"""
EPI Expiry Notifier Worker — PaverOS V594 / NM3-3

Worker asyncio que cada 24h consulta safety.v_epi_expiry_alerts (V594) y
crea action_items en knowledge.action_items para EPIs próximos a caducar.

Niveles alerta (de la vista V594):
  EXPIRED       — ya caducó (URGENTE, retirar EPI inmediato)
  EXPIRES_7D    — caduca en ≤7 días (CRÍTICO, reponer ya)
  EXPIRES_30D   — caduca en ≤30 días (PLANIFICAR reposición)
  NO_EXPIRY_SET — sin fecha caducidad (revisar configuración)
  OK            — no genera alerta

Cumplimiento normativo:
  - ISO 45001 §8.1.2 — gestión de EPI con trazabilidad
  - STN-21 — trazabilidad EPI batch_number + en_norm
  - Reglamento UE 2016/425 — vigencia EPI categoría II/III

Diseño:
  - Poll cada POLL_INTERVAL_SECONDS = 86400 (24h)
  - Deduplica: no crea action_item duplicado si ya existe abierto para misma delivery_id
  - Asigna a staff supervisor de la persona afectada (lookup vía rrhh.organigrama)
  - Backoff exponencial ante errores BD

Integración main.py:
  from app.workers.epi_expiry_notifier import epi_expiry_notifier_loop
  task = asyncio.create_task(epi_expiry_notifier_loop(), name="epi_expiry_notifier")
"""

import asyncio
import logging
from typing import Any, Dict, List

from app.database import db

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS: int = 86400  # 24h
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 900.0

PRIORITY_BY_ALERT = {
    "EXPIRED": "P0",
    "EXPIRES_7D": "P1",
    "EXPIRES_30D": "P2",
    "NO_EXPIRY_SET": "P3",
}

ALERT_TITLE_TEMPLATE = {
    "EXPIRED": "EPI CADUCADO — retirar {epi_name} ({epi_code}) entregado a staff {staff_id}",
    "EXPIRES_7D": "EPI caduca en ≤7 días — reponer {epi_name} ({epi_code}) staff {staff_id}",
    "EXPIRES_30D": "EPI caduca en ≤30 días — planificar reposición {epi_name} ({epi_code})",
    "NO_EXPIRY_SET": "EPI sin fecha caducidad — revisar config {epi_name} ({epi_code})",
}


def _fetch_alerts() -> List[Dict[str, Any]]:
    try:
        return db.execute_query(
            """SELECT delivery_id, staff_id, epi_id, epi_code, epi_name,
                      category, batch_number, en_norm,
                      delivered_at, expiry_date, days_to_expiry, alert_level
               FROM safety.v_epi_expiry_alerts
               WHERE alert_level IN ('EXPIRED','EXPIRES_7D','EXPIRES_30D','NO_EXPIRY_SET')"""
        )
    except Exception:
        logger.debug("Vista safety.v_epi_expiry_alerts no disponible aún.")
        return []


def _action_item_already_open(delivery_id: str, alert_level: str) -> bool:
    rows = db.execute_query(
        """SELECT 1
           FROM knowledge.action_items
           WHERE source_table = 'safety.epi_deliveries'
             AND source_id = ?
             AND metadata_json LIKE ?
             AND status IN ('open','in_progress')""",
        (delivery_id, f'%"alert_level":"{alert_level}"%'),
    )
    return len(rows) > 0


def _resolve_supervisor_staff_id(staff_id: str) -> str | None:
    """Lookup supervisor PRL del empleado vía rrhh.staff_supervisor_map (si existe)."""
    try:
        rows = db.execute_query(
            """SELECT TOP 1 supervisor_staff_id
               FROM rrhh.staff_supervisor_map
               WHERE staff_id = ? AND is_active = 1""",
            (staff_id,),
        )
        if rows:
            return rows[0].get("supervisor_staff_id")
    except Exception:
        pass
    return None


def _create_action_item(alert: Dict[str, Any]) -> None:
    delivery_id = alert["delivery_id"]
    alert_level = alert["alert_level"]
    epi_name = alert.get("epi_name") or "?"
    epi_code = alert.get("epi_code") or "?"
    staff_id = alert.get("staff_id") or "?"
    priority = PRIORITY_BY_ALERT.get(alert_level, "P3")
    title = ALERT_TITLE_TEMPLATE.get(alert_level, "EPI alerta").format(
        epi_name=epi_name, epi_code=epi_code, staff_id=staff_id
    )

    supervisor = _resolve_supervisor_staff_id(staff_id)
    assigned_to = supervisor or staff_id

    metadata = (
        f'{{"alert_level":"{alert_level}",'
        f'"days_to_expiry":{alert.get("days_to_expiry") or "null"},'
        f'"epi_code":"{epi_code}","epi_name":"{epi_name}",'
        f'"en_norm":"{alert.get("en_norm") or ""}",'
        f'"batch_number":"{alert.get("batch_number") or ""}"}}'
    )

    db.execute_non_query(
        """INSERT INTO knowledge.action_items
            (id, title, priority, status, source_table, source_id,
             assigned_to_staff_id, metadata_json, created_at, created_by)
           VALUES (NEWID(), ?, ?, 'open',
                   'safety.epi_deliveries', ?, ?, ?, GETDATE(), 'epi_expiry_notifier')""",
        (title, priority, delivery_id, assigned_to, metadata),
    )
    logger.info(
        "EPI alerta creada: %s · staff %s · supervisor %s · priority %s",
        title, staff_id, supervisor, priority,
    )


def _process_epi_alerts() -> int:
    alerts = _fetch_alerts()
    created = 0
    for alert in alerts:
        delivery_id = alert["delivery_id"]
        alert_level = alert["alert_level"]
        if _action_item_already_open(delivery_id, alert_level):
            continue
        try:
            _create_action_item(alert)
            created += 1
        except Exception as exc:
            logger.exception("Error creando action_item EPI delivery=%s: %s", delivery_id, exc)
    return created


async def epi_expiry_notifier_loop() -> None:
    backoff = MIN_BACKOFF
    logger.info("EPI expiry notifier iniciado (poll cada %ds)", POLL_INTERVAL_SECONDS)

    while True:
        try:
            created = await asyncio.to_thread(_process_epi_alerts)
            if created > 0:
                logger.info("EPI cycle: %d alertas nuevas creadas.", created)
            backoff = MIN_BACKOFF
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("EPI expiry notifier cancelado.")
            raise
        except Exception as exc:
            logger.exception("Error EPI notifier loop: %s", exc)
            await asyncio.sleep(backoff)
            backoff = min(backoff * 2, MAX_BACKOFF)
