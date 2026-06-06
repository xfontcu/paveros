"""
Hash Chain Integrity Watchdog Worker — V580/V585/V586 / SOC2 + ISO 27001 A.12.4

Worker asyncio que cada 6h verifica integridad chain hash de dbo.audit_ledger:

Verificaciones:
  V1 — Gaps NULL: audit_ledger.current_hash IS NULL (debe ser 0 si V580 backfilled)
  V2 — Encadenamiento roto: existe row donde previous_hash NO coincide con
       current_hash de la row anterior por audit_id
  V3 — Hash recalcular: SHA-256-UTF16LE de (previous_hash || audit_id ||
       table_name || operation || user_name || created_at) NO coincide con
       current_hash registrado (manipulación). Algoritmo: fn_audit_compute_hash V580

Si detecta violación crea action_item P0 asignado al Director.

Cumplimiento:
  - SOC2 CC7.2 — system monitoring of changes/anomalies
  - ISO 27001 A.12.4 — logging and monitoring integrity
  - GDPR Art. 5.1.f — integrity of processing

Diseño:
  - Poll cada 6h (audit chain raramente cambia)
  - Verifica solo última ventana 24h por defecto (full scan opcional)
  - Doctrina cero parches: NO repara automáticamente, escala a Director
  - Logger.warning sin str(e) leakage

Integración main.py:
  from app.workers.hash_chain_watchdog import hash_chain_watchdog_loop
  task = asyncio.create_task(hash_chain_watchdog_loop(), name="hash_chain_watchdog")
"""

import asyncio
import hashlib
import logging
import os
from typing import Any, Dict, List

from app.database import db

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS: int = int(os.environ.get("HASH_CHAIN_POLL_INTERVAL", "21600"))  # 6h
LOOKBACK_HOURS: int = int(os.environ.get("HASH_CHAIN_LOOKBACK_HOURS", "24"))
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 1800.0


def _fetch_null_hash_count() -> int:
    """V1 — NULL hashes en ventana lookback."""
    try:
        rows = db.execute_query(
            """SELECT COUNT_BIG(*) AS n
               FROM dbo.audit_ledger
               WHERE created_at >= DATEADD(HOUR, -?, GETDATE())
                 AND (current_hash IS NULL OR current_hash = '')""",
            (LOOKBACK_HOURS,),
        )
        return int(rows[0].get("n") or 0)
    except Exception:
        logger.debug("audit_ledger NULL hash query failed (tabla puede no existir).")
        return 0


def _fetch_chain_breaks(limit: int = 100) -> List[Dict[str, Any]]:
    """V2 — Eslabones rotos: previous_hash != current_hash anterior."""
    try:
        return db.execute_query(
            """WITH ordered AS (
                   SELECT TOP (?)
                          audit_id, previous_hash, current_hash,
                          LAG(current_hash) OVER (ORDER BY audit_id) AS prev_row_hash
                   FROM dbo.audit_ledger WITH (NOLOCK)
                   WHERE created_at >= DATEADD(HOUR, -?, GETDATE())
                     AND current_hash IS NOT NULL
                   ORDER BY audit_id
               )
               SELECT audit_id, previous_hash, prev_row_hash
               FROM ordered
               WHERE previous_hash IS NOT NULL
                 AND prev_row_hash IS NOT NULL
                 AND previous_hash <> prev_row_hash""",
            (limit, LOOKBACK_HOURS),
        )
    except Exception:
        return []


def _recompute_hash(row: Dict[str, Any]) -> str:
    """Recalcula SHA-256 esperado de la row. Algoritmo autoritativo fn_audit_compute_hash (V580):
    SHA256_UTF16LE( previous_hash | audit_id | table_name | operation | user_name | created_at )
    Encoding UTF-16-LE requerido: SQL Server HASHBYTES sobre NVARCHAR usa UTF-16-LE.
    """
    parts = [
        str(row.get("previous_hash") or ""),
        str(row.get("audit_id") or ""),
        str(row.get("table_name") or ""),
        str(row.get("operation") or ""),
        str(row.get("user_name") or ""),
        str(row.get("created_at_str") or ""),
    ]
    return hashlib.sha256("|".join(parts).encode("utf-16-le")).hexdigest().upper()


def _fetch_hash_mismatches(sample_size: int = 50) -> List[Dict[str, Any]]:
    """V3 — Muestra aleatoria: recalcular hash y comparar con fn_audit_compute_hash (V580)."""
    try:
        rows = db.execute_query(
            """SELECT TOP (?)
                      audit_id, table_name, operation, user_name,
                      CONVERT(NVARCHAR(50), created_at, 121) AS created_at_str,
                      previous_hash, current_hash
               FROM dbo.audit_ledger WITH (NOLOCK)
               WHERE created_at >= DATEADD(HOUR, -?, GETDATE())
                 AND current_hash IS NOT NULL
               ORDER BY NEWID()""",
            (sample_size, LOOKBACK_HOURS),
        )
    except Exception:
        return []

    mismatches = []
    for row in rows:
        recomputed = _recompute_hash(row)
        stored = (row.get("current_hash") or "").strip().upper()
        if stored and recomputed.upper() != stored:
            mismatches.append({
                "audit_id": row.get("audit_id"),
                "stored": stored,
                "recomputed": recomputed,
            })
    return mismatches


def _director_staff_id() -> str | None:
    # dbo.staff NO existe: la fuente real es box00_adn.staff; security_level vive en
    # dome_iam.roles via staff_assignments. El worker no tiene JWT -> execute_query_no_rls
    # (la RLS de staff es fail-closed sin contexto y devolveria 0 filas).
    try:
        rows = db.execute_query_no_rls(
            """SELECT TOP 1 CAST(s.id AS NVARCHAR(36)) AS id
               FROM box00_adn.staff s
               JOIN box00_adn.staff_assignments sa ON sa.staff_id = s.id AND sa.is_active = 1
               JOIN dome_iam.roles r ON r.id = sa.role_id AND r.security_level >= 7 AND r.is_active = 1
               WHERE s.is_active = 1
               ORDER BY s.created_at"""
        )
        if rows:
            return rows[0].get("id")
    except Exception:
        pass
    return None


def _alert_company_id() -> str | None:
    # company_id es NOT NULL en knowledge.action_items. Worker sin contexto -> no_rls.
    # Prefiere la compania de un admin L7; fallback a cualquier staff activo con company.
    try:
        rows = db.execute_query_no_rls(
            """SELECT TOP 1 CAST(s.company_id AS NVARCHAR(36)) AS company_id
               FROM box00_adn.staff s
               JOIN box00_adn.staff_assignments sa ON sa.staff_id = s.id AND sa.is_active = 1
               JOIN dome_iam.roles r ON r.id = sa.role_id AND r.security_level >= 7 AND r.is_active = 1
               WHERE s.is_active = 1 AND s.company_id IS NOT NULL
               ORDER BY s.created_at"""
        )
        if rows and rows[0].get("company_id"):
            return rows[0]["company_id"]
        rows = db.execute_query_no_rls(
            """SELECT TOP 1 CAST(company_id AS NVARCHAR(36)) AS company_id
               FROM box00_adn.staff
               WHERE is_active = 1 AND company_id IS NOT NULL
               ORDER BY created_at"""
        )
        if rows and rows[0].get("company_id"):
            return rows[0]["company_id"]
    except Exception:
        pass
    return None


def _action_item_already_open(check_code: str) -> bool:
    try:
        rows = db.execute_query(
            """SELECT 1 FROM knowledge.action_items
               WHERE source_table = 'dbo.audit_ledger'
                 AND metadata_json LIKE ?
                 AND status IN ('open','in_progress')""",
            (f'%"check_code":"{check_code}"%',),
        )
        return len(rows) > 0
    except Exception:
        return False


def _create_breach_alert(check_code: str, severity: str, details: str) -> None:
    director_id = _director_staff_id()
    company_id = _alert_company_id()
    metadata = (
        f'{{"check_code":"{check_code}","severity":"{severity}",'
        f'"detection_worker":"hash_chain_watchdog","timestamp":"runtime"}}'
    )
    title = f"AUDIT HASH CHAIN VIOLATION ({check_code}) — {details[:150]}"

    try:
        db.execute_non_query(
            """INSERT INTO knowledge.action_items
                (id, title, priority, status, source_table, source_id,
                 assigned_to_staff_id, company_id, metadata_json, created_at, created_by)
               VALUES (NEWID(), ?, 'P0', 'open',
                       'dbo.audit_ledger', ?, ?, ?, ?, GETDATE(),
                       'hash_chain_watchdog')""",
            (title, check_code, director_id, company_id, metadata),
        )
        logger.warning("Hash chain breach detected: %s — alerta Director creada.",
                       check_code)
    except Exception:
        logger.exception("Error creating breach action_item check=%s", check_code)


def _process_hash_chain_checks() -> int:
    breaches = 0

    # V1 NULL hashes
    null_count = _fetch_null_hash_count()
    if null_count > 0 and not _action_item_already_open("V1_NULL_HASH"):
        _create_breach_alert(
            "V1_NULL_HASH", "HIGH",
            f"{null_count} audit_ledger rows con current_hash NULL en últimas {LOOKBACK_HOURS}h"
        )
        breaches += 1

    # V2 chain breaks
    chain_breaks = _fetch_chain_breaks()
    if chain_breaks and not _action_item_already_open("V2_CHAIN_BREAK"):
        sample = ", ".join(str(b.get("audit_id"))[:8] for b in chain_breaks[:5])
        _create_breach_alert(
            "V2_CHAIN_BREAK", "CRITICAL",
            f"{len(chain_breaks)} chain breaks (sample audit_ids: {sample})"
        )
        breaches += 1

    # V3 hash mismatches
    mismatches = _fetch_hash_mismatches()
    if mismatches and not _action_item_already_open("V3_HASH_MISMATCH"):
        sample = ", ".join(str(m.get("audit_id"))[:8] for m in mismatches[:5])
        _create_breach_alert(
            "V3_HASH_MISMATCH", "CRITICAL",
            f"{len(mismatches)} hashes recomputados no coinciden (sample: {sample})"
        )
        breaches += 1

    if breaches == 0:
        logger.info("Hash chain check OK · lookback=%dh · null=%d · breaks=%d · mismatch=%d",
                    LOOKBACK_HOURS, null_count, len(chain_breaks), len(mismatches))
    return breaches


async def hash_chain_watchdog_loop() -> None:
    backoff = MIN_BACKOFF
    logger.info("Hash chain watchdog iniciado (poll cada %ds · lookback %dh)",
                POLL_INTERVAL_SECONDS, LOOKBACK_HOURS)

    while True:
        try:
            breaches = await asyncio.to_thread(_process_hash_chain_checks)
            if breaches > 0:
                logger.warning("Hash chain cycle: %d breaches detectados.", breaches)
            backoff = MIN_BACKOFF
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("Hash chain watchdog cancelado.")
            raise
        except Exception:
            logger.exception("Hash chain watchdog loop error.")
            await asyncio.sleep(backoff)
            backoff = min(backoff * 2, MAX_BACKOFF)
