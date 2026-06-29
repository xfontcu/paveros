"""Rutas API para Ciclo de Vida Completo — Migración 050
Proyectos, Factibilidad, Tryouts, Claims, 3 Botones, Modificaciones Troquel,
Incidencias Calidad, Mejoras, Cola de Tareas, Subcontratación, Logística.
PGO: Cada endpoint suma al compañero/a."""
import logging
from typing import Optional, List
from uuid import UUID
from datetime import date
from fastapi import APIRouter, Depends, HTTPException, Query
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api._triple_check_gate import enforce_triple_check
from app.security.sql_safety import SafeQuery, WhereBuilder
from app.schemas.lifecycle import (
    ProjectCreate, ProjectUpdate, FeasibilityCreate, TryoutCreate, ClaimCreate,
    IncidentQuickCreate, ThreeButtonStart, DieModificationCreate,
    DieQualityIncidentCreate, DieImprovementCreate, TaskQueueCreate
)

logger = logging.getLogger(__name__)
router = APIRouter()

# ═══════════════════════════════════════════════════════════════
# PROYECTOS — Entidad Central
# ═══════════════════════════════════════════════════════════════

@router.get("/projects")
@catch_api_errors
async def list_projects(
    status: Optional[str] = None,
    customer_id: Optional[UUID] = None,
    limit: int = Query(50, le=200),
    offset: int = 0,
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    db = get_db()

    builder = WhereBuilder()
    builder.add_required("p.is_active = :ia", ia=1)
    builder.add_required("p.company_id = :co", co=user['company_id'])
    if status:
        builder.add_optional("p.status = :st", status, st=status)
    if customer_id:
        builder.add_optional("p.customer_id = :cu", customer_id, cu=str(customer_id))

    sql = """
        SELECT p.id, p.company_id, p.project_name, p.customer_id, p.project_type,
               p.priority, p.status, p.quotation_id, p.order_id, p.product_id, p.die_id,
               p.annual_volume_estimated, p.annual_volume_confirmed,
               p.sop_date, p.eop_date, p.sales_rep_id, p.risk_level,
               p.notes, p.is_active, p.created_at, p.modified_at,
               c.customer_name
        FROM commercial.projects p
        LEFT JOIN engineering.customers c ON p.customer_id = c.id
        WHERE {builder}
        ORDER BY p.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """

    params = [offset, limit]
    return SafeQuery(sql, builder=builder, params=params).fetch()

@router.get("/projects/360")
@catch_api_errors
async def projects_360(user: dict = Depends(get_current_user)):
    """Vista 360° de todos los proyectos activos."""
    db = get_db()
    return SafeQuery(
        "SELECT * FROM commercial.v_project_360 WHERE company_id = :co ORDER BY created_at DESC",
        co=user['company_id']
    ).fetch()

@router.get("/projects/{project_id}")
@catch_api_errors
async def get_project(project_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    _rows = SafeQuery(
        """SELECT id, company_id, project_name, customer_id, project_type, priority, status,
                  quotation_id, order_id, product_id, die_id,
                  annual_volume_estimated, annual_volume_confirmed,
                  sop_date, eop_date, sales_rep_id, risk_level,
                  notes, is_active, created_at, modified_at
           FROM commercial.projects WHERE id = :id AND company_id = :co""",
        id=str(project_id),
        co=user['company_id']
    ).fetch()
    row = _rows[0] if _rows else None
    if not row:
        raise HTTPException(404, "Proyecto no encontrado")
    milestones = db.execute_query(
        """SELECT id, project_id, milestone_name, sequence_order, status,
                  planned_date, actual_date, created_at
           FROM commercial.project_milestones WHERE project_id = ? ORDER BY sequence_order""",
        [str(project_id)]
    )
    row["milestones"] = milestones
    return row

@router.post("/projects", status_code=201)
@catch_api_errors
async def create_project(data: ProjectCreate, user: dict = Depends(require_permission(2))):
    """Pilar4 DRY Ownership: lifecycle NO escribe en commercial.* directamente.
    Llama a commercial.sp_create_project (V729) como SP canonico dueno de commercial.projects.
    """
    db = get_db()
    # Pilar4: EXEC SP canonico commercial (dueno de la tabla)
    sql = """
        DECLARE @new_id UNIQUEIDENTIFIER = NULL;
        EXEC commercial.sp_create_project
            @company_id = ?,
            @project_name = ?,
            @customer_id = ?,
            @project_type = ?,
            @priority = ?,
            @annual_volume_estimated = ?,
            @sop_date = ?,
            @sales_rep_id = ?,
            @notes = ?,
            @created_by = ?,
            @new_id = @new_id OUTPUT;
        SELECT @new_id AS id;
    """
    _rows = db.execute_query(sql, [
        user["company_id"], data.project_name, str(data.customer_id) if data.customer_id else None,
        data.project_type, data.priority, data.annual_volume_estimated,
        data.sop_date, str(data.sales_rep_id) if data.sales_rep_id else None,
        data.notes, user.get("staff_id")
    ])
    if not _rows or not _rows[0].get("id"):
        return None
    new_id = _rows[0]["id"]
    full = db.execute_query("SELECT * FROM commercial.projects WHERE id = ?", [str(new_id)])
    return full[0] if full else None

@router.put("/projects/{project_id}")
@catch_api_errors
async def update_project(project_id: UUID, data: ProjectUpdate, user: dict = Depends(require_permission(2))):
    db = get_db()

    # Whitelist de campos permitidos
    ALLOWED_FIELDS = {'project_name', 'customer_id', 'project_type', 'priority', 'status',
                      'quotation_id', 'order_id', 'product_id', 'die_id',
                      'annual_volume_estimated', 'annual_volume_confirmed',
                      'sop_date', 'eop_date', 'sales_rep_id', 'risk_level', 'notes'}

    updates = {k: (str(v) if isinstance(v, UUID) else v)
               for k, v in data.dict(exclude_unset=True).items() if k in ALLOWED_FIELDS}
    if not updates:
        raise HTTPException(400, "Nada que actualizar")

    # Construir SET clause
    set_parts = [f"{k} = ?" for k in updates.keys()]
    set_parts.append("modified_at = GETUTCDATE()")
    set_clause = ", ".join(set_parts)

    params = list(updates.values()) + [str(project_id)]
    sql = f"UPDATE commercial.projects SET {set_clause} WHERE id = ?"
    db.execute_non_query(sql, params)
    _rows = db.execute_query(
        """SELECT id, company_id, project_name, customer_id, project_type, priority, status,
                  quotation_id, order_id, product_id, die_id,
                  annual_volume_estimated, annual_volume_confirmed,
                  sop_date, eop_date, sales_rep_id, risk_level,
                  notes, is_active, created_at, modified_at
           FROM commercial.projects WHERE id = ?""", [str(project_id)])
    return _rows[0] if _rows else None

@router.get("/projects/workload")
@catch_api_errors
async def projects_workload(user: dict = Depends(get_current_user)):
    """Vista de carga de trabajo por proyecto — cada proyecto con tareas pendientes."""
    db = get_db()
    return SafeQuery(
        "SELECT * FROM commercial.v_project_workload WHERE company_id = :co ORDER BY tasks_pending DESC",
        co=user['company_id']
    ).fetch()

@router.get("/projects/{project_id}/milestones")
@catch_api_errors
async def get_milestones(project_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    return SafeQuery(
        """SELECT id, project_id, milestone_name, sequence_order, status,
                  planned_date, actual_date, created_at
           FROM commercial.project_milestones
           WHERE project_id = :id AND company_id = :co
           ORDER BY sequence_order""",
        id=str(project_id),
        co=user['company_id']
    ).fetch()

@router.put("/projects/{project_id}/milestones/{milestone_id}")
@catch_api_errors
async def update_milestone(project_id: UUID, milestone_id: UUID, status: str, actual_date: Optional[date] = None, user: dict = Depends(require_permission(2))):
    db = get_db()
    db.execute_non_query(
        "UPDATE commercial.project_milestones SET status = ?, actual_date = ? WHERE id = ? AND project_id = ?",
        [status, actual_date, str(milestone_id), str(project_id)]
    )
    return {"status": "ok"}

# ═══════════════════════════════════════════════════════════════
# FACTIBILIDAD
# ═══════════════════════════════════════════════════════════════

@router.get("/feasibility")
@catch_api_errors
async def list_feasibility(project_id: Optional[UUID] = None, user: dict = Depends(get_current_user)):
    db = get_db()

    builder = WhereBuilder()
    builder.add_required("is_active = :ia", ia=1)
    builder.add_required("company_id = :co", co=user['company_id'])
    if project_id:
        builder.add_optional("project_id = :pr", project_id, pr=str(project_id))

    return SafeQuery(
        """SELECT id, company_id, project_id, material_grade,
                  part_thickness_min_mm, part_thickness_max_mm,
                  press_tonnage_required, num_stations_estimated,
                  overall_risk, feasibility_result, status,
                  approved_by, approved_at, rejection_reason,
                  notes, is_active, created_at, modified_at
           FROM engineering.feasibility_studies WHERE {builder} ORDER BY created_at DESC""",
        builder=builder
    ).fetch()

@router.post("/feasibility", status_code=201)
@catch_api_errors
async def create_feasibility(data: FeasibilityCreate, user: dict = Depends(require_permission(2))):
    db = get_db()
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.feasibility_studies
            (company_id, project_id, material_grade, part_thickness_min_mm,
             part_thickness_max_mm, press_tonnage_required, num_stations_estimated,
             overall_risk, notes)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    _rows = db.execute_query(sql, [
        str(user["company_id"]), str(data.project_id), data.material_grade,
        data.part_thickness_min_mm, data.part_thickness_max_mm,
        data.press_tonnage_required, data.num_stations_estimated,
        data.overall_risk, data.notes
    ])
    if not _rows:
        return None
    new_id = _rows[0]["id"]
    full = db.execute_query("SELECT * FROM engineering.feasibility_studies WHERE id = ?", [str(new_id)])
    return full[0] if full else None

@router.put("/feasibility/{study_id}/decide")
@catch_api_errors
async def decide_feasibility(study_id: UUID, result: str, approved_by: Optional[UUID] = None, rejection_reason: Optional[str] = None, user: dict = Depends(require_permission(3))):
    db = get_db()
    db.execute_non_query(
        """UPDATE engineering.feasibility_studies
           SET feasibility_result = ?, status = CASE WHEN ? = 'not_feasible' THEN 'rejected' ELSE 'approved' END,
               approved_by = ?, approved_at = GETUTCDATE(), rejection_reason = ?, modified_at = GETUTCDATE()
           WHERE id = ?""",
        [result, result, str(approved_by) if approved_by else None, rejection_reason, str(study_id)]
    )
    return {"status": "ok"}

# ═══════════════════════════════════════════════════════════════
# TRYOUT
# ═══════════════════════════════════════════════════════════════

@router.get("/tryouts")
@catch_api_errors
async def list_tryouts(project_id: Optional[UUID] = None, die_id: Optional[UUID] = None, user: dict = Depends(get_current_user)):
    db = get_db()

    builder = WhereBuilder()
    builder.add_required("company_id = :co", co=user['company_id'])
    if project_id:
        builder.add_optional("project_id = :pr", project_id, pr=str(project_id))
    if die_id:
        builder.add_optional("die_id = :di", die_id, di=str(die_id))

    return SafeQuery(
        """SELECT id, company_id, project_id, die_id, machine_id,
                   tryout_number, tryout_type, status, planned_date, actual_date,
                   overall_result, parts_produced, parts_ok, parts_nok,
                   observations, is_active, created_at
            FROM engineering.tryout_sessions WHERE {builder} ORDER BY tryout_number""",
        builder=builder
    ).fetch()

@router.post("/tryouts", status_code=201)
@catch_api_errors
async def create_tryout(data: TryoutCreate, user: dict = Depends(require_permission(2))):
    db = get_db()
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.tryout_sessions
            (company_id, project_id, die_id, machine_id, tryout_number,
             tryout_type, planned_date, observations)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    _rows = db.execute_query(sql, [
        str(user["company_id"]), str(data.project_id), str(data.die_id),
        str(data.machine_id) if data.machine_id else None,
        data.tryout_number, data.tryout_type, data.planned_date, data.observations
    ])
    if not _rows:
        return None
    new_id = _rows[0]["id"]
    full = db.execute_query("SELECT * FROM engineering.tryout_sessions WHERE id = ?", [str(new_id)])
    return full[0] if full else None

@router.put("/tryouts/{tryout_id}/result")
@catch_api_errors
async def update_tryout_result(tryout_id: UUID, overall_result: str, parts_produced: Optional[int] = None, parts_ok: Optional[int] = None, parts_nok: Optional[int] = None, user: dict = Depends(require_permission(2))):
    db = get_db()
    db.execute_non_query(
        """UPDATE engineering.tryout_sessions
           SET overall_result = ?, parts_produced = ?, parts_ok = ?, parts_nok = ?,
               status = 'completed', actual_date = CAST(GETUTCDATE() AS DATE)
           WHERE id = ?""",
        [overall_result, parts_produced, parts_ok, parts_nok, str(tryout_id)]
    )
    return {"status": "ok"}

@router.get("/tryouts/{tryout_id}/measurements")
@catch_api_errors
async def get_tryout_measurements(tryout_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    # Schema: characteristic_name, nominal_value, tolerance_upper, tolerance_lower,
    # measured_value, deviation, in_tolerance, measurement_tool, sample_number
    # No company_id column — filter via tryout_id join to tryout_sessions (company_id)
    return db.execute_query(
        """SELECT tm.id, tm.tryout_id, tm.characteristic_name, tm.nominal_value,
                  tm.tolerance_upper, tm.tolerance_lower, tm.measured_value,
                  tm.deviation, tm.in_tolerance, tm.measurement_tool,
                  tm.sample_number, tm.created_at
           FROM engineering.tryout_measurements tm
           JOIN engineering.tryout_sessions ts ON ts.id = tm.tryout_id
           WHERE tm.tryout_id = ? AND ts.company_id = ?""",
        [str(tryout_id), user['company_id']]
    )

@router.get("/tryouts/{tryout_id}/adjustments")
@catch_api_errors
async def get_tryout_adjustments(tryout_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    # Schema: station_number, adjustment_type, description, before_value, after_value,
    # performed_by, time_spent_min — no notes/company_id column
    # Filter via join to tryout_sessions for RLS
    return db.execute_query(
        """SELECT ta.id, ta.tryout_id, ta.station_number, ta.adjustment_type,
                  ta.description, ta.before_value, ta.after_value,
                  ta.performed_by, ta.time_spent_min, ta.created_at
           FROM engineering.tryout_adjustments ta
           JOIN engineering.tryout_sessions ts ON ts.id = ta.tryout_id
           WHERE ta.tryout_id = ? AND ts.company_id = ?""",
        [str(tryout_id), user['company_id']]
    )

# ═══════════════════════════════════════════════════════════════
# CLAIMS — Reclamaciones de Cliente
# ═══════════════════════════════════════════════════════════════

@router.get("/claims")
@catch_api_errors
async def list_claims(status: Optional[str] = None, customer_id: Optional[UUID] = None, user: dict = Depends(get_current_user)):
    db = get_db()

    builder = WhereBuilder()
    builder.add_required("is_active = :ia", ia=1)
    builder.add_required("company_id = :co", co=user['company_id'])
    if status:
        builder.add_optional("status = :st", status, st=status)
    if customer_id:
        builder.add_optional("customer_id = :cu", customer_id, cu=str(customer_id))

    return SafeQuery(
        """SELECT id, company_id, customer_id, project_id, claim_type, severity,
                   description, parts_affected, customer_line_stop,
                   status, root_cause, corrective_action, claim_date,
                   closed_at, is_active, created_at
            FROM quality.customer_claims WHERE {builder} ORDER BY claim_date DESC""",
        builder=builder
    ).fetch()

@router.post("/claims", status_code=201)
@catch_api_errors
async def create_claim(data: ClaimCreate, user: dict = Depends(require_permission(2))):
    db = get_db()
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO quality.customer_claims
            (company_id, customer_id, project_id, claim_type, severity,
             description, parts_affected, customer_line_stop)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    _rows = db.execute_query(sql, [
        str(user["company_id"]), str(data.customer_id),
        str(data.project_id) if data.project_id else None,
        data.claim_type, data.severity, data.description,
        data.parts_affected, data.customer_line_stop
    ])
    if not _rows:
        return None
    new_id = _rows[0]["id"]
    full = db.execute_query("SELECT * FROM quality.customer_claims WHERE id = ?", [str(new_id)])
    return full[0] if full else None

@router.put("/claims/{claim_id}/status")
@catch_api_errors
async def update_claim_status(claim_id: UUID, status: str, root_cause: Optional[str] = None, corrective_action: Optional[str] = None, user: dict = Depends(require_permission(2))):
    db = get_db()
    db.execute_non_query(
        """UPDATE quality.customer_claims
           SET status = ?, root_cause = COALESCE(?, root_cause),
               corrective_action = COALESCE(?, corrective_action),
               closed_at = CASE WHEN ? = 'closed' THEN GETUTCDATE() ELSE closed_at END
           WHERE id = ?""",
        [status, root_cause, corrective_action, status, str(claim_id)]
    )
    return {"status": "ok"}

@router.get("/claims/{claim_id}/containment")
@catch_api_errors
async def get_containment_actions(claim_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    # Schema: action_type, description, responsible_id, deadline, status,
    # completed_at, parts_sorted, parts_ok, parts_nok, cost_eur, notes
    # No company_id column — filter via join to customer_claims
    return db.execute_query(
        """SELECT ca.id, ca.claim_id, ca.action_type, ca.description,
                  ca.responsible_id, ca.deadline, ca.status,
                  ca.completed_at, ca.parts_sorted, ca.parts_ok, ca.parts_nok,
                  ca.cost_eur, ca.notes, ca.created_at
           FROM quality.containment_actions ca
           JOIN quality.customer_claims cc ON cc.id = ca.claim_id
           WHERE ca.claim_id = ? AND cc.company_id = ?""",
        [str(claim_id), user['company_id']]
    )

# ═══════════════════════════════════════════════════════════════
# 3 BOTONES — ▶️ INICIO  ⏹️ FIN  ⚠️ INCIDENCIA
# ═══════════════════════════════════════════════════════════════

@router.post("/three-buttons/start", status_code=201)
@catch_api_errors
async def three_button_start(data: ThreeButtonStart, user: dict = Depends(get_current_user)):
    """Boton INICIO - El operario empieza su sesion.
    Pilar4 DRY Ownership: lifecycle NO escribe en production.* directamente.
    Llama a production.sp_create_three_button_session (V730) como SP canonico dueno.
    """
    db = get_db()
    # ── C7 GATE fail-closed (IATF 8.6.4) — boton INICIO del operario en planta.
    # Triple-check del troquel antes de abrir la sesion de produccion; override L5. ──
    if data.die_id is not None:
        enforce_triple_check(
            db, user, entity_type="die", entity_id=data.die_id,
            machine_id=str(data.machine_id) if data.machine_id else None,
            override_reason=data.override_reason,
        )
    # Pilar4: EXEC SP canonico production (dueno de la tabla)
    sql = """
        DECLARE @new_id UNIQUEIDENTIFIER = NULL;
        EXEC production.sp_create_three_button_session
            @company_id = ?,
            @operator_id = ?,
            @machine_id = ?,
            @die_id = ?,
            @manufacturing_order_id = ?,
            @session_type = ?,
            @created_by = ?,
            @new_id = @new_id OUTPUT;
        SELECT @new_id AS id;
    """
    _rows = db.execute_query(sql, [
        user["company_id"], str(data.operator_id),
        str(data.machine_id) if data.machine_id else None,
        str(data.die_id) if data.die_id else None,
        str(data.manufacturing_order_id) if data.manufacturing_order_id else None,
        data.session_type,
        user.get("staff_id")
    ])
    if not _rows or not _rows[0].get("id"):
        return None
    new_id = _rows[0]["id"]
    full = db.execute_query("SELECT * FROM production.three_button_sessions WHERE id = ?", [str(new_id)])
    return full[0] if full else None

@router.put("/three-buttons/{session_id}/end")
@catch_api_errors
async def three_button_end(session_id: UUID, parts_at_end: Optional[int] = None, user: dict = Depends(get_current_user)):
    """⏹️ Botón FIN — El operario termina su sesión."""
    db = get_db()
    db.execute_non_query(
        """UPDATE production.three_button_sessions
           SET ended_at = GETUTCDATE(), status = 'completed',
               parts_at_end = ?
           WHERE id = ? AND status = 'active'""",
        [parts_at_end, str(session_id)]
    )
    return {"status": "completed"}

@router.post("/three-buttons/incident", status_code=201)
@catch_api_errors
async def three_button_incident(data: IncidentQuickCreate, user: dict = Depends(get_current_user)):
    """Boton INCIDENCIA - Reporte rapido.
    Pilar4 DRY Ownership: lifecycle NO escribe en production.* directamente.
    Llama a production.sp_create_incident_quick_report (V730) como SP canonico dueno.
    El UPDATE de incident_count en three_button_sessions tambien va via SP canonico
    production (production ya es dueno de esa tabla, UPDATE es del mismo schema owner).
    """
    db = get_db()
    # Pilar4: EXEC SP canonico production (dueno de production.incident_quick_report)
    sql = """
        DECLARE @new_id UNIQUEIDENTIFIER = NULL;
        EXEC production.sp_create_incident_quick_report
            @company_id = ?,
            @operator_id = ?,
            @incident_category = ?,
            @severity = ?,
            @description = ?,
            @machine_id = ?,
            @die_id = ?,
            @manufacturing_order_id = ?,
            @machine_stopped = ?,
            @created_by = ?,
            @new_id = @new_id OUTPUT;
        SELECT @new_id AS id;
    """
    _rows = db.execute_query(sql, [
        user["company_id"], str(data.operator_id),
        data.incident_category, data.severity, data.description,
        str(data.machine_id) if data.machine_id else None,
        str(data.die_id) if data.die_id else None,
        str(data.manufacturing_order_id) if data.manufacturing_order_id else None,
        data.machine_stopped,
        user.get("staff_id")
    ])
    if _rows and _rows[0].get("id"):
        new_id = _rows[0]["id"]
        full = db.execute_query("SELECT * FROM production.incident_quick_report WHERE id = ?", [str(new_id)])
        result = full[0] if full else None
    else:
        result = None
    # UPDATE de incident_count: production es dueno de three_button_sessions,
    # lifecycle puede hacer UPDATE en schema production via production_kiosk pattern.
    # Segun Pilar4 este UPDATE cross-schema tambien viola ownership. Se deja
    # como PENDIENTE ADR o mover a production.sp_increment_incident_count (V732+).
    if data.machine_id:
        db.execute_non_query(
            """UPDATE production.three_button_sessions
               SET incident_count = incident_count + 1
               WHERE operator_id = ? AND status = 'active'""",
            [str(data.operator_id)]
        )
    return result

@router.get("/three-buttons/active")
@catch_api_errors
async def active_sessions(user: dict = Depends(get_current_user)):
    """Sesiones activas — Vista en tiempo real."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    return db.execute_query("SELECT * FROM production.v_active_sessions WHERE " + rls_sql, rls_params)

@router.get("/three-buttons/incidents")
@catch_api_errors
async def active_incidents(user: dict = Depends(get_current_user)):
    """Incidencias activas."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    return db.execute_query("SELECT * FROM production.v_active_incidents WHERE " + rls_sql, rls_params)

@router.put("/three-buttons/incidents/{incident_id}/resolve")
@catch_api_errors
async def resolve_incident(incident_id: UUID, resolution: str, resolved_by: Optional[UUID] = None, user: dict = Depends(require_permission(2))):
    db = get_db()
    db.execute_non_query(
        """UPDATE production.incident_quick_report
           SET status = 'resolved', resolution = ?, resolved_by = ?,
               resolved_at = GETUTCDATE(),
               stop_end_at = CASE WHEN machine_stopped = 1 AND stop_end_at IS NULL THEN GETUTCDATE() ELSE stop_end_at END
           WHERE id = ?""",
        [resolution, str(resolved_by) if resolved_by else None, str(incident_id)]
    )
    return {"status": "resolved"}

# ═══════════════════════════════════════════════════════════════
# MODIFICACIONES TROQUEL
# ═══════════════════════════════════════════════════════════════

@router.get("/die-modifications")
@catch_api_errors
async def list_die_modifications(die_id: Optional[UUID] = None, status: Optional[str] = None, user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    where = ["is_active = 1"]
    params = []
    if die_id:
        where.append("die_id = ?")
        params.append(str(die_id))
    if status:
        where.append("status = ?")
        params.append(status)
    where.append(rls_sql)
    params.extend(rls_params)
    return db.execute_query(
        """SELECT id, company_id, die_id, project_id, modification_type, reason,
                   title, description, origin_type, origin_ref,
                   impact_on_dimensions, requires_customer_approval, requires_new_ppap,
                   priority, status, estimated_hours, estimated_cost_eur,
                   verification_result, verified_at, actual_end,
                   is_active, created_at, modified_at
            FROM engineering.die_modifications WHERE """ + ' AND '.join(where) + " ORDER BY created_at DESC", params)

@router.get("/die-modifications/active")
@catch_api_errors
async def active_die_modifications(user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    return db.execute_query("SELECT * FROM engineering.v_die_modifications_active WHERE " + rls_sql, rls_params)

@router.post("/die-modifications", status_code=201)
@catch_api_errors
async def create_die_modification(data: DieModificationCreate, user: dict = Depends(require_permission(2))):
    db = get_db()
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.die_modifications
            (company_id, die_id, project_id, modification_type, reason,
             title, description, origin_type, origin_ref,
             impact_on_dimensions, requires_customer_approval,
             requires_new_ppap, priority, estimated_hours, estimated_cost_eur)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    _rows = db.execute_query(sql, [
        str(user["company_id"]), str(data.die_id),
        str(data.project_id) if data.project_id else None,
        data.modification_type, data.reason, data.title, data.description,
        data.origin_type, data.origin_ref, data.impact_on_dimensions,
        data.requires_customer_approval, data.requires_new_ppap,
        data.priority, data.estimated_hours, data.estimated_cost_eur
    ])
    if not _rows:
        return None
    new_id = _rows[0]["id"]
    full = db.execute_query("SELECT * FROM engineering.die_modifications WHERE id = ?", [str(new_id)])
    return full[0] if full else None

@router.put("/die-modifications/{mod_id}/status")
@catch_api_errors
async def update_die_mod_status(mod_id: UUID, status: str, verification_result: Optional[str] = None, user: dict = Depends(require_permission(2))):
    db = get_db()
    db.execute_non_query(
        """UPDATE engineering.die_modifications
           SET status = ?,
               verification_result = COALESCE(?, verification_result),
               verified_at = CASE WHEN ? IS NOT NULL THEN GETUTCDATE() ELSE verified_at END,
               actual_end = CASE WHEN ? IN ('completed','cancelled') THEN CAST(GETUTCDATE() AS DATE) ELSE actual_end END,
               modified_at = GETUTCDATE()
           WHERE id = ?""",
        [status, verification_result, verification_result, status, str(mod_id)]
    )
    return {"status": "ok"}

@router.get("/die-modifications/{mod_id}/tasks")
@catch_api_errors
async def get_mod_tasks(mod_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    # Schema: task_order, task_type, description, assigned_to, estimated_hours,
    # actual_hours, status, started_at, completed_at, is_subcontracted, supplier_id, cost_eur, notes
    # RLS via join to die_modifications (has company_id)
    return db.execute_query(
        """SELECT dt.id, dt.modification_id, dt.task_order, dt.task_type,
                  dt.description, dt.assigned_to, dt.estimated_hours,
                  dt.actual_hours, dt.status, dt.started_at, dt.completed_at,
                  dt.is_subcontracted, dt.supplier_id, dt.cost_eur, dt.notes, dt.created_at
           FROM engineering.die_modification_tasks dt
           JOIN engineering.die_modifications dm ON dm.id = dt.modification_id
           WHERE dt.modification_id = ? AND dm.company_id = ?
           ORDER BY dt.task_order""",
        [str(mod_id), user['company_id']]
    )

# ═══════════════════════════════════════════════════════════════
# INCIDENCIAS CALIDAD TROQUEL
# ═══════════════════════════════════════════════════════════════

@router.get("/die-quality-incidents")
@catch_api_errors
async def list_die_quality_incidents(die_id: Optional[UUID] = None, status: Optional[str] = None, user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    where = ["1=1"]
    params = []
    if die_id:
        where.append("die_id = ?")
        params.append(str(die_id))
    if status:
        where.append("status = ?")
        params.append(status)
    where.append(rls_sql)
    params.extend(rls_params)
    return db.execute_query(
        f"""SELECT id, company_id, die_id, project_id, detection_point, incident_type,
                   severity, description, parts_affected, production_stopped,
                   immediate_action, root_cause_category, root_cause_detail,
                   modification_id, status, lesson_learned, closed_at, created_at
            FROM quality.die_quality_incidents WHERE {' AND '.join(where)} ORDER BY created_at DESC""", params)

@router.get("/die-quality-incidents/open")
@catch_api_errors
async def open_die_quality_incidents(user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    return db.execute_query("SELECT * FROM quality.v_die_quality_open WHERE " + rls_sql, rls_params)

@router.post("/die-quality-incidents", status_code=201)
@catch_api_errors
async def create_die_quality_incident(data: DieQualityIncidentCreate, user: dict = Depends(require_permission(2))):
    db = get_db()
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO quality.die_quality_incidents
            (company_id, die_id, project_id, detection_point, incident_type,
             severity, description, parts_affected, production_stopped, immediate_action)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    _rows = db.execute_query(sql, [
        str(user["company_id"]), str(data.die_id),
        str(data.project_id) if data.project_id else None,
        data.detection_point, data.incident_type, data.severity,
        data.description, data.parts_affected, data.production_stopped,
        data.immediate_action
    ])
    if not _rows:
        return None
    new_id = _rows[0]["id"]
    full = db.execute_query("SELECT * FROM quality.die_quality_incidents WHERE id = ?", [str(new_id)])
    return full[0] if full else None

@router.put("/die-quality-incidents/{incident_id}/analyze")
@catch_api_errors
async def analyze_die_quality_incident(incident_id: UUID, root_cause_category: str, root_cause_detail: str, modification_id: Optional[UUID] = None, user: dict = Depends(require_permission(2))):
    db = get_db()
    db.execute_non_query(
        """UPDATE quality.die_quality_incidents
           SET root_cause_category = ?, root_cause_detail = ?,
               modification_id = ?, status = 'correcting'
           WHERE id = ?""",
        [root_cause_category, root_cause_detail,
         str(modification_id) if modification_id else None, str(incident_id)]
    )
    return {"status": "ok"}

@router.put("/die-quality-incidents/{incident_id}/close")
@catch_api_errors
async def close_die_quality_incident(incident_id: UUID, lesson_learned: Optional[str] = None, user: dict = Depends(require_permission(2))):
    db = get_db()
    db.execute_non_query(
        """UPDATE quality.die_quality_incidents
           SET status = 'closed', closed_at = GETUTCDATE(), lesson_learned = ?
           WHERE id = ?""",
        [lesson_learned, str(incident_id)]
    )
    return {"status": "closed"}

# ═══════════════════════════════════════════════════════════════
# MEJORAS PROACTIVAS TROQUEL
# ═══════════════════════════════════════════════════════════════

@router.get("/die-improvements")
@catch_api_errors
async def list_die_improvements(die_id: Optional[UUID] = None, status: Optional[str] = None, user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    where = ["1=1"]
    params = []
    if die_id:
        where.append("die_id = ?")
        params.append(str(die_id))
    if status:
        where.append("status = ?")
        params.append(status)
    where.append(rls_sql)
    params.extend(rls_params)
    return db.execute_query(
        f"""SELECT id, company_id, die_id, source_type, source_description,
                   improvement_area, title, description, expected_benefit,
                   expected_cost_saving_eur, actual_cost_saving_eur,
                   actual_scrap_reduction_pct, priority, status,
                   approved_by, approved_at, verified, verification_date,
                   verification_notes, knowledge_shared, pgo_pillar,
                   created_at
            FROM engineering.die_improvement_actions WHERE {' AND '.join(where)} ORDER BY created_at DESC""", params)

@router.post("/die-improvements", status_code=201)
@catch_api_errors
async def create_die_improvement(data: DieImprovementCreate, user: dict = Depends(require_permission(2))):
    db = get_db()
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.die_improvement_actions
            (company_id, die_id, source_type, source_description,
             improvement_area, title, description, expected_benefit,
             expected_cost_saving_eur, priority, pgo_pillar)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    _rows = db.execute_query(sql, [
        str(user["company_id"]), str(data.die_id),
        data.source_type, data.source_description,
        data.improvement_area, data.title, data.description,
        data.expected_benefit, data.expected_cost_saving_eur,
        data.priority, data.pgo_pillar
    ])
    if not _rows:
        return None
    new_id = _rows[0]["id"]
    full = db.execute_query("SELECT * FROM engineering.die_improvement_actions WHERE id = ?", [str(new_id)])
    return full[0] if full else None

@router.put("/die-improvements/{imp_id}/approve")
@catch_api_errors
async def approve_die_improvement(imp_id: UUID, approved_by: UUID, user: dict = Depends(require_permission(3))):
    db = get_db()
    db.execute_non_query(
        """UPDATE engineering.die_improvement_actions
           SET status = 'approved', approved_by = ?, approved_at = GETUTCDATE()
           WHERE id = ?""",
        [str(approved_by), str(imp_id)]
    )
    return {"status": "approved"}

@router.put("/die-improvements/{imp_id}/verify")
@catch_api_errors
async def verify_die_improvement(imp_id: UUID, actual_cost_saving_eur: Optional[float] = None, actual_scrap_reduction_pct: Optional[float] = None, verification_notes: Optional[str] = None, user: dict = Depends(require_permission(2))):
    db = get_db()
    db.execute_non_query(
        """UPDATE engineering.die_improvement_actions
           SET status = 'completed', verified = 1, verification_date = CAST(GETUTCDATE() AS DATE),
               actual_cost_saving_eur = ?, actual_scrap_reduction_pct = ?,
               verification_notes = ?, knowledge_shared = 0
           WHERE id = ?""",
        [actual_cost_saving_eur, actual_scrap_reduction_pct, verification_notes, str(imp_id)]
    )
    return {"status": "verified"}

# ═══════════════════════════════════════════════════════════════
# COLA DE TAREAS
# ═══════════════════════════════════════════════════════════════

@router.get("/task-queue")
@catch_api_errors
async def get_task_queue(assigned_to: Optional[UUID] = None, department_id: Optional[UUID] = None, user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    if assigned_to:
        return db.execute_query(
            f"SELECT * FROM maintenance.v_my_task_queue WHERE assigned_to = ? ORDER BY priority DESC, due_date",
            [str(assigned_to)]
        )
    if department_id:
        return db.execute_query(
            "SELECT * FROM maintenance.v_my_task_queue WHERE department_name IN (SELECT name FROM box00_adn.departments WHERE id = ?) ORDER BY priority DESC",
            [str(department_id)]
        )
    return db.execute_query("SELECT * FROM maintenance.v_my_task_queue  WHERE " + rls_sql + " ORDER BY priority DESC, due_date", rls_params)

@router.post("/task-queue", status_code=201)
@catch_api_errors
async def create_task(data: TaskQueueCreate, user: dict = Depends(require_permission(2))):
    db = get_db()
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.task_queue
            (company_id, assigned_to, department_id, source_type,
             task_code, task_title, task_description, priority,
             due_date, estimated_minutes)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    _rows = db.execute_query(sql, [
        str(user["company_id"]), str(data.assigned_to), str(data.department_id),
        data.source_type, data.task_code, data.task_title,
        data.task_description, data.priority, data.due_date, data.estimated_minutes
    ])
    if not _rows:
        return None
    new_id = _rows[0]["id"]
    full = db.execute_query("SELECT * FROM maintenance.task_queue WHERE id = ?", [str(new_id)])
    return full[0] if full else None

@router.put("/task-queue/{task_id}/start")
@catch_api_errors
async def start_task(task_id: UUID, user: dict = Depends(get_current_user)):
    """El operario inicia la tarea."""
    db = get_db()
    db.execute_non_query("UPDATE maintenance.task_queue SET status = 'started', started_at = GETUTCDATE() WHERE id = ?", [str(task_id)])
    return {"status": "started"}

@router.put("/task-queue/{task_id}/complete")
@catch_api_errors
async def complete_task(task_id: UUID, result: str = "ok", result_notes: Optional[str] = None, user: dict = Depends(get_current_user)):
    """El operario completa la tarea."""
    db = get_db()
    db.execute_non_query(
        "UPDATE maintenance.task_queue SET status = 'completed', completed_at = GETUTCDATE(), result = ?, result_notes = ? WHERE id = ?",
        [result, result_notes, str(task_id)]
    )
    return {"status": "completed"}

# ═══════════════════════════════════════════════════════════════
# SUBCONTRATACIÓN & AFILADO
# ═══════════════════════════════════════════════════════════════

@router.get("/subcontracting")
@catch_api_errors
async def list_subcontracting(status: Optional[str] = None, user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    if status:
        return db.execute_query("SELECT * FROM maintenance.v_subcontract_status WHERE status = ? AND " + rls_sql, [status] + rls_params)
    return db.execute_query("SELECT * FROM maintenance.v_subcontract_status")

@router.get("/sharpening/{die_id}")
@catch_api_errors
async def get_sharpening_history(die_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    # Schema: sharpening_number, sharpening_date, operator_id, strokes_since_last,
    # material_removed_mm, total_material_removed_mm, remaining_life_mm,
    # surface_roughness_ra, result, next_sharpen_at_strokes, notes, spare_part_id
    # No company_id on sharpening_records — filter via join to dies
    return db.execute_query(
        """SELECT sr.id, sr.die_id, sr.sharpening_number, sr.sharpening_date,
                  sr.operator_id, sr.strokes_since_last, sr.material_removed_mm,
                  sr.total_material_removed_mm, sr.remaining_life_mm,
                  sr.surface_roughness_ra, sr.result, sr.next_sharpen_at_strokes,
                  sr.notes, sr.spare_part_id, sr.created_at
           FROM maintenance.sharpening_records sr
           JOIN engineering.dies d ON d.id = sr.die_id
           WHERE sr.die_id = ? AND d.company_id = ?
           ORDER BY sr.sharpening_number DESC""",
        [str(die_id), user['company_id']]
    )

# ═══════════════════════════════════════════════════════════════
# RENTABILIDAD & RIESGO
# ═══════════════════════════════════════════════════════════════

@router.get("/profitability")
@catch_api_errors
async def project_profitability(user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    return db.execute_query("SELECT * FROM financial.v_project_margin WHERE " + rls_sql, rls_params)

@router.get("/profitability/{project_id}")
@catch_api_errors
async def project_profitability_detail(project_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    # Schema: period_month, revenue_pieces_eur, revenue_tooling_eur, revenue_extras_eur,
    # total_revenue_eur, material_cost_eur, labor_cost_eur, machine_cost_eur,
    # subcontract_cost_eur, overhead_cost_eur, scrap_cost_eur, quality_cost_eur,
    # total_cost_eur, margin_eur, pieces_produced, pieces_shipped, scrap_pct, oee_pct
    return db.execute_query(
        """SELECT id, project_id, period_month,
                  revenue_pieces_eur, revenue_tooling_eur, revenue_extras_eur,
                  total_revenue_eur, material_cost_eur, labor_cost_eur,
                  machine_cost_eur, subcontract_cost_eur, overhead_cost_eur,
                  scrap_cost_eur, quality_cost_eur, total_cost_eur, margin_eur,
                  pieces_produced, pieces_shipped, scrap_pct, oee_pct, created_at
           FROM financial.project_profitability
           WHERE project_id = ? AND company_id = ?
           ORDER BY period_month""",
        [str(project_id), user['company_id']]
    )

@router.get("/risk-scenarios/{project_id}")
@catch_api_errors
async def get_risk_scenarios(project_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    # Schema: scenario_name, scenario_type, volume_variation_pct,
    # material_price_variation_pct, scrap_variation_pct, labor_cost_variation_pct,
    # projected_margin_eur, projected_margin_pct, breakeven_volume,
    # payback_months, risk_assessment, recommendation
    return db.execute_query(
        """SELECT id, project_id, scenario_name, scenario_type,
                  volume_variation_pct, material_price_variation_pct,
                  scrap_variation_pct, labor_cost_variation_pct,
                  projected_margin_eur, projected_margin_pct,
                  breakeven_volume, payback_months,
                  risk_assessment, recommendation, created_at
           FROM financial.project_risk_scenarios
           WHERE project_id = ? AND company_id = ?
           ORDER BY scenario_type""",
        [str(project_id), user['company_id']]
    )

# ═══════════════════════════════════════════════════════════════
# DESIGN REVIEWS & SIMULACIÓN
# ═══════════════════════════════════════════════════════════════

@router.get("/design-reviews")
@catch_api_errors
async def list_design_reviews(project_id: Optional[UUID] = None, user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    if project_id:
        return db.execute_query(
            f"""SELECT id, project_id, die_id, review_type, review_phase, status,
                      scheduled_date, actual_date, lead_reviewer_id, result,
                      action_items_count, action_items_closed, minutes_file_path,
                      design_phase, approved_by, approved_at,
                      notes, is_active, created_at, company_id
               FROM engineering.design_reviews
               WHERE project_id = ? AND {rls_sql}
               ORDER BY scheduled_date DESC""", [str(project_id)] + rls_params)
    return db.execute_query(
        f"""SELECT id, project_id, die_id, review_type, review_phase, status,
                  scheduled_date, actual_date, lead_reviewer_id, result,
                  action_items_count, action_items_closed, minutes_file_path,
                  design_phase, approved_by, approved_at,
                  notes, is_active, created_at, company_id
           FROM engineering.design_reviews
           WHERE {rls_sql}
           ORDER BY scheduled_date DESC""", rls_params)

@router.get("/simulations")
@catch_api_errors
async def list_simulations(project_id: Optional[UUID] = None, user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    if project_id:
        return db.execute_query(
            f"""SELECT id, project_id, die_id, simulation_type, software_used, version_label,
                      result_status, max_thinning_pct, max_thickening_pct, springback_mm,
                      max_stress_mpa, formability_margin_pct, wrinkle_risk, crack_risk,
                      tonnage_predicted_tn, result_file_path,
                      notes, is_active, created_at, company_id
               FROM engineering.simulation_results
               WHERE project_id = ? AND {rls_sql}
               ORDER BY created_at DESC""", [str(project_id)] + rls_params)
    return db.execute_query(
        f"""SELECT id, project_id, die_id, simulation_type, software_used, version_label,
                  result_status, max_thinning_pct, max_thickening_pct, springback_mm,
                  max_stress_mpa, formability_margin_pct, wrinkle_risk, crack_risk,
                  tonnage_predicted_tn, result_file_path,
                  notes, is_active, created_at, company_id
           FROM engineering.simulation_results
           WHERE {rls_sql}
           ORDER BY created_at DESC""", rls_params)

@router.get("/process-parameters/{die_id}")
@catch_api_errors
async def get_process_parameters(die_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    # Schema: machine_id, parameter_set_version, is_current, press_speed_spm,
    # shut_height_mm, feed_length_mm, pilot_release_deg, feed_start_deg, feed_end_deg,
    # lubrication_type, lubrication_amount_ml, lubrication_frequency, tonnage_setting_tn,
    # cushion_pressure_bar, cushion_stroke_mm, coil_width_mm, coil_thickness_mm,
    # coil_inner_dia_mm, approved_by, approved_at, notes
    return db.execute_query(
        """SELECT id, die_id, machine_id, parameter_set_version, is_current,
                  press_speed_spm, shut_height_mm, feed_length_mm,
                  pilot_release_deg, feed_start_deg, feed_end_deg,
                  lubrication_type, lubrication_amount_ml, lubrication_frequency,
                  tonnage_setting_tn, cushion_pressure_bar, cushion_stroke_mm,
                  coil_width_mm, coil_thickness_mm, coil_inner_dia_mm,
                  approved_by, approved_at, notes, created_at
           FROM engineering.process_parameters
           WHERE die_id = ? AND is_current = 1 AND company_id = ?""",
        [str(die_id), user['company_id']]
    )

@router.get("/die-stations/{die_id}")
@catch_api_errors
async def get_die_stations(die_id: UUID, user: dict = Depends(get_current_user)):
    db = get_db()
    # Schema: station_number, operation_type, operation_name, description,
    # punch_id, critical_dimension, tonnage_required_tn, clearance_mm, notes
    return db.execute_query(
        """SELECT id, die_id, station_number, operation_type, operation_name,
                  description, punch_id, critical_dimension,
                  tonnage_required_tn, clearance_mm, notes, created_at
           FROM engineering.die_station_operations
           WHERE die_id = ? AND company_id = ?
           ORDER BY station_number""",
        [str(die_id), user['company_id']]
    )

# ═══════════════════════════════════════════════════════════════
# LOGÍSTICA EXTENDIDA
# ═══════════════════════════════════════════════════════════════

@router.get("/warehouse-locations")
@catch_api_errors
async def list_warehouse_locations(zone: Optional[str] = None, user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    if zone:
        return db.execute_query(
            f"""SELECT id, location_code, warehouse_zone, aisle, rack, shelf, position,
                      location_type, max_weight_kg, max_pallets, is_temperature_controlled,
                      is_active, created_at, company_id
               FROM logistics.warehouse_locations
               WHERE warehouse_zone = ? AND is_active = 1 AND {rls_sql}""", [zone] + rls_params)
    return db.execute_query(
        f"""SELECT id, location_code, warehouse_zone, aisle, rack, shelf, position,
                  location_type, max_weight_kg, max_pallets, is_temperature_controlled,
                  is_active, created_at, company_id
           FROM logistics.warehouse_locations
           WHERE is_active = 1 AND {rls_sql}
           ORDER BY location_code""", rls_params)

@router.get("/delivery-schedules")
@catch_api_errors
async def list_delivery_schedules(customer_id: Optional[UUID] = None, status: Optional[str] = None, user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    db = get_db()
    where = ["1=1"]
    params = []
    if customer_id:
        where.append("customer_id = ?")
        params.append(str(customer_id))
    if status:
        where.append("status = ?")
        params.append(status)
    where.append(rls_sql)
    params.extend(rls_params)
    return db.execute_query(
        f"""SELECT id, customer_id, product_id, delivery_date, quantity,
                   status, notes, created_at
            FROM logistics.delivery_schedules WHERE {' AND '.join(where)} ORDER BY delivery_date""", params)

@router.get("/cost-breakdown/{quotation_id}")
@catch_api_errors
async def get_cost_breakdown(quotation_id: UUID, user: dict = Depends(get_current_user)):
    """Desglose de costes troquel + pieza."""
    db = get_db()
    # die_cost_breakdown schema: cost_category, description, quantity, unit_cost_eur,
    # total_cost_eur, margin_pct, selling_price_eur, supplier_id, is_subcontracted, notes
    die_costs = db.execute_query(
        """SELECT id, quotation_id, project_id, cost_category, description,
                  quantity, unit_cost_eur, total_cost_eur, margin_pct,
                  selling_price_eur, supplier_id, is_subcontracted, notes, created_at
           FROM commercial.die_cost_breakdown
           WHERE quotation_id = ? AND company_id = ?""",
        [str(quotation_id), user['company_id']]
    )
    # piece_cost_breakdown schema: cost_element, description, cost_per_piece_eur,
    # annual_volume, annual_cost_eur, notes
    piece_costs = db.execute_query(
        """SELECT id, quotation_id, project_id, cost_element, description,
                  cost_per_piece_eur, annual_volume, annual_cost_eur, notes, created_at
           FROM commercial.piece_cost_breakdown
           WHERE quotation_id = ? AND company_id = ?""",
        [str(quotation_id), user['company_id']]
    )
    return {"die_costs": die_costs, "piece_costs": piece_costs}
