"""
BCP Health Monitor Worker — PaverOS V590 / NM4-2

Worker asyncio que cada 12h consulta engineering.v_bcp_critical_components (V590)
y monitoriza componentes críticos (wear_class A/B) con riesgo de continuidad.

Niveles bcp_risk_level (de la vista V590):
  CRITICAL — wear_class A + (sin supplier O lead_time >30d)
  HIGH     — wear_class A + lead_time >14d, o wear_class A/B sin lead_time
  MEDIUM   — wear_class A con supplier corto
  LOW      — el resto

Alerta cuando bcp_risk_level CRITICAL/HIGH y stock actual cae bajo umbral:
  umbral_min = MAX(min_stock_level, lead_time_days × consumo_diario_promedio × 1.5)

Cumplimiento normativo:
  - ISO 22301 §8.4 — Business Continuity Plan operativo
  - IATF 16949 §6.1.2.3 — análisis de riesgos cadena suministro
  - Kraljic Matrix (alineado con V595)

Diseño:
  - Poll cada POLL_INTERVAL_SECONDS = 43200 (12h)
  - Calcula stock actual desde maintenance.stock_movements sum(in)-sum(out)
  - Deduplica: no crea action_item duplicado si ya hay abierto por mismo component_id
  - Asigna a Compras (dept code 'PURCHASING') o Director si Compras no resuelve

Integración main.py:
  from app.workers.bcp_health_monitor import bcp_health_monitor_loop
  task = asyncio.create_task(bcp_health_monitor_loop(), name="bcp_health_monitor")
"""

import asyncio
import logging
from typing import Any, Dict, List

from app.database import db

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS: int = 43200  # 12h
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 900.0

PRIORITY_BY_RISK = {
    "CRITICAL": "P0",
    "HIGH": "P1",
    "MEDIUM": "P2",
}


def _fetch_critical_components() -> List[Dict[str, Any]]:
    try:
        return db.execute_query(
            """SELECT component_id, die_id, die_number, position_code,
                      component_category, wear_class, min_stock_level,
                      supplier_id, supplier_name, lead_time_days,
                      avg_lead_deviation_days, bcp_risk_level,
                      bcp_continuity_status, company_id
               FROM engineering.v_bcp_critical_components
               WHERE bcp_risk_level IN ('CRITICAL','HIGH')"""
        )
    except Exception:
        logger.debug("Vista engineering.v_bcp_critical_components no disponible aún.")
        return []


def _current_stock(component_id: str) -> float:
    try:
        rows = db.execute_query(
            """SELECT COALESCE(SUM(
                   CASE WHEN movement_type IN ('input','receipt') THEN quantity
                        WHEN movement_type IN ('consumption','output','salida_chatarra') THEN -quantity
                        ELSE 0 END
               ), 0) AS current_stock
               FROM maintenance.stock_movements
               WHERE component_def_id = ?""",
            (component_id,),
        )
        if rows:
            return float(rows[0].get("current_stock") or 0)
    except Exception as exc:
        logger.debug("Stock query falló component=%s: %s", component_id, exc)
    return 0.0


def _daily_consumption_12m(component_id: str) -> float:
    try:
        rows = db.execute_query(
            """SELECT COALESCE(SUM(quantity), 0) / 365.0 AS daily_avg
               FROM maintenance.stock_movements
               WHERE component_def_id = ?
                 AND movement_type IN ('consumption','output')
                 AND created_at >= DATEADD(MONTH, -12, GETDATE())""",
            (component_id,),
        )
        if rows:
            return float(rows[0].get("daily_avg") or 0)
    except Exception:
        pass
    return 0.0


def _action_item_already_open(component_id: str, risk: str) -> bool:
    rows = db.execute_query(
        """SELECT 1 FROM knowledge.action_items
           WHERE source_table = 'engineering.die_components'
             AND source_id = ?
             AND metadata_json LIKE ?
             AND status IN ('open','in_progress')""",
        (component_id, f'%"bcp_risk_level":"{risk}"%'),
    )
    return len(rows) > 0


def _resolve_purchasing_lead() -> str | None:
    try:
        rows = db.execute_query(
            """SELECT TOP 1 s.id AS staff_id
               FROM dbo.staff s
               INNER JOIN rrhh.departments d ON d.id = s.department_id
               WHERE d.code = 'PURCHASING' AND s.is_active = 1
               ORDER BY s.security_level DESC"""
        )
        if rows:
            return rows[0].get("staff_id")
    except Exception:
        pass
    return None


def _create_action_item(comp: Dict[str, Any], current_stock: float,
                        threshold: float, assigned_to: str | None) -> None:
    component_id = comp["component_id"]
    risk = comp["bcp_risk_level"]
    pos = comp.get("position_code") or "?"
    die_num = comp.get("die_number") or "?"
    supplier = comp.get("supplier_name") or "SIN PROVEEDOR"
    lead = comp.get("lead_time_days")
    priority = PRIORITY_BY_RISK.get(risk, "P3")

    title = (
        f"BCP {risk} — componente {pos} troquel {die_num} · "
        f"stock {current_stock:.0f} < umbral {threshold:.0f} · "
        f"supplier {supplier} (lead {lead}d)"
    )

    metadata = (
        f'{{"bcp_risk_level":"{risk}",'
        f'"current_stock":{current_stock:.2f},'
        f'"threshold":{threshold:.2f},'
        f'"lead_time_days":{lead if lead is not None else "null"},'
        f'"continuity_status":"{comp.get("bcp_continuity_status") or ""}",'
        f'"supplier_id":"{comp.get("supplier_id") or ""}"}}'
    )

    db.execute_non_query(
        """INSERT INTO knowledge.action_items
            (id, title, priority, status, source_table, source_id,
             assigned_to_staff_id, metadata_json, created_at, created_by)
           VALUES (NEWID(), ?, ?, 'open',
                   'engineering.die_components', ?, ?, ?, GETDATE(),
                   'bcp_health_monitor')""",
        (title, priority, component_id, assigned_to, metadata),
    )
    logger.warning("BCP alerta %s · component=%s · stock %.0f<umbral %.0f",
                   risk, component_id, current_stock, threshold)


def _process_bcp_alerts() -> int:
    components = _fetch_critical_components()
    if not components:
        return 0
    purchasing_lead = _resolve_purchasing_lead()
    created = 0
    for comp in components:
        component_id = comp["component_id"]
        risk = comp["bcp_risk_level"]
        if _action_item_already_open(component_id, risk):
            continue

        stock = _current_stock(component_id)
        lead = comp.get("lead_time_days") or 30
        daily = _daily_consumption_12m(component_id)
        min_level = float(comp.get("min_stock_level") or 0)
        # Umbral: max(min_stock_level, lead_time × consumo_diario × 1.5 safety factor)
        threshold = max(min_level, lead * daily * 1.5)

        if stock < threshold:
            try:
                _create_action_item(comp, stock, threshold, purchasing_lead)
                created += 1
            except Exception as exc:
                logger.exception("Error creando action_item BCP component=%s: %s",
                                 component_id, exc)
    return created


async def bcp_health_monitor_loop() -> None:
    backoff = MIN_BACKOFF
    logger.info("BCP health monitor iniciado (poll cada %ds)", POLL_INTERVAL_SECONDS)

    while True:
        try:
            created = await asyncio.to_thread(_process_bcp_alerts)
            if created > 0:
                logger.warning("BCP cycle: %d alertas nuevas creadas.", created)
            backoff = MIN_BACKOFF
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("BCP health monitor cancelado.")
            raise
        except Exception as exc:
            logger.exception("Error BCP monitor loop: %s", exc)
            await asyncio.sleep(backoff)
            backoff = min(backoff * 2, MAX_BACKOFF)
