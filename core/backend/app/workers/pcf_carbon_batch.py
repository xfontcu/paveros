"""
PCF Carbon Batch Worker — ISO 14067 §7.2.4 (Worker 22)

Worker asyncio que cada semana (lunes 3 AM) calcula huella carbono
(Product Carbon Footprint) por producto consolidando:
  - sustainability.v_ti_carbon_footprint_monthly (V591 ADR-032)
  - sustainability.ti_infrastructure_devices (V591)
  - Si existe tabla sustainability.pcf_history, persiste agregación

Patrón:
  1) Lee carbon footprint mensual último mes cerrado
  2) Compara con mes anterior → delta_pct
  3) Si abs(delta_pct) > 10% → action_item P3 Director Sostenibilidad
  4) Si carbon_kg_co2e > umbral (configurable) → P2

Cumplimiento:
  - ISO 14067 §7.2.4 product carbon footprint quantification
  - SBTi (Science-Based Targets initiative) reporting prep
  - Director constitucional: huella carbono visible Director 2026-05-29

⚠️ ESTADO: SKELETON H2. Consume vista V591 si existe.
Si no existe → returns gracefully sin action.

Integración main.py:
  from app.workers.pcf_carbon_batch import pcf_carbon_batch_loop
  task = asyncio.create_task(pcf_carbon_batch_loop(), name="pcf_carbon_batch")
"""

import asyncio
import logging
import os
from typing import Any, Dict, List

from app.database import db

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS: int = int(os.environ.get("PCF_POLL_INTERVAL", "604800"))  # 7 días
DELTA_THRESHOLD_PCT: float = float(os.environ.get("PCF_DELTA_ALERT_PCT", "10.0"))
HIGH_FOOTPRINT_KG: float = float(os.environ.get("PCF_HIGH_THRESHOLD_KG", "1000.0"))
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 3600.0


def _fetch_monthly_footprint() -> List[Dict[str, Any]]:
    """Lee footprint último mes cerrado + mes anterior."""
    try:
        return db.execute_query(
            """SELECT TOP 24 year, month, total_power_w, total_kwh_month,
                      total_kg_co2e_month, n_devices, company_id
               FROM sustainability.v_ti_carbon_footprint_monthly
               ORDER BY year DESC, month DESC"""
        )
    except Exception:
        logger.debug("sustainability.v_ti_carbon_footprint_monthly no disponible.")
        return []


def _compute_delta(current: float, previous: float) -> float:
    if previous == 0:
        return 0.0
    return ((current - previous) / previous) * 100.0


def _persist_pcf_snapshot(month_data: Dict[str, Any]) -> None:
    """Persiste snapshot en sustainability.pcf_history si existe."""
    try:
        db.execute_non_query(
            """INSERT INTO sustainability.pcf_history
                (id, year, month, total_kg_co2e, n_devices, company_id,
                 created_at)
               VALUES (NEWID(), ?, ?, ?, ?, ?, GETDATE())""",
            (month_data.get("year"), month_data.get("month"),
             month_data.get("total_kg_co2e_month") or 0,
             month_data.get("n_devices") or 0,
             month_data.get("company_id")),
        )
    except Exception:
        # Tabla pcf_history no existe — log debug y continúa
        logger.debug("sustainability.pcf_history no existe (pendiente migración).")


def _resolve_sustainability_director() -> str | None:
    """Lookup staff del dept SOSTENIBILIDAD security_level más alto."""
    try:
        rows = db.execute_query(
            """SELECT TOP 1 s.id AS staff_id
               FROM dbo.staff s
               INNER JOIN rrhh.departments d ON d.id = s.department_id
               WHERE d.code IN ('SOSTENIBILIDAD','SUSTAINABILITY','ESG')
                 AND s.is_active = 1
               ORDER BY s.security_level DESC"""
        )
        if rows:
            return rows[0].get("staff_id")
    except Exception:
        pass
    # Fallback: Director L7
    try:
        rows = db.execute_query(
            """SELECT TOP 1 id FROM dbo.staff
               WHERE security_level = 7 AND is_active = 1"""
        )
        return rows[0].get("id") if rows else None
    except Exception:
        return None


def _action_item_already_open(year: int, month: int, alert_type: str) -> bool:
    try:
        rows = db.execute_query(
            """SELECT 1 FROM knowledge.action_items
               WHERE source_table = 'sustainability.v_ti_carbon_footprint_monthly'
                 AND metadata_json LIKE ?
                 AND status IN ('open','in_progress')""",
            (f'%"year":{year},"month":{month},"alert_type":"{alert_type}"%',),
        )
        return len(rows) > 0
    except Exception:
        return False


def _create_pcf_alert(
    year: int, month: int, kg: float, delta_pct: float,
    alert_type: str, priority: str, assignee: str | None,
) -> None:
    if _action_item_already_open(year, month, alert_type):
        return

    title = (
        f"PCF {alert_type} — {year}-{month:02d}: "
        f"{kg:,.1f} kg CO2e (Δ {delta_pct:+.1f}% vs mes anterior)"
    )
    metadata = (
        f'{{"year":{year},"month":{month},"alert_type":"{alert_type}",'
        f'"kg_co2e":{kg:.2f},"delta_pct":{delta_pct:.2f},'
        f'"iso_standard":"ISO 14067 §7.2.4"}}'
    )
    try:
        db.execute_non_query(
            """INSERT INTO knowledge.action_items
                (id, title, priority, status, source_table, source_id,
                 assigned_to_staff_id, metadata_json, created_at, created_by)
               VALUES (NEWID(), ?, ?, 'open',
                       'sustainability.v_ti_carbon_footprint_monthly', NULL,
                       ?, ?, GETDATE(), 'pcf_carbon_batch')""",
            (title, priority, assignee, metadata),
        )
        logger.info("PCF alert created: %s · priority %s", title, priority)
    except Exception:
        logger.exception("PCF alert creation failed")


def _process_pcf_cycle() -> int:
    monthly = _fetch_monthly_footprint()
    if len(monthly) < 2:
        # Necesita al menos 2 meses para delta
        return 0

    current = monthly[0]
    previous = monthly[1]
    current_kg = float(current.get("total_kg_co2e_month") or 0)
    prev_kg = float(previous.get("total_kg_co2e_month") or 0)
    delta_pct = _compute_delta(current_kg, prev_kg)

    # Persist snapshot histórico
    _persist_pcf_snapshot(current)

    assignee = _resolve_sustainability_director()
    alerts = 0

    # Alert por delta significativo
    if abs(delta_pct) > DELTA_THRESHOLD_PCT:
        alert_type = "INCREASE" if delta_pct > 0 else "DECREASE"
        priority = "P2" if delta_pct > 20 else "P3"
        _create_pcf_alert(
            current["year"], current["month"], current_kg, delta_pct,
            alert_type, priority, assignee,
        )
        alerts += 1

    # Alert por footprint alto absoluto
    if current_kg > HIGH_FOOTPRINT_KG:
        _create_pcf_alert(
            current["year"], current["month"], current_kg, delta_pct,
            "HIGH_ABSOLUTE", "P2", assignee,
        )
        alerts += 1

    return alerts


async def pcf_carbon_batch_loop() -> None:
    backoff = MIN_BACKOFF
    logger.info("PCF Carbon batch iniciado (poll cada %ds · delta threshold ±%.1f%%)",
                POLL_INTERVAL_SECONDS, DELTA_THRESHOLD_PCT)

    while True:
        try:
            n = await asyncio.to_thread(_process_pcf_cycle)
            if n > 0:
                logger.info("PCF cycle: %d alertas generadas.", n)
            backoff = MIN_BACKOFF
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("PCF Carbon batch cancelado.")
            raise
        except Exception:
            logger.exception("PCF Carbon batch loop error.")
            await asyncio.sleep(backoff)
            backoff = min(backoff * 2, MAX_BACKOFF)
