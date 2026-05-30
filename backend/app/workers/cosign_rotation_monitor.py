"""
Cosign Rotation Monitor Worker — ADR-031 cert distribution (Worker 23)

Worker asyncio daily check expiración:
  - TDE database master key (12 meses default rotación)
  - TDE certificates per database (12 meses)
  - Cosign signing keys (12 meses)
  - Backup encryption certificates (24 meses)
  - WebAuthn server attestation (5 años)

Alertas:
  CRITICAL P0 — cert expira <7 días
  HIGH P1 — cert expira <30 días
  MEDIUM P2 — cert expira <90 días (planning)

Asigna a Director ROL47 (único custodio claves).

Cumplimiento:
  - ADR-031 TDE cert distribution sneakernet
  - ADR-021 Backup encryption TDE rotation
  - ISO 27001 A.10.1 cryptographic controls
  - SOC2 CC6.1 key management

⚠️ ESTADO: stub. Queries asumen tablas SQL Server master.sys.certificates +
custodian table interna. Si schema incompleto, retorna 0 gracefully.

Integración main.py:
  from app.workers.cosign_rotation_monitor import cosign_rotation_loop
  task = asyncio.create_task(cosign_rotation_loop(), name="cosign_rotation")
"""

import asyncio
import logging
import os
from datetime import datetime
from typing import Any, Dict, List

from app.database import db

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS: int = int(os.environ.get("COSIGN_ROT_POLL_INTERVAL", "86400"))  # 24h
ALERT_CRITICAL_DAYS: int = 7
ALERT_HIGH_DAYS: int = 30
ALERT_MEDIUM_DAYS: int = 90
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 3600.0


def _fetch_sql_certs() -> List[Dict[str, Any]]:
    """Lista TDE + service certificates SQL Server + días expiración."""
    try:
        return db.execute_query(
            """SELECT name AS cert_name, subject,
                      DATEDIFF(DAY, GETDATE(), expiry_date) AS days_to_expiry,
                      thumbprint, expiry_date
               FROM master.sys.certificates
               WHERE pvt_key_encryption_type IN ('MK','PW','SM')
                 AND expiry_date IS NOT NULL"""
        )
    except Exception:
        logger.debug("master.sys.certificates query no aplicable (permisos).")
        return []


def _fetch_custodian_keys() -> List[Dict[str, Any]]:
    """Lista claves custodian (cosign + backup) registradas internamente."""
    try:
        return db.execute_query(
            """SELECT key_id, key_type, custodian_name,
                      DATEDIFF(DAY, GETDATE(), expiry_date) AS days_to_expiry,
                      cosign_fingerprint, expiry_date
               FROM security.cryptographic_keys
               WHERE is_active = 1 AND expiry_date IS NOT NULL"""
        )
    except Exception:
        # Tabla security.cryptographic_keys pendiente — gracefully []
        return []


def _classify_severity(days_to_expiry: int) -> tuple[str, str] | None:
    """Returns (severity_label, priority_p) or None si no urgente."""
    if days_to_expiry < 0:
        return ("EXPIRED", "P0")
    if days_to_expiry <= ALERT_CRITICAL_DAYS:
        return ("CRITICAL", "P0")
    if days_to_expiry <= ALERT_HIGH_DAYS:
        return ("HIGH", "P1")
    if days_to_expiry <= ALERT_MEDIUM_DAYS:
        return ("MEDIUM", "P2")
    return None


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


def _action_item_already_open(cert_name: str, severity: str) -> bool:
    try:
        rows = db.execute_query(
            """SELECT 1 FROM knowledge.action_items
               WHERE source_table = 'security.cryptographic_keys'
                 AND metadata_json LIKE ?
                 AND status IN ('open','in_progress')""",
            (f'%"cert":"{cert_name}","severity":"{severity}"%',),
        )
        return len(rows) > 0
    except Exception:
        return False


def _create_rotation_alert(cert: Dict[str, Any], severity: str, priority: str) -> None:
    cert_name = cert.get("cert_name") or cert.get("key_id") or "unknown"
    days = cert.get("days_to_expiry")
    director_id = _resolve_director()

    if _action_item_already_open(cert_name, severity):
        return

    title = (
        f"COSIGN/TDE rotation {severity} — {cert_name} expira en {days}d"
        if days >= 0 else
        f"COSIGN/TDE EXPIRED — {cert_name} venció hace {abs(days)}d"
    )
    metadata = (
        f'{{"cert":"{cert_name}","severity":"{severity}",'
        f'"days_to_expiry":{days},'
        f'"thumbprint":"{cert.get("thumbprint", "")}",'
        f'"adr":"ADR-031"}}'
    )
    try:
        db.execute_non_query(
            """INSERT INTO knowledge.action_items
                (id, title, priority, status, source_table, source_id,
                 assigned_to_staff_id, metadata_json, created_at, created_by)
               VALUES (NEWID(), ?, ?, 'open',
                       'security.cryptographic_keys', NULL, ?, ?, GETDATE(),
                       'cosign_rotation_monitor')""",
            (title, priority, director_id, metadata),
        )
        logger.warning("Cert rotation alert: %s · priority %s", title, priority)
    except Exception:
        logger.exception("Cosign rotation alert creation failed")


def _process_rotation_cycle() -> int:
    certs = _fetch_sql_certs() + _fetch_custodian_keys()
    if not certs:
        return 0

    alerts_created = 0
    for cert in certs:
        days = cert.get("days_to_expiry")
        if days is None:
            continue
        classification = _classify_severity(int(days))
        if not classification:
            continue
        severity, priority = classification
        try:
            _create_rotation_alert(cert, severity, priority)
            alerts_created += 1
        except Exception:
            logger.exception("Cert processing failed")
    return alerts_created


async def cosign_rotation_loop() -> None:
    backoff = MIN_BACKOFF
    logger.info("Cosign rotation monitor iniciado (poll cada %ds)", POLL_INTERVAL_SECONDS)

    while True:
        try:
            n = await asyncio.to_thread(_process_rotation_cycle)
            if n > 0:
                logger.warning("Cosign rotation cycle: %d alertas creadas.", n)
            backoff = MIN_BACKOFF
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("Cosign rotation monitor cancelado.")
            raise
        except Exception:
            logger.exception("Cosign rotation loop error.")
            await asyncio.sleep(backoff)
            backoff = min(backoff * 2, MAX_BACKOFF)
