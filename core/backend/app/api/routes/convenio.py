"""
Convenio Colectivo Siderometalúrgico - PaverBD
XX Convenio Colectivo Industria Siderometalúrgica Provincia de Barcelona
Vigencia: 01/01/2025 - 31/12/2027 | DOGC 13/02/2026 | Cód. 08002545011994
Acceso restringido a Nivel 3+.
"""
import logging
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from app.database import Database, get_db
from app.schemas.rrhh import SalaryGroupAssign
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/convenio", tags=["Convenio Colectivo Siderometalúrgico"])



# ── Helper ───────────────────────────────────────────────────────

@catch_api_errors
def _require_l3(current_user: dict = Depends(get_current_user)):
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(403, "Acceso restringido a nivel 3+")
    return current_user


@catch_api_errors
def _require_l4(current_user: dict = Depends(get_current_user)):
    if current_user.get("security_level", 0) < 4:
        raise HTTPException(403, "Acceso restringido a nivel 4+ (datos salariales sensibles)")
    return current_user


# ══════════════════════════════════════════════════════════════
# GET /convenio/salary-groups
# ══════════════════════════════════════════════════════════════

@router.get("/salary-groups")
@catch_api_errors
def list_salary_groups(
    active_only: bool = Query(True, description="Solo grupos activos"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l3),
):
    """Lista todos los grupos salariales del convenio colectivo."""
    where = "WHERE is_active = 1" if active_only else ""
    rows = db.execute_query(
        f"""
        SELECT
            id,
            group_code,
            group_name,
            category_description,
            base_salary_annual_eur,
            extra_payments_count,
            extra_payment_amount_eur,
            total_annual_eur,
            effective_date,
            expiry_date,
            convenio_reference,
            is_active,
            created_at
        FROM rrhh.salary_groups
        {where}
        ORDER BY group_code
        """,
        [],
    )
    return {"data": rows, "total": len(rows)}


# ══════════════════════════════════════════════════════════════
# GET /convenio/salary-groups/{id}
# ══════════════════════════════════════════════════════════════

@router.get("/salary-groups/{group_id}")
@catch_api_errors
def get_salary_group(
    group_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l3),
):
    """Detalle de un grupo salarial por ID."""
    rows = db.execute_query(
        """
        SELECT
            id,
            group_code,
            group_name,
            category_description,
            base_salary_annual_eur,
            extra_payments_count,
            extra_payment_amount_eur,
            total_annual_eur,
            effective_date,
            expiry_date,
            convenio_reference,
            is_active,
            created_at
        FROM rrhh.salary_groups
        WHERE id = ?
        """,
        [group_id],
    )
    if not rows:
        raise HTTPException(404, f"Grupo salarial {group_id!r} no encontrado")
    return rows[0]


# ══════════════════════════════════════════════════════════════
# PUT /convenio/staff/{staff_id}/salary-group
# ══════════════════════════════════════════════════════════════

@router.put("/staff/{staff_id}/salary-group")
@catch_api_errors
def assign_salary_group(
    staff_id: str,
    body: SalaryGroupAssign,
    request: Request,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l4),
):
    """Asigna un grupo salarial (y mejora voluntaria) a un empleado."""
    validate_if_match_for(request, db, "box00_adn.staff", staff_id)
    # RLS + Verificar que el empleado existe
    rls_sql, rls_params = rls_company_filter(user, "")
    staff_check = db.execute_query(
        f"SELECT id, first_name, last_name FROM box00_adn.staff WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [staff_id] + rls_params,
    )
    if not staff_check:
        raise HTTPException(404, f"Empleado {staff_id!r} no encontrado o inactivo")

    # Verificar que el grupo existe
    group_check = db.execute_query(
        "SELECT id, group_code, group_name FROM rrhh.salary_groups WHERE id = ? AND is_active = 1",
        [body.salary_group_id],
    )
    if not group_check:
        raise HTTPException(404, f"Grupo salarial {body.salary_group_id!r} no encontrado o inactivo")

    voluntary = body.voluntary_improvement_monthly_eur  # puede ser None

    db.execute_non_query(
        """
        UPDATE box00_adn.staff
        SET salary_group_id = ?,
            voluntary_improvement_monthly_eur = ?,
            modified_at = GETUTCDATE(),
            modified_by = ?
        WHERE id = ?
        """,
        [body.salary_group_id, voluntary, user.get("email", "system"), staff_id],
    )

    return {
        "ok": True,
        "staff_id": staff_id,
        "full_name": f"{staff_check[0]['first_name']} {staff_check[0]['last_name']}",
        "salary_group": group_check[0]["group_code"],
        "group_name": group_check[0]["group_name"],
        "voluntary_improvement_monthly_eur": voluntary,
    }


# ══════════════════════════════════════════════════════════════
# PUT /convenio/bulk-assign
# ══════════════════════════════════════════════════════════════

@router.put("/bulk-assign")
@catch_api_errors
def bulk_assign_salary_group(
    salary_group_id: str = Query(..., description="UUID del grupo salarial a asignar"),
    only_unassigned: bool = Query(True, description="Solo empleados sin grupo"),
    department_id: Optional[str] = Query(None, description="Filtrar por departamento"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l4),
):
    """Asigna un grupo salarial a múltiples empleados de una vez.
    Por defecto solo a los que no tienen grupo asignado.
    """
    # Verificar que el grupo existe
    group = db.execute_query(
        "SELECT id, group_code, group_name FROM rrhh.salary_groups WHERE id = ? AND is_active = 1",
        [salary_group_id],
    )
    if not group:
        raise HTTPException(404, f"Grupo salarial {salary_group_id!r} no encontrado")

    rls_sql, rls_params = rls_company_filter(user, "")
    conditions = [f"{rls_sql}", "is_active = 1"]
    params: list = list(rls_params)

    if only_unassigned:
        conditions.append("salary_group_id IS NULL")
    if department_id:
        conditions.append("department_id = ?")
        params.append(department_id)

    where = " AND ".join(conditions)

    # Contar afectados
    count_row = db.execute_query(
        f"SELECT COUNT(*) AS cnt FROM box00_adn.staff WHERE {where}",
        params,
    )
    affected = count_row[0]["cnt"] if count_row else 0

    if affected == 0:
        return {"ok": True, "affected": 0, "message": "No hay empleados que cumplan los criterios"}

    # Ejecutar update masivo
    db.execute_non_query(
        f"""
        UPDATE box00_adn.staff
        SET salary_group_id = ?,
            modified_at = GETUTCDATE(),
            modified_by = ?
        WHERE {where}
        """,
        [salary_group_id, user.get("email", "system")] + params,
    )

    logger.info(
        "Bulk assign: %d empleados → grupo %s (%s) por %s",
        affected, group[0]["group_code"], group[0]["group_name"], user.get("email"),
    )

    return {
        "ok": True,
        "affected": affected,
        "group_code": group[0]["group_code"],
        "group_name": group[0]["group_name"],
        "message": f"{affected} empleados asignados al grupo {group[0]['group_code']} ({group[0]['group_name']})",
    }


# ══════════════════════════════════════════════════════════════
# GET /convenio/staff/{staff_id}/salary
# ══════════════════════════════════════════════════════════════

@router.get("/staff/{staff_id}/salary")
@catch_api_errors
def get_staff_salary(
    staff_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l3),
):
    """Salary breakdown individual de un empleado.

    NOTA (2026-06-08): rrhh.v_staff_salary_breakdown NO expone company_id, por lo
    que no se puede aplicar RLS por empresa sin AMPLIAR la vista. Se filtra solo
    por staff_id."""
    rows = db.execute_query(
        "SELECT * FROM rrhh.v_staff_salary_breakdown WHERE staff_id = ?",
        [staff_id],
    )
    if not rows:
        raise HTTPException(404, "Sin datos salariales para este empleado")
    return rows[0]


# ══════════════════════════════════════════════════════════════
# GET /convenio/staff-breakdown
# ══════════════════════════════════════════════════════════════

@router.get("/staff-breakdown")
@catch_api_errors
def staff_breakdown(
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=200),
    department_id: Optional[str] = Query(None),
    group_code: Optional[str] = Query(None),
    search: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l4),
):
    """
    Vista completa de empleados con su grupo salarial, mejora voluntaria y coste total.
    Paginada. Filtros: departamento, grupo, búsqueda por nombre.
    """
    offset = (page - 1) * page_size
    params: list = []
    filters: list[str] = []

    # RLS: filtro por empresa
    rls_sql, rls_params = rls_company_filter(user, "")
    if rls_sql != "1=1":
        filters.append(rls_sql)
        params.extend(rls_params)

    if department_id:
        filters.append("department_id = ?")
        params.append(department_id)
    if group_code:
        filters.append("group_code = ?")
        params.append(group_code)
    if search:
        filters.append("staff_name LIKE ?")
        params.append(f"%{search}%")

    where = ("WHERE " + " AND ".join(filters)) if filters else ""

    count_rows = db.execute_query(
        f"SELECT COUNT(*) AS total FROM rrhh.v_staff_salary_breakdown {where}",
        params,
    )
    total = count_rows[0]["total"] if count_rows else 0

    rows = db.execute_query(
        f"""
        SELECT *
        FROM rrhh.v_staff_salary_breakdown
        {where}
        ORDER BY staff_name
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
        """,
        params + [offset, page_size],
    )

    return {
        "data": rows,
        "total": total,
        "page": page,
        "page_size": page_size,
        "pages": (total + page_size - 1) // page_size,
    }


# ══════════════════════════════════════════════════════════════
# GET /convenio/summary
# ══════════════════════════════════════════════════════════════

@router.get("/summary")
@catch_api_errors
def convenio_summary(
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l4),
):
    """
    Estadísticas del convenio:
    - Coste total convenio (suma convenio_total_annual_eur de todos los empleados)
    - Coste total empresa (convenio + mejoras voluntarias)
    - % mejora voluntaria media
    - Desglose por departamento
    - Distribución por grupo salarial
    """
    rls_sql, rls_params = rls_company_filter(user, "")
    rls_where = f"WHERE {rls_sql}" if rls_sql != "1=1" else ""

    # Totales globales
    global_stats = db.execute_query(
        f"""
        SELECT
            COUNT(*)                                                                                       AS total_staff,
            COUNT(group_code)                                                                              AS staff_with_group,
            ISNULL(SUM(base_salary_annual_eur + ISNULL(extra_payments_eur,0) + ISNULL(transport_plus_eur,0)), 0) AS total_convenio_eur,
            ISNULL(SUM(total_annual_package_eur), 0)                                                       AS total_empresa_eur,
            ISNULL(SUM(voluntary_improvement_eur), 0)                                                      AS total_voluntary_eur,
            CASE WHEN ISNULL(SUM(base_salary_annual_eur + ISNULL(extra_payments_eur,0) + ISNULL(transport_plus_eur,0)), 0) > 0
                 THEN ROUND(
                     ISNULL(SUM(voluntary_improvement_eur), 0) * 100.0
                     / NULLIF(SUM(base_salary_annual_eur + ISNULL(extra_payments_eur,0) + ISNULL(transport_plus_eur,0)), 0),
                     2
                 )
                 ELSE 0
            END                                                                                            AS pct_voluntary_avg
        FROM rrhh.v_staff_salary_breakdown
        {rls_where}
        """,
        rls_params,
    )

    # Desglose por departamento
    by_dept = db.execute_query(
        f"""
        SELECT
            ISNULL(department_name, 'Sin departamento')                                                                    AS department_name,
            COUNT(*)                                                                                                        AS staff_count,
            ISNULL(SUM(base_salary_annual_eur + ISNULL(extra_payments_eur,0) + ISNULL(transport_plus_eur,0)), 0)           AS convenio_total_eur,
            ISNULL(SUM(total_annual_package_eur), 0)                                                                       AS empresa_total_eur,
            ISNULL(SUM(voluntary_improvement_eur), 0)                                                                      AS voluntary_total_eur
        FROM rrhh.v_staff_salary_breakdown
        {rls_where}
        GROUP BY department_name
        ORDER BY empresa_total_eur DESC
        """,
        rls_params,
    )

    # Distribución por grupo salarial
    by_group = db.execute_query(
        f"""
        SELECT
            ISNULL(group_code, 'Sin asignar')              AS group_code,
            ISNULL(group_name, 'Sin grupo')                AS group_name,
            COUNT(*)                                       AS staff_count,
            ISNULL(MIN(total_annual_package_eur), 0)       AS min_gross_annual_eur,
            ISNULL(MAX(total_annual_package_eur), 0)       AS max_gross_annual_eur,
            ISNULL(AVG(total_annual_package_eur), 0)       AS avg_gross_annual_eur,
            ISNULL(SUM(total_annual_package_eur), 0)       AS total_gross_annual_eur
        FROM rrhh.v_staff_salary_breakdown
        {rls_where}
        GROUP BY group_code, group_name
        ORDER BY group_code
        """,
        rls_params,
    )

    return {
        "global": global_stats[0] if global_stats else {},
        "by_department": by_dept,
        "by_group": by_group,
        "convenio_info": {
            "name": "XX Convenio Colectivo Industria Siderometalúrgica Provincia de Barcelona",
            "reference": "DOGC 13/02/2026 — Cód. 08002545011994",
            "effective_date": "2025-01-01",
            "expiry_date": "2027-12-31",
            "increment_2025": "4%",
            "increment_2026": "3%",
            "increment_2027": "3%",
            "total_increment": "10%",
            "extra_payments": 2,
            "extra_payment_months": "Junio y Diciembre",
        },
    }
