"""
Sustainability Router — PaverBD (Migración 37)
Endpoints para huella de carbono, consumo energético y residuos.

Rol 17 (Sostenibilidad): generosidad intergeneracional
Rol 13 (Procesos): cada golpe de prensa tiene coste energético
Rol 16 (KPIs): CO2/pieza como indicador estratégico
"""
import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from typing import Any, Optional
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.database import db
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Dashboard de Carbono ─────────────────────────────────────────────────────

@router.get("/carbon/dashboard")
@catch_api_errors
async def carbon_dashboard(
    year: Optional[int] = None,
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Dashboard de huella de carbono: resumen mensual por empresa.

    Usa sustainability.v_monthly_carbon_summary.
    """
    company_filter = ""
    params = []
    security = current_user.get("security_level", 1)
    company_id = current_user.get("company_id")

    if security < 5 and company_id:
        company_filter = " WHERE company_id = ?"
        params.append(company_id)

    sql = f"""SELECT * FROM sustainability.v_monthly_carbon_summary
              {company_filter}
              WHERE {rls_sql}
              ORDER BY year DESC, month DESC"""
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"monthly_summary": rows, "count": len(rows)}

@router.get("/carbon/shifts")
@catch_api_errors
async def carbon_shifts(
    machine_id: Optional[str] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    current_user: dict = Depends(get_current_user),
):
    """Huella de carbono por turno individual.

    Usa sustainability.v_shift_carbon_footprint.
    """
    conditions = []
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if machine_id:
        conditions.append("machine_id = ?")
        params.append(machine_id)
    if date_from:
        conditions.append("shift_date >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("shift_date <= ?")
        params.append(date_to)

    where = " AND ".join(conditions) if conditions else "1=1"
    sql = f"""SELECT TOP 200 shift_id, machine_name, machine_code, shift_date, shift_number,
                     energy_kwh, co2_kg, co2_per_piece_kg, total_strokes, good_parts, oee_pct
              FROM sustainability.v_shift_carbon_footprint
              WHERE {where}
              ORDER BY shift_date DESC, shift_number DESC"""

    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"shifts": rows, "count": len(rows)}

# ── Metas de Carbono ─────────────────────────────────────────────────────────

@router.get("/carbon/targets")
@catch_api_errors
async def list_carbon_targets(
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    """Lista metas de reducción de carbono."""
    rows = db.execute_query(
        f"""SELECT id, company_id, target_year, target_quarter,
                  target_co2_tons, target_kwh, target_waste_kg,
                  baseline_year, reduction_pct, status
           FROM sustainability.carbon_targets
           WHERE is_active = 1
           AND {rls_sql}
           ORDER BY target_year DESC, target_quarter""",
        tuple(rls_params) if rls_params else None,
    )
    return {"targets": rows, "count": len(rows)}

class CarbonTargetCreate(BaseModel):
    company_id: Optional[Any] = None
    target_year: int
    target_quarter: Optional[int] = None
    target_co2_tons: float
    target_kwh: Optional[float] = None
    target_waste_kg: Optional[float] = None
    baseline_year: int
    reduction_pct: float = 0

@router.post("/carbon/targets")
@catch_api_errors
async def create_carbon_target(
    req: CarbonTargetCreate,
    current_user: dict = Depends(require_security_level(4)),
):
    """Crear meta de reducción de carbono (requiere Manager+)."""
    db.execute_non_query(
        """INSERT INTO sustainability.carbon_targets (
               company_id, target_year, target_quarter,
               target_co2_tons, target_kwh, target_waste_kg,
               baseline_year, reduction_pct, created_by
           ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            req.company_id, req.target_year, req.target_quarter,
            req.target_co2_tons, req.target_kwh, req.target_waste_kg,
            req.baseline_year, req.reduction_pct,
            current_user.get("staff_id"),
        ),
    )
    return {"status": "created", "target_year": req.target_year}

# ── Consumo Energético ───────────────────────────────────────────────────────

@router.get("/consumption")
@catch_api_errors
async def list_consumption_records(
    year: Optional[int] = None,
    current_user: dict = Depends(get_current_user),
):
    """Registros de consumo energético mensual."""
    conditions = ["cr.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "cr.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if year:
        conditions.append("YEAR(cr.period_month) = ?")
        params.append(year)

    where = " AND ".join(conditions)
    rows = db.execute_query(
        f"""SELECT cr.id, cr.company_id, cr.period_month,
                   ef.factor_name, ef.category, ef.unit,
                   cr.quantity_consumed, cr.co2_kg_calculated, cr.cost_eur
            FROM sustainability.consumption_records cr
            JOIN sustainability.emission_factors ef ON cr.factor_id = ef.id
            WHERE {where}
            ORDER BY cr.period_month DESC""",
        tuple(params) if params else None,
    )
    return {"consumption": rows, "count": len(rows)}

# ── Residuos ─────────────────────────────────────────────────────────────────

@router.get("/waste")
@catch_api_errors
async def list_waste_records(
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    """Registros de residuos y reciclaje."""
    rows = db.execute_query(
        f"""SELECT id, company_id, waste_date, waste_type, material_type,
                  weight_kg, destination, recycler_name, revenue_eur
           FROM sustainability.waste_records
           WHERE is_active = 1
           AND {rls_sql}
           ORDER BY waste_date DESC""",
        tuple(rls_params) if rls_params else None,
    )
    return {"waste": rows, "count": len(rows)}

# ── Huella por Producto ──────────────────────────────────────────────────────

@router.get("/carbon/products")
@catch_api_errors
async def product_carbon_footprint(
    current_user: dict = Depends(get_current_user),
):
    """Huella de carbono por producto/troquel."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "pcf.")
    rows = db.execute_query(
        f"""SELECT pcf.id, pcf.calculation_date,
                  pcf.material_co2_kg, pcf.energy_co2_kg, pcf.transport_co2_kg,
                  pcf.waste_co2_kg, pcf.recycling_credit_kg, pcf.total_co2_kg,
                  pcf.co2_per_piece_kg, pcf.pieces_produced
           FROM sustainability.product_carbon_footprint pcf
           WHERE {rls_sql}
           ORDER BY pcf.calculation_date DESC"""
    )
    return {"products": rows, "count": len(rows)}
