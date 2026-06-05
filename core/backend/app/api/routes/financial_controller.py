"""Rutas API para Financial Controller Dashboard - PaverBD v27
Cuadro de mando integral financiero con indemnización en costes de personal.

Vistas BD:
  - financial.v_controller_summary (cuadro de mando por empresa)
  - financial.v_staff_cost_detail (detalle personal con indemnización)
  - financial.v_die_profitability (rentabilidad por troquel)
  - financial.v_budget_vs_actual (presupuesto vs real)
"""
import logging
from typing import Optional, List
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from decimal import Decimal
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


@catch_api_errors
def _dec(v) -> float:
    """Convert Decimal/None to float."""
    if v is None:
        return 0.0
    return float(v)


# ─── 1. Cuadro de Mando Integral ───

@router.get("/summary")
@catch_api_errors
def get_controller_summary(
    fiscal_year: int = Query(2026),
    user=Depends(require_security_level(3))
):
    """Cuadro de mando financiero integral por empresa."""
    rls_sql, rls_params = rls_company_filter(user)
    where = f"WHERE fiscal_year = ? AND {rls_sql}"
    params = [fiscal_year] + list(rls_params)

    rows = db.execute_query(
        f"SELECT * FROM financial.v_controller_summary {where}",
        tuple(params)
    )
    # Convert Decimals to floats
    return [{k: _dec(v) if isinstance(v, Decimal) else v for k, v in row.items()} for row in rows]


@router.get("/summary/group")
@catch_api_errors
def get_group_summary(
    fiscal_year: int = Query(2026),
    user=Depends(require_security_level(3))
):
    """Resumen consolidado del grupo."""
    rls_sql, rls_params = rls_company_filter(user)
    rows = db.execute_query(
        f"SELECT * FROM financial.v_controller_summary WHERE fiscal_year = ? AND {rls_sql}",
        (fiscal_year,) + tuple(rls_params)
    )
    if not rows:
        return {"company_id": 10, "fiscal_year": fiscal_year, "total_employees": 0}

    # Aggregate
    result = {
        "company_id": 10, "fiscal_year": fiscal_year,
        "total_employees": 0, "direct_employees": 0, "indirect_employees": 0,
        "total_salaries": 0.0, "total_ss": 0.0, "total_labor_cost": 0.0,
        "total_severance_provision": 0.0, "total_cost_with_severance": 0.0,
        "avg_salary": 0.0, "avg_severance": 0.0,
        "total_assets": 0, "total_depreciation": 0.0,
        "direct_expenses": 0.0, "indirect_expenses": 0.0, "total_expenses": 0.0,
        "grand_total_cost": 0.0,
        "total_invoices": 0, "total_invoiced": 0.0, "total_collected": 0.0, "total_pending": 0.0,
        "estimated_ebitda": 0.0, "hourly_rate": 0.0,
    }
    hr_sum = 0.0
    for r in rows:
        for k in ["total_employees", "direct_employees", "indirect_employees", "total_assets", "total_invoices"]:
            result[k] += r.get(k, 0) or 0
        for k in ["total_salaries", "total_ss", "total_labor_cost", "total_severance_provision",
                   "total_cost_with_severance", "total_depreciation", "direct_expenses",
                   "indirect_expenses", "total_expenses", "grand_total_cost",
                   "total_invoiced", "total_collected", "total_pending", "estimated_ebitda"]:
            result[k] += _dec(r.get(k, 0))
        hr_sum += _dec(r.get("hourly_rate", 0))

    n = len(rows)
    result["avg_salary"] = result["total_salaries"] / max(result["total_employees"], 1)
    result["avg_severance"] = result["total_severance_provision"] / max(result["total_employees"], 1)
    result["hourly_rate"] = round(hr_sum / n, 2) if n else 0
    return result


# ─── 2. Detalle Staff con Indemnización ───

@router.get("/staff")
@catch_api_errors
def get_staff_costs(
    fiscal_year: int = Query(2026),
    user=Depends(require_security_level(3))
):
    """Detalle de coste de personal con indemnización."""
    rls_sql, rls_params = rls_company_filter(user)
    where = f"WHERE fiscal_year = ? AND {rls_sql}"
    params = [fiscal_year] + list(rls_params)

    rows = db.execute_query(
        f"SELECT * FROM financial.v_staff_cost_detail {where} ORDER BY annual_total_real_cost DESC",
        tuple(params)
    )
    return [{k: _dec(v) if isinstance(v, Decimal) else (str(v) if not isinstance(v, (int, float, bool, str, type(None))) else v) for k, v in row.items()} for row in rows]


@router.put("/staff/{staff_id}/severance")
@catch_api_errors
def update_staff_severance(
    staff_id: str,
    severance_days_per_year: int = Query(20, ge=0, le=45),
    seniority_years: int = Query(1, ge=0, le=50),
    user=Depends(require_security_level(3))
):
    """Actualizar parámetros de indemnización de un trabajador."""
    row = db.execute_query(
        "SELECT annual_gross_salary_eur FROM costing.gct_staff_costs WHERE id = ?",
        (staff_id,)
    )
    if not row:
        raise HTTPException(404, "Trabajador no encontrado")

    salary = _dec(row[0]["annual_gross_salary_eur"])
    provision = round((salary / 365.0) * severance_days_per_year * seniority_years, 2)

    db.execute_non_query(
        """UPDATE costing.gct_staff_costs
           SET severance_days_per_year = ?,
               seniority_years = ?,
               severance_provision_eur = ?,
               modified_at = GETDATE()
           WHERE id = ?""",
        (severance_days_per_year, seniority_years, provision, staff_id)
    )

    return {
        "id": staff_id,
        "severance_days_per_year": severance_days_per_year,
        "seniority_years": seniority_years,
        "severance_provision_eur": provision,
    }


# ─── 3. Rentabilidad por Troquel ───

@router.get("/dies")
@catch_api_errors
def get_die_profitability(
    status: Optional[str] = Query(None),
    user=Depends(require_security_level(3))
):
    """Rentabilidad por troquel."""
    rls_sql, rls_params = rls_company_filter(user)
    where_parts = [rls_sql]
    params: list = list(rls_params)
    if status:
        where_parts.append("status = ?")
        params.append(status)

    rows = db.execute_query(
        f"SELECT * FROM financial.v_die_profitability WHERE {' AND '.join(where_parts)} ORDER BY margin_eur DESC",
        tuple(params) if params else None
    )
    return [{k: _dec(v) if isinstance(v, Decimal) else (str(v) if not isinstance(v, (int, float, bool, str, type(None))) else v) for k, v in row.items()} for row in rows]


# ─── 4. Budget vs Actual ───

@router.get("/budget")
@catch_api_errors
def get_budget_vs_actual(
    user=Depends(require_security_level(3))
):
    """Presupuesto vs gasto real por centro de coste."""
    rls_sql, rls_params = rls_company_filter(user)
    where = f"WHERE {rls_sql}"
    params: list = list(rls_params)

    rows = db.execute_query(
        f"SELECT * FROM financial.v_budget_vs_actual {where} ORDER BY center_code",
        tuple(params) if params else None
    )
    return [{k: _dec(v) if isinstance(v, Decimal) else (str(v) if not isinstance(v, (int, float, bool, str, type(None))) else v) for k, v in row.items()} for row in rows]


# ─── 5. Evolución Tasa Hora ───

@router.get("/hourly-rate-evolution")
@catch_api_errors
def get_hourly_rate_evolution(
    user=Depends(require_security_level(3))
):
    """Evolución de la tasa hora por empresa y año."""
    rls_sql, rls_params = rls_company_filter(user)
    where = f"WHERE is_active = 1 AND {rls_sql}"
    params: list = list(rls_params)

    rows = db.execute_query(
        f"""SELECT company_id, fiscal_year, calculated_hourly_rate,
                   working_days, hours_per_day, efficiency_factor,
                   total_direct_staff, total_indirect_staff, target_profit_eur
            FROM costing.hourly_rate_config {where}
            ORDER BY company_id, fiscal_year""",
        tuple(params) if params else None
    )
    return [{k: _dec(v) if isinstance(v, Decimal) else v for k, v in row.items()} for row in rows]


# ─── 6. Simulador What-If ───

@router.post("/what-if")
@catch_api_errors
def simulate_what_if(
    steel_price_change_pct: float = Query(0),
    price_change_pct: float = Query(0),
    scrap_change_pct: float = Query(0),
    salary_change_pct: float = Query(0),
    energy_change_pct: float = Query(0),
    company_id: int = Query(20),
    fiscal_year: int = Query(2026),
    user=Depends(require_security_level(3))
):
    """Simulador What-If: impacto de cambios en costes/precios."""
    rls_sql, rls_params = rls_company_filter(user)
    rows = db.execute_query(
        f"SELECT * FROM financial.v_controller_summary WHERE company_id = ? AND fiscal_year = ? AND {rls_sql}",
        (company_id, fiscal_year) + tuple(rls_params)
    )
    if not rows:
        raise HTTPException(404, "No hay datos para esa empresa/año")

    s = rows[0]
    results = []

    labor = _dec(s.get("total_labor_cost", 0))
    expenses = _dec(s.get("total_expenses", 0))
    invoiced = _dec(s.get("total_invoiced", 0))
    total_cost = _dec(s.get("grand_total_cost", 0))

    scenarios = [
        (steel_price_change_pct, "Acero", expenses * 0.4),
        (price_change_pct, "Precio venta", invoiced),
        (scrap_change_pct, "Scrap", total_cost * 0.03),
        (salary_change_pct, "Salarios", labor),
        (energy_change_pct, "Energia", expenses * 0.25),
    ]

    for pct, name, base in scenarios:
        if pct != 0:
            impact = base * (pct / 100)
            results.append({
                "scenario": f"{name} {pct:+.0f}%",
                "current_value": round(base, 2),
                "projected_value": round(base + impact, 2),
                "impact_eur": round(impact, 2),
                "impact_pct": round(impact / max(total_cost, 1) * 100, 2),
            })

    return results
