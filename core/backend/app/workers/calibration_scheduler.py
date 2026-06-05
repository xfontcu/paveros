"""
Calibration Scheduler Worker — PaverOS V593 / NM3-1

Worker asyncio que cada 24h consulta quality.v_calibration_status (V593) y
crea action_items para instrumentos con calibración vencida o próxima.

Niveles iso17025_status (de la vista V593):
  OVERDUE             — calibración vencida (URGENTE, retirar uso producción)
  DUE_7D              — vence en ≤7 días (CRÍTICO, agendar)
  DUE_30D             — vence en ≤30 días (PLANIFICAR)
  NEVER_CALIBRATED    — instrumento nuevo sin calibrar (REVISAR setup)
  INTERVAL_UNDEFINED  — sin intervalo configurado (REVISAR config maestro)
  OK                  — no genera alerta

Cumplimiento normativo:
  - ISO 17025 §6.4 — instrumentos de medida calibrados y trazables a patrones
  - IATF 16949 §7.1.5 — control de medios de medición
  - MSA Reference Manual 4th Ed. — Gauge R&R verdict en última calibración

Diseño:
  - Poll cada POLL_INTERVAL_SECONDS = 86400 (24h)
  - Deduplica: no crea action_item duplicado si ya existe abierto para mismo instrument_id
  - Asigna a equipo de metrología (lookup vía dept code 'METROLOGY')
  - Si OVERDUE: además marca instrumento como NOT_AVAILABLE_FOR_PRODUCTION

Integración main.py:
  from app.workers.calibration_scheduler import calibration_scheduler_loop
  task = asyncio.create_task(calibration_scheduler_loop(), name="calibration_scheduler")
"""

import asyncio
import logging
from typing import Any, Dict, List

from app.database import db

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS: int = 86400  # 24h
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 900.0

PRIORITY_BY_STATUS = {
    "OVERDUE": "P0",
    "DUE_7D": "P1",
    "DUE_30D": "P2",
    "NEVER_CALIBRATED": "P2",
    "INTERVAL_UNDEFINED": "P3",
}

TITLE_TEMPLATE = {
    "OVERDUE": "CALIBRACIÓN VENCIDA — {code} {desc} (vencido hace {abs_days}d)",
    "DUE_7D": "Calibración vence en ≤7 días — {code} {desc}",
    "DUE_30D": "Calibración vence en ≤30 días — agendar {code} {desc}",
    "NEVER_CALIBRATED": "Instrumento NUNCA calibrado — {code} {desc}",
    "INTERVAL_UNDEFINED": "Intervalo calibración sin configurar — {code} {desc}",
}


def _fetch_calibration_alerts() -> List[Dict[str, Any]]:
    try:
        return db.execute_query(
            """SELECT instrument_id, instrument_code, description, instrument_type,
                      manufacturer, model, serial_number,
                      last_calibration_date, next_calibration_due,
                      certificate_number, msa_gage_rr_pct, msa_verdict,
                      iso17025_status, days_to_due, company_id
               FROM quality.v_calibration_status
               WHERE iso17025_status IN
                  ('OVERDUE','DUE_7D','DUE_30D','NEVER_CALIBRATED','INTERVAL_UNDEFINED')"""
        )
    except Exception:
        logger.debug("Vista quality.v_calibration_status no disponible aún.")
        return []


def _action_item_already_open(instrument_id: str, status: str) -> bool:
    rows = db.execute_query(
        """SELECT 1
           FROM knowledge.action_items
           WHERE source_table = 'maintenance.calibration_instruments'
             AND source_id = ?
             AND metadata_json LIKE ?
             AND status IN ('open','in_progress')""",
        (instrument_id, f'%"iso17025_status":"{status}"%'),
    )
    return len(rows) > 0


def _resolve_metrology_team_lead() -> str | None:
    """Lookup staff lead del departamento METROLOGY."""
    try:
        rows = db.execute_query(
            """SELECT TOP 1 s.id AS staff_id
               FROM dbo.staff s
               INNER JOIN rrhh.departments d ON d.id = s.department_id
               WHERE d.code = 'METROLOGY' AND s.is_active = 1
               ORDER BY s.security_level DESC"""
        )
        if rows:
            return rows[0].get("staff_id")
    except Exception:
        pass
    return None


def _mark_instrument_not_available(instrument_id: str) -> None:
    """Si OVERDUE, marca instrumento NOT_AVAILABLE_FOR_PRODUCTION."""
    try:
        db.execute_non_query(
            """UPDATE maintenance.calibration_instruments
               SET calibration_status = 'OVERDUE',
                   available_for_production = 0,
                   modified_at = GETDATE(),
                   modified_by = 'calibration_scheduler'
               WHERE id = ?""",
            (instrument_id,),
        )
    except Exception as exc:
        logger.debug("No se pudo marcar instrument %s NOT_AVAILABLE: %s", instrument_id, exc)


def _create_action_item(alert: Dict[str, Any], assigned_to: str | None) -> None:
    instrument_id = alert["instrument_id"]
    status = alert["iso17025_status"]
    code = alert.get("instrument_code") or "?"
    desc = alert.get("description") or "?"
    days = alert.get("days_to_due")
    abs_days = abs(days) if days is not None else 0

    priority = PRIORITY_BY_STATUS.get(status, "P3")
    title = TITLE_TEMPLATE.get(status, "Calibración alerta").format(
        code=code, desc=desc, abs_days=abs_days
    )

    metadata = (
        f'{{"iso17025_status":"{status}",'
        f'"days_to_due":{days if days is not None else "null"},'
        f'"instrument_code":"{code}",'
        f'"next_calibration_due":"{alert.get("next_calibration_due") or ""}",'
        f'"msa_verdict":"{alert.get("msa_verdict") or ""}",'
        f'"msa_gage_rr_pct":{alert.get("msa_gage_rr_pct") or "null"}}}'
    )

    db.execute_non_query(
        """INSERT INTO knowledge.action_items
            (id, title, priority, status, source_table, source_id,
             assigned_to_staff_id, metadata_json, created_at, created_by)
           VALUES (NEWID(), ?, ?, 'open',
                   'maintenance.calibration_instruments', ?, ?, ?, GETDATE(),
                   'calibration_scheduler')""",
        (title, priority, instrument_id, assigned_to, metadata),
    )

    if status == "OVERDUE":
        _mark_instrument_not_available(instrument_id)

    logger.info("Calibración alerta creada: %s · priority %s · assigned %s",
                title, priority, assigned_to)


def _process_calibration_alerts() -> int:
    alerts = _fetch_calibration_alerts()
    if not alerts:
        return 0
    metrology_lead = _resolve_metrology_team_lead()
    created = 0
    for alert in alerts:
        instrument_id = alert["instrument_id"]
        status = alert["iso17025_status"]
        if _action_item_already_open(instrument_id, status):
            continue
        try:
            _create_action_item(alert, metrology_lead)
            created += 1
        except Exception as exc:
            logger.exception("Error creando action_item calibration instrument=%s: %s",
                             instrument_id, exc)
    return created


async def calibration_scheduler_loop() -> None:
    backoff = MIN_BACKOFF
    logger.info("Calibration scheduler iniciado (poll cada %ds)", POLL_INTERVAL_SECONDS)

    while True:
        try:
            created = await asyncio.to_thread(_process_calibration_alerts)
            if created > 0:
                logger.info("Calibration cycle: %d alertas nuevas creadas.", created)
            backoff = MIN_BACKOFF
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("Calibration scheduler cancelado.")
            raise
        except Exception as exc:
            logger.exception("Error calibration scheduler loop: %s", exc)
            await asyncio.sleep(backoff)
            backoff = min(backoff * 2, MAX_BACKOFF)
