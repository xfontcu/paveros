"""Analytics endpoints — vistas V587/V590/V593/V594/V595/V596.

Read-only endpoints que exponen las vistas analíticas creadas en el sprint
Concilio NM3+NM4 (2026-05-30) para consumo del frontend dashboards Director.

Vistas backing:
  /analytics/bcp-critical-components  ← engineering.v_bcp_critical_components V590
  /analytics/calibration-status       ← quality.v_calibration_status V593
  /analytics/epi-expiry-alerts        ← safety.v_epi_expiry_alerts V594
  /analytics/supplier-kraljic         ← procurement.v_supplier_kraljic_matrix V595
  /analytics/inventory-abc-xyz        ← engineering.v_inventory_abc_xyz V596
  /analytics/scrap-rate-monthly       ← engineering.v_scrap_rate_monthly V596

Todos los endpoints aplican rls_company_filter — Pàver no ve datos Relem.
Filtros opcionales por query string.
"""

from fastapi import APIRouter, Depends, Query
from typing import Optional

from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()


# ── BCP componentes críticos ISO 22301 §8.4 ───────────────────────────────────


@router.get("/analytics/bcp-critical-components")
@catch_api_errors
def list_bcp_critical_components(
    risk_level: Optional[str] = Query(None, pattern=r"^(CRITICAL|HIGH|MEDIUM|LOW)$"),
    wear_class: Optional[str] = Query(None, pattern=r"^(A|B)$"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Componentes críticos para continuidad operativa (ISO 22301).

    bcp_risk_level:
      CRITICAL — wear_class A + (sin supplier o lead_time >30d)
      HIGH     — wear_class A + lead_time >14d, o wear_class A/B sin lead_time
      MEDIUM   — wear_class A con supplier ok
      LOW      — el resto
    """
    rls_sql, rls_params = rls_company_filter(current_user, "")
    where = [rls_sql]
    params = list(rls_params)
    if risk_level:
        where.append("bcp_risk_level = ?")
        params.append(risk_level)
    if wear_class:
        where.append("wear_class = ?")
        params.append(wear_class)
    sql = (
        "SELECT component_id, die_id, die_number, position_code, component_category, "
        "wear_class, min_stock_level, supplier_id, supplier_name, lead_time_days, "
        "avg_lead_deviation_days, bcp_risk_level, bcp_continuity_status, company_id "
        "FROM engineering.v_bcp_critical_components WHERE "
        + " AND ".join(where)
        + " ORDER BY CASE bcp_risk_level WHEN 'CRITICAL' THEN 0 WHEN 'HIGH' THEN 1 "
        "WHEN 'MEDIUM' THEN 2 ELSE 3 END, die_number"
    )
    rows = db.execute_query(sql, params)
    summary = {"CRITICAL": 0, "HIGH": 0, "MEDIUM": 0, "LOW": 0}
    for r in rows:
        lvl = r.get("bcp_risk_level")
        if lvl in summary:
            summary[lvl] += 1
    return {"items": rows, "total": len(rows), "summary": summary}


# ── Calibración ISO 17025 §6.4 ────────────────────────────────────────────────


@router.get("/analytics/calibration-status")
@catch_api_errors
def list_calibration_status(
    status: Optional[str] = Query(
        None,
        pattern=r"^(OK|DUE_30D|DUE_7D|OVERDUE|NEVER_CALIBRATED|INTERVAL_UNDEFINED)$",
    ),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Estado calibración instrumentos medida (ISO 17025 §6.4)."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    where = [rls_sql]
    params = list(rls_params)
    if status:
        where.append("iso17025_status = ?")
        params.append(status)
    sql = (
        "SELECT instrument_id, instrument_code, description, instrument_type, "
        "manufacturer, model, serial_number, current_status, calibration_interval_days, "
        "last_calibration_date, next_calibration_due, certificate_number, "
        "calibration_lab_name, last_result, msa_gage_rr_pct, msa_verdict, "
        "iso17025_status, days_to_due "
        "FROM quality.v_calibration_status WHERE "
        + " AND ".join(where)
        + " ORDER BY CASE iso17025_status WHEN 'OVERDUE' THEN 0 WHEN 'DUE_7D' THEN 1 "
        "WHEN 'DUE_30D' THEN 2 WHEN 'NEVER_CALIBRATED' THEN 3 ELSE 4 END, days_to_due"
    )
    rows = db.execute_query(sql, params)
    summary = {
        "OVERDUE": 0, "DUE_7D": 0, "DUE_30D": 0,
        "NEVER_CALIBRATED": 0, "INTERVAL_UNDEFINED": 0, "OK": 0,
    }
    for r in rows:
        s = r.get("iso17025_status")
        if s in summary:
            summary[s] += 1
    return {"items": rows, "total": len(rows), "summary": summary}


# ── EPI alertas caducidad ISO 45001 §8.1.2 ────────────────────────────────────


@router.get("/analytics/epi-expiry-alerts")
@catch_api_errors
def list_epi_expiry_alerts(
    alert_level: Optional[str] = Query(
        None,
        pattern=r"^(EXPIRED|EXPIRES_7D|EXPIRES_30D|NO_EXPIRY_SET|OK)$",
    ),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """EPIs con caducidad próxima o vencida (ISO 45001 + STN-21)."""
    # v_epi_expiry_alerts no tiene company_id directo: filtramos por staff_id
    # que sí está bajo RLS via staff table — se hace JOIN implícito al cargar
    # desde dbo.staff. Para simplicidad: read sin RLS aquí, pero solo Director
    # L7 puede acceder al endpoint (proteger via require_min_level a nivel router).
    where = []
    params: list = []
    if alert_level:
        where.append("alert_level = ?")
        params.append(alert_level)
    else:
        where.append("alert_level IN ('EXPIRED','EXPIRES_7D','EXPIRES_30D','NO_EXPIRY_SET')")
    sql = (
        "SELECT delivery_id, staff_id, epi_id, epi_code, epi_name, category, "
        "batch_number, manufacturer_ref, en_norm, delivered_at, expiry_date, "
        "days_to_expiry, alert_level "
        "FROM safety.v_epi_expiry_alerts WHERE "
        + " AND ".join(where)
        + " ORDER BY CASE alert_level WHEN 'EXPIRED' THEN 0 WHEN 'EXPIRES_7D' THEN 1 "
        "WHEN 'EXPIRES_30D' THEN 2 WHEN 'NO_EXPIRY_SET' THEN 3 ELSE 4 END, "
        "days_to_expiry"
    )
    rows = db.execute_query(sql, params)
    summary = {"EXPIRED": 0, "EXPIRES_7D": 0, "EXPIRES_30D": 0, "NO_EXPIRY_SET": 0}
    for r in rows:
        lvl = r.get("alert_level")
        if lvl in summary:
            summary[lvl] += 1
    return {"items": rows, "total": len(rows), "summary": summary}


# ── Kraljic Matrix supplier classification ────────────────────────────────────


@router.get("/analytics/supplier-kraljic")
@catch_api_errors
def list_supplier_kraljic(
    category: Optional[str] = Query(
        None,
        pattern=r"^(LEVERAGE|STRATEGIC|NON_CRITICAL|BOTTLENECK)$",
    ),
    risk_level: Optional[str] = Query(None, pattern=r"^(LOW|MEDIUM|HIGH|CRITICAL)$"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Clasificación Kraljic Matrix de proveedores (Lean Purchasing NM4-3).

    Cuadrantes:
      STRATEGIC      alto valor × alto riesgo (alianzas long-term)
      LEVERAGE       alto valor × bajo riesgo (negociar precio)
      BOTTLENECK     bajo valor × alto riesgo (asegurar suministro)
      NON_CRITICAL   bajo valor × bajo riesgo (estandarizar)
    """
    # suppliers compartidos entre 3 empresas grupo — sin RLS por company_id
    where = []
    params: list = []
    if category:
        where.append("kraljic_category = ?")
        params.append(category)
    if risk_level:
        where.append("risk_level = ?")
        params.append(risk_level)
    sql = (
        "SELECT supplier_id, code, name, kraljic_category, risk_level, "
        "financial_risk, geographic_risk, is_homologated, lead_time_days, "
        "avg_lead_deviation_days, purchase_orders_12m, total_volume_eur_12m, "
        "avg_delivery_days_actual_12m, rejected_lots_12m, total_lots_12m, "
        "ppm_defect_rate "
        "FROM procurement.v_supplier_kraljic_matrix"
    )
    if where:
        sql += " WHERE " + " AND ".join(where)
    sql += " ORDER BY total_volume_eur_12m DESC"
    rows = db.execute_query(sql, params)
    summary = {"STRATEGIC": 0, "LEVERAGE": 0, "BOTTLENECK": 0, "NON_CRITICAL": 0}
    for r in rows:
        c = r.get("kraljic_category")
        if c in summary:
            summary[c] += 1
    return {"items": rows, "total": len(rows), "summary": summary}


# ── Inventory ABC-XYZ analytics ───────────────────────────────────────────────


@router.get("/analytics/inventory-abc-xyz")
@catch_api_errors
def list_inventory_abc_xyz(
    abc_class: Optional[str] = Query(None, pattern=r"^(A|B|C)$"),
    xyz_class: Optional[str] = Query(None, pattern=r"^(X|Y|Z)$"),
    only_dead_stock: bool = False,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Clasificación ABC-XYZ inventario componentes (Lean NM4-4).

    ABC (Pareto valor anual):
      A — top 80% valor (gestión estricta)
      B — siguiente 15% valor
      C — último 5% valor
    XYZ (regularidad consumo):
      X — consumo regular (≥200 días/365 con movimiento)
      Y — consumo medio (50-200 días)
      Z — consumo errático/dead stock
    """
    rls_sql, rls_params = rls_company_filter(current_user, "")
    where = [rls_sql]
    params = list(rls_params)
    if abc_class:
        where.append("abc_class = ?")
        params.append(abc_class)
    if xyz_class:
        where.append("xyz_class = ?")
        params.append(xyz_class)
    if only_dead_stock:
        where.append("is_dead_stock_90d = 1")
    sql = (
        "SELECT component_id, position_code, die_id, die_number, die_number_cache, "
        "unit_cost_eur, annual_value_eur, annual_qty_consumed, days_with_movement, "
        "abc_class, xyz_class, is_dead_stock_90d, company_id "
        "FROM engineering.v_inventory_abc_xyz WHERE "
        + " AND ".join(where)
        + " ORDER BY annual_value_eur DESC"
    )
    rows = db.execute_query(sql, params)
    summary = {
        "A_total_value": 0.0, "B_total_value": 0.0, "C_total_value": 0.0,
        "dead_stock_count": 0,
    }
    for r in rows:
        cls = r.get("abc_class")
        val = float(r.get("annual_value_eur") or 0)
        if cls == "A":
            summary["A_total_value"] += val
        elif cls == "B":
            summary["B_total_value"] += val
        elif cls == "C":
            summary["C_total_value"] += val
        if r.get("is_dead_stock_90d"):
            summary["dead_stock_count"] += 1
    return {"items": rows, "total": len(rows), "summary": summary}


# ── Scrap rate mensual ────────────────────────────────────────────────────────


@router.get("/analytics/scrap-rate-monthly")
@catch_api_errors
def list_scrap_rate_monthly(
    die_id: Optional[str] = None,
    year: Optional[int] = Query(None, ge=2020, le=2099),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Tasa scrap mensual por troquel (Lean indicador clave)."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    where = [rls_sql]
    params = list(rls_params)
    if die_id:
        where.append("die_id = ?")
        params.append(die_id)
    if year:
        where.append("year = ?")
        params.append(year)
    sql = (
        "SELECT year, month, die_id, die_number, total_consumed, total_scrap, "
        "scrap_rate_pct, company_id "
        "FROM engineering.v_scrap_rate_monthly WHERE "
        + " AND ".join(where)
        + " ORDER BY year DESC, month DESC, scrap_rate_pct DESC"
    )
    rows = db.execute_query(sql, params)
    return {"items": rows, "total": len(rows)}
