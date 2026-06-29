"""Rutas API para Motor GCT — Gestion de Costes de Taller - PaverBD v27
Calculo del precio hora por departamento, empresa y grupo.

Tablas BD:
  - costing.gct_config (configuracion por departamento/empresa/anio)
  - costing.gct_staff_costs (costes de personal con SS calculado)
  - costing.gct_assets (maquinaria con amortizacion)
  - costing.gct_expenses (gastos directos e indirectos)
  - costing.v_gct_department_hourly_rate (vista precio hora departamento)
  - costing.v_gct_company_hourly_rate (vista precio hora empresa)
  - costing.v_gct_group_hourly_rate (vista precio hora grupo)
"""
import logging
from typing import Any, Optional, List
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()


# -- Schemas --
class GctConfigUpdate(BaseModel):
    working_days: Optional[float] = None
    hours_per_day: Optional[float] = None
    efficiency_factor: Optional[float] = None
    direct_staff_count: Optional[int] = None
    indirect_staff_count: Optional[int] = None
    profit_target_eur: Optional[float] = None
    notes: Optional[str] = None


class GctStaffCostCreate(BaseModel):
    id: Optional[str] = None  # para update
    department_id: str
    company_id: Optional[Any] = None
    fiscal_year: int = 2026
    employee_name: str = Field(..., min_length=2, max_length=150)
    is_direct: bool = True
    annual_gross_salary_eur: float = Field(..., ge=0)
    social_security_pct: float = Field(33.0, ge=0, le=100)


class GctAssetCreate(BaseModel):
    id: Optional[str] = None
    department_id: str
    company_id: Optional[Any] = None
    asset_name: str = Field(..., min_length=2, max_length=100)
    purchase_price_eur: float = Field(..., ge=0)
    useful_life_years: int = Field(5, ge=0, le=100)
    machine_id: Optional[str] = None
    notes: Optional[str] = None


class GctExpenseCreate(BaseModel):
    id: Optional[str] = None
    department_id: Optional[str] = None
    company_id: Optional[Any] = None
    fiscal_year: int = 2026
    expense_type: str = Field("otro", max_length=30)
    expense_name: str = Field(..., min_length=2, max_length=100)
    annual_amount_eur: float = Field(..., ge=0)
    is_direct: bool = False
    notes: Optional[str] = None


# ============================================================================
# GET /gct/summary — Resumen global: precio hora departamento + empresa + grupo
# ============================================================================
@router.get("/summary")
@catch_api_errors
async def gct_summary(
    fiscal_year: int = Query(2026, ge=2020, le=2050),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Resumen completo: precio hora de todos los departamentos, empresas y grupo."""
    rls_sql, rls_params = rls_company_filter(user, "")

    departments = db.execute_query("""
        SELECT
            CAST(config_id AS VARCHAR(36)) AS config_id,
            CAST(department_id AS VARCHAR(36)) AS department_id,
            department_code, department_name,
            company_id, company_name, fiscal_year,
            working_days, hours_per_day, efficiency_factor,
            direct_staff_count, indirect_staff_count,
            profit_target_eur,
            direct_staff_cost_eur, direct_salaries_eur, direct_ss_eur,
            indirect_staff_cost_eur,
            depreciation_eur, asset_count,
            direct_expenses_eur, prorated_indirect_expenses_eur,
            billable_hours, total_cost_eur, hourly_rate_eur
        FROM costing.v_gct_department_hourly_rate
        WHERE fiscal_year = ? AND """ + rls_sql + """
        ORDER BY company_name, department_code
    """, [fiscal_year] + rls_params)

    companies = db.execute_query("""
        SELECT
            company_id, company_name, fiscal_year,
            department_count,
            total_direct_staff_cost_eur, total_indirect_staff_cost_eur,
            total_depreciation_eur,
            total_direct_expenses_eur, total_indirect_expenses_eur,
            total_profit_target_eur,
            total_billable_hours, total_cost_eur, hourly_rate_eur
        FROM costing.v_gct_company_hourly_rate
        WHERE fiscal_year = ? AND """ + rls_sql + """
        ORDER BY company_name
    """, [fiscal_year] + rls_params)

    group = db.execute_query("""
        SELECT
            fiscal_year, company_count, total_department_count,
            group_direct_staff_cost_eur, group_indirect_staff_cost_eur,
            group_depreciation_eur,
            group_direct_expenses_eur, group_indirect_expenses_eur,
            group_profit_target_eur,
            group_billable_hours, group_total_cost_eur, hourly_rate_eur
        FROM costing.v_gct_group_hourly_rate
        WHERE fiscal_year = ?
    """, fiscal_year)

    @catch_api_errors
    def _row_to_dict(row):
        if row is None:
            return None
        if isinstance(row, dict):
            return {k: float(v) if isinstance(v, __import__('decimal').Decimal) else v for k, v in row.items()}
        return row

    return {
        "fiscal_year": fiscal_year,
        "departments": [_row_to_dict(d) for d in departments] if departments else [],
        "companies": [_row_to_dict(c) for c in companies] if companies else [],
        "group": _row_to_dict(group),
    }


# ============================================================================
# GET /gct/department/{dept_id}/{year}
# ============================================================================
@router.get("/department/{dept_id}/{year}")
@catch_api_errors
async def gct_department_detail(
    dept_id: str,
    year: int,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Detalle completo de un departamento: desglose de costes."""
    rls_sql, rls_params = rls_company_filter(user, "")
    row = db.execute_query("""
        SELECT
            CAST(config_id AS VARCHAR(36)) AS config_id,
            CAST(department_id AS VARCHAR(36)) AS department_id,
            department_code, department_name,
            company_id, company_name, fiscal_year,
            working_days, hours_per_day, efficiency_factor,
            direct_staff_count, indirect_staff_count,
            profit_target_eur,
            direct_staff_cost_eur, direct_salaries_eur, direct_ss_eur,
            indirect_staff_cost_eur,
            depreciation_eur, asset_count,
            direct_expenses_eur, prorated_indirect_expenses_eur,
            billable_hours, total_cost_eur, hourly_rate_eur
        FROM costing.v_gct_department_hourly_rate
        WHERE CAST(department_id AS VARCHAR(36)) = ? AND fiscal_year = ? AND """ + rls_sql + """
    """, [dept_id, year] + rls_params)
    if not row:
        raise HTTPException(status_code=404, detail="Departamento/anio no encontrado en GCT")
    return row


# ============================================================================
# GET /gct/company/{company_id}/{year}
# ============================================================================
@router.get("/company/{company_id}/{year}")
@catch_api_errors
async def gct_company_detail(
    company_id: int,
    year: int,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Precio hora de una empresa (media ponderada)."""
    rls_sql, rls_params = rls_company_filter(user, "")
    row = db.execute_query("""
        SELECT company_id, company_name, fiscal_year,
            department_count,
            total_direct_staff_cost_eur, total_indirect_staff_cost_eur,
            total_depreciation_eur,
            total_direct_expenses_eur, total_indirect_expenses_eur,
            total_profit_target_eur,
            total_billable_hours, total_cost_eur, hourly_rate_eur
        FROM costing.v_gct_company_hourly_rate
        WHERE company_id = ? AND fiscal_year = ? AND """ + rls_sql + """
    """, [company_id, year] + rls_params)
    if not row:
        raise HTTPException(status_code=404, detail="Empresa/anio no encontrado en GCT")
    return row


# ============================================================================
# GET /gct/group/{year}
# ============================================================================
@router.get("/group/{year}")
@catch_api_errors
async def gct_group_detail(
    year: int,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Precio hora del grupo consolidado."""
    row = db.execute_query("""
        SELECT fiscal_year, company_count, total_department_count,
            group_direct_staff_cost_eur, group_indirect_staff_cost_eur,
            group_depreciation_eur,
            group_direct_expenses_eur, group_indirect_expenses_eur,
            group_profit_target_eur,
            group_billable_hours, group_total_cost_eur, hourly_rate_eur
        FROM costing.v_gct_group_hourly_rate
        WHERE fiscal_year = ?
    """, year)
    if not row:
        raise HTTPException(status_code=404, detail="No hay datos GCT para este anio")
    return row


# ============================================================================
# GET /gct/config/{dept_id}/{year}
# ============================================================================
@router.get("/config/{dept_id}/{year}")
@catch_api_errors
async def gct_get_config(
    dept_id: str,
    year: int,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Obtener configuracion GCT de un departamento."""
    rls_sql, rls_params = rls_company_filter(user, "")
    row = db.execute_query("""
        SELECT CAST(id AS VARCHAR(36)) AS id,
            CAST(department_id AS VARCHAR(36)) AS department_id,
            company_id, fiscal_year,
            working_days, hours_per_day, efficiency_factor,
            direct_staff_count, indirect_staff_count,
            profit_target_eur, notes
        FROM costing.gct_config
        WHERE CAST(department_id AS VARCHAR(36)) = ? AND fiscal_year = ? AND is_active = 1 AND """ + rls_sql + """
    """, [dept_id, year] + rls_params)
    if not row:
        raise HTTPException(status_code=404, detail="Configuracion no encontrada")
    return row


# ============================================================================
# PUT /gct/config/{dept_id}/{year}
# ============================================================================
@router.put("/config/{dept_id}/{year}")
@catch_api_errors
async def gct_update_config(
    dept_id: str,
    year: int,
    data: GctConfigUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Actualizar configuracion GCT de un departamento."""
    rls_sql, rls_params = rls_company_filter(user, "")
    sets = []
    params = []
    if data.working_days is not None:
        sets.append("working_days = ?")
        params.append(data.working_days)
    if data.hours_per_day is not None:
        sets.append("hours_per_day = ?")
        params.append(data.hours_per_day)
    if data.efficiency_factor is not None:
        sets.append("efficiency_factor = ?")
        params.append(data.efficiency_factor)
    if data.direct_staff_count is not None:
        sets.append("direct_staff_count = ?")
        params.append(data.direct_staff_count)
    if data.indirect_staff_count is not None:
        sets.append("indirect_staff_count = ?")
        params.append(data.indirect_staff_count)
    if data.profit_target_eur is not None:
        sets.append("profit_target_eur = ?")
        params.append(data.profit_target_eur)
    if data.notes is not None:
        sets.append("notes = ?")
        params.append(data.notes)

    if not sets:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")

    sets.append("modified_at = SYSDATETIME()")
    params.extend([dept_id, year] + rls_params)

    db.execute_non_query("""
        UPDATE costing.gct_config
        SET """ + ', '.join(sets) + """
        WHERE CAST(department_id AS VARCHAR(36)) = ? AND fiscal_year = ? AND is_active = 1 AND """ + rls_sql + """
    """, *params)

    return {"status": "ok", "message": "Configuracion actualizada"}


# ============================================================================
# GET /gct/staff-costs/{dept_id}/{year}
# ============================================================================
@router.get("/staff-costs/{dept_id}/{year}")
@catch_api_errors
async def gct_staff_costs(
    dept_id: str,
    year: int,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Listado de personal con costes de un departamento."""
    rls_sql, rls_params = rls_company_filter(user, "")
    rows = db.execute_query("""
        SELECT CAST(id AS VARCHAR(36)) AS id,
            employee_name, is_direct,
            annual_gross_salary_eur, social_security_pct,
            social_security_eur, total_cost_eur
        FROM costing.gct_staff_costs
        WHERE CAST(department_id AS VARCHAR(36)) = ? AND fiscal_year = ? AND is_active = 1 AND """ + rls_sql + """
        ORDER BY is_direct DESC, employee_name
    """, [dept_id, year] + rls_params)
    return rows or []


# ============================================================================
# POST /gct/staff-costs
# ============================================================================
@router.post("/staff-costs")
@catch_api_errors
async def gct_upsert_staff_cost(
    data: GctStaffCostCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crear o actualizar coste de personal."""
    if data.id:
        db.execute_non_query("""
            UPDATE costing.gct_staff_costs
            SET employee_name = ?, is_direct = ?,
                annual_gross_salary_eur = ?, social_security_pct = ?,
                modified_at = SYSDATETIME()
            WHERE CAST(id AS VARCHAR(36)) = ? AND is_active = 1
        """, data.employee_name, data.is_direct,
            data.annual_gross_salary_eur, data.social_security_pct,
            data.id)
        return {"status": "ok", "message": "Personal actualizado"}
    else:
        result = db.execute_query("""
            INSERT INTO costing.gct_staff_costs
                (department_id, company_id, fiscal_year, employee_name, is_direct,
                 annual_gross_salary_eur, social_security_pct)
            OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
            VALUES (?, ?, ?, ?, ?, ?, ?)
        """, data.department_id, current_user["company_id"], data.fiscal_year,
            data.employee_name, data.is_direct,
            data.annual_gross_salary_eur, data.social_security_pct)
        return {"status": "ok", "id": result["id"] if result else None}


# ============================================================================
# DELETE /gct/staff-costs/{id}
# ============================================================================
@router.delete("/staff-costs/{staff_cost_id}")
@catch_api_errors
async def gct_delete_staff_cost(
    staff_cost_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Desactivar un registro de personal."""
    db.execute_non_query("""
        UPDATE costing.gct_staff_costs
        SET is_active = 0, modified_at = SYSDATETIME()
        WHERE CAST(id AS VARCHAR(36)) = ?
    """, staff_cost_id)
    return {"status": "ok"}


# ============================================================================
# GET /gct/assets/{dept_id}
# ============================================================================
@router.get("/assets/{dept_id}")
@catch_api_errors
async def gct_assets(
    dept_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Listado de activos/maquinaria de un departamento."""
    rls_sql, rls_params = rls_company_filter(user, "")
    rows = db.execute_query("""
        SELECT CAST(id AS VARCHAR(36)) AS id,
            CAST(machine_id AS VARCHAR(36)) AS machine_id,
            asset_name, purchase_price_eur,
            useful_life_years, annual_depreciation_eur, notes
        FROM costing.gct_assets
        WHERE CAST(department_id AS VARCHAR(36)) = ? AND is_active = 1 AND """ + rls_sql + """
        ORDER BY asset_name
    """, [dept_id] + rls_params)
    return rows or []


# ============================================================================
# POST /gct/assets
# ============================================================================
@router.post("/assets")
@catch_api_errors
async def gct_upsert_asset(
    data: GctAssetCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crear o actualizar activo."""
    if data.id:
        db.execute_non_query("""
            UPDATE costing.gct_assets
            SET asset_name = ?, purchase_price_eur = ?,
                useful_life_years = ?, notes = ?,
                modified_at = SYSDATETIME()
            WHERE CAST(id AS VARCHAR(36)) = ? AND is_active = 1
        """, data.asset_name, data.purchase_price_eur,
            data.useful_life_years, data.notes,
            data.id)
        return {"status": "ok", "message": "Activo actualizado"}
    else:
        machine_id_val = data.machine_id if data.machine_id else None
        result = db.execute_query("""
            INSERT INTO costing.gct_assets
                (department_id, company_id, asset_name, purchase_price_eur,
                 useful_life_years, machine_id, notes)
            OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
            VALUES (?, ?, ?, ?, ?, ?, ?)
        """, data.department_id, current_user["company_id"],
            data.asset_name, data.purchase_price_eur,
            data.useful_life_years, machine_id_val, data.notes)
        return {"status": "ok", "id": result["id"] if result else None}


# ============================================================================
# DELETE /gct/assets/{id}
# ============================================================================
@router.delete("/assets/{asset_id}")
@catch_api_errors
async def gct_delete_asset(
    asset_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Desactivar un activo."""
    db.execute_non_query("""
        UPDATE costing.gct_assets
        SET is_active = 0, modified_at = SYSDATETIME()
        WHERE CAST(id AS VARCHAR(36)) = ?
    """, asset_id)
    return {"status": "ok"}


# ============================================================================
# GET /gct/expenses/{company_id}/{year}
# ============================================================================
@router.get("/expenses/{company_id}/{year}")
@catch_api_errors
async def gct_expenses(
    company_id: int,
    year: int,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Listado de gastos de una empresa (directos e indirectos)."""
    rls_sql, rls_params = rls_company_filter(user, "e.")
    rows = db.execute_query("""
        SELECT CAST(e.id AS VARCHAR(36)) AS id,
            CAST(e.department_id AS VARCHAR(36)) AS department_id,
            d.name AS department_name,
            e.company_id, e.fiscal_year,
            e.expense_type, e.expense_name,
            e.annual_amount_eur, e.is_direct, e.notes
        FROM costing.gct_expenses e
            LEFT JOIN box00_adn.departments d ON e.department_id = d.id
        WHERE e.company_id = ? AND e.fiscal_year = ? AND e.is_active = 1 AND """ + rls_sql + """
        ORDER BY e.is_direct DESC, e.expense_type, e.expense_name
    """, [company_id, year] + rls_params)
    return rows or []


# ============================================================================
# POST /gct/expenses
# ============================================================================
@router.post("/expenses")
@catch_api_errors
async def gct_upsert_expense(
    data: GctExpenseCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crear o actualizar gasto."""
    if data.id:
        db.execute_non_query("""
            UPDATE costing.gct_expenses
            SET expense_type = ?, expense_name = ?,
                annual_amount_eur = ?, is_direct = ?, notes = ?,
                department_id = ?,
                modified_at = SYSDATETIME()
            WHERE CAST(id AS VARCHAR(36)) = ? AND is_active = 1
        """, data.expense_type, data.expense_name,
            data.annual_amount_eur, data.is_direct, data.notes,
            data.department_id,
            data.id)
        return {"status": "ok", "message": "Gasto actualizado"}
    else:
        result = db.execute_query("""
            INSERT INTO costing.gct_expenses
                (department_id, company_id, fiscal_year, expense_type,
                 expense_name, annual_amount_eur, is_direct, notes)
            OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        """, data.department_id, current_user["company_id"], data.fiscal_year,
            data.expense_type, data.expense_name,
            data.annual_amount_eur, data.is_direct, data.notes)
        return {"status": "ok", "id": result["id"] if result else None}


# ============================================================================
# DELETE /gct/expenses/{id}
# ============================================================================
@router.delete("/expenses/{expense_id}")
@catch_api_errors
async def gct_delete_expense(
    expense_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Desactivar un gasto."""
    db.execute_non_query("""
        UPDATE costing.gct_expenses
        SET is_active = 0, modified_at = SYSDATETIME()
        WHERE CAST(id AS VARCHAR(36)) = ?
    """, expense_id)
    return {"status": "ok"}


# ============================================================================
# GET /gct/compare — Tabla comparativa
# ============================================================================
@router.get("/compare")
@catch_api_errors
async def gct_compare(
    fiscal_year: int = Query(2026, ge=2020, le=2050),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Tabla comparativa: todos los departamentos + empresas + grupo."""
    rls_sql, rls_params = rls_company_filter(user, "")

    departments = db.execute_query("""
        SELECT department_code, department_name, company_name,
            direct_staff_cost_eur, depreciation_eur,
            direct_expenses_eur, prorated_indirect_expenses_eur,
            profit_target_eur,
            billable_hours, total_cost_eur, hourly_rate_eur
        FROM costing.v_gct_department_hourly_rate
        WHERE fiscal_year = ? AND """ + rls_sql + """
        ORDER BY company_name, department_code
    """, [fiscal_year] + rls_params)

    companies = db.execute_query("""
        SELECT company_name,
            total_direct_staff_cost_eur AS direct_staff_cost_eur,
            total_depreciation_eur AS depreciation_eur,
            total_direct_expenses_eur AS direct_expenses_eur,
            total_indirect_expenses_eur AS indirect_expenses_eur,
            total_profit_target_eur AS profit_target_eur,
            total_billable_hours AS billable_hours,
            total_cost_eur, hourly_rate_eur
        FROM costing.v_gct_company_hourly_rate
        WHERE fiscal_year = ? AND """ + rls_sql + """
        ORDER BY company_name
    """, [fiscal_year] + rls_params)

    group = db.execute_query("""
        SELECT group_billable_hours AS billable_hours,
            group_total_cost_eur AS total_cost_eur,
            hourly_rate_eur
        FROM costing.v_gct_group_hourly_rate
        WHERE fiscal_year = ?
    """, fiscal_year)

    return {
        "fiscal_year": fiscal_year,
        "departments": departments or [],
        "companies": companies or [],
        "group": group,
    }
