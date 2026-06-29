"""spare_parts/analytics.py — extraído de spare_parts.py monolítico (split sin parches)."""
import logging
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from uuid import UUID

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
    year: Optional[int] = Query(None, ge=2020),
    month: Optional[int] = Query(None, ge=1, le=12),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Histórico de fill rate — agregación mensual (parámetros: year, month).

    Si se omiten year/month, retorna todos los registros ordenados por mes DESC.
    Si se especifican, filtra por período específico.

    Fórmula: fill_rate_pct = (fulfilled_requests / total_requests) × 100

    Query params:
    - year: año civil (2020+), opcional
    - month: mes 1-12, opcional
    """
    rls_sql, rls_params = rls_company_filter(current_user, "fra.")
    where_clauses = [rls_sql]
    params = list(rls_params)

    if year is not None:
        where_clauses.append("fra.calc_year = ?")
        params.append(year)

    if month is not None:
        where_clauses.append("fra.calc_month = ?")
        params.append(month)

    where_sql = " AND ".join(where_clauses) if where_clauses else "1=1"

    query = f"""
        SELECT fra.company_id, fra.month_start, fra.month_end, fra.die_id,
               d.die_number, fra.total_requests, fra.fulfilled_requests,
               fra.fill_rate_pct,
               CAST(CAST(fra.fulfilled_requests AS FLOAT) /
                    NULLIF(fra.total_requests, 0) * 100 AS DECIMAL(5,2))
                    AS fill_rate_recalc_pct,
               fra.calculated_at, fra.calculated_by
        FROM maintenance.fill_rate_audit fra
        LEFT JOIN engineering.dies d ON fra.die_id = d.id
        WHERE {where_sql}
          AND fra.is_active = 1
        ORDER BY fra.month_start DESC, fra.die_id ASC
    """

    rows = db.execute_query(query, params)

    # Agrupar por mes para resumen
    monthly_summary = {}
    for row in rows:
        month_key = row.get("month_start")
        if month_key:
            if month_key not in monthly_summary:
                monthly_summary[month_key] = {
                    "month_start": month_key,
                    "month_end": row.get("month_end"),
                    "total_items": 0,
                    "avg_fill_rate_pct": 0,
                    "items": []
                }
            monthly_summary[month_key]["items"].append(row)
            monthly_summary[month_key]["total_items"] += 1

    # Calcular promedio por mes
    for month_data in monthly_summary.values():
        if month_data["items"]:
            fill_rates = [
                float(item.get("fill_rate_pct") or 0)
                for item in month_data["items"]
                if item.get("fill_rate_pct") is not None
            ]
            if fill_rates:
                month_data["avg_fill_rate_pct"] = round(
                    sum(fill_rates) / len(fill_rates), 2
                )

    return {
        "summary": list(monthly_summary.values()),
        "detail_rows": rows,
        "total_records": len(rows)
    }

# ── 3. Fill Rate Calculate ────────────────────────────────────────────────────


@router.post("/fill-rate/calculate")
@handle_api_error
@catch_api_errors
def calculate_fill_rate(
    data: FillRateCalculationRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Calcula fill rate para período mensual (year, month).

    Inputs:
    - year (opcional): año civil (default = actual)
    - month (opcional): mes 1-12 (default = mes actual)
    - die_id (opcional): filtro por troquel específico

    Outputs:
    - total_requests: total peticiones (triple_check_log + reorder_drafts)
    - fulfilled_requests: peticiones servidas (resultado 'pass' o status 'completed')
    - fill_rate_pct: porcentaje (fulfilled/total × 100)

    Auditoría: registra en maintenance.fill_rate_audit
    """
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(
            status_code=403,
            detail="Requiere nivel de seguridad 3 o superior para calcular fill rate"
        )

    try:
        # Parámetros: convertir die_id string → UUID si se proporciona
        die_id_param = data.die_id if isinstance(data.die_id, str) else (
            str(data.die_id) if data.die_id else None
        )

        result = db.execute_query(
            """
            DECLARE @out_fill_rate DECIMAL(5,2);
            DECLARE @out_total INT;
            DECLARE @out_fulfilled INT;

            EXEC maintenance.sp_calculate_fill_rate
                @year = ?,
                @month = ?,
                @die_id = ?,
                @fill_rate = @out_fill_rate OUTPUT,
                @total_requests = @out_total OUTPUT,
                @fulfilled_requests = @out_fulfilled OUTPUT;

            SELECT @out_fill_rate AS fill_rate_pct,
                   @out_total AS total_requests,
                   @out_fulfilled AS fulfilled_requests;
            """,
            [data.year, data.month, die_id_param]
        )
        return result[0] if result else {"status": "calculated"}

    except Exception as e:
        logger.error(f"Error calculating fill_rate: {str(e)}")
        raise HTTPException(status_code=500, detail=f"Error cálculo fill_rate: {str(e)}")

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


