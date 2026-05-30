"""Rutas API para Dashboard GMAO - PaverBD v27
Fase 4: KPIs avanzados (MTBF, MTTR, disponibilidad, tendencias, desgaste)."""
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, Query, Depends
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()


@router.get("/gmao-summary")
@handle_api_error
@catch_api_errors
def gmao_summary(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Resumen principal del GMAO"""
    rls_die, rls_die_params = rls_company_filter(current_user, "d.")
    rls_wo, rls_wo_params = rls_company_filter(current_user, "wo.")
    rls_sl, rls_sl_params = rls_company_filter(current_user, "sl.")

    active_dies = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.dies d WHERE d.status = 'active' AND d.is_active = 1 AND " + rls_die,
        rls_die_params
    )
    open_wos = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.work_orders wo WHERE wo.status NOT IN ('completed','cancelled') AND wo.is_active = 1 AND " + rls_wo,
        rls_wo_params
    )
    low_stock = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.stock_levels sl"
        " JOIN engineering.die_components dc ON dc.id = sl.component_def_id"
        " WHERE dc.min_stock_level > 0 AND sl.available_quantity < dc.min_stock_level AND " + rls_sl,
        rls_sl_params
    )
    overdue = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.dies d"
        " WHERE d.next_maintenance_due < CAST(SYSDATETIME() AS DATE)"
        " AND d.status = 'active' AND d.is_active = 1 AND " + rls_die,
        rls_die_params
    )
    return {
        "active_dies": active_dies or 0,
        "open_work_orders": open_wos or 0,
        "low_stock_alerts": low_stock or 0,
        "overdue_maintenance": overdue or 0,
    }


@router.get("/die-status-distribution")
@handle_api_error
@catch_api_errors
def die_status_distribution(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Distribución de troqueles por estado"""
    return db.execute_query(
        "SELECT status, COUNT(*) AS count FROM engineering.dies WHERE is_active = 1 GROUP BY status ORDER BY count DESC"
    )


@router.get("/wo-by-priority")
@handle_api_error
@catch_api_errors
def wo_by_priority(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """OTs agrupadas por prioridad y estado"""
    return db.execute_query("""
        SELECT priority, status, COUNT(*) AS count
        FROM maintenance.work_orders WHERE is_active = 1
        GROUP BY priority, status ORDER BY priority, status
    """)


@router.get("/recent-activity")
@handle_api_error
@catch_api_errors
def recent_activity(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Últimos 20 eventos del lifecycle"""
    return db.execute_query("""
        SELECT TOP 20 cl.event_type, cl.event_notes, cl.created_at,
               ci.barcode_id, d.die_number,
               CONCAT(s.first_name, ' ', s.last_name) AS performed_by_name
        FROM maintenance.component_lifecycle_log cl
        LEFT JOIN engineering.component_instances ci ON ci.id = cl.component_instance_id
        LEFT JOIN engineering.dies d ON d.id = cl.die_id
        LEFT JOIN box00_adn.staff s ON s.id = cl.performed_by
        ORDER BY cl.created_at DESC
    """)


@router.get("/stock-alerts-summary")
@handle_api_error
@catch_api_errors
def stock_alerts_summary(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Resumen de alertas de stock por severidad"""
    return db.execute_query("""
        SELECT
            SUM(CASE WHEN sl.available_quantity <= 0 THEN 1 ELSE 0 END) AS critical,
            SUM(CASE WHEN sl.available_quantity > 0
                      AND dc.min_stock_level > 0
                      AND sl.available_quantity <= dc.min_stock_level * 0.5 THEN 1 ELSE 0 END) AS high,
            SUM(CASE WHEN dc.min_stock_level > 0
                      AND sl.available_quantity > dc.min_stock_level * 0.5
                      AND sl.available_quantity <= dc.min_stock_level THEN 1 ELSE 0 END) AS medium,
            COUNT(*) AS total_monitored
        FROM maintenance.stock_levels sl
        JOIN engineering.die_components dc ON dc.id = sl.component_def_id
    """)


# ── FASE 4: KPIs Avanzados ─────────────────────────────────────────────────


@router.get("/kpi/mtbf-mttr")
@handle_api_error
@catch_api_errors
def kpi_mtbf_mttr(
    months: int = Query(6, ge=1, le=24),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """MTBF y MTTR por troquel (últimos N meses).

    - MTBF (Mean Time Between Failures): días promedio entre OTs completadas por troquel
    - MTTR (Mean Time To Repair): horas promedio desde started_at hasta completed_at
    - Disponibilidad: % del tiempo que el troquel NO está en mantenimiento
    """
    rls_sql, rls_params = rls_company_filter(current_user, "d.")

    sql = f"""
        WITH wo_completed AS (
            SELECT wo.die_id, wo.started_at, wo.completed_at,
                   DATEDIFF(HOUR, wo.started_at, wo.completed_at) AS repair_hours,
                   ROW_NUMBER() OVER (PARTITION BY wo.die_id ORDER BY wo.completed_at) AS rn,
                   LAG(wo.completed_at) OVER (PARTITION BY wo.die_id ORDER BY wo.completed_at) AS prev_completed
            FROM maintenance.work_orders wo
            JOIN engineering.dies d ON d.id = wo.die_id
            WHERE wo.status = 'completed'
              AND wo.started_at IS NOT NULL
              AND wo.completed_at IS NOT NULL
              AND wo.completed_at >= DATEADD(MONTH, -?, SYSDATETIME())
              AND wo.is_active = 1
              AND {rls_sql}
        )
        SELECT d.die_number, d.id AS die_id, d.status AS die_status,
               COUNT(wc.die_id) AS completed_wos,
               ISNULL(AVG(wc.repair_hours), 0) AS mttr_hours,
               ISNULL(AVG(CASE WHEN wc.prev_completed IS NOT NULL
                   THEN DATEDIFF(DAY, wc.prev_completed, wc.started_at)
                   ELSE NULL END), 0) AS mtbf_days,
               ISNULL(SUM(wc.repair_hours), 0) AS total_downtime_hours,
               CASE WHEN COUNT(wc.die_id) > 0
                    THEN ROUND(100.0 - (CAST(SUM(wc.repair_hours) AS FLOAT)
                         / (? * 24.0 * 30.0) * 100.0), 1)
                    ELSE 100.0 END AS availability_pct
        FROM engineering.dies d
        LEFT JOIN wo_completed wc ON wc.die_id = d.id
        WHERE d.is_active = 1 AND d.status = 'active'
        GROUP BY d.die_number, d.id, d.status
        ORDER BY completed_wos DESC, d.die_number
    """
    params = [months] + rls_params + [months]
    return db.execute_query(sql, params)


@router.get("/kpi/cost-trends")
@handle_api_error
@catch_api_errors
def kpi_cost_trends(
    months: int = Query(12, ge=1, le=36),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Tendencia de costes de mantenimiento por mes (labor + piezas)."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")

    sql = f"""
        SELECT FORMAT(wo.completed_at, 'yyyy-MM') AS month,
               COUNT(*) AS completed_wos,
               ISNULL(SUM(wo.total_labor_hours), 0) AS total_labor_hours,
               ISNULL(SUM(wo.total_parts_cost), 0) AS total_parts_cost,
               ISNULL(SUM(wo.total_cost), 0) AS total_cost,
               ISNULL(AVG(wo.total_cost), 0) AS avg_cost_per_wo
        FROM maintenance.work_orders wo
        JOIN engineering.dies d ON d.id = wo.die_id
        WHERE wo.status = 'completed'
          AND wo.completed_at >= DATEADD(MONTH, -?, SYSDATETIME())
          AND wo.is_active = 1
          AND {rls_sql}
        GROUP BY FORMAT(wo.completed_at, 'yyyy-MM')
        ORDER BY month
    """
    params = [months] + rls_params
    return db.execute_query(sql, params)


@router.get("/kpi/component-wear")
@handle_api_error
@catch_api_errors
def kpi_component_wear(
    die_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Análisis de desgaste de componentes: vida útil restante, ciclos de rectificado.

    Calcula para cada instancia activa:
    - % de vida útil consumida (basado en longitud)
    - Ciclos de rectificado restantes
    - Estimación de vida útil restante en días (basado en tasa de desgaste histórica)
    """
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    conditions = [rls_sql, "ci.is_active = 1", "ci.status NOT IN ('discarded')"]
    params = list(rls_params)

    if die_id:
        conditions.append("dc.die_id = ?")
        params.append(str(die_id))

    where = " AND ".join(conditions)

    sql = f"""
        SELECT ci.id AS instance_id, ci.barcode_id, ci.status,
               ci.current_length_mm, ci.regrind_count,
               dc.position_code, dc.component_category,
               dc.nominal_length_mm, dc.minimum_safe_length_mm,
               dc.max_regrind_cycles,
               d.die_number,
               -- Vida util basada en longitud
               CASE WHEN dc.nominal_length_mm > dc.minimum_safe_length_mm
                    THEN ROUND(
                        (CAST(dc.nominal_length_mm - ci.current_length_mm AS FLOAT)
                         / NULLIF(dc.nominal_length_mm - dc.minimum_safe_length_mm, 0)) * 100, 1)
                    ELSE 0 END AS wear_pct,
               -- Margen restante
               ISNULL(ci.current_length_mm - dc.minimum_safe_length_mm, 0) AS remaining_mm,
               -- Ciclos restantes
               ISNULL(dc.max_regrind_cycles - ci.regrind_count, 0) AS cycles_remaining,
               -- Severidad
               CASE
                   WHEN ci.current_length_mm <= dc.minimum_safe_length_mm THEN 'critical'
                   WHEN dc.nominal_length_mm > dc.minimum_safe_length_mm
                        AND (ci.current_length_mm - dc.minimum_safe_length_mm)
                            / NULLIF(dc.nominal_length_mm - dc.minimum_safe_length_mm, 0) < 0.2
                        THEN 'high'
                   WHEN dc.nominal_length_mm > dc.minimum_safe_length_mm
                        AND (ci.current_length_mm - dc.minimum_safe_length_mm)
                            / NULLIF(dc.nominal_length_mm - dc.minimum_safe_length_mm, 0) < 0.5
                        THEN 'medium'
                   ELSE 'low'
               END AS severity,
               -- Tasa de desgaste (rectificados/dia basada en lifecycle)
               (SELECT TOP 1
                    CASE WHEN DATEDIFF(DAY, MIN(cl2.created_at), MAX(cl2.created_at)) > 0
                         THEN ROUND(
                            CAST(COUNT(*) AS FLOAT)
                            / NULLIF(DATEDIFF(DAY, MIN(cl2.created_at), MAX(cl2.created_at)), 1), 4)
                         ELSE NULL END
                FROM maintenance.component_lifecycle_log cl2
                WHERE cl2.component_instance_id = ci.id
                  AND cl2.event_type = 'ground'
               ) AS wear_rate_mm_per_day
        FROM engineering.component_instances ci
        JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        WHERE {where}
        ORDER BY
            CASE
                WHEN ci.current_length_mm <= dc.minimum_safe_length_mm THEN 0
                WHEN dc.nominal_length_mm > dc.minimum_safe_length_mm
                     AND (ci.current_length_mm - dc.minimum_safe_length_mm)
                         / NULLIF(dc.nominal_length_mm - dc.minimum_safe_length_mm, 0) < 0.2
                     THEN 1
                ELSE 2
            END,
            ci.current_length_mm ASC
    """
    return db.execute_query(sql, params)


@router.get("/kpi/wo-flow-stats")
@handle_api_error
@catch_api_errors
def kpi_wo_flow_stats(
    months: int = Query(6, ge=1, le=24),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Estadísticas del flujo de OTs: tiempos promedio por fase, tasas de completado/cancelación."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")

    sql = f"""
        SELECT
            COUNT(*) AS total_wos,
            SUM(CASE WHEN wo.status = 'completed' THEN 1 ELSE 0 END) AS completed,
            SUM(CASE WHEN wo.status = 'cancelled' THEN 1 ELSE 0 END) AS cancelled,
            SUM(CASE WHEN wo.status IN ('draft','pending','assigned','in_progress','on_hold')
                THEN 1 ELSE 0 END) AS in_flight,
            -- Tasa de completado (%)
            CASE WHEN COUNT(*) > 0
                 THEN ROUND(100.0 * SUM(CASE WHEN wo.status = 'completed' THEN 1 ELSE 0 END)
                      / COUNT(*), 1)
                 ELSE 0 END AS completion_rate,
            -- Tiempo promedio creacion → inicio (horas)
            AVG(CASE WHEN wo.started_at IS NOT NULL
                THEN CAST(DATEDIFF(HOUR, wo.created_at, wo.started_at) AS FLOAT)
                ELSE NULL END) AS avg_hours_to_start,
            -- MTTR promedio (horas)
            AVG(CASE WHEN wo.completed_at IS NOT NULL AND wo.started_at IS NOT NULL
                THEN CAST(DATEDIFF(HOUR, wo.started_at, wo.completed_at) AS FLOAT)
                ELSE NULL END) AS avg_mttr_hours,
            -- Coste promedio por OT completada
            AVG(CASE WHEN wo.status = 'completed' THEN wo.total_cost ELSE NULL END) AS avg_cost,
            -- Por tipo de mantenimiento
            SUM(CASE WHEN wo.maintenance_type = 'preventive' THEN 1 ELSE 0 END) AS preventive_count,
            SUM(CASE WHEN wo.maintenance_type = 'corrective' THEN 1 ELSE 0 END) AS corrective_count,
            SUM(CASE WHEN wo.maintenance_type = 'predictive' THEN 1 ELSE 0 END) AS predictive_count
        FROM maintenance.work_orders wo
        JOIN engineering.dies d ON d.id = wo.die_id
        WHERE wo.created_at >= DATEADD(MONTH, -?, SYSDATETIME())
          AND wo.is_active = 1
          AND {rls_sql}
    """
    params = [months] + rls_params
    result = db.execute_query(sql, params)
    return result[0] if result else {}


@router.get("/kpi/predictive-alerts")
@handle_api_error
@catch_api_errors
def kpi_predictive_alerts(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Alertas predictivas: componentes cercanos a fin de vida, mantenimientos vencidos,
    y troqueles con alta frecuencia de fallos."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")

    alerts = []

    # 1. Componentes con desgaste critico o alto (< 20% vida util)
    sql_wear = (
        "SELECT ci.barcode_id, dc.position_code, dc.component_category,"
        " d.die_number, ci.current_length_mm, dc.minimum_safe_length_mm,"
        " dc.nominal_length_mm, ci.regrind_count, dc.max_regrind_cycles"
        " FROM engineering.component_instances ci"
        " JOIN engineering.die_components dc ON dc.id = ci.component_def_id"
        " JOIN engineering.dies d ON d.id = dc.die_id"
        " WHERE ci.is_active = 1"
        " AND ci.status IN ('installed', 'in_stock')"
        " AND dc.nominal_length_mm > dc.minimum_safe_length_mm"
        " AND (ci.current_length_mm - dc.minimum_safe_length_mm)"
        " / NULLIF(dc.nominal_length_mm - dc.minimum_safe_length_mm, 0) < 0.2"
        " AND " + rls_sql +
        " ORDER BY (ci.current_length_mm - dc.minimum_safe_length_mm) ASC"
    )
    wear_alerts = db.execute_query(sql_wear, rls_params)

    for w in wear_alerts:
        remaining = float(w["current_length_mm"] - w["minimum_safe_length_mm"])
        alerts.append({
            "type": "wear",
            "severity": "critical" if remaining <= 0 else "high",
            "title": f"Desgaste critico: {w['position_code']} en {w['die_number']}",
            "detail": f"Quedan {remaining:.2f} mm de margen. "
                      f"Rectificados: {w['regrind_count']}/{w['max_regrind_cycles']}",
            "entity": {"die_number": w["die_number"], "barcode": w["barcode_id"]},
        })

    # 2. Mantenimientos vencidos
    sql_overdue = (
        "SELECT d.die_number, d.next_maintenance_due, d.last_maintenance_date,"
        " DATEDIFF(DAY, d.next_maintenance_due, SYSDATETIME()) AS days_overdue"
        " FROM engineering.dies d"
        " WHERE d.next_maintenance_due < CAST(SYSDATETIME() AS DATE)"
        " AND d.status = 'active' AND d.is_active = 1"
        " AND " + rls_sql +
        " ORDER BY d.next_maintenance_due ASC"
    )
    overdue = db.execute_query(sql_overdue, rls_params)

    for o in overdue:
        alerts.append({
            "type": "overdue",
            "severity": "critical" if o["days_overdue"] > 30 else "high" if o["days_overdue"] > 7 else "medium",
            "title": f"Mantenimiento vencido: {o['die_number']}",
            "detail": f"Vencido hace {o['days_overdue']} dias (ultima mto: {o['last_maintenance_date']})",
            "entity": {"die_number": o["die_number"]},
        })

    # 3. Troqueles con alta frecuencia de fallos (>3 correctivos en 3 meses)
    sql_failures = (
        "SELECT d.die_number, COUNT(*) AS corrective_count"
        " FROM maintenance.work_orders wo"
        " JOIN engineering.dies d ON d.id = wo.die_id"
        " WHERE wo.maintenance_type = 'corrective'"
        " AND wo.created_at >= DATEADD(MONTH, -3, SYSDATETIME())"
        " AND wo.is_active = 1"
        " AND " + rls_sql +
        " GROUP BY d.die_number"
        " HAVING COUNT(*) >= 3"
        " ORDER BY COUNT(*) DESC"
    )
    frequent_failures = db.execute_query(sql_failures, rls_params)

    for f in frequent_failures:
        alerts.append({
            "type": "frequent_failure",
            "severity": "high",
            "title": f"Alta frecuencia de fallos: {f['die_number']}",
            "detail": f"{f['corrective_count']} correctivos en los ultimos 3 meses",
            "entity": {"die_number": f["die_number"]},
        })

    # 4. Ciclos de rectificado agotados
    sql_regrind = (
        "SELECT ci.barcode_id, dc.position_code, d.die_number,"
        " ci.regrind_count, dc.max_regrind_cycles"
        " FROM engineering.component_instances ci"
        " JOIN engineering.die_components dc ON dc.id = ci.component_def_id"
        " JOIN engineering.dies d ON d.id = dc.die_id"
        " WHERE ci.is_active = 1"
        " AND ci.status IN ('installed', 'in_stock')"
        " AND dc.max_regrind_cycles > 0"
        " AND ci.regrind_count >= dc.max_regrind_cycles"
        " AND " + rls_sql
    )
    regrind_exhausted = db.execute_query(sql_regrind, rls_params)

    for r in regrind_exhausted:
        alerts.append({
            "type": "regrind_exhausted",
            "severity": "high",
            "title": f"Ciclos agotados: {r['position_code']} en {r['die_number']}",
            "detail": f"Rectificados: {r['regrind_count']}/{r['max_regrind_cycles']}. Reemplazar.",
            "entity": {"die_number": r["die_number"], "barcode": r["barcode_id"]},
        })

    # Ordenar por severidad
    severity_order = {"critical": 0, "high": 1, "medium": 2, "low": 3}
    alerts.sort(key=lambda a: severity_order.get(a["severity"], 9))

    return {
        "total_alerts": len(alerts),
        "by_severity": {
            "critical": sum(1 for a in alerts if a["severity"] == "critical"),
            "high": sum(1 for a in alerts if a["severity"] == "high"),
            "medium": sum(1 for a in alerts if a["severity"] == "medium"),
        },
        "alerts": alerts,
    }


# ── Dashboard Ejecutivo Consolidado ──────────────────────────────────────────


@router.get("/executive-summary")
@handle_api_error
@catch_api_errors
def executive_summary(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Dashboard Ejecutivo Consolidado: OEE + Financiero + Calidad + Produccion + Personal + Alertas."""
    rls_mo, rls_mo_params = rls_company_filter(current_user, "mo.")
    rls_inv, rls_inv_params = rls_company_filter(current_user, "inv.")
    rls_st, rls_st_params = rls_company_filter(current_user, "s.")

    # ── 1. OEE ultimos 30 dias ──
    oee_30d = db.execute_query("""
        SELECT
            ISNULL(AVG(oee_pct), 0) AS avg_oee,
            ISNULL(AVG(availability_pct), 0) AS avg_availability,
            ISNULL(AVG(performance_pct), 0) AS avg_performance,
            ISNULL(AVG(quality_pct), 0) AS avg_quality,
            COUNT(*) AS total_shifts
        FROM telemetry.oee_shifts
        WHERE shift_date >= DATEADD(DAY, -30, CAST(SYSDATETIME() AS DATE))
    """)
    oee_summary = oee_30d[0] if oee_30d else {
        "avg_oee": 0, "avg_availability": 0, "avg_performance": 0,
        "avg_quality": 0, "total_shifts": 0,
    }

    # ── 2. OEE trend 6 meses ──
    oee_trend = db.execute_query("""
        SELECT
            FORMAT(shift_date, 'yyyy-MM') AS month,
            ROUND(AVG(oee_pct), 1) AS avg_oee,
            ROUND(AVG(availability_pct), 1) AS avg_availability,
            ROUND(AVG(performance_pct), 1) AS avg_performance,
            ROUND(AVG(quality_pct), 1) AS avg_quality,
            COUNT(*) AS shifts
        FROM telemetry.oee_shifts
        WHERE shift_date >= DATEADD(MONTH, -6, CAST(SYSDATETIME() AS DATE))
        GROUP BY FORMAT(shift_date, 'yyyy-MM')
        ORDER BY month
    """)

    # ── 3. Produccion (OFs 7 dias) con RLS ──
    prod_active = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.manufacturing_orders mo"
        " WHERE mo.status IN ('in_progress','started') AND mo.is_active = 1 AND " + rls_mo,
        rls_mo_params
    )
    prod_pending = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.manufacturing_orders mo"
        " WHERE mo.status IN ('draft','pending','planned') AND mo.is_active = 1 AND " + rls_mo,
        rls_mo_params
    )
    prod_completed_7d = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.manufacturing_orders mo"
        " WHERE mo.status = 'completed'"
        " AND mo.modified_at >= DATEADD(DAY, -7, SYSDATETIME())"
        " AND mo.is_active = 1 AND " + rls_mo,
        rls_mo_params
    )

    production = {
        "active": prod_active or 0,
        "pending": prod_pending or 0,
        "completed_7d": prod_completed_7d or 0,
    }

    # ── 4. Calidad (NCs 30 dias) ──
    quality_data = db.execute_query("""
        SELECT
            SUM(CASE WHEN status NOT IN ('closed','cancelled') THEN 1 ELSE 0 END) AS open_ncs,
            SUM(CASE WHEN status IN ('closed','cancelled') AND closed_at >= DATEADD(DAY, -30, SYSDATETIME()) THEN 1 ELSE 0 END) AS closed_30d,
            SUM(CASE WHEN created_at >= DATEADD(DAY, -30, SYSDATETIME()) THEN 1 ELSE 0 END) AS new_30d
        FROM quality.non_conformities
        WHERE is_active = 1
    """)
    quality = quality_data[0] if quality_data else {"open_ncs": 0, "closed_30d": 0, "new_30d": 0}

    # ── 5. Financiero (facturas 30d) con RLS ──
    sql_finance = (
        "SELECT"
        " ISNULL(SUM(CASE WHEN inv.payment_status = 'paid' AND inv.paid_at >= DATEADD(DAY, -30, SYSDATETIME()) THEN inv.total_amount_eur ELSE 0 END), 0) AS collected_30d,"
        " ISNULL(SUM(CASE WHEN inv.payment_status IN ('pending','partial') THEN inv.total_amount_eur ELSE 0 END), 0) AS pending_amount,"
        " ISNULL(SUM(CASE WHEN inv.payment_status IN ('pending','partial') AND inv.due_date < CAST(SYSDATETIME() AS DATE) THEN inv.total_amount_eur ELSE 0 END), 0) AS overdue_amount,"
        " SUM(CASE WHEN inv.payment_status IN ('pending','partial') THEN 1 ELSE 0 END) AS pending_invoices"
        " FROM commercial.invoices inv"
        " WHERE inv.is_active = 1 AND " + rls_inv
    )
    finance_data = db.execute_query(sql_finance, rls_inv_params)
    finance = finance_data[0] if finance_data else {
        "collected_30d": 0, "pending_amount": 0, "overdue_amount": 0, "pending_invoices": 0,
    }

    # ── 6. Personal activo con RLS ──
    active_staff = db.execute_scalar("""
        SELECT COUNT(*) FROM box00_adn.staff s
        WHERE s.is_active = 1 AND {}
    """.format(rls_st), rls_st_params)

    # ── 7. Alertas activas ──
    alerts_data = db.execute_query("""
        SELECT TOP 20 id, alert_type, severity, message AS title, details AS description, detected_at AS created_at
        FROM maintenance.bd_alerts
        WHERE resolved_at IS NULL AND is_active = 1
        ORDER BY
            CASE severity WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
            detected_at DESC
    """)
    alerts_count = db.execute_scalar("""
        SELECT COUNT(*) FROM maintenance.bd_alerts WHERE resolved_at IS NULL AND is_active = 1
    """)

    return {
        "oee": oee_summary,
        "oee_trend": oee_trend,
        "production": production,
        "quality": quality,
        "finance": finance,
        "active_staff": active_staff or 0,
        "alerts": {
            "total": alerts_count or 0,
            "items": alerts_data or [],
        },
    }


# ── Búsqueda Global ──────────────────────────────────────────────────────────


@router.get("/search")
@handle_api_error
@catch_api_errors
def global_search(
    q: str = Query(..., min_length=2, description="Termino de busqueda"),
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Busqueda global: troqueles, componentes, OTs, staff."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    rls_wo, rls_wo_params = rls_company_filter(current_user, "wo.")
    term = f"%{q}%"

    results = {}

    # Troqueles
    sql_dies = (
        "SELECT TOP 5 d.id, d.die_number, d.notes, d.status"
        " FROM engineering.dies d"
        " WHERE (d.die_number LIKE ? OR ISNULL(d.notes,'') LIKE ?) AND d.is_active = 1 AND " + rls_sql
    )
    dies_rows = db.execute_query(sql_dies, [term, term] + rls_params)
    results["dies"] = dies_rows

    # Componentes (por position_code o categoria)
    sql_comps = (
        "SELECT TOP 5 cd.id, cd.position_code, cd.component_category, cd.die_id"
        " FROM engineering.die_components cd"
        " JOIN engineering.dies d ON d.id = cd.die_id"
        " WHERE (cd.position_code LIKE ? OR cd.component_category LIKE ?) AND cd.is_active = 1 AND " + rls_sql
    )
    comp_rows = db.execute_query(sql_comps, [term, term] + rls_params)
    results["components"] = comp_rows

    # Ordenes de trabajo
    sql_wo = (
        "SELECT TOP 5 wo.id, wo.wo_number, wo.description, wo.status"
        " FROM maintenance.work_orders wo"
        " WHERE (wo.wo_number LIKE ? OR wo.description LIKE ?) AND wo.is_active = 1 AND " + rls_wo
    )
    wo_rows = db.execute_query(sql_wo, [term, term] + rls_wo_params)
    results["work_orders"] = wo_rows

    return results
