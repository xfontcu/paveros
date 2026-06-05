"""spare_parts/analytics.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/bcp/critical-components")
@catch_api_errors
def bcp_critical_components(
    risk_level: Optional[str] = Query(None, pattern=r"^(CRITICAL|HIGH|MEDIUM|LOW)$"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """BCP/ISO 22301 — componentes críticos de continuidad de negocio.

    Concilio Forense 2026-05-29 NM4-2. View `engineering.v_bcp_critical_components`
    (V590) combina wear_class A/B × lead_time > 30d × supplier.
    Director Compras puede demostrar plan de continuidad ante auditor.
    """
    rls_sql, rls_params = rls_company_filter(current_user, "v.")
    where = [rls_sql]
    params = list(rls_params)
    if risk_level:
        where.append("v.bcp_risk_level = ?")
        params.append(risk_level)
    rows = db.execute_query(
        f"""SELECT v.component_id, v.die_id, v.die_number, v.position_code,
                   v.component_category, v.wear_class, v.min_stock_level,
                   v.supplier_name, v.lead_time_days, v.avg_lead_deviation_days,
                   v.bcp_risk_level, v.bcp_continuity_status
            FROM engineering.v_bcp_critical_components v
            WHERE {' AND '.join(where)}
            ORDER BY
                CASE v.bcp_risk_level
                    WHEN 'CRITICAL' THEN 0 WHEN 'HIGH' THEN 1
                    WHEN 'MEDIUM' THEN 2 ELSE 3
                END,
                v.lead_time_days DESC""",
        params
    )
    summary = {"CRITICAL": 0, "HIGH": 0, "MEDIUM": 0, "LOW": 0}
    for r in rows:
        lvl = r.get("bcp_risk_level")
        if lvl in summary:
            summary[lvl] += 1
    return {"items": rows, "total": len(rows), "summary": summary}


@router.get("/dashboard/cost-by-category")
@handle_api_error
@catch_api_errors
def cost_by_wear_class(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.read")),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Coste agregado por categoría de componente (vista v_spare_parts_cost_by_wear_class)."""
    company_id = current_user.get("company_id")
    return db.execute_query(f"""
        SELECT * FROM maintenance.v_spare_parts_cost_by_wear_class
        WHERE company_id = ?
        AND {rls_sql}
        ORDER BY total_live_eur DESC
    """, [company_id] + rls_params)

# ── GAP 8: Wear prediction ───────────────────────────────────────────────


@router.get("/supplier-performance")
@handle_api_error
@catch_api_errors
def supplier_quality_performance(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.read")),
):
    """Rendimiento de calidad por proveedor (tasa de aceptación en inspecciones entrantes)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(f"""
        SELECT * FROM quality.v_supplier_quality_performance
        WHERE {rls_sql}
        ORDER BY acceptance_rate_pct ASC, total_inspections DESC
    """, rls_params)


@router.get("/fill-rate")
@handle_api_error
@catch_api_errors
def get_fill_rate(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Histórico mensual de fill rate (vista v_spare_fill_rate)."""
    return db.execute_query(
        "SELECT * FROM maintenance.v_spare_fill_rate ORDER BY month_start DESC"
    )

# ── 3. Fill Rate Calculate ────────────────────────────────────────────────────


@router.post("/fill-rate/calculate")
@handle_api_error
@catch_api_errors
def calculate_fill_rate(
    data: FillRateCalculationRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Ejecuta sp_calculate_fill_rate para la fecha indicada (o hoy si no se indica)."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(status_code=403, detail="Requiere nivel de seguridad 3 o superior")
    result = db.execute_query(
        "EXEC maintenance.sp_calculate_fill_rate @calc_date = ?",
        [data.calc_date]
    )
    return result[0] if result else {"status": "calculated"}

# ── 4. Obsolescence Candidates ────────────────────────────────────────────────


@router.get("/weighted-avg-cost")
@handle_api_error
@catch_api_errors
def get_weighted_avg_cost(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Coste medio ponderado por recambio (vista v_spare_weighted_avg_cost)."""
    return db.execute_query("""
        SELECT * FROM maintenance.v_spare_weighted_avg_cost
        ORDER BY total_stock_value_eur DESC
    """)

# ── 9. Preventive vs Corrective ───────────────────────────────────────────────


@router.get("/preventive-vs-corrective")
@handle_api_error
@catch_api_errors
def get_preventive_vs_corrective(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Comparativa mensual consumo preventivo vs correctivo."""
    return db.execute_query("""
        SELECT * FROM maintenance.v_spare_preventive_vs_corrective
        ORDER BY month_start DESC
    """)

# ── 10. Weibull Validation Log ────────────────────────────────────────────────


