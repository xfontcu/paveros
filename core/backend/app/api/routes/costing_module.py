"""Rutas API para Motor Hermes — Costing Avanzado - PaverBD v27
Calculo de tasa hora taller, centros de coste, gastos, salarios,
coste total de troquel y rentabilidad por proyecto.

NOTA: La BD real usa:
  - costing.cost_centers (id, center_code, center_name, center_type, department_id, company_id)
  - costing.annual_expenses (id, cost_center_id, fiscal_year, expense_type, amount_eur, description)
  - costing.salary_components (id, staff_id, fiscal_year, base_salary_eur, social_security_pct,
      social_security_eur, is_direct_labor, cost_center_id)
  - Views: v_hourly_rate_calculation, v_project_profitability, v_die_total_cost
"""
import logging
from typing import Any, Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# -- Constantes --
_VALID_CENTER_TYPES = {
    "directo", "indirecto", "estructura", "comercial", "financiero", "amortizacion",
}
_VALID_EXPENSE_TYPES = {
    "alquiler", "suministros", "mantenimiento", "seguros", "material_oficina",
    "herramientas", "subcontratacion", "transporte", "formacion", "amortizacion",
    "impuestos", "servicios_profesionales", "marketing", "otro",
}


# -- Schemas --
class CostCenterCreate(BaseModel):
    company_id: Optional[Any] = None
    center_code: str = Field(..., min_length=2, max_length=20)
    center_name: str = Field(..., min_length=3, max_length=200)
    center_type: str = Field("directo")
    department_id: Optional[str] = None


class ExpenseCreate(BaseModel):
    cost_center_id: str
    fiscal_year: int = Field(..., ge=2020, le=2050)
    expense_type: str
    amount_eur: float
    description: Optional[str] = None


class SalaryCreate(BaseModel):
    staff_id: str
    fiscal_year: int = Field(..., ge=2020, le=2050)
    base_salary_eur: float
    social_security_pct: float = Field(33.0, ge=0, le=100)
    is_direct_labor: bool = True
    cost_center_id: Optional[str] = None


# ── 1. GET /costing/hourly-rate ──────────────────────────────────────────
@router.get("/costing/hourly-rate")
@catch_api_errors
async def get_hourly_rate(
    company_id: Optional[int] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Tasa hora calculada por empresa (Motor Hermes)."""
    rls_sql, rls_params = rls_company_filter(user)
    sql = "SELECT * FROM costing.v_hourly_rate_calculation WHERE 1=1"
    params: list = []
    if rls_sql != "1=1":
        sql += f" AND {rls_sql}"
        params.extend(rls_params)
    elif company_id:
        sql += " AND company_id = ?"
        params.append(company_id)
    rows = db.execute_query(sql, params or None)
    return {"items": rows, "total": len(rows)}


# ── 2. GET /costing/cost-centers ─────────────────────────────────────────
@router.get("/costing/cost-centers")
@catch_api_errors
async def list_cost_centers(
    company_id: Optional[int] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Listar centros de coste."""
    rls_sql, rls_params = rls_company_filter(user)
    sql = "SELECT id, center_code, center_name, center_type, department_id, created_at, modified_at, is_active, company_id FROM costing.cost_centers WHERE is_active = 1"
    params: list = []
    if rls_sql != "1=1":
        sql += f" AND {rls_sql}"
        params.extend(rls_params)
    elif company_id:
        sql += " AND company_id = ?"
        params.append(company_id)
    sql += " ORDER BY center_code"
    rows = db.execute_query(sql, params or None)
    return {"items": rows, "total": len(rows)}


# ── 3. POST /costing/cost-centers ────────────────────────────────────────
@router.post("/costing/cost-centers", status_code=201)
@catch_api_errors
async def create_cost_center(
    body: CostCenterCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crear centro de coste."""
    if body.center_type not in _VALID_CENTER_TYPES:
        raise HTTPException(400, f"center_type invalido. Validos: {sorted(_VALID_CENTER_TYPES)}")
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO costing.cost_centers
            (center_code, center_name, center_type, department_id, company_id)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        body.center_code.upper(),
        body.center_name,
        body.center_type,
        body.department_id,
        current_user["company_id"],
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(500, "Error al crear centro de coste")
    return {"id": result[0]["id"], "message": "Centro de coste creado"}


# ── 4. GET /costing/expenses/{year} ──────────────────────────────────────
@router.get("/costing/expenses/{year}")
@catch_api_errors
async def get_expenses(
    year: int,
    cost_center_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Gastos anuales filtrados por anio y centro de coste."""
    sql = """
        SELECT ae.*, cc.center_code, cc.center_name
        FROM costing.annual_expenses ae
        JOIN costing.cost_centers cc ON cc.id = ae.cost_center_id
        WHERE ae.fiscal_year = ? AND ae.is_active = 1
    """
    params: list = [year]
    if cost_center_id:
        sql += " AND ae.cost_center_id = ?"
        params.append(cost_center_id)
    sql += " ORDER BY ae.expense_type"
    rows = db.execute_query(sql, params)
    total = sum(r.get("amount_eur", 0) or 0 for r in rows)
    return {"items": rows, "total_count": len(rows), "total_eur": total}


# ── 5. POST /costing/expenses ────────────────────────────────────────────
@router.post("/costing/expenses", status_code=201)
@catch_api_errors
async def create_expense(
    body: ExpenseCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Registrar gasto."""
    if body.expense_type not in _VALID_EXPENSE_TYPES:
        raise HTTPException(400, f"expense_type invalido. Validos: {sorted(_VALID_EXPENSE_TYPES)}")
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO costing.annual_expenses
            (cost_center_id, fiscal_year, expense_type, amount_eur, description)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        body.cost_center_id,
        body.fiscal_year,
        body.expense_type,
        body.amount_eur,
        body.description,
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(500, "Error al registrar gasto")
    return {"id": result[0]["id"], "message": "Gasto registrado"}


# ── 6. GET /costing/salaries/{year} ──────────────────────────────────────
@router.get("/costing/salaries/{year}")
@catch_api_errors
async def get_salaries(
    year: int,
    cost_center_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Componentes salariales del anio."""
    sql = """
        SELECT sc.*, cc.center_code, cc.center_name
        FROM costing.salary_components sc
        LEFT JOIN costing.cost_centers cc ON cc.id = sc.cost_center_id
        WHERE sc.fiscal_year = ? AND sc.is_active = 1
    """
    params: list = [year]
    if cost_center_id:
        sql += " AND sc.cost_center_id = ?"
        params.append(cost_center_id)
    sql += " ORDER BY sc.is_direct_labor DESC"
    rows = db.execute_query(sql, params)
    total = sum(r.get("base_salary_eur", 0) or 0 for r in rows)
    return {"items": rows, "total_count": len(rows), "total_eur": total}


# ── 7. POST /costing/salaries ────────────────────────────────────────────
@router.post("/costing/salaries", status_code=201)
@catch_api_errors
async def create_salary(
    body: SalaryCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(4)),
):
    """Registrar componente salarial."""
    ss_eur = round(body.base_salary_eur * body.social_security_pct / 100, 2)
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO costing.salary_components
            (staff_id, fiscal_year, base_salary_eur, social_security_pct,
             social_security_eur, is_direct_labor, cost_center_id)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        body.staff_id,
        body.fiscal_year,
        body.base_salary_eur,
        body.social_security_pct,
        ss_eur,
        1 if body.is_direct_labor else 0,
        body.cost_center_id,
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(500, "Error al registrar componente salarial")
    return {"id": result[0]["id"], "message": "Componente salarial registrado"}


# ── 8. GET /costing/die-cost/{die_id} ────────────────────────────────────
@router.get("/costing/die-cost/{die_id}")
@catch_api_errors
async def get_die_cost(
    die_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Motor Hermes: coste total desglosado de un troquel."""
    rls_sql, rls_params = rls_company_filter(user)
    sql = f"SELECT * FROM costing.v_die_total_cost WHERE die_id = ? AND {rls_sql}"
    rows = db.execute_query(sql, [str(die_id)] + rls_params)
    if not rows:
        raise HTTPException(404, "Troquel no encontrado en el desglose de costes")
    row = rows[0]

    # Tasa hora para calcular coste real
    hr_sql = "SELECT TOP 1 calculated_hourly_rate_eur FROM costing.v_hourly_rate_calculation WHERE company_id = ?"
    hr_rows = db.execute_query(hr_sql, [row.get("company_id")])
    tasa = hr_rows[0]["calculated_hourly_rate_eur"] if hr_rows else 0

    horas_total = row.get("internal_hours", 0) or 0
    coste_horas = horas_total * tasa
    row["tasa_hora_eur"] = tasa
    row["coste_horas_real"] = round(coste_horas, 2)
    return row


# ── 9. GET /costing/project-profitability ─────────────────────────────────
@router.get("/costing/project-profitability")
@catch_api_errors
async def project_profitability(
    company_id: Optional[int] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Rentabilidad por proyecto (pedido)."""
    rls_sql, rls_params = rls_company_filter(user)
    sql = "SELECT * FROM costing.v_project_profitability WHERE 1=1"
    params: list = []
    if rls_sql != "1=1":
        sql += f" AND {rls_sql}"
        params.extend(rls_params)
    elif company_id:
        sql += " AND company_id = ?"
        params.append(company_id)
    sql += " ORDER BY margin_pct DESC"
    rows = db.execute_query(sql, params or None)
    return {"items": rows, "total": len(rows)}


# ── 10. GET /costing/dashboard ────────────────────────────────────────────
@router.get("/costing/dashboard")
@catch_api_errors
async def costing_dashboard(
    company_id: Optional[int] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Resumen economico global del Motor Hermes."""
    rls_sql, rls_params = rls_company_filter(user)

    # Tasa hora
    hr_sql = "SELECT * FROM costing.v_hourly_rate_calculation WHERE 1=1"
    hr_params: list = []
    if rls_sql != "1=1":
        hr_sql += f" AND {rls_sql}"
        hr_params.extend(rls_params)
    elif company_id:
        hr_sql += " AND company_id = ?"
        hr_params.append(company_id)
    hourly = db.execute_query(hr_sql, hr_params or None)

    # Centros de coste
    cc_sql = """
        SELECT cc.center_code, cc.center_name, cc.center_type
        FROM costing.cost_centers cc
        WHERE cc.is_active = 1
    """
    cc_params: list = []
    if rls_sql != "1=1":
        cc_sql += f" AND cc.{rls_sql}"
        cc_params.extend(rls_params)
    elif company_id:
        cc_sql += " AND cc.company_id = ?"
        cc_params.append(company_id)
    cc_sql += " ORDER BY cc.center_code"
    centers = db.execute_query(cc_sql, cc_params or None)

    # Top 5 proyectos por margen
    pp_sql = "SELECT TOP 5 * FROM costing.v_project_profitability WHERE 1=1"
    pp_params: list = []
    if rls_sql != "1=1":
        pp_sql += f" AND {rls_sql}"
        pp_params.extend(rls_params)
    elif company_id:
        pp_sql += " AND company_id = ?"
        pp_params.append(company_id)
    pp_sql += " ORDER BY margin_pct DESC"
    top_projects = db.execute_query(pp_sql, pp_params or None)

    return {
        "hourly_rates": hourly,
        "cost_centers": centers,
        "top_projects": top_projects,
    }


# ── 11. CHR Dinámico — Coste Hora Real por Convenio ───────────────────────

@router.get("/costing/chr-dinamico")
@catch_api_errors
async def get_chr_dinamico(
    group_code: Optional[str] = Query(None, description="Filtrar por GP1-GP7"),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """CHR dinámico por empleado: salario Convenio + SS + formación / horas reales."""
    conditions = []
    params = []
    if group_code:
        conditions.append("group_code = ?")
        params.append(group_code)

    where = "WHERE " + " AND ".join(conditions) if conditions else ""
    sql_chr = (
        "SELECT staff_id, staff_name, employee_number, group_code, group_name,"
        " es_directo, salario_bruto_total, ss_empresa_eur, formacion_eur,"
        " coste_empresa_total, horas_convenio, horas_ausencia, horas_reales,"
        " chr_convenio_eur_h, chr_real_eur_h, absentismo_pct"
        " FROM rrhh.v_chr_dinamico"
        " " + where +
        " ORDER BY group_code, staff_name"
    )
    rows = db.execute_query(sql_chr, params or None)
    return {"data": rows or [], "count": len(rows or [])}


@router.get("/costing/chr-por-grupo")
@catch_api_errors
async def get_chr_por_grupo(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """CHR medio por grupo profesional GP1-GP7."""
    rows = db.execute_query("""
        SELECT group_code, group_name, num_empleados,
               chr_convenio_medio, chr_real_medio, chr_real_min, chr_real_max,
               absentismo_medio_pct, coste_empresa_medio
        FROM rrhh.v_chr_por_grupo
        ORDER BY group_code
    """)
    return {"data": rows or [], "count": len(rows or [])}


@router.get("/costing/phase-cost-chr/{of_component_id}")
@catch_api_errors
async def get_phase_costs_with_chr(
    of_component_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Coste de fases con CHR dinámico vs coste original."""
    rows = db.execute_query("""
        SELECT phase_id, phase_type, operator_name, group_code,
               chr_real_eur_h, actual_minutes,
               labor_cost_chr_eur, labor_cost_original,
               machine_cost_eur, consumables_cost_eur, subcontract_cost,
               total_cost_chr_eur, total_cost_original, estimated_cost_eur
        FROM costing.v_phase_cost_chr_dinamico
        WHERE of_component_id = ?
        ORDER BY phase_id
    """, [of_component_id])
    return {"data": rows or [], "count": len(rows or [])}
