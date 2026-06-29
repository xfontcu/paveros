"""spare_parts/dashboard.py — extraído de spare_parts.py monolítico (split sin parches)."""
import logging
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.stock import (
    SparePartCreateRequest, SparePartUpdateRequest, SparePartMoveRequest,
    KioskSpareMove,
    LocationCreateRequest, LocationUpdateRequest,
    MinStockRuleCreateRequest, MinStockRuleUpdateRequest,
    CostEntryCreateRequest,
    CycleCountCreateRequest, CycleCountUpdateRequest,
    InterchangeableCreateRequest, ApproveInterchangeableRequest, RejectInterchangeableRequest,
    CertificateCreateRequest,
    WeibullValidationCreateRequest,
    RegisterSharpeningRequest,
    FillRateCalculationRequest,
    ObsolescenceDetectionRequest, ObsolescenceDecisionRequest,
    StrokeCountUpdateRequest,
    DowntimeSparepartRequest,
    AutoConsumeWorkOrderRequest,
    ReorderDraftStatusUpdateRequest,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/alerts")
@handle_api_error
@catch_api_errors
def get_alerts(severity: Optional[str] = None, alert_type: Optional[str] = None, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """All active alerts."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    conds: list = ["1=1"]
    params: list = []
    if severity: conds.append("severity = ?"); params.append(severity)
    if alert_type: conds.append("alert_type = ?"); params.append(alert_type)
    w = " AND ".join(conds)
    return db.execute_query(f"""SELECT * FROM maintenance.v_spare_part_alerts WHERE {w}
    AND {rls_sql}
        ORDER BY CASE severity WHEN 'critical' THEN 0 WHEN 'warning' THEN 1 ELSE 2 END""", params)


@router.get("/below-minimum")
@handle_api_error
@catch_api_errors
def get_below_minimum(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Components below minimum stock."""
    return db.execute_query(f"""SELECT * FROM maintenance.v_spare_part_stock_status
        WHERE stock_vs_min IN ('BAJO','CRITICO') AND minimum_qty > 0
        AND {rls_sql}
        ORDER BY CASE stock_vs_min WHEN 'CRITICO' THEN 0 ELSE 1 END, die_number""", rls_params)


@router.get("/dashboard")
@handle_api_error
@catch_api_errors
def get_dashboard(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """KPIs: total stock value, below min count, alerts, movements today, live cost totals.
    RLS: filtra por company_id del usuario (L5 ve cross-company)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    kpis: dict = {}
    security_level = current_user.get("security_level", 0)
    company_filter = ""
    company_params: list = []
    if security_level < 5:
        company_id = current_user.get("company_id")
        if company_id:
            company_filter = " AND company_id = ?"
            company_params = [company_id]

    row = db.execute_query(f"""SELECT COUNT(*) AS total_items,
        SUM(CASE WHEN status='disponible' THEN 1 ELSE 0 END) AS available_items,
        ISNULL(SUM(ISNULL(replacement_value_eur, ISNULL(fabrication_cost_eur, purchase_cost_eur))),0) AS total_value_eur,
        ISNULL(SUM(total_sharpening_cost_eur),0) AS total_sharpening_cost_eur,
        ISNULL(SUM(cost_total_live_eur),0) AS total_live_cost_eur
    FROM maintenance.spare_part_inventory WHERE is_active=1 AND status<>'chatarra'{company_filter}""", company_params)
    if row: kpis.update(row[0])
    below = db.execute_query("SELECT COUNT(*) AS below_minimum_count FROM maintenance.v_spare_part_stock_status WHERE stock_vs_min IN ('BAJO','CRITICO') AND minimum_qty > 0")
    if below: kpis["below_minimum_count"] = below[0]["below_minimum_count"]
    alerts = db.execute_query("""SELECT SUM(CASE WHEN severity='critical' THEN 1 ELSE 0 END) AS critical_alerts,
        SUM(CASE WHEN severity='warning' THEN 1 ELSE 0 END) AS warning_alerts,
        COUNT(*) AS total_alerts FROM maintenance.v_spare_part_alerts""")
    if alerts: kpis.update(alerts[0])
    today = db.execute_query(f"SELECT COUNT(*) AS movements_today FROM maintenance.spare_part_movements WHERE is_active=1 AND CAST(moved_at AS DATE)=CAST(SYSUTCDATETIME() AS DATE){company_filter}", company_params)
    if today: kpis["movements_today"] = today[0]["movements_today"]
    dist = db.execute_query(f"SELECT status, COUNT(*) AS cnt FROM maintenance.spare_part_inventory WHERE is_active=1 AND status<>'chatarra'{company_filter} GROUP BY status ORDER BY cnt DESC", company_params)
    kpis["status_distribution"] = dist or []
    return kpis


@router.get("/kpi-dashboard")
@handle_api_error
@catch_api_errors
def get_kpi_dashboard(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """KPIs globales del módulo de recambios (vista v_spare_kpi_dashboard)."""
    rows = db.execute_query("SELECT * FROM maintenance.v_spare_kpi_dashboard")
    return rows[0] if rows else {}

# ── 2. Fill Rate ──────────────────────────────────────────────────────────────


@router.get("/press-semaphore")
@handle_api_error
@catch_api_errors
def get_press_semaphore(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Semáforo de stock por prensa (rojo/amarillo/verde)."""
    return db.execute_query("""
        SELECT * FROM maintenance.v_spare_press_semaphore
        ORDER BY CASE semaphore WHEN 'RED' THEN 0 WHEN 'YELLOW' THEN 1 WHEN 'GREEN' THEN 2 ELSE 3 END
    """)

# ── 8. Weighted Avg Cost ──────────────────────────────────────────────────────


@router.post("/downtime-spare", status_code=201)
@handle_api_error
@catch_api_errors
def register_downtime_spare(
    data: DowntimeSparepartRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("production.write")),
):
    """Registra una parada de producción causada por falta de recambio."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(status_code=403, detail="Requiere nivel de seguridad 3 o superior")
    cid = current_user.get("company_id", 1) or 1
    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO production.downtime_events
            (company_id, machine_id, production_order_id, start_time, end_time,
             duration_minutes, reason, is_spare_related,
             spare_part_id, component_def_id, die_id, estimated_cost_eur,
             reported_by)
        OUTPUT inserted.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [
        cid, data.machine_id, data.production_order_id,
        data.start_time, data.end_time, data.duration_minutes, data.reason,
        data.spare_part_id, data.component_def_id, data.die_id,
        data.estimated_cost_eur, current_user.get("staff_id")
    ])
    return result[0] if result else {"status": "created"}

# ── 13. Autoconsumo al cerrar OT ─────────────────────────────────────────────


@router.get("/lifecycle-status")
@handle_api_error
@catch_api_errors
def get_lifecycle_status(
    status: Optional[str] = Query(None, description="Filter by lifecycle_signal"),
    die_number: Optional[str] = Query(None, description="Filter by die_number"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Returns all spare parts with lifecycle signals from v_spare_lifecycle_status."""
    conds = []
    params: list = []
    if status:
        conds.append("lifecycle_signal = ?")
        params.append(status)
    if die_number:
        conds.append("die_number = ?")
        params.append(die_number)
    where = (" WHERE " + " AND ".join(conds)) if conds else ""
    return db.execute_query(
        f"SELECT * FROM maintenance.v_spare_lifecycle_status{where} ORDER BY spare_code",
        params,
    )


@router.get("/lifecycle-signals-summary")
@handle_api_error
@catch_api_errors
def get_lifecycle_signals_summary(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Returns count grouped by lifecycle_signal for dashboard cards."""
    return db.execute_query(
        "SELECT lifecycle_signal, COUNT(*) AS total FROM maintenance.v_spare_lifecycle_status GROUP BY lifecycle_signal ORDER BY total DESC",
    )


