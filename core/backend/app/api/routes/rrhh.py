"""
RRHH Router - PaverBD
Core: Dashboard, Staff listing, GCT (CHR), Staff phase-history.
Sub-routers: rrhh_iluo, rrhh_training, rrhh_wellbeing, rrhh_assignments.
Acceso restringido a Nivel 4-5.
"""
import logging
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from typing import Optional
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.schemas.rrhh import GctPersonalUpdate
from app.api.error_handler_fixed import catch_api_errors
from app.security.sql_safety import SafeQuery, WhereBuilder
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for

logger = logging.getLogger(__name__)
router = APIRouter()


@catch_api_errors
def _require_rrhh(current_user: dict = Depends(get_current_user)):
    """Solo nivel 4+ puede acceder a RRHH."""
    if current_user.get("security_level", 0) < 4:
        raise HTTPException(403, "Acceso restringido a nivel 4+")
    return current_user


@catch_api_errors
def _require_l5(current_user: dict = Depends(get_current_user)):
    """Solo nivel 5 puede acceder a datos sensibles (biometrics, medical)."""
    if current_user.get("security_level", 0) < 5:
        raise HTTPException(403, "Acceso restringido a nivel 5 (datos sensibles)")
    return current_user


# ======================================================================
# DASHBOARD RRHH - KPIs principales
# ======================================================================

@router.get("/summary")
@router.get("/dashboard")
@catch_api_errors
def rrhh_summary(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """KPIs principales del dashboard RRHH."""
    # SafeQuery con WhereBuilder para RLS
    builder = WhereBuilder()
    builder.add_required("s.is_active = :active", active=1)
    builder.add_required("s.company_id = :co", co=user['company_id'])

    # Total empleados activos por empresa
    staff_by_company = SafeQuery("""
        SELECT c.name as company_name, c.id as company_id, COUNT(*) as count
        FROM box00_adn.staff s
        JOIN box00_adn.companies c ON c.id = s.company_id
        WHERE {builder}
        GROUP BY c.name, c.id
    """, builder=builder).fetch()

    total_staff = sum(r["count"] for r in staff_by_company)

    # PGO medio
    pgo_avg = db.execute_scalar("""
        SELECT AVG(score) FROM rrhh.pgo_evaluations
    """) or 0

    # Polivalencia (% con nivel U u O)
    total_iluo = db.execute_scalar("SELECT COUNT(*) FROM rrhh.iluo_matrix WHERE is_active=1") or 0
    high_iluo = db.execute_scalar(
        "SELECT COUNT(*) FROM rrhh.iluo_matrix WHERE iluo_level IN ('U','O') AND is_active=1"
    ) or 0
    polivalencia = round((high_iluo / total_iluo * 100) if total_iluo > 0 else 0, 1)

    # Alertas EPI (caducados o por caducar en 30 dias)
    epi_alerts = db.execute_scalar("""
        SELECT COUNT(*) FROM rrhh.epi_assignments
        WHERE status = 'active' AND is_active = 1
          AND expiry_date <= DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE))
    """) or 0

    # Fatiga cognitiva: operarios en riesgo
    fatiga_riesgo = db.execute_scalar("""
        SELECT COUNT(DISTINCT staff_id) FROM rrhh.fatigue_records
        WHERE risk_level = 'high_risk'
          AND record_date >= DATEADD(DAY, -7, CAST(SYSDATETIME() AS DATE))
    """) or 0

    # CHR (Precio Hora)
    chr_data = db.execute_query("SELECT chr_hora, total_estructura, horas_facturables FROM rrhh.v_gct_precio_hora")
    precio_hora = float(chr_data[0]["chr_hora"]) if chr_data else 0

    return {
        "total_staff": total_staff,
        "staff_by_company": staff_by_company,
        "pgo_average": round(float(pgo_avg), 1),
        "polivalencia_pct": polivalencia,
        "epi_alerts": epi_alerts,
        "fatiga_riesgo": fatiga_riesgo,
        "precio_hora": precio_hora,
        "total_iluo": total_iluo,
        "high_iluo": high_iluo,
    }


# ======================================================================
# STAFF - Listado integral con metricas
# ======================================================================

@router.get("/staff")
@catch_api_errors
def list_staff(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Listado de empleados con ILUO max, PGO, alertas EPI y fatiga.
    V377 (2026-05-12): reescrito para usar db.execute_query directo en lugar
    de SafeQuery.fetch() (que no esta implementada en el modulo sql_safety).
    Mantiene paridad funcional (filtros is_active=1 y company_id del usuario)."""
    sql = """
        SELECT s.id, s.first_name, s.last_name, s.employee_code, s.job_title,
               s.hire_date, s.is_external,
               c.name as company_name, c.id AS company_id,
               d.name as department_name,
               (SELECT TOP 1 iluo_level FROM rrhh.iluo_matrix
                WHERE staff_id = s.id AND is_active = 1
                ORDER BY CASE iluo_level WHEN 'O' THEN 4 WHEN 'U' THEN 3 WHEN 'L' THEN 2 ELSE 1 END DESC
               ) as iluo_max,
               (SELECT COUNT(*) FROM rrhh.iluo_matrix WHERE staff_id = s.id AND is_active = 1) as skill_count,
               (SELECT AVG(score) FROM rrhh.pgo_evaluations WHERE staff_id = s.id) as pgo_score,
               (SELECT COUNT(*) FROM rrhh.pgo_evaluations WHERE staff_id = s.id) as pgo_eval_count,
               (SELECT COUNT(*) FROM rrhh.epi_assignments ea
                WHERE ea.staff_id = s.id AND ea.status = 'active' AND ea.is_active = 1
                  AND ea.expiry_date <= DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE))
               ) as epi_alerts,
               (SELECT TOP 1 risk_level FROM rrhh.fatigue_records
                WHERE staff_id = s.id ORDER BY record_date DESC
               ) as fatigue_status,
               ISNULL((SELECT ROUND(SUM(duration_minutes) / 60.0, 1)
                FROM maintenance.phase_time_logs
                WHERE operator_id = s.id AND is_active = 1), 0)
               +
               ISNULL((SELECT ROUND(SUM(DATEDIFF(MINUTE, start_at, ISNULL(end_at, SYSDATETIME())) / 60.0), 1)
                FROM production.time_entries
                WHERE staff_id = s.id AND is_active = 1), 0)
               as total_hours,
               (SELECT TOP 1 chr_individual FROM rrhh.v_cet_por_empleado
                WHERE staff_id = s.id
               ) as chr_individual
        FROM box00_adn.staff s
        JOIN box00_adn.companies c ON c.id = s.company_id
        LEFT JOIN box00_adn.departments d ON d.id = s.department_id
        WHERE s.is_active = 1 AND s.company_id = ?
        ORDER BY c.id, s.last_name, s.first_name
    """
    rows = db.execute_query(sql, (user['company_id'],))
    return rows


# ======================================================================
# GCT - GESTION COSTES TALLER (CHR)
# ======================================================================

@router.get("/gct/summary")
@catch_api_errors
def gct_summary(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Resumen GCT con Precio Hora calculado."""
    data = db.execute_query("SELECT * FROM rrhh.v_gct_precio_hora")
    if not data:
        return {"error": "Sin datos GCT"}

    r = data[0]
    return {
        "precio_hora": float(r["chr_hora"]),
        "total_estructura": float(r["total_estructura"]),
        "horas_facturables": float(r["horas_facturables"]),
        "sueldos_directos": float(r["sueldos_directos"]),
        "sueldos_indirectos": float(r["sueldos_indirectos"]),
        "amortizacion_anual": float(r["amortizacion_anual"]),
        "otros_directos": float(r["otros_directos"]),
        "gastos_indirectos": float(r["gastos_indirectos"]),
        "dias_trabajados": float(r["dias_trabajados"]),
        "horas_diarias": float(r["horas_diarias"]),
        "eficiencia": float(r["porcentaje_eficiencia"]),
        "beneficio_objetivo": float(r["beneficio_objetivo"]),
        "personal_directo": r["personal_directo_num"],
        "personal_indirecto": r["personal_indirecto_num"],
    }


@router.get("/gct/personal")
@catch_api_errors
def gct_personal(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Listado personal GCT con sueldos y coste formacion."""
    # RBAC: solo nivel 5 ve sueldos reales
    if user.get("security_level", 0) >= 5:
        return db.execute_query(
            "SELECT id, staff_id, nombre, es_directo, es_indirecto, "
            "sueldo_bruto_anual, coste_formacion_anual "
            "FROM rrhh.gct_personal WHERE is_active=1 ORDER BY nombre"
        )
    else:
        return db.execute_query(
            "SELECT id, staff_id, nombre, es_directo, es_indirecto, "
            "'*** (RBAC)' as sueldo_bruto_anual, '*** (RBAC)' as coste_formacion_anual "
            "FROM rrhh.gct_personal WHERE is_active=1 ORDER BY nombre"
        )


@router.patch("/gct/personal/{gct_id}")
@catch_api_errors
def update_gct_personal_formacion(
    gct_id: str,
    data: GctPersonalUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l5),
):
    """Actualizar coste de formacion anual de un empleado (solo L5)."""
    existing = db.execute_query(
        "SELECT id FROM rrhh.gct_personal WHERE id=? AND is_active=1", [gct_id]
    )
    if not existing:
        raise HTTPException(404, "Registro GCT no encontrado")
    db.execute_non_query(
        "UPDATE rrhh.gct_personal SET coste_formacion_anual=?, modified_at=SYSDATETIME() WHERE id=?",
        [data.coste_formacion_anual, gct_id],
    )
    return {"ok": True}


@router.get("/gct/cet")
@catch_api_errors
def gct_cet(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """CHR individual por empleado desde v_cet_por_empleado (solo L5 ve cifras reales)."""
    builder = WhereBuilder()
    builder.add_required("v.company_id = :co", co=user['company_id'])

    if user.get("security_level", 0) >= 5:
        return SafeQuery("""
            SELECT v.gct_personal_id, v.staff_id, v.employee_code, v.nombre_completo,
                   v.company_id, v.salario_bruto_anual, v.seguridad_social_empresa,
                   v.prorrateo_seguros, v.coste_formacion_anual,
                   v.cet_anual, v.chr_individual, v.es_directo, v.es_indirecto
            FROM rrhh.v_cet_por_empleado v
            WHERE {builder}
            ORDER BY v.chr_individual DESC
        """, builder=builder).fetch()
    else:
        return SafeQuery("""
            SELECT v.gct_personal_id, v.staff_id, v.employee_code, v.nombre_completo,
                   v.company_id,
                   '*** (RBAC)' as salario_bruto_anual,
                   '*** (RBAC)' as seguridad_social_empresa,
                   '*** (RBAC)' as prorrateo_seguros,
                   '*** (RBAC)' as coste_formacion_anual,
                   '*** (RBAC)' as cet_anual,
                   '*** (RBAC)' as chr_individual,
                   v.es_directo, v.es_indirecto
            FROM rrhh.v_cet_por_empleado v
            WHERE {builder}
            ORDER BY v.nombre_completo
        """, builder=builder).fetch()


@router.get("/gct/maquinaria")
@catch_api_errors
def gct_maquinaria(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    return db.execute_query("""
        SELECT id, descripcion, precio_compra, anos_amortizacion, es_maquinaria,
               CASE WHEN anos_amortizacion > 0 THEN ROUND(precio_compra / anos_amortizacion, 2) ELSE 0 END as coste_anual
        FROM rrhh.gct_costes_directos WHERE is_active=1
        ORDER BY es_maquinaria DESC, descripcion
    """)


@router.get("/gct/gastos")
@catch_api_errors
def gct_gastos(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    return db.execute_query(
        "SELECT id, concepto, importe_anual FROM rrhh.gct_gastos_indirectos WHERE is_active=1 ORDER BY concepto"
    )


# ======================================================================
# STAFF PHASE HISTORY
# ======================================================================

@router.get("/staff/{staff_id}/phase-history")
@catch_api_errors
def get_staff_phase_history(
    staff_id: UUID,
    limit: int = Query(20, ge=1, le=100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Ultimas fases completadas por un operario."""
    rows = db.execute_query("""
        SELECT TOP (?)
            ptl.id,
            ofc.of_id AS manufacturing_order_id,
            mo.of_number,
            ocp.phase_type_id,
            mpt.name AS phase_name,
            ptl.started_at,
            ptl.ended_at AS completed_at,
            ptl.duration_minutes,
            ptl.checkout_reason,
            ptl.labor_cost_eur
        FROM maintenance.phase_time_logs ptl
        LEFT JOIN maintenance.of_component_phases ocp
            ON ocp.id = ptl.of_component_phase_id
        LEFT JOIN maintenance.of_components ofc
            ON ofc.id = ocp.of_component_id
        LEFT JOIN maintenance.manufacturing_orders mo
            ON mo.id = ofc.of_id
        LEFT JOIN master.manufacturing_phase_types mpt
            ON mpt.id = ocp.phase_type_id
        WHERE ptl.operator_id = ?
          AND ptl.ended_at IS NOT NULL
          AND ptl.is_active = 1
        ORDER BY ptl.ended_at DESC
    """, [limit, str(staff_id)])
    return rows


# ======================================================================
# SALARY GROUPS (CONVENIO COLECTIVO) - CRUD
# ======================================================================

@router.get("/salary-groups")
@catch_api_errors
def list_salary_groups(
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Listado de todos los grupos salariales (Convenio Colectivo)."""
    rows = db.execute_query("""
        SELECT id, group_code, group_name, category_description AS description,
               base_salary_annual_eur, extra_payments_eur, transport_plus_eur,
               seniority_plus_per_year_eur,
               effective_date AS effective_from, expiry_date AS effective_to,
               convenio_reference AS convenio_name,
               is_active, created_at,
               (SELECT COUNT(*) FROM box00_adn.staff s
                WHERE s.salary_group_id = sg.id AND s.is_active = 1) as staff_count
        FROM rrhh.salary_groups sg
        ORDER BY sg.group_code
    """)
    return rows


@router.get("/salary-groups/{id}")
@catch_api_errors
def get_salary_group(
    id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Obtener un grupo salarial con detalles y cantidad de personal asignado."""
    rows = db.execute_query("""
        SELECT id, group_code, group_name, category_description AS description,
               base_salary_annual_eur, extra_payments_eur, transport_plus_eur,
               seniority_plus_per_year_eur,
               effective_date AS effective_from, expiry_date AS effective_to,
               convenio_reference AS convenio_name,
               is_active, created_at,
               (SELECT COUNT(*) FROM box00_adn.staff s
                WHERE s.salary_group_id = sg.id AND s.is_active = 1) as staff_count
        FROM rrhh.salary_groups sg
        WHERE sg.id = ?
    """, [id])

    if not rows:
        raise HTTPException(404, f"Grupo salarial {id} no encontrado")

    return rows[0]


@router.put("/salary-groups/{id}")
@catch_api_errors
def update_salary_group(
    id: str,
    data: dict,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Actualizar grupo salarial (base, plus antigüedad, transporte, pagas extra, etc.)."""
    existing = db.execute_query(
        "SELECT id FROM rrhh.salary_groups WHERE id = ?", [id]
    )
    if not existing:
        raise HTTPException(404, "Grupo salarial no encontrado")

    # Validar que el grupo existe
    update_fields = []
    params = []

    if "base_salary_annual_eur" in data and data["base_salary_annual_eur"] is not None:
        if data["base_salary_annual_eur"] <= 0:
            raise HTTPException(400, "Salario base debe ser > 0")
        update_fields.append("base_salary_annual_eur = ?")
        params.append(data["base_salary_annual_eur"])

    if "extra_payments_eur" in data and data["extra_payments_eur"] is not None:
        if data["extra_payments_eur"] < 0:
            raise HTTPException(400, "Pagas extra no puede ser negativo")
        update_fields.append("extra_payments_eur = ?")
        params.append(data["extra_payments_eur"])

    if "transport_plus_eur" in data and data["transport_plus_eur"] is not None:
        if data["transport_plus_eur"] < 0:
            raise HTTPException(400, "Plus transporte no puede ser negativo")
        update_fields.append("transport_plus_eur = ?")
        params.append(data["transport_plus_eur"])

    if "seniority_plus_per_year_eur" in data and data["seniority_plus_per_year_eur"] is not None:
        if data["seniority_plus_per_year_eur"] < 0:
            raise HTTPException(400, "Plus antigüedad no puede ser negativo")
        update_fields.append("seniority_plus_per_year_eur = ?")
        params.append(data["seniority_plus_per_year_eur"])

    if "group_name" in data and data["group_name"] is not None:
        update_fields.append("group_name = ?")
        params.append(data["group_name"])

    if "description" in data and data["description"] is not None:
        update_fields.append("category_description = ?")
        params.append(data["description"])

    if "is_active" in data and data["is_active"] is not None:
        update_fields.append("is_active = ?")
        params.append(1 if data["is_active"] else 0)

    if "effective_to" in data and data["effective_to"] is not None:
        update_fields.append("expiry_date = ?")
        params.append(data["effective_to"])

    if not update_fields:
        raise HTTPException(400, "No hay campos para actualizar")

    params.append(id)
    query = f"UPDATE rrhh.salary_groups SET {', '.join(update_fields)} WHERE id = ?"

    db.execute_non_query(query, params)
    return {"ok": True, "id": id}


@router.get("/salary-breakdown")
@catch_api_errors
def get_salary_breakdown(
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Desglose salarial de todo el personal desde la vista v_staff_salary_breakdown.

    NOTA (2026-06-08): la vista v_staff_salary_breakdown NO expone company_id /
    department_id / is_active, por lo que NO se puede aplicar el filtro RLS por
    company_id sin AMPLIAR la vista. Se reescribe el SELECT a las columnas reales
    de la vista. Si en el futuro se requiere RLS aquí, REQUIERE AMPLIAR OBJETO
    (rrhh.v_staff_salary_breakdown) para incluir company_id."""
    rows = db.execute_query("""
        SELECT v.staff_id, v.staff_name AS full_name, v.employee_number AS employee_code,
               v.group_code, v.group_name,
               v.base_salary_annual_eur, v.extra_payments_eur, v.transport_plus_eur,
               v.seniority_plus_per_year_eur, v.voluntary_improvement_eur,
               v.total_annual_package_eur AS total_annual_eur,
               v.convenio_reference AS convenio_name,
               v.effective_date AS effective_from, v.expiry_date AS effective_to
        FROM rrhh.v_staff_salary_breakdown v
        ORDER BY v.staff_name
    """)

    return rows


@router.put("/staff/{staff_id}/salary")
@catch_api_errors
def assign_staff_salary_group(
    staff_id: str,
    data: dict,
    request: Request,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Asignar grupo salarial + mejora voluntaria a un empleado."""
    validate_if_match_for(request, db, "box00_adn.staff", staff_id)

    # Validar que el staff existe
    staff_rows = db.execute_query(
        "SELECT id FROM box00_adn.staff WHERE id = ? AND is_active = 1", [staff_id]
    )
    if not staff_rows:
        raise HTTPException(404, "Empleado no encontrado")

    # Validar que el grupo salarial existe
    salary_group_id = data.get("salary_group_id")
    if salary_group_id:
        sg_rows = db.execute_query(
            "SELECT id FROM rrhh.salary_groups WHERE id = ? AND is_active = 1", [salary_group_id]
        )
        if not sg_rows:
            raise HTTPException(404, "Grupo salarial no encontrado")

    voluntary_improvement = data.get("voluntary_improvement_eur", 0)
    if voluntary_improvement is None:
        voluntary_improvement = 0

    if voluntary_improvement < 0:
        raise HTTPException(400, "Mejora voluntaria no puede ser negativa")

    # Actualizar staff
    db.execute_non_query(
        """UPDATE box00_adn.staff
           SET salary_group_id = ?, voluntary_improvement_eur = ?
           WHERE id = ?""",
        [salary_group_id if salary_group_id else None, voluntary_improvement, staff_id]
    )

    return {"ok": True, "staff_id": staff_id, "salary_group_id": salary_group_id}


@router.get("/staff/{staff_id}/salary-calculation")
@catch_api_errors
def calculate_staff_salary(
    staff_id: str,
    reference_date: Optional[str] = Query(None, description="YYYY-MM-DD format (defaults to today)"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l5),
):
    """Calcular salario total de un empleado incluyendo antigüedad."""
    # sp_calculate_staff_salary no existe en STAGING — usar v_staff_salary_breakdown
    rows = db.execute_query(
        """SELECT v.staff_id, v.staff_name AS nombre_completo, v.employee_number AS employee_code,
                  v.group_code, v.group_name,
                  v.base_salary_annual_eur, v.extra_payments_eur, v.transport_plus_eur,
                  v.seniority_plus_per_year_eur, v.voluntary_improvement_eur,
                  v.total_annual_package_eur,
                  v.convenio_reference, v.effective_date, v.expiry_date
           FROM rrhh.v_staff_salary_breakdown v
           WHERE v.staff_id = ?""",
        [staff_id]
    )

    if not rows:
        raise HTTPException(404, "Empleado no encontrado o sin grupo salarial asignado")

    return rows[0]


@router.get("/salary-compliance-check")
@catch_api_errors
def salary_compliance_check(
    company_id: Optional[int] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Validar cumplimiento de convenio: staff sin grupo asignado, grupos inactivos, etc."""

    params = []
    if company_id is not None:
        params.append(company_id)
    else:
        params.append(None)

    params.append(None)  # check_date = NULL (usa hoy)

    rows = db.execute_query(
        "EXEC rrhh.sp_validate_salary_compliance ?, ?", params
    )

    return {"compliance_issues": rows}


# ══════════════════════════════════════════════════════════════════════════════
# PILAR 1: ILUO Qualifications (Migration 189)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/staff/{staff_id}/qualifications")
@catch_api_errors
def get_staff_qualifications(
    staff_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Obtener certificaciones ILUO de un operario."""
    # SECURITY: RLS check
    builder = WhereBuilder()
    builder.add_required("id = :id", id=str(staff_id))
    builder.add_required("company_id = :co", co=user['company_id'])

    staff_row = SafeQuery(
        "SELECT id FROM box00_adn.staff WHERE {builder}",
        builder=builder
    ).fetch()

    if not staff_row:
        raise HTTPException(404, "Staff no encontrado o acceso denegado")

    qualifications = db.execute_query(
        """SELECT id, staff_id, phase_type_id, level, certified_at, expiry_date AS expires_at, notes
           FROM rrhh.iluo_qualifications
           WHERE staff_id = ? AND is_active = 1
           ORDER BY phase_type_id""",
        [str(staff_id)]
    )
    return {"items": qualifications or [], "count": len(qualifications or [])}


@router.post("/staff/{staff_id}/qualifications")
@catch_api_errors
def create_qualification(
    staff_id: UUID,
    phase_type_id: int,
    level: str,
    expires_at: Optional[str] = None,
    notes: Optional[str] = None,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(4)),
):
    """Crear certificación ILUO (L4+)."""
    if level not in ('I', 'L', 'U', 'O'):
        raise HTTPException(400, "level debe ser I, L, U u O")

    # SECURITY: RLS check
    builder = WhereBuilder()
    builder.add_required("id = :id", id=str(staff_id))
    builder.add_required("company_id = :co", co=user['company_id'])

    staff_row = SafeQuery(
        "SELECT id FROM box00_adn.staff WHERE {builder}",
        builder=builder
    ).fetch()

    if not staff_row:
        raise HTTPException(404, "Staff no encontrado")

    # Verificar que phase_type existe
    phase = db.execute_query("SELECT id FROM master.manufacturing_phase_types WHERE id = ?", [phase_type_id])
    if not phase:
        raise HTTPException(400, "phase_type_id no existe")

    # MERGE: insert or update
    db.execute_non_query(
        """
        MERGE INTO rrhh.iluo_qualifications AS tgt
        USING (SELECT ? AS staff_id, ? AS phase_type_id) AS src
        ON tgt.staff_id = src.staff_id AND tgt.phase_type_id = src.phase_type_id
        WHEN MATCHED THEN
            UPDATE SET level = ?, certified_by = ?, expiry_date = ?, notes = ?, modified_at = SYSUTCDATETIME()
        WHEN NOT MATCHED THEN
            INSERT (staff_id, phase_type_id, level, certified_by, expiry_date, notes)
            VALUES (?, ?, ?, ?, ?, ?);
        """,
        [str(staff_id), phase_type_id, level, str(user["staff_id"]), expires_at, notes,
         str(staff_id), phase_type_id, level, str(user["staff_id"]), expires_at, notes]
    )
    logger.info("ILUO qual created: staff=%s phase=%d level=%s", staff_id, phase_type_id, level)
    return {"created": True, "staff_id": str(staff_id), "phase_type_id": phase_type_id}


# ══════════════════════════════════════════════════════════════════════════════
# PILAR 2: CHR Dinámico
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/staff/{staff_id}/chr")
@catch_api_errors
def get_staff_chr(
    staff_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Obtener CHR dinámico (base + SS + amortización + bonus)."""
    # v_staff_chr no existe en STAGING — usar v_chr_dinamico
    builder = WhereBuilder()
    builder.add_required("staff_id = :id", id=str(staff_id))
    builder.add_required("company_id = :co", co=user['company_id'])

    chr_row = SafeQuery(
        """SELECT staff_id, staff_name AS full_name, company_id,
                  salario_bruto_total AS base_salary_eur,
                  ss_empresa_eur,
                  formacion_eur AS amortization_formacion_eur,
                  chr_convenio_eur_h AS chr_base_eur_hour,
                  chr_real_eur_h AS chr_dynamic_eur_hour
            FROM rrhh.v_chr_dinamico
            WHERE {builder}""",
        builder=builder
    ).fetch()

    if not chr_row:
        raise HTTPException(404, "Staff no encontrado")
    return chr_row[0] if isinstance(chr_row, list) else chr_row


# ══════════════════════════════════════════════════════════════════════════════
# PILAR 3: Onboarding Tasks
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/staff/{staff_id}/onboarding")
@catch_api_errors
def get_onboarding_status(
    staff_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Obtener estado onboarding."""
    builder = WhereBuilder()
    builder.add_required("id = :id", id=str(staff_id))
    builder.add_required("company_id = :co", co=user['company_id'])

    staff_row = SafeQuery(
        "SELECT id FROM box00_adn.staff WHERE {builder}",
        builder=builder
    ).fetch()

    if not staff_row:
        raise HTTPException(404, "Staff no encontrado")

    tasks = db.execute_query(
        """SELECT id, task_type, completed_at, verified_by, notes, created_at
           FROM rrhh.onboarding_tasks
           WHERE staff_id = ? AND is_active = 1
           ORDER BY created_at""",
        [str(staff_id)]
    )

    total = len(tasks) if tasks else 0
    completed = len([t for t in (tasks or []) if t.get('completed_at')])
    pct = int(100 * completed / total) if total > 0 else 0

    return {"staff_id": str(staff_id), "total_tasks": total, "completed_tasks": completed,
            "completion_pct": pct, "tasks": tasks or []}


@router.post("/staff/{staff_id}/onboarding/{task_type}")
@catch_api_errors
def mark_onboarding_complete(
    staff_id: UUID,
    task_type: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Marcar tarea onboarding completada (L3+)."""
    if task_type not in ('alta_ss', 'epi_asignados', 'formacion_seguridad', 'primera_maquina_asignada'):
        raise HTTPException(400, "task_type inválido")

    builder = WhereBuilder()
    builder.add_required("id = :id", id=str(staff_id))
    builder.add_required("company_id = :co", co=user['company_id'])

    staff_row = SafeQuery(
        "SELECT id FROM box00_adn.staff WHERE {builder}",
        builder=builder
    ).fetch()

    if not staff_row:
        raise HTTPException(404, "Staff no encontrado")

    db.execute_non_query(
        """UPDATE rrhh.onboarding_tasks SET completed_at = SYSUTCDATETIME(), verified_by = ?
           WHERE staff_id = ? AND task_type = ? AND is_active = 1""",
        [str(user["staff_id"]), str(staff_id), task_type]
    )
    logger.info("Onboarding task complete: staff=%s task=%s", staff_id, task_type)
    return {"updated": True, "staff_id": str(staff_id), "task_type": task_type}


# ══════════════════════════════════════════════════════════════════════════════
# Badges (Read-Only)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/staff/{staff_id}/badges")
@catch_api_errors
def get_staff_badges(
    staff_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Obtener badges ganados."""
    builder = WhereBuilder()
    builder.add_required("id = :id", id=str(staff_id))
    builder.add_required("company_id = :co", co=user['company_id'])

    staff_row = SafeQuery(
        "SELECT id FROM box00_adn.staff WHERE {builder}",
        builder=builder
    ).fetch()

    if not staff_row:
        raise HTTPException(404, "Staff no encontrado")

    # rrhh.badges no existe en STAGING — usar rrhh.staff_badges JOIN rrhh.reputation_badges
    badges = db.execute_query(
        """SELECT sb.id, rb.badge_code AS badge_type, sb.awarded_at AS earned_at,
                  rb.description
           FROM rrhh.staff_badges sb
           JOIN rrhh.reputation_badges rb ON rb.id = sb.badge_id
           WHERE sb.staff_id = ? AND sb.is_active = 1
           ORDER BY sb.awarded_at DESC""",
        [str(staff_id)]
    )
    return {"staff_id": str(staff_id), "badges": badges or []}


# ══════════════════════════════════════════════════════════════════════════════
# PILAR 4: IFC (Cognitive Fatigue Index)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/staff/{staff_id}/fatigue-index")
@catch_api_errors
def get_fatigue_index(
    staff_id: UUID,
    window_days: int = Query(7, ge=1, le=30),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Calcular IFC (0-100)."""
    from datetime import datetime, timedelta

    builder = WhereBuilder()
    builder.add_required("id = :id", id=str(staff_id))
    builder.add_required("company_id = :co", co=user['company_id'])

    staff_row = SafeQuery(
        "SELECT id FROM box00_adn.staff WHERE {builder}",
        builder=builder
    ).fetch()

    if not staff_row:
        raise HTTPException(404, "Staff no encontrado")

    start_date = datetime.utcnow() - timedelta(days=window_days)

    # Horas trabajadas — phase_time_logs usa operator_id (no staff_id) y started_at/ended_at
    hours_row = db.execute_query(
        """SELECT COALESCE(SUM(DATEDIFF(HOUR, started_at, ended_at)), 0) AS total_hours
           FROM maintenance.phase_time_logs
           WHERE operator_id = ? AND started_at >= ? AND ended_at IS NOT NULL""",
        [str(staff_id), start_date]
    )
    working_hours = hours_row[0]["total_hours"] if hours_row else 0

    # Pausas
    breaks_row = db.execute_query(
        """SELECT COUNT(*) AS break_count FROM maintenance.phase_time_logs
           WHERE operator_id = ? AND started_at >= ? AND checkout_reason IN ('fatigue', 'break')""",
        [str(staff_id), start_date]
    )
    break_count = breaks_row[0]["break_count"] if breaks_row else 0

    # Flags — quality_flags usa of_component_phase_id (no phase_time_log_id)
    flags_row = db.execute_query(
        """SELECT COUNT(*) AS flag_count FROM maintenance.quality_flags qf
           JOIN maintenance.of_component_phases ocp ON ocp.id = qf.of_component_phase_id
           JOIN maintenance.phase_time_logs ptl ON ptl.of_component_phase_id = ocp.id
           WHERE ptl.operator_id = ? AND qf.flag_type = 'worker_fatigue_warning' AND qf.created_at >= ?""",
        [str(staff_id), start_date]
    )
    fatigue_flags = flags_row[0]["flag_count"] if flags_row else 0

    # Calcular IFC
    ifc_base = min(50, (working_hours / 7) * 1.5)
    ifc_penalty = fatigue_flags * 5
    ifc_bonus = break_count * 2
    ifc_score = max(0, min(100, ifc_base + ifc_penalty - ifc_bonus))

    if ifc_score < 30:
        status = "healthy"
        rec = "Sin restricciones"
    elif ifc_score < 60:
        status = "caution"
        rec = "Monitorear"
    elif ifc_score < 80:
        status = "warning"
        rec = "Considerar descanso"
    else:
        status = "critical"
        rec = "NO asignar operaciones complejas"

    return {
        "staff_id": str(staff_id),
        "ifc_score": round(ifc_score, 1),
        "working_hours_7d": working_hours,
        "break_count_7d": break_count,
        "fatigue_flags_7d": fatigue_flags,
        "status": status,
        "recommendation": rec
    }


# ══════════════════════════════════════════════════════════════════════════════
# PILAR 6: Cross-Company Assignments
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/staff/{staff_id}/assignments")
@catch_api_errors
def get_staff_assignments(
    staff_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Obtener asignaciones cross-company."""
    builder = WhereBuilder()
    builder.add_required("id = :id", id=str(staff_id))
    builder.add_required("company_id = :co", co=user['company_id'])

    staff_row = SafeQuery(
        "SELECT id FROM box00_adn.staff WHERE {builder}",
        builder=builder
    ).fetch()

    if not staff_row:
        raise HTTPException(404, "Staff no encontrado")

    # rrhh.staff_assignments fue consolidado en box00_adn.staff_assignments (Migración 040)
    assignments = db.execute_query(
        """SELECT id, staff_id, home_company_id, working_company_id, assignment_type,
                  start_date, end_date, is_active
           FROM box00_adn.staff_assignments
           WHERE staff_id = ? AND is_active = 1
           ORDER BY start_date DESC""",
        [str(staff_id)]
    )
    return {"staff_id": str(staff_id), "assignments": assignments or []}


@router.post("/staff/{staff_id}/assignments")
@catch_api_errors
def create_staff_assignment(
    staff_id: UUID,
    home_company_id: int,
    working_company_id: int,
    assignment_type: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(4)),
):
    """Crear asignación temporal (L4+)."""
    if assignment_type not in ('permanent', 'temporary_pgo', 'training', 'emergency'):
        raise HTTPException(400, "assignment_type inválido")

    builder = WhereBuilder()
    builder.add_required("id = :id", id=str(staff_id))
    builder.add_required("company_id = :co", co=user['company_id'])

    staff_row = SafeQuery(
        "SELECT id FROM box00_adn.staff WHERE {builder}",
        builder=builder
    ).fetch()

    if not staff_row:
        raise HTTPException(404, "Staff no encontrado")

    # Validar companies
    home = db.execute_query("SELECT id FROM box00_adn.companies WHERE id = ?", [home_company_id])
    work = db.execute_query("SELECT id FROM box00_adn.companies WHERE id = ?", [working_company_id])
    if not home or not work:
        raise HTTPException(400, "company_id no existe")

    # rrhh.staff_assignments consolidado en box00_adn.staff_assignments (Migración 040)
    db.execute_non_query(
        """INSERT INTO box00_adn.staff_assignments
           (staff_id, home_company_id, working_company_id, assignment_type, start_date, approved_by)
           VALUES (?, ?, ?, ?, SYSUTCDATETIME(), ?)""",
        [str(staff_id), home_company_id, working_company_id, assignment_type, str(user["staff_id"])]
    )
    logger.info("Assignment created: staff=%s home=%d work=%d type=%s", staff_id, home_company_id, working_company_id, assignment_type)
    return {"created": True, "staff_id": str(staff_id), "assignment_type": assignment_type}
