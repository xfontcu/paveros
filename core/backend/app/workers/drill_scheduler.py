"""
DR Drill Scheduler Worker — ADR-027 ISO 22301 §8.5 (Worker 24)

Worker asyncio diario que verifica:
  - Si último DR drill se ejecutó dentro de 30 días → OK
  - Si >30d sin drill → action_item P1 al Director
  - Si >60d sin drill → action_item P0 CRITICAL (compliance gap)

Cumplimiento:
  - ADR-027 RTO ≤60min RPO=0 + drill mensual obligatorio
  - ADR-033 OWASP + DR drill mensual live
  - ISO 22301 §8.5 BCP testing requirements
  - IATF 16949 §6.1.2.3 análisis riesgos verificable

Tipos drill tracked:
  - DB_BACKUP_RESTORE — restore backup encrypted + verify
  - HUB_FAILOVER — Hub HA activa-pasiva drill
  - CAJA_FAILOVER_GEMELA — caja física → caja gemela (ADR-029)
  - NETWORK_MESH_SPLIT — split-brain scenario
  - IOC_PROPAGATION — IoC mesh propagation test
  - GDPR_SUBJECT_RIGHTS — derechos GDPR (acceso/borrado)

⚠️ STUB: tabla compliance.dr_drills pendiente V602.

Integración main.py:
  from app.workers.drill_scheduler import drill_scheduler_loop
  task = asyncio.create_task(drill_scheduler_loop(), name="drill_scheduler")
"""

import asyncio
import logging
import os
from datetime import datetime
from typing import Any, Dict, List

from app.database import db

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS: int = int(os.environ.get("DRILL_POLL_INTERVAL", "86400"))  # 24h
WARN_DAYS = 30
CRITICAL_DAYS = 60
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 3600.0

DRILL_TYPES = [
    "DB_BACKUP_RESTORE",
    "HUB_FAILOVER",
    "CAJA_FAILOVER_GEMELA",
    "NETWORK_MESH_SPLIT",
    "IOC_PROPAGATION",
    "GDPR_SUBJECT_RIGHTS",
]


def _fetch_last_drill_per_type() -> Dict[str, Dict[str, Any]]:
    """Para cada DRILL_TYPE devuelve último drill registrado."""
    last_per_type: Dict[str, Dict[str, Any]] = {}
    try:
        rows = db.execute_query(
            """SELECT drill_type,
                      MAX(executed_at) AS last_executed_at,
                      DATEDIFF(DAY, MAX(executed_at), GETDATE()) AS days_since
               FROM compliance.dr_drills
               WHERE is_active = 1 AND success = 1
               GROUP BY drill_type"""
        )
        for r in rows:
            last_per_type[r["drill_type"]] = r
    except Exception:
        logger.debug("compliance.dr_drills tabla no existe (V602 pendiente)")
    return last_per_type


def _resolve_director() -> str | None:
    try:
        rows = db.execute_query(
            """SELECT TOP 1 id FROM dbo.staff
               WHERE security_level = 7 AND is_active = 1
               ORDER BY created_at"""
        )
        return rows[0].get("id") if rows else None
    except Exception:
        return None


def _action_item_already_open(drill_type: str, severity: str) -> bool:
    try:
        rows = db.execute_query(
            """SELECT 1 FROM knowledge.action_items
               WHERE source_table = 'compliance.dr_drills'
                 AND metadata_json LIKE ?
                 AND status IN ('open','in_progress')""",
            (f'%"drill_type":"{drill_type}","severity":"{severity}"%',),
        )
        return len(rows) > 0
    except Exception:
        return False


def _create_drill_alert(drill_type: str, days_since: int | None, severity: str, priority: str) -> None:
    if _action_item_already_open(drill_type, severity):
        return
    director_id = _resolve_director()
    days_str = f"{days_since}d" if days_since is not None else "NEVER"
    title = (
        f"DR drill {severity} — {drill_type} no ejecutado en {days_str} "
        f"(ISO 22301 §8.5)"
    )
    metadata = (
        f'{{"drill_type":"{drill_type}","severity":"{severity}",'
        f'"days_since":{days_since if days_since is not None else "null"},'
        f'"adr":"ADR-027","iso":"22301 §8.5"}}'
    )
    try:
        db.execute_non_query(
            """INSERT INTO knowledge.action_items
                (id, title, priority, status, source_table, source_id,
                 assigned_to_staff_id, metadata_json, created_at, created_by)
               VALUES (NEWID(), ?, ?, 'open',
                       'compliance.dr_drills', NULL, ?, ?, GETDATE(),
                       'drill_scheduler')""",
            (title, priority, director_id, metadata),
        )
        logger.warning("Drill alert: %s · priority %s", title, priority)
    except Exception:
        logger.exception("Drill alert creation failed")


def _process_drill_cycle() -> int:
    last_drills = _fetch_last_drill_per_type()
    alerts_created = 0

    for drill_type in DRILL_TYPES:
        last = last_drills.get(drill_type)
        days_since = last.get("days_since") if last else None

        # NUNCA ejecutado → CRITICAL
        if days_since is None:
            _create_drill_alert(drill_type, None, "NEVER", "P0")
            alerts_created += 1
            continue

        # >60d sin drill → CRITICAL
        if days_since > CRITICAL_DAYS:
            _create_drill_alert(drill_type, days_since, "CRITICAL", "P0")
            alerts_created += 1
            continue

        # >30d sin drill → HIGH
        if days_since > WARN_DAYS:
            _create_drill_alert(drill_type, days_since, "HIGH", "P1")
            alerts_created += 1
            continue

    return alerts_created


async def drill_scheduler_loop() -> None:
    backoff = MIN_BACKOFF
    logger.info("Drill scheduler iniciado (poll cada %ds · drill types: %s)",
                POLL_INTERVAL_SECONDS, len(DRILL_TYPES))

    while True:
        try:
            n = await asyncio.to_thread(_process_drill_cycle)
            if n > 0:
                logger.warning("Drill cycle: %d alertas creadas.", n)
            backoff = MIN_BACKOFF
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("Drill scheduler cancelado.")
            raise
        except Exception:
            logger.exception("Drill scheduler loop error.")
            await asyncio.sleep(backoff)
            backoff = min(backoff * 2, MAX_BACKOFF)
