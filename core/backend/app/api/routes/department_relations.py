"""Department Relations + CHR by Department — PaverBD v27

Feature 1: Internal client/supplier relations between departments.
Feature 2: Cost per Hour (CHR) aggregated by department.
"""
import logging
from fastapi import APIRouter, HTTPException, Depends, Query
from pydantic import BaseModel
from typing import Optional
from uuid import UUID
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter(tags=["Department Relations & CHR"])

# ── Schemas ──────────────────────────────────────────────────────────────────

class DepartmentRelationCreate(BaseModel):
    client_department_id: str
    supplier_department_id: str
    relation_type: str = "interno"
    service_description: Optional[str] = None
    sla_days: Optional[int] = None
    cost_allocation_method: str = "directo"

# ── FEATURE 1: Department Relations ──────────────────────────────────────────

@router.get("/departments/relations")
@catch_api_errors
def list_department_relations(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
    active_only: bool = Query(default=True),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dr.")
    f"""List all department client/supplier relations."""
    where = "WHERE dr.is_active = 1" if active_only else ""
    sql_relations = (
        "SELECT"
        " dr.id, dr.client_department_id, dc.code AS client_code, dc.name AS client_name,"
        " dr.supplier_department_id, ds.code AS supplier_code, ds.name AS supplier_name,"
        " dr.relation_type, dr.service_description, dr.sla_days,"
        " dr.cost_allocation_method, dr.is_active, dr.created_at"
        " FROM box00_adn.department_relations dr"
        " JOIN box00_adn.departments dc ON dc.id = dr.client_department_id"
        " JOIN box00_adn.departments ds ON ds.id = dr.supplier_department_id"
        " " + where +
        " AND " + rls_sql +
        " ORDER BY dc.name, ds.name"
    )
    rows = db.execute_query(sql_relations, rls_params)
    return {"relations": rows, "total": len(rows)}

@router.post("/departments/relations")
@catch_api_errors
def create_department_relation(
    data: DepartmentRelationCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Create a new department client/supplier relation."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(403, "Se requiere nivel de seguridad 3 o superior")

    if data.client_department_id == data.supplier_department_id:
        raise HTTPException(400, "Un departamento no puede ser cliente y proveedor de si mismo")

    if data.relation_type not in ("interno", "externo", "mixto"):
        raise HTTPException(400, "relation_type debe ser: interno, externo o mixto")

    if data.cost_allocation_method not in ("directo", "prorrateo", "abc"):
        raise HTTPException(400, "cost_allocation_method debe ser: directo, prorrateo o abc")

    # Check departments exist
    for dept_id, label in [(data.client_department_id, "cliente"), (data.supplier_department_id, "proveedor")]:
        rows_check = db.execute_query("SELECT id FROM box00_adn.departments WHERE id = ? AND is_active = 1", [dept_id])
        if not rows_check:
            raise HTTPException(404, f"Departamento {label} no encontrado: {dept_id}")

    # Check uniqueness
    existing = db.execute_query(
        "SELECT id FROM box00_adn.department_relations WHERE client_department_id = ? AND supplier_department_id = ?",
        [data.client_department_id, data.supplier_department_id]
    )
    if existing:
        raise HTTPException(409, "Ya existe una relacion entre estos departamentos")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO box00_adn.department_relations
            (client_department_id, supplier_department_id, relation_type,
             service_description, sla_days, cost_allocation_method)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [
        data.client_department_id, data.supplier_department_id,
        data.relation_type, data.service_description,
        data.sla_days, data.cost_allocation_method,
    ])

    logger.info("Department relation created: %s -> %s", data.client_department_id, data.supplier_department_id)
    return {"id": str(result[0]["id"]) if result else None, "message": "Relacion creada"}

@router.delete("/departments/relations/{relation_id}")
@catch_api_errors
def delete_department_relation(
    relation_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Soft-delete a department relation."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(403, "Se requiere nivel de seguridad 3 o superior")

    existing = db.execute_query(
        "SELECT id FROM box00_adn.department_relations WHERE id = ? AND is_active = 1",
        [relation_id]
    )
    if not existing:
        raise HTTPException(404, "Relacion no encontrada")

    db.execute_non_query(
        "UPDATE box00_adn.department_relations SET is_active = 0 WHERE id = ?",
        [relation_id]
    )
    return {"message": "Relacion eliminada"}

@router.get("/departments/{dept_id}/clients")
@catch_api_errors
def get_department_clients(
    dept_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Get departments that this department serves as supplier."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dr.")
    sql_clients = (
        "SELECT"
        " dr.id AS relation_id,"
        " dr.client_department_id,"
        " dc.code AS client_code,"
        " dc.name AS client_name,"
        " dr.service_description,"
        " dr.sla_days,"
        " dr.relation_type,"
        " dr.cost_allocation_method"
        " FROM box00_adn.department_relations dr"
        " JOIN box00_adn.departments dc ON dc.id = dr.client_department_id"
        " WHERE dr.supplier_department_id = ? AND dr.is_active = 1"
        " AND " + rls_sql +
        " ORDER BY dc.name"
    )
    rows = db.execute_query(sql_clients, [dept_id] + rls_params)
    return {"clients": rows, "total": len(rows)}

@router.get("/departments/{dept_id}/suppliers")
@catch_api_errors
def get_department_suppliers(
    dept_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Get departments that supply services to this department."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dr.")
    sql_suppliers = (
        "SELECT"
        " dr.id AS relation_id,"
        " dr.supplier_department_id,"
        " ds.code AS supplier_code,"
        " ds.name AS supplier_name,"
        " dr.service_description,"
        " dr.sla_days,"
        " dr.relation_type,"
        " dr.cost_allocation_method"
        " FROM box00_adn.department_relations dr"
        " JOIN box00_adn.departments ds ON ds.id = dr.supplier_department_id"
        " WHERE dr.client_department_id = ? AND dr.is_active = 1"
        " AND " + rls_sql +
        " ORDER BY ds.name"
    )
    rows = db.execute_query(sql_suppliers, [dept_id] + rls_params)
    return {"suppliers": rows, "total": len(rows)}

# ── FEATURE 2: CHR by Department ────────────────────────────────────────────

@router.get("/departments/chr")
@catch_api_errors
def get_chr_by_department(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Get Cost per Hour (CHR) aggregated by department."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql_chr_dept = (
        "SELECT"
        " department_id, department_name, department_code,"
        " staff_count, avg_chr_eur_hour,"
        " avg_machine_purchase_cost_eur,"
        " combined_rate_eur_hour"
        " FROM rrhh.v_chr_by_department"
        " WHERE " + rls_sql +
        " ORDER BY department_code"
    )
    rows = db.execute_query(sql_chr_dept, rls_params)
    return {"departments": rows, "total": len(rows)}

@router.get("/departments/{dept_id}/chr")
@catch_api_errors
def get_department_chr_detail(
    dept_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    f"""Get CHR detail for one department with staff breakdown."""
    # Department summary
    sql_chr_summary = (
        "SELECT department_id, department_name, department_code,"
        " staff_count, avg_chr_eur_hour,"
        " avg_machine_purchase_cost_eur, combined_rate_eur_hour"
        " FROM rrhh.v_chr_by_department"
        " WHERE department_id = ?"
        " AND " + rls_sql
    )
    summary_rows = db.execute_query(sql_chr_summary, [dept_id] + rls_params)
    summary = summary_rows[0] if summary_rows else None
    if not summary:
        raise HTTPException(404, "Departamento no encontrado")

    # Staff breakdown (latest CHR snapshot per staff member)
    staff_chr = db.execute_query("""
        SELECT
            s.id AS staff_id,
            s.employee_code,
            s.first_name + ' ' + s.last_name AS nombre,
            cs.chr_eur_hour,
            cs.cet_annual_eur,
            cs.snapshot_date
        FROM box00_adn.staff s
        LEFT JOIN rrhh.chr_snapshots cs ON cs.staff_id = s.id
            AND cs.snapshot_date = (
                SELECT MAX(cs2.snapshot_date) FROM rrhh.chr_snapshots cs2 WHERE cs2.staff_id = s.id
            )
        WHERE s.department_id = ? AND s.is_active = 1
                AND {}
        ORDER BY s.employee_code
    """.format(rls_sql), [dept_id] + rls_params)

    # Machine cost breakdown
    machines = db.execute_query("""
        SELECT
            m.id AS machine_id,
            m.name AS machine_name,
            m.asset_code AS machine_code,
            m.purchase_cost_eur,
            CASE WHEN m.purchase_cost_eur > 0 THEN m.purchase_cost_eur / 5.0 / 1800.0 ELSE 0 END AS amortized_rate_eur_hour
        FROM master.machines m
        WHERE m.department_id = ? AND m.is_active = 1
        AND {}
        ORDER BY m.name
    """.format(rls_sql), [dept_id] + rls_params)

    return {
        "summary": summary,
        "staff_chr": staff_chr,
        "machines": machines,
    }
