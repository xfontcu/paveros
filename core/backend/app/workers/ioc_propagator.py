"""
IoC Propagator Worker — ADR-036 Director 2026-05-30 (ciberseguridad mesh)

Worker asyncio que cada 30s detecta IoCs nuevos en compliance.iocs y los
propaga al resto del enjambre via canal "telemetría inversa".

⚠️ ESTADO: SKELETON / STUB H2.
  - Tabla compliance.iocs pendiente V601
  - NATS broker no operativo todavía
  - Threat intel feeds externos (CVE, signatures) integración pendiente
  - Esta implementación simula propagación pero NO toca red real
  - Tests cubren detección + threshold quarantine + dedup

Patrón objetivo (ADR-036):
  1) Cada caja detecta IoC localmente (anomaly detection, signature match)
  2) Caja escribe IoC en su tabla local → telemetría inversa al Hub
  3) Hub agrega + valida + correlaciona cross-caja
  4) Si >= QUARANTINE_THRESHOLD cajas confirman → quarantine mesh
  5) Hub broadcast IoC + quarantine instruction a todas las cajas
  6) SLA: <30s desde detección hasta aplicación última caja

Tipos IoC:
  - HASH_MALICIOUS (md5, sha256 archivo malicioso)
  - IP_SUSPICIOUS (IP origen tráfico sospechoso)
  - PATTERN_ATTACK (regex/yara rule match)
  - SIGNATURE_CVE (CVE-XXXX-XXXX firma vulnerable)
  - BEHAVIOR_ANOMALY (acceso fuera horario, escalada privilegios)

Cumplimiento:
  - ADR-036 IoC propagation + quarantine automática
  - ISO 27001 A.12.6 vulnerabilidades técnicas
  - SOC2 CC7.2 monitoring anomalies
  - TISAX L4 incident response

Integración main.py:
  from app.workers.ioc_propagator import ioc_propagator_loop
  task = asyncio.create_task(ioc_propagator_loop(), name="ioc_propagator")
"""

import asyncio
import logging
import os
from datetime import datetime
from typing import Any, Dict, List

from app.database import db

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS: int = int(os.environ.get("IOC_POLL_INTERVAL", "30"))
QUARANTINE_THRESHOLD: int = int(os.environ.get("IOC_QUARANTINE_THRESHOLD", "3"))
MIN_BACKOFF: float = 30.0
MAX_BACKOFF: float = 600.0


def _fetch_new_iocs() -> List[Dict[str, Any]]:
    """Detecta IoCs nuevos no propagados todavía.

    Tabla compliance.iocs (V601 pendiente — stub returns [] gracefully).
    """
    try:
        return db.execute_query(
            """SELECT ioc_id, ioc_type, ioc_value, source_box_id,
                      severity, confidence_score, detected_at
               FROM compliance.iocs
               WHERE propagated = 0 AND is_active = 1
               ORDER BY detected_at DESC"""
        )
    except Exception:
        logger.debug("compliance.iocs tabla no existe aún (V601 pendiente)")
        return []


def _count_corroborating_boxes(ioc_value: str, ioc_type: str) -> int:
    """Cuántas cajas reportaron el mismo IoC (threshold confidence)."""
    try:
        rows = db.execute_query(
            """SELECT COUNT(DISTINCT source_box_id) AS n_boxes
               FROM compliance.iocs
               WHERE ioc_value = ? AND ioc_type = ? AND is_active = 1""",
            (ioc_value, ioc_type),
        )
        return int(rows[0].get("n_boxes") or 0) if rows else 0
    except Exception:
        return 0


def _should_quarantine(ioc: Dict[str, Any]) -> bool:
    """Decide si activar quarantine basado en threshold + severity."""
    n_corroborating = _count_corroborating_boxes(ioc["ioc_value"], ioc["ioc_type"])
    return n_corroborating >= QUARANTINE_THRESHOLD


def _broadcast_ioc_to_mesh(ioc: Dict[str, Any], quarantine: bool) -> int:
    """Broadcast IoC + quarantine instruction a todas las cajas.

    H2 stub: solo log. H3: NATS publish a 'enjambre.security.ioc'.
    Returns: number of boxes notified (stub = 0).
    """
    action = "QUARANTINE" if quarantine else "BLOCK"
    logger.warning(
        "IoC %s broadcast: type=%s value=%s severity=%s (H2 stub — H3 NATS pendiente)",
        action, ioc.get("ioc_type"), ioc.get("ioc_value", "")[:50],
        ioc.get("severity"),
    )
    return 0


def _mark_propagated(ioc_id: str, boxes_notified: int) -> None:
    try:
        db.execute_non_query(
            """UPDATE compliance.iocs
               SET propagated = 1, propagated_at = GETDATE(),
                   boxes_notified = ?
               WHERE ioc_id = ?""",
            (boxes_notified, ioc_id),
        )
    except Exception:
        # CRITICAL: silenciar este error causaría que el IoC se reprocese
        # indefinidamente en cada ciclo (propagated=0 nunca se actualiza).
        logger.error("IoC: _mark_propagated falló para ioc_id=%s — IoC se reintentará en próximo ciclo", ioc_id, exc_info=True)


def _create_director_alert_if_critical(ioc: Dict[str, Any]) -> None:
    """Si IoC severity=CRITICAL crea action_item P0 al Director."""
    if ioc.get("severity") != "CRITICAL":
        return

    # Buscar Director L7
    try:
        rows = db.execute_query(
            """SELECT TOP 1 id FROM dbo.staff
               WHERE security_level = 7 AND is_active = 1
               ORDER BY created_at"""
        )
        director_id = rows[0].get("id") if rows else None

        title = (
            f"SECURITY ALERT — IoC CRITICAL propagado: "
            f"{ioc.get('ioc_type')} value={str(ioc.get('ioc_value', ''))[:80]}"
        )
        metadata = (
            f'{{"ioc_type":"{ioc.get("ioc_type")}",'
            f'"severity":"CRITICAL","propagated_at":"runtime",'
            f'"source_worker":"ioc_propagator"}}'
        )
        db.execute_non_query(
            """INSERT INTO knowledge.action_items
                (id, title, priority, status, source_table, source_id,
                 assigned_to_staff_id, metadata_json, created_at, created_by)
               VALUES (NEWID(), ?, 'P0', 'open',
                       'compliance.iocs', ?, ?, ?, GETDATE(),
                       'ioc_propagator')""",
            (title, ioc.get("ioc_id"), director_id, metadata),
        )
    except Exception:
        logger.exception("IoC: error creando alert P0 Director")


def _process_ioc_cycle() -> int:
    iocs = _fetch_new_iocs()
    if not iocs:
        return 0

    propagated = 0
    for ioc in iocs:
        try:
            quarantine = _should_quarantine(ioc)
            boxes = _broadcast_ioc_to_mesh(ioc, quarantine)
            _mark_propagated(ioc.get("ioc_id"), boxes)
            _create_director_alert_if_critical(ioc)
            propagated += 1
        except Exception:
            logger.exception("IoC propagation failed for %s", ioc.get("ioc_id"))

    return propagated


async def ioc_propagator_loop() -> None:
    backoff = MIN_BACKOFF
    logger.info("IoC propagator iniciado (poll cada %ds · quarantine threshold %d cajas)",
                POLL_INTERVAL_SECONDS, QUARANTINE_THRESHOLD)

    while True:
        try:
            n = await asyncio.to_thread(_process_ioc_cycle)
            if n > 0:
                logger.warning("IoC cycle: %d IoCs propagated.", n)
            backoff = MIN_BACKOFF
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("IoC propagator cancelado.")
            raise
        except Exception:
            logger.exception("IoC propagator loop error.")
            await asyncio.sleep(backoff)
            backoff = min(backoff * 2, MAX_BACKOFF)
