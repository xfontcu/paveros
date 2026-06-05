"""Rutas API para Reuniones, Actas, Acciones y Decisiones - PaverBD v27
Gestión completa del ciclo: convocatoria → grabación → acta IA → aprobación → acciones.
Las acciones con requires_staff_time generan OT automáticamente."""
import hashlib
import logging
import os
import uuid as uuid_mod
from typing import Optional
from uuid import UUID
from pydantic import BaseModel, Field
from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File, Form
from app.database import Database, get_db
from app.config import settings
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.pagination import PaginationParams, get_pagination, paginated_response
from app.api.error_handler_fixed import catch_api_errors
from app.schemas.meetings import (
    MeetingCreate, MeetingUpdate, AttendeeCreate, ActionCreate, ActionUpdate,
    ActionCompleteRequest, DecisionCreate, MeetingLinkCreate
)

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Constantes de validación ──────────────────────────────────────────────
_VALID_MEETING_TYPES = {
    "diseno", "fabricacion", "mantenimiento", "comercial",
    "homologacion", "calidad", "produccion", "revision", "general",
    "direccion", "seguridad", "mejora_continua",
}
_VALID_ACTA_STATUSES = {
    "sin_acta", "borrador_ia", "borrador_manual", "en_revision", "aprobada",
}
_VALID_ATTENDEE_ROLES = {"convocante", "asistente", "invitado_externo", "secretario"}
_VALID_ACTION_STATUSES = {"pendiente", "en_curso", "completada", "vencida", "cancelada"}
_VALID_ACTION_TRANSITIONS = {
    "pendiente":  {"en_curso", "cancelada"},
    "en_curso":   {"completada", "cancelada"},
    "vencida":    {"en_curso", "completada", "cancelada"},
    # completada y cancelada son terminales
}
_VALID_ENTITY_TYPES = {
    "troquel", "componente", "pieza", "cliente", "of", "ot",
    "proyecto", "proveedor", "maquina", "fase", "otro",
}
_VALID_RECORDING_TYPES = {"audio", "video", "teams"}
_VALID_DECISION_DOMAINS = {
    "diseno", "fabricacion", "mecanizado", "mantenimiento",
    "comercial", "calidad", "produccion", "logistica", "general",
}

# Almacenamiento de grabaciones — Fuera de la BD, en disco dedicado
_MEETINGS_STORAGE_DIR = os.environ.get(
    "MEETINGS_STORAGE_DIR",
    r"F:\PaverOS\Reunions"
)
_MAX_RECORDING_SIZE = 10 * 1024 * 1024 * 1024  # 10 GB (video 1080p ~65 min)

# Campos permitidos en UPDATE de reunión
_MEETING_UPDATE_FIELDS = {
    "title", "meeting_type", "meeting_date", "location",
    "duration_minutes", "acta_text", "transcript_text",
}

# Campos permitidos en UPDATE de acción
_ACTION_UPDATE_FIELDS = {
    "description", "detailed_notes", "assigned_to", "deadline",
    "milestone_date", "milestone_description", "milestone_completed",
    "escalate_to", "priority", "estimated_hours", "work_location",
}

# ── Helpers ───────────────────────────────────────────────────────────────

@catch_api_errors
def _get_meeting_or_404(db: Database, meeting_id: UUID) -> dict:
    """Obtiene reunión activa o lanza 404."""
    result = db.execute_query(
        "SELECT id, company_id, acta_status FROM knowledge.meetings WHERE id = ? AND is_active = 1",
        [str(meeting_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Reunión no encontrada")
    return result[0]

@catch_api_errors
def _get_action_or_404(db: Database, action_id: UUID) -> dict:
    """Obtiene acción activa o lanza 404."""
    result = db.execute_query(
        """SELECT id, meeting_id, status, assigned_to, generated_wo_id
           FROM knowledge.meeting_actions WHERE id = ? AND is_active = 1""",
        [str(action_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Acción no encontrada")
    return result[0]

@catch_api_errors
def _validate_action_transition(current_status: str, target_status: str):
    """Valida que la transición de estado de acción es permitida."""
    allowed = _VALID_ACTION_TRANSITIONS.get(current_status, set())
    if target_status not in allowed:
        raise HTTPException(
            status_code=400,
            detail=f"Transición no permitida: {current_status} → {target_status}. "
                   f"Válidas: {', '.join(sorted(allowed)) if allowed else 'ninguna (estado terminal)'}",
        )

# ── Endpoints: Reuniones CRUD ────────────────────────────────────────────

@router.get("/")
@catch_api_errors
def list_meetings(
    meeting_type: Optional[str] = None,
    acta_status: Optional[str] = None,
    date_from: Optional[str] = Query(None, description="Fecha desde (YYYY-MM-DD)"),
    date_to: Optional[str] = Query(None, description="Fecha hasta (YYYY-MM-DD)"),
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar reuniones con filtros y paginacion (RLS por company_id)."""
    conditions = ["m.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # RLS

    if meeting_type:
        if meeting_type not in _VALID_MEETING_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo de reunion no valido: {meeting_type}")
        conditions.append("m.meeting_type = ?")
        params.append(meeting_type)
    if acta_status:
        if acta_status not in _VALID_ACTA_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado de acta no valido: {acta_status}")
        conditions.append("m.acta_status = ?")
        params.append(acta_status)
    if date_from:
        conditions.append("m.meeting_date >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("m.meeting_date <= ?")
        params.append(date_to)

    where = " AND ".join(conditions)

    total = db.execute_scalar(
        f"SELECT COUNT(*) FROM knowledge.meetings m WHERE {where}", params
    ) or 0

    sql = f"""
        SELECT m.id, m.title, m.meeting_type, m.meeting_date, m.location,
               m.duration_minutes, m.acta_status, m.transcript_status,
               m.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS convocante,
               comp.name AS empresa,
               (SELECT COUNT(*) FROM knowledge.meeting_attendees ma
                WHERE ma.meeting_id = m.id) AS attendees_count,
               (SELECT COUNT(*) FROM knowledge.meeting_actions mac
                WHERE mac.meeting_id = m.id AND mac.is_active = 1) AS actions_count
        FROM knowledge.meetings m
        JOIN box00_adn.staff s ON s.id = m.convener_id
        JOIN box00_adn.companies comp ON comp.id = m.company_id
        WHERE {where}
        ORDER BY m.meeting_date DESC
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, params)
    return paginated_response(items, total, pagination)

# ── Specific-path GET routes (must be declared BEFORE /{meeting_id}) ─

@router.get("/staff-lookup")
@catch_api_errors
def staff_lookup(
    q: Optional[str] = Query(None, description="Buscar por nombre"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista de personal activo para seleccionar asistentes."""
    conditions = ["s.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if q:
        conditions.append("(s.first_name + ' ' + s.last_name LIKE ?)")
        params.append(f"%{q}%")

    where = " AND ".join(conditions)
    sql = f"""
        SELECT s.id, s.first_name + ' ' + s.last_name AS full_name,
               s.email, d.name AS department_name
        FROM box00_adn.staff s
        LEFT JOIN box00_adn.departments d ON d.id = s.department_id
        WHERE {where}
        ORDER BY s.last_name, s.first_name
    """
    return db.execute_query(sql, params)

# ── Plantillas de reunion ─────────────────────────────────────────

@router.get("/templates/list")
@catch_api_errors
def list_meeting_templates(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar plantillas de reunion disponibles."""
    templates = db.execute_query("""
        SELECT t.id, t.template_code, t.template_name, t.meeting_type,
               t.default_duration_min, t.default_location,
               t.objectives_template, t.rules, t.recurrence,
               (SELECT COUNT(*) FROM knowledge.template_agenda_items a
                WHERE a.template_id = t.id AND a.is_active = 1) AS agenda_items_count
        FROM knowledge.meeting_templates t
        WHERE t.is_active = 1
        ORDER BY t.template_name
    """)
    return {"templates": templates, "count": len(templates)}

@router.get("/templates/{template_id}/agenda")
@catch_api_errors
def get_template_agenda(
    template_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener items del orden del dia de una plantilla."""
    items = db.execute_query("""
        SELECT id, sort_order, title, description, duration_min,
               responsible_role, is_mandatory
        FROM knowledge.template_agenda_items
        WHERE template_id = ? AND is_active = 1
        ORDER BY sort_order
    """, [str(template_id)])
    return {"agenda_items": items}

# ── Acciones sin meeting_id (must be declared BEFORE /{meeting_id}) ─

@router.get("/actions/pending")
@catch_api_errors
def list_pending_actions(
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Acciones pendientes del usuario actual (usa v_pending_actions) con paginacion."""
    email = current_user["email"]
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM knowledge.v_pending_actions WHERE responsable_email = ?",
        [email],
    ) or 0
    sql = f"""
        SELECT *
        FROM knowledge.v_pending_actions
        WHERE responsable_email = ?
        AND {rls_sql}
        ORDER BY
            CASE alerta
                WHEN 'vencida' THEN 1
                WHEN 'critica' THEN 2
                WHEN 'urgente' THEN 3
                WHEN 'proxima' THEN 4
                ELSE 5
            END,
            deadline ASC
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, [email] + rls_params)
    return paginated_response(items, total, pagination)

@router.get("/actions/reminders")
@catch_api_errors
def list_actions_needing_reminder(
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.read")),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Acciones que necesitan recordatorio hoy (debe_recordar_hoy=1) con paginacion."""
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM knowledge.v_pending_actions WHERE debe_recordar_hoy = 1"
    ) or 0
    sql = f"""
        SELECT *
        FROM knowledge.v_pending_actions
        WHERE debe_recordar_hoy = 1
        AND {rls_sql}
        ORDER BY deadline ASC
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, rls_params)
    return paginated_response(items, total, pagination)

@router.get("/actions/my-pending")
@catch_api_errors
def my_pending_actions(
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "a.")
    f"""Acciones pendientes asignadas al usuario actual con paginacion."""
    staff_id = current_user["staff_id"]
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM knowledge.meeting_actions WHERE assigned_to = ? AND is_active = 1 AND status IN ('pendiente', 'en_curso')",
        [staff_id],
    ) or 0
    sql = f"""
        SELECT a.id, a.description, a.deadline, a.status, a.priority,
               m.title AS meeting_title, m.meeting_date,
               CONCAT(s.first_name, ' ', s.last_name) AS assigned_to_name
        FROM knowledge.meeting_actions a
        JOIN knowledge.meetings m ON m.id = a.meeting_id
        JOIN box00_adn.staff s ON s.id = a.assigned_to
        WHERE a.assigned_to = ? AND a.is_active = 1
          AND a.status IN ('pendiente', 'en_curso')
        AND {rls_sql}
        ORDER BY a.deadline ASC
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, [staff_id] + rls_params)
    return paginated_response(items, total, pagination)

@router.put("/actions/{action_id}")
@catch_api_errors
def update_action(
    action_id: UUID,
    data: ActionUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Actualizar acción de reunión."""
    action = _get_action_or_404(db, action_id)

    if action["status"] in ("completada", "cancelada"):
        raise HTTPException(status_code=400, detail="No se pueden editar acciones completadas o canceladas")

    updates = []
    params = []

    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _ACTION_UPDATE_FIELDS:
            continue
        updates.append(f"{field} = ?")
        if isinstance(value, UUID):
            params.append(str(value))
        elif isinstance(value, bool):
            params.append(1 if value else 0)
        else:
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(action_id))

    sql = f"UPDATE knowledge.meeting_actions SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Acción %s actualizada por %s", action_id, current_user["staff_id"])
    return {"message": "Acción actualizada"}

@router.post("/actions/{action_id}/start")
@catch_api_errors
def start_action(
    action_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Iniciar una acción (pendiente/vencida → en_curso)."""
    action = _get_action_or_404(db, action_id)
    _validate_action_transition(action["status"], "en_curso")

    sql = """
        UPDATE knowledge.meeting_actions
        SET status = 'en_curso', started_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(action_id)])
    logger.info("Acción %s iniciada por %s", action_id, current_user["staff_id"])
    return {"message": "Acción iniciada", "status": "en_curso"}

@router.post("/actions/{action_id}/complete")
@catch_api_errors
def complete_action(
    action_id: UUID,
    data: ActionCompleteRequest = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Completar acción. Opcionalmente genera una entrada de know-how."""
    action = _get_action_or_404(db, action_id)
    _validate_action_transition(action["status"], "completada")

    # Datos por defecto si no se envía body
    if data is None:
        data = ActionCompleteRequest()

    generated_knowhow_id = None

    # Generar know-how si se solicita
    if data.generate_knowhow and data.knowhow_title and data.knowhow_domain:
        if data.knowhow_domain not in _VALID_DECISION_DOMAINS:
            raise HTTPException(status_code=400, detail=f"Dominio de know-how no válido: {data.knowhow_domain}")

        # Obtener company_id de la reunión asociada
        meeting = db.execute_query(
            "SELECT company_id FROM knowledge.meetings WHERE id = ?",
            [str(action["meeting_id"])]
        )
        company_id = meeting[0]["company_id"] if meeting else 1

        kh_sql = """
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO knowledge.entries
                (company_id, title, content, domain, category,
                 source_type, source_id, created_by)
            OUTPUT INSERTED.id INTO @tmp
            VALUES (?, ?, ?, ?, 'leccion_aprendida', 'reunion', ?, ?)
                    SELECT id FROM @tmp;
        """
        kh_result = db.execute_query(kh_sql, [
            company_id, data.knowhow_title,
            data.completion_notes or data.knowhow_title,
            data.knowhow_domain, str(action["meeting_id"]),
            current_user["staff_id"],
        ])
        if kh_result:
            generated_knowhow_id = kh_result[0]["id"]

    sql = """
        UPDATE knowledge.meeting_actions
        SET status = 'completada', completed_at = SYSDATETIME(),
            completion_notes = ?,
            generated_knowhow_id = COALESCE(?, generated_knowhow_id),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        data.completion_notes,
        str(generated_knowhow_id) if generated_knowhow_id else None,
        current_user["staff_id"], str(action_id),
    ])

    logger.info("Acción %s completada por %s", action_id, current_user["staff_id"])
    response = {"message": "Acción completada", "status": "completada"}
    if generated_knowhow_id:
        response["generated_knowhow_id"] = str(generated_knowhow_id)
    return response

# ── Endpoints: Reuniones por ID ────────────────────────────────────

@router.get("/{meeting_id}")
@catch_api_errors
def get_meeting(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    f"""Detalle de reunión con asistentes, vínculos y resumen de acciones."""
    sql = """
        SELECT m.*,
               CONCAT(s.first_name, ' ', s.last_name) AS convocante_nombre,
               CONCAT(sa.first_name, ' ', sa.last_name) AS aprobado_por_nombre,
               comp.name AS empresa
        FROM knowledge.meetings m
        JOIN box00_adn.staff s ON s.id = m.convener_id
        LEFT JOIN box00_adn.staff sa ON sa.id = m.acta_approved_by
        JOIN box00_adn.companies comp ON comp.id = m.company_id
        WHERE m.id = ? AND m.is_active = 1
    """
    result = db.execute_query(sql, [str(meeting_id)])
    if not result:
        raise HTTPException(status_code=404, detail="Reunión no encontrada")

    meeting = result[0]

    # Cargar asistentes
    meeting["attendees"] = db.execute_query("""
        SELECT ma.id, ma.staff_id, ma.external_name, ma.external_company,
               ma.role, ma.attended,
               CONCAT(s.first_name, ' ', s.last_name) AS staff_name
        FROM knowledge.meeting_attendees ma
        LEFT JOIN box00_adn.staff s ON s.id = ma.staff_id
        WHERE ma.meeting_id = ?
        AND """ + rls_sql + """
        ORDER BY ma.role, s.last_name
    """, [str(meeting_id)] + rls_params)

    # Cargar vínculos
    meeting["links"] = db.execute_query("""
        SELECT ml.id, ml.entity_type, ml.entity_id
        FROM knowledge.meeting_links ml
        WHERE ml.meeting_id = ?
        AND """ + rls_sql + """
    """, [str(meeting_id)] + rls_params)

    # Resumen de acciones
    meeting["actions_summary"] = db.execute_query("""
        SELECT status, COUNT(*) AS total
        FROM knowledge.meeting_actions
        WHERE meeting_id = ? AND is_active = 1
        AND """ + rls_sql + """
        GROUP BY status
    """, [str(meeting_id)] + rls_params)

    return meeting

@router.post("/", status_code=201)
@catch_api_errors
def create_meeting(
    data: MeetingCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crear reunión. El convocante es el usuario actual. Cualquier usuario autenticado puede crear."""
    meeting_type = data.meeting_type or "general"
    if meeting_type not in _VALID_MEETING_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de reunión no válido: {meeting_type}")

    company_id = current_user["company_id"]
    meeting_date = data.meeting_date or __import__('datetime').datetime.now().isoformat()

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO knowledge.meetings
            (company_id, title, meeting_type, meeting_date, location,
             duration_minutes, convener_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        company_id, data.title, meeting_type, meeting_date,
        data.location, data.duration_minutes,
        current_user["staff_id"], current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    meeting_id = result[0]["id"]

    # Añadir al convocante como asistente con rol 'convocante'
    db.execute_non_query("""
        INSERT INTO knowledge.meeting_attendees (meeting_id, staff_id, role, attended)
        VALUES (?, ?, 'convocante', 1)
    """, [str(meeting_id), current_user["staff_id"]])

    logger.info(
        "Reunión creada: '%s' (tipo=%s, fecha=%s) por %s",
        data.title, data.meeting_type, data.meeting_date, current_user["staff_id"],
    )
    return {"id": meeting_id, "message": "Reunión creada"}

@router.put("/{meeting_id}")
@catch_api_errors
def update_meeting(
    meeting_id: UUID,
    data: MeetingUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Actualizar reunión."""
    meeting = _get_meeting_or_404(db, meeting_id)

    # No permitir editar reuniones con acta aprobada
    if meeting["acta_status"] == "aprobada":
        raise HTTPException(status_code=400, detail="No se puede modificar una reunión con acta aprobada")

    updates = []
    params = []

    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _MEETING_UPDATE_FIELDS:
            continue
        if field == "meeting_type" and value not in _VALID_MEETING_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo de reunión no válido: {value}")
        updates.append(f"{field} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(meeting_id))

    sql = f"UPDATE knowledge.meetings SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Reunión %s actualizada por %s", meeting_id, current_user["staff_id"])
    return {"message": "Reunión actualizada"}

@router.delete("/{meeting_id}", status_code=204)
@catch_api_errors
def delete_meeting(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("meetings.write")),
):
    """Soft-delete de una reunión (is_active=0).
    No se permite eliminar reuniones con acta aprobada."""
    # Verificar que existe y pertenece a la company del usuario (RLS)
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    existing = db.execute_query(
        f"SELECT m.id, m.acta_status FROM knowledge.meetings m WHERE m.id = ? AND m.is_active = 1 AND {rls_sql}",
        [str(meeting_id)] + rls_params,
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Reunión no encontrada")
    if existing[0]["acta_status"] == "aprobada":
        raise HTTPException(status_code=400, detail="No se puede eliminar una reunión con acta aprobada")

    db.execute_non_query(
        "UPDATE knowledge.meetings SET is_active = 0 WHERE id = ? AND is_active = 1",
        [str(meeting_id)],
    )
    logger.info("Reunión %s eliminada (soft-delete) por %s", meeting_id, current_user["staff_id"])
    # 204 No Content — sin cuerpo de respuesta

# ── Asistentes ───────────────────────────────────────────────────────────

@router.post("/{meeting_id}/attendees", status_code=201)
@catch_api_errors
def add_attendee(
    meeting_id: UUID,
    data: AttendeeCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Añadir asistente a una reunión (staff interno o invitado externo)."""
    _get_meeting_or_404(db, meeting_id)

    if data.role not in _VALID_ATTENDEE_ROLES:
        raise HTTPException(status_code=400, detail=f"Rol no válido: {data.role}")

    # Validar que tenga staff_id o external_name
    if not data.staff_id and not data.external_name:
        raise HTTPException(status_code=400, detail="Debe indicar staff_id o external_name")

    # Verificar duplicado de staff
    if data.staff_id:
        existing = db.execute_scalar(
            """SELECT COUNT(*) FROM knowledge.meeting_attendees
               WHERE meeting_id = ? AND staff_id = ?""",
            [str(meeting_id), str(data.staff_id)]
        )
        if existing and existing > 0:
            raise HTTPException(status_code=409, detail="Este asistente ya está registrado")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO knowledge.meeting_attendees
            (meeting_id, staff_id, external_name, external_company, role, attended)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(meeting_id),
        str(data.staff_id) if data.staff_id else None,
        data.external_name, data.external_company,
        data.role, 1 if data.attended else 0,
    ]
    result = db.execute_query(sql, params)
    return {"id": result[0]["id"], "message": "Asistente añadido"}

@router.delete("/{meeting_id}/attendees/{att_id}")
@catch_api_errors
def remove_attendee(
    meeting_id: UUID,
    att_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Quitar asistente de una reunión."""
    attendee = db.execute_query(
        "SELECT id FROM knowledge.meeting_attendees WHERE id = ? AND meeting_id = ?",
        [str(att_id), str(meeting_id)]
    )
    if not attendee:
        raise HTTPException(status_code=404, detail="Asistente no encontrado")

    db.execute_non_query(
        "DELETE FROM knowledge.meeting_attendees WHERE id = ?",
        [str(att_id)]
    )
    logger.info("Asistente %s eliminado de reunión %s por %s", att_id, meeting_id, current_user["staff_id"])
    return {"message": "Asistente eliminado"}

# ── Grabación ────────────────────────────────────────────────────────────

@router.post("/{meeting_id}/upload-recording", status_code=201)
@catch_api_errors
async def upload_recording(
    meeting_id: UUID,
    file: UploadFile = File(..., description="Archivo de grabación (audio/video)"),
    recording_type: str = Form("audio", description="Tipo de grabación"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Subir grabación de una reunión. Se almacena en storage/meetings/{meeting_id}/."""
    _get_meeting_or_404(db, meeting_id)

    if recording_type not in _VALID_RECORDING_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de grabación no válido: {recording_type}")

    if not file.filename:
        raise HTTPException(status_code=400, detail="Nombre de archivo requerido")

    _, ext = os.path.splitext(file.filename.lower())

    # Leer contenido
    content = await file.read()
    if len(content) == 0:
        raise HTTPException(status_code=400, detail="Archivo vacío")
    if len(content) > _MAX_RECORDING_SIZE:
        raise HTTPException(
            status_code=400,
            detail=f"Archivo demasiado grande ({len(content)} bytes). Máximo: {_MAX_RECORDING_SIZE} bytes"
        )

    # Crear directorio de destino
    meeting_dir = os.path.join(_MEETINGS_STORAGE_DIR, str(meeting_id))
    os.makedirs(meeting_dir, exist_ok=True)

    # Nombre único
    unique_name = f"recording_{uuid_mod.uuid4().hex[:8]}{ext}"
    file_path = os.path.join(meeting_dir, unique_name)
    relative_path = os.path.join(_MEETINGS_STORAGE_DIR, str(meeting_id), unique_name)

    # Escribir archivo
    try:
        with open(file_path, "wb") as f:
            f.write(content)
    except OSError as e:
        logger.error("Error al guardar grabación en %s: %s", file_path, e)
        raise HTTPException(status_code=500, detail="Error al guardar el archivo")

    # Actualizar reunión con ruta de grabación
    sql = """
        UPDATE knowledge.meetings
        SET recording_file_path = ?, recording_type = ?,
            transcript_status = 'pendiente',
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        relative_path, recording_type, current_user["staff_id"], str(meeting_id),
    ])

    logger.info(
        "Grabación subida a reunión %s: %s (%d bytes) por %s",
        meeting_id, unique_name, len(content), current_user["staff_id"],
    )
    return {
        "file_path": relative_path,
        "message": "Grabación subida correctamente",
    }

# ── Aprobación de acta ──────────────────────────────────────────────────

@router.post("/{meeting_id}/approve-acta")
@catch_api_errors
def approve_acta(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.approve")),
):
    """Aprobar el acta de la reunión. Cambia acta_status a 'aprobada'."""
    meeting = _get_meeting_or_404(db, meeting_id)

    if meeting["acta_status"] == "aprobada":
        raise HTTPException(status_code=400, detail="El acta ya está aprobada")
    if meeting["acta_status"] == "sin_acta":
        raise HTTPException(status_code=400, detail="No hay acta para aprobar")

    sql = """
        UPDATE knowledge.meetings
        SET acta_status = 'aprobada',
            acta_approved_by = ?, acta_approved_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        current_user["staff_id"], current_user["staff_id"], str(meeting_id),
    ])
    logger.info("Acta de reunión %s aprobada por %s", meeting_id, current_user["staff_id"])
    return {"message": "Acta aprobada"}

# ── Acciones ─────────────────────────────────────────────────────────────

@router.get("/{meeting_id}/actions")
@catch_api_errors
def list_actions(
    meeting_id: UUID,
    status: Optional[str] = None,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar acciones de una reunion con paginacion."""
    _get_meeting_or_404(db, meeting_id)

    conditions = ["a.meeting_id = ?", "a.is_active = 1"]
    params = [str(meeting_id)]

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "a.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status:
        if status not in _VALID_ACTION_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no valido: {status}")
        conditions.append("a.status = ?")
        params.append(status)

    where = " AND ".join(conditions)

    total = db.execute_scalar(
        f"SELECT COUNT(*) FROM knowledge.meeting_actions a WHERE {where}", params
    ) or 0

    sql = f"""
        SELECT a.id, a.description, a.detailed_notes, a.deadline, a.status,
               a.priority, a.requires_staff_time, a.estimated_hours,
               a.work_location, a.generated_wo_id, a.generated_knowhow_id,
               a.started_at, a.completed_at, a.completion_notes,
               a.escalated, a.escalated_at, a.escalation_notes,
               a.milestone_date, a.milestone_description, a.milestone_completed,
               a.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS responsable,
               CONCAT(se.first_name, ' ', se.last_name) AS escalado_a
        FROM knowledge.meeting_actions a
        JOIN box00_adn.staff s ON s.id = a.assigned_to
        LEFT JOIN box00_adn.staff se ON se.id = a.escalate_to
        WHERE {where}
        ORDER BY a.priority ASC, a.deadline ASC
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, params)
    return paginated_response(items, total, pagination)

@router.post("/{meeting_id}/actions", status_code=201)
@catch_api_errors
def create_action(
    meeting_id: UUID,
    data: ActionCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crear acción de reunión.
    Si requires_staff_time=True, crea OT automáticamente vinculada."""
    meeting = _get_meeting_or_404(db, meeting_id)

    if data.work_location and data.work_location not in ("oficina", "taller", "mixto"):
        raise HTTPException(status_code=400, detail=f"Ubicación no válida: {data.work_location}")

    generated_wo_id = None

    # Si requiere horas de staff, crear OT automáticamente
    if data.requires_staff_time:
        try:
            wo_sql = """
                DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
                INSERT INTO maintenance.work_orders
                    (company_id, wo_number, maintenance_type, status,
                     priority, description, assigned_to, created_by)
                OUTPUT INSERTED.id INTO @tmp
                VALUES (?, CONCAT('WO-ACC-', FORMAT(SYSDATETIME(), 'yyyyMMdd-HHmmss')),
                        'otro', 'draft', ?, ?, ?, ?)
                        SELECT id FROM @tmp;
            """
            wo_params = [
                meeting["company_id"],
                data.priority,
                f"[Acción de reunión] {data.description}",
                str(data.assigned_to),
                current_user["staff_id"],
            ]
            wo_result = db.execute_query(wo_sql, wo_params)
            if wo_result:
                generated_wo_id = wo_result[0]["id"]
                logger.info("OT automática creada: %s para acción de reunión %s", generated_wo_id, meeting_id)
        except Exception as e:
            logger.warning("No se pudo crear OT automática para acción: %s", e)
            # Continuar sin OT — la acción se crea igualmente

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO knowledge.meeting_actions
            (meeting_id, description, detailed_notes, assigned_to, deadline,
             escalate_to, priority, requires_staff_time, estimated_hours,
             work_location, milestone_date, milestone_description,
             generated_wo_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(meeting_id), data.description, data.detailed_notes,
        str(data.assigned_to), data.deadline,
        str(data.escalate_to) if data.escalate_to else None,
        data.priority, 1 if data.requires_staff_time else 0,
        data.estimated_hours, data.work_location,
        data.milestone_date, data.milestone_description,
        str(generated_wo_id) if generated_wo_id else None,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)

    logger.info(
        "Acción creada en reunión %s: '%s' (asignada a %s, deadline=%s) por %s",
        meeting_id, data.description, data.assigned_to, data.deadline, current_user["staff_id"],
    )
    response = {"id": result[0]["id"], "message": "Acción creada"}
    if generated_wo_id:
        response["generated_wo_id"] = str(generated_wo_id)
    return response

# ── Decisiones ───────────────────────────────────────────────────────────

@router.post("/{meeting_id}/decisions", status_code=201)
@catch_api_errors
def create_decision(
    meeting_id: UUID,
    data: DecisionCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crear decisión de acta. Opcionalmente genera know-how automáticamente."""
    meeting = _get_meeting_or_404(db, meeting_id)

    if data.decision_domain not in _VALID_DECISION_DOMAINS:
        raise HTTPException(status_code=400, detail=f"Dominio no válido: {data.decision_domain}")

    generated_entry_id = None

    # Generar know-how automáticamente si se solicita
    if data.generate_knowhow:
        kh_sql = """
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO knowledge.entries
                (company_id, title, content, domain, category,
                 source_type, source_id, created_by)
            OUTPUT INSERTED.id INTO @tmp
            VALUES (?, ?, ?, ?, 'decision', 'reunion', ?, ?)
                    SELECT id FROM @tmp;
        """
        kh_result = db.execute_query(kh_sql, [
            meeting["company_id"],
            f"Decisión: {data.decision_text[:200]}",
            data.decision_text,
            data.decision_domain,
            str(meeting_id),
            current_user["staff_id"],
        ])
        if kh_result:
            generated_entry_id = kh_result[0]["id"]

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO knowledge.acta_decisions
            (meeting_id, decision_text, decision_domain, generated_entry_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    result = db.execute_query(sql, [
        str(meeting_id), data.decision_text, data.decision_domain,
        str(generated_entry_id) if generated_entry_id else None,
        current_user["staff_id"],
    ])

    logger.info("Decisión creada en reunión %s por %s", meeting_id, current_user["staff_id"])
    response = {"id": result[0]["id"], "message": "Decisión creada"}
    if generated_entry_id:
        response["generated_entry_id"] = str(generated_entry_id)
    return response

@router.get("/{meeting_id}/decisions")
@catch_api_errors
def list_decisions(
    meeting_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ad.")
    f"""Listar decisiones del acta de una reunion con paginacion."""
    _get_meeting_or_404(db, meeting_id)
    mid = str(meeting_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM knowledge.acta_decisions WHERE meeting_id = ?", [mid]
    ) or 0
    sql = f"""
        SELECT ad.id, ad.decision_text, ad.decision_domain,
               ad.generated_entry_id, ad.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS creado_por
        FROM knowledge.acta_decisions ad
        JOIN box00_adn.staff s ON s.id = ad.created_by
        WHERE ad.meeting_id = ?
        AND {rls_sql}
        ORDER BY ad.created_at ASC
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, [mid] + rls_params)
    return paginated_response(items, total, pagination)

# ── Vínculos de reunión ─────────────────────────────────────────────────

@router.post("/{meeting_id}/links", status_code=201)
@catch_api_errors
def add_meeting_link(
    meeting_id: UUID,
    data: MeetingLinkCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vincular reunión a un objeto de negocio."""
    _get_meeting_or_404(db, meeting_id)

    if data.entity_type not in _VALID_ENTITY_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de entidad no válido: {data.entity_type}")

    # Verificar duplicado (constraint uq_mtl_unique_link)
    existing = db.execute_scalar(
        """SELECT COUNT(*) FROM knowledge.meeting_links
           WHERE meeting_id = ? AND entity_type = ? AND entity_id = ?""",
        [str(meeting_id), data.entity_type, str(data.entity_id)]
    )
    if existing and existing > 0:
        raise HTTPException(status_code=409, detail="Este vínculo ya existe")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO knowledge.meeting_links (meeting_id, entity_type, entity_id)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?)
                SELECT id FROM @tmp;
    """
    result = db.execute_query(sql, [
        str(meeting_id), data.entity_type, str(data.entity_id),
    ])
    logger.info(
        "Vínculo creado: reunión %s → %s:%s por %s",
        meeting_id, data.entity_type, data.entity_id, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "message": "Vínculo creado"}

@router.get("/{meeting_id}/links")
@catch_api_errors
def list_meeting_links(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ml.")
    f"""Listar vínculos de una reunión a objetos de negocio."""
    _get_meeting_or_404(db, meeting_id)

    sql = f"""
        SELECT ml.id, ml.entity_type, ml.entity_id
        FROM knowledge.meeting_links ml
        WHERE ml.meeting_id = ?
    AND {rls_sql}
    """
    return db.execute_query(sql, [str(meeting_id)] + rls_params)

# ── Orden del dia de reunion ──────────────────────────────────────

@router.get("/{meeting_id}/agenda")
@catch_api_errors
def get_meeting_agenda(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Obtener el orden del dia de una reunion."""
    _get_meeting_or_404(db, meeting_id)
    items = db.execute_query("""
        SELECT id, sort_order, title, description, presenter_id,
               duration_min, status, outcome, ai_notes,
               started_at, completed_at
        FROM knowledge.meeting_agenda_items
        WHERE meeting_id = ? AND is_active = 1
        AND """ + rls_sql + """
        ORDER BY sort_order
    """, [str(meeting_id)] + rls_params)
    return {"agenda_items": items}

class AgendaItemCreate(BaseModel):
    title: str
    description: Optional[str] = None
    presenter_id: Optional[str] = None
    duration_min: Optional[int] = None

@router.post("/{meeting_id}/agenda")
@catch_api_errors
def add_agenda_item(
    meeting_id: UUID,
    item: AgendaItemCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Anadir punto al orden del dia."""
    _get_meeting_or_404(db, meeting_id)
    max_order = db.execute_scalar("""
        SELECT ISNULL(MAX(sort_order), 0) FROM knowledge.meeting_agenda_items
        WHERE meeting_id = ?
    """, [str(meeting_id)]) or 0

    db.execute_non_query("""
        INSERT INTO knowledge.meeting_agenda_items
            (id, meeting_id, sort_order, title, description, presenter_id, duration_min)
        VALUES (NEWID(), ?, ?, ?, ?, ?, ?)
    """, [str(meeting_id), max_order + 1, item.title, item.description,
          item.presenter_id, item.duration_min])
    return {"status": "created"}

@router.post("/{meeting_id}/apply-template/{template_id}")
@catch_api_errors
def apply_template_to_meeting(
    meeting_id: UUID,
    template_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Aplica una plantilla al orden del dia de la reunion."""
    _get_meeting_or_404(db, meeting_id)

    db.execute_non_query("""
        UPDATE m SET
            objectives = t.objectives_template,
            template_id = t.id,
            modified_at = SYSDATETIME(),
            modified_by = ?
        FROM knowledge.meetings m
        JOIN knowledge.meeting_templates t ON t.id = ?
        WHERE m.id = ?
    """, [current_user["staff_id"], str(template_id), str(meeting_id)])

    db.execute_non_query("""
        INSERT INTO knowledge.meeting_agenda_items
            (id, meeting_id, sort_order, title, description, duration_min)
        SELECT NEWID(), ?, ta.sort_order, ta.title, ta.description, ta.duration_min
        FROM knowledge.template_agenda_items ta
        WHERE ta.template_id = ? AND ta.is_active = 1
          AND NOT EXISTS (
              SELECT 1 FROM knowledge.meeting_agenda_items ma
              WHERE ma.meeting_id = ? AND ma.title = ta.title
          )
        ORDER BY ta.sort_order
    """, [str(meeting_id), str(template_id), str(meeting_id)])

    return {"status": "template_applied"}

# ── Acuerdos (IA + manual) ────────────────────────────────────────

@router.get("/{meeting_id}/agreements")
@catch_api_errors
def get_meeting_agreements(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ma.")
    f"""Obtener acuerdos de una reunion (IA + manuales)."""
    _get_meeting_or_404(db, meeting_id)
    agreements = db.execute_query("""
        SELECT ma.id, ma.agreement_text, ma.responsible_id,
               ma.responsible_name, ma.deadline, ma.priority,
               ma.status, ma.source, ma.confidence_score,
               s.first_name + ' ' + s.last_name AS responsible_full_name
        FROM knowledge.meeting_agreements ma
        LEFT JOIN box00_adn.staff s ON s.id = ma.responsible_id
        WHERE ma.meeting_id = ? AND ma.is_active = 1
        AND """ + rls_sql + """
        ORDER BY ma.sort_order
    """, [str(meeting_id)] + rls_params)
    return {"agreements": agreements}

# ── IA: Transcribir + Generar Acta ────────────────────────────────

@router.post("/{meeting_id}/transcribe")
@catch_api_errors
async def transcribe_meeting(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Transcribe la grabacion de la reunion usando Whisper (STT)."""
    import subprocess

    meeting = _get_meeting_or_404(db, meeting_id)

    # Si ya hay transcripcion, devolverla directamente
    existing = meeting.get("transcript_text")
    if existing:
        return {
            "status": "already_transcribed",
            "transcript": existing,
            "transcript_length": len(existing),
            "model": meeting.get("transcript_model", "whisper-base"),
        }

    recording_path = meeting.get("recording_file_path")
    if not recording_path:
        raise HTTPException(400, "No hay grabacion. Graba la reunion primero.")

    full_path = recording_path if os.path.isabs(recording_path) else os.path.join(
        os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(__file__)))),
        recording_path
    )

    if not os.path.exists(full_path):
        raise HTTPException(404, f"Archivo no encontrado: {recording_path}")

    # Transcribir con Whisper
    try:
        result = subprocess.run(
            ["whisper", full_path, "--language", "es", "--model", "base",
             "--output_format", "txt", "--output_dir", os.path.dirname(full_path)],
            capture_output=True, text=True, timeout=600
        )
        txt_path = full_path.rsplit(".", 1)[0] + ".txt"
        if os.path.exists(txt_path):
            with open(txt_path, "r", encoding="utf-8") as f:
                transcript = f.read()
        else:
            transcript = result.stdout or "[Transcripcion vacia]"
    except FileNotFoundError:
        raise HTTPException(500, "Whisper no instalado. Ejecuta: pip install openai-whisper")
    except subprocess.TimeoutExpired:
        raise HTTPException(504, "Transcripcion excedio el tiempo limite (10 min)")

    # Guardar en BD
    db.execute_non_query("""
        UPDATE knowledge.meetings
        SET transcript_text = ?, transcript_status = 'completada',
            transcribed_at = SYSDATETIME(), transcript_model = 'whisper-base',
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ?
    """, [transcript, current_user["staff_id"], str(meeting_id)])

    return {
        "status": "transcribed",
        "transcript": transcript,
        "transcript_length": len(transcript),
        "model": "whisper-base",
    }

@router.post("/{meeting_id}/ai-generate-acta")
@catch_api_errors
async def ai_generate_acta(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Genera acta automatica: Grabacion -> Whisper (STT) -> LLM -> Acta + Acuerdos."""
    import subprocess
    import json as json_mod

    meeting = _get_meeting_or_404(db, meeting_id)

    recording_path = meeting.get("recording_file_path")
    if not recording_path:
        raise HTTPException(400, "No hay grabacion. Graba la reunion primero.")

    full_path = recording_path if os.path.isabs(recording_path) else os.path.join(
        os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(__file__)))),
        recording_path
    )

    if not os.path.exists(full_path):
        raise HTTPException(404, f"Archivo no encontrado: {recording_path}")

    # Paso 1: Transcribir con Whisper
    transcript = meeting.get("transcript_text")
    if not transcript:
        try:
            result = subprocess.run(
                ["whisper", full_path, "--language", "es", "--model", "base",
                 "--output_format", "txt", "--output_dir", os.path.dirname(full_path)],
                capture_output=True, text=True, timeout=300
            )
            txt_path = full_path.rsplit(".", 1)[0] + ".txt"
            if os.path.exists(txt_path):
                with open(txt_path, "r", encoding="utf-8") as f:
                    transcript = f.read()
            else:
                transcript = result.stdout or "[Transcripcion pendiente]"
        except (FileNotFoundError, subprocess.TimeoutExpired):
            transcript = "[Whisper no disponible. pip install openai-whisper]"

        db.execute_non_query("""
            UPDATE knowledge.meetings
            SET transcript_text = ?, transcript_status = 'completada',
                transcribed_at = SYSDATETIME(), transcript_model = 'whisper-base',
                modified_at = SYSDATETIME(), modified_by = ?
            WHERE id = ?
        """, [transcript, current_user["staff_id"], str(meeting_id)])

    # Paso 2: Generar acta con LLM local
    agenda = db.execute_query("""
        SELECT title FROM knowledge.meeting_agenda_items
        WHERE meeting_id = ? AND is_active = 1 ORDER BY sort_order
    """, [str(meeting_id)])
    agenda_text = "\n".join([f"- {a['title']}" for a in agenda]) if agenda else "Sin orden del dia"
    objectives = meeting.get("objectives") or "Sin objetivos"

    prompt = f"""Analiza esta transcripcion de reunion y genera:

1. ACTA estructurada por puntos del orden del dia
2. ACUERDOS en JSON: [{{"acuerdo":"texto","responsable":"nombre","deadline":"YYYY-MM-DD","prioridad":"medium"}}]

ORDEN DEL DIA:
{agenda_text}

OBJETIVOS:
{objectives}

TRANSCRIPCION:
{transcript[:8000]}

Formato respuesta:
---ACTA---
(acta)
---ACUERDOS---
(JSON)"""

    try:
        import httpx
        resp = httpx.post(
            "http://127.0.0.1:11434/api/generate",
            json={"model": "paverbd-unified:72b", "prompt": prompt, "stream": False},
            timeout=300,
        )
        ai_text = resp.json().get("response", "")
    except Exception as e:
        logger.warning(f"LLM no disponible: {e}")
        ai_text = f"---ACTA---\n[IA no disponible]\n---ACUERDOS---\n[]"

    # Parsear
    acta_text = ai_text
    agreements_json = "[]"
    if "---ACUERDOS---" in ai_text:
        parts = ai_text.split("---ACUERDOS---")
        acta_text = parts[0].replace("---ACTA---", "").strip()
        agreements_json = parts[1].strip()

    db.execute_non_query("""
        UPDATE knowledge.meetings
        SET acta_text = ?, acta_status = 'borrador_ia', ai_summary = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ?
    """, [acta_text, acta_text[:500], current_user["staff_id"], str(meeting_id)])

    saved = 0
    try:
        j_start = agreements_json.find("[")
        j_end = agreements_json.rfind("]") + 1
        if j_start >= 0 and j_end > j_start:
            for i, agr in enumerate(json_mod.loads(agreements_json[j_start:j_end])):
                db.execute_non_query("""
                    INSERT INTO knowledge.meeting_agreements
                        (id, meeting_id, sort_order, agreement_text,
                         responsible_name, deadline, priority, source, confidence_score)
                    VALUES (NEWID(), ?, ?, ?, ?, ?, ?, 'ai', 0.85)
                """, [str(meeting_id), i+1, agr.get("acuerdo",""),
                      agr.get("responsable",""), agr.get("deadline"),
                      agr.get("prioridad","medium")])
                saved += 1
    except Exception as e:
        logger.warning(f"Error acuerdos IA: {e}")

    return {
        "status": "acta_generated",
        "transcript_length": len(transcript),
        "acta_length": len(acta_text),
        "agreements_extracted": saved,
    }

# ── Download recording ─────────────────────────────────────────────

@router.get("/{meeting_id}/download-recording")
@catch_api_errors
def download_recording(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Descargar grabacion de una reunion."""
    from fastapi.responses import FileResponse

    result = db.execute_query(
        """SELECT recording_file_path, recording_type
           FROM knowledge.meetings WHERE id = ? AND is_active = 1""",
        [str(meeting_id)]
    )
    if not result or not result[0].get("recording_file_path"):
        raise HTTPException(404, "No hay grabacion disponible")

    recording_path = result[0]["recording_file_path"]
    # La ruta ya es absoluta (F:\PaverOS\Reunions\{id}\file)
    full_path = recording_path if os.path.isabs(recording_path) else os.path.join(
        os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(__file__)))),
        recording_path
    )

    if not os.path.exists(full_path):
        raise HTTPException(404, "Archivo de grabacion no encontrado en disco")

    media_type = "audio/webm" if "audio" in (result[0].get("recording_type") or "") else "application/octet-stream"
    return FileResponse(full_path, media_type=media_type, filename=os.path.basename(full_path))

# ── Template CRUD ──────────────────────────────────────────────────

class TemplateCreate(BaseModel):
    template_code: str = Field(..., min_length=3, max_length=30)
    template_name: str = Field(..., min_length=3, max_length=200)
    meeting_type: str
    default_duration_min: int = Field(60, gt=0)
    default_location: Optional[str] = Field(None, max_length=200)
    objectives_template: Optional[str] = None
    rules: Optional[str] = None
    required_roles: Optional[str] = None
    recurrence: Optional[str] = None

@router.post("/templates", status_code=201)
@catch_api_errors
def create_template(
    data: TemplateCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crear plantilla de reunion."""
    if data.meeting_type not in _VALID_MEETING_TYPES:
        raise HTTPException(400, f"Tipo de reunion no valido: {data.meeting_type}")
    if data.recurrence and data.recurrence not in ("daily", "weekly", "biweekly", "monthly", "quarterly", "adhoc"):
        raise HTTPException(400, f"Recurrencia no valida: {data.recurrence}")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO knowledge.meeting_templates
            (company_id, template_code, template_name, meeting_type,
             default_duration_min, default_location, objectives_template,
             rules, required_roles, recurrence, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    result = db.execute_query(sql, [
        current_user.get("company_id", 1), data.template_code, data.template_name,
        data.meeting_type, data.default_duration_min, data.default_location,
        data.objectives_template, data.rules, data.required_roles,
        data.recurrence, current_user["staff_id"],
    ])
    return {"id": result[0]["id"], "message": "Plantilla creada"}

# ── Acta: obtener + actualizar + aprobar (aliases para frontend) ───

@router.get("/{meeting_id}/minutes")
@catch_api_errors
def get_meeting_minutes(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Obtener acta de la reunion."""
    result = db.execute_query(
        f"""SELECT acta_text AS content, acta_status AS status,
                  ai_summary, acta_approved_by, acta_approved_at
           FROM knowledge.meetings WHERE id = ? AND is_active = 1 AND {rls_sql}""",
        [str(meeting_id)]
    )
    if not result:
        raise HTTPException(404, "Reunion no encontrada")
    return result[0]

class UpdateMinutesRequest(BaseModel):
    content: str = Field(default="", max_length=50000)

@router.put("/{meeting_id}/minutes")
@catch_api_errors
def update_meeting_minutes(
    meeting_id: UUID,
    data: UpdateMinutesRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Actualizar texto del acta."""
    _get_meeting_or_404(db, meeting_id)
    content = data.content
    status = "borrador_manual" if content.strip() else "sin_acta"
    db.execute_non_query("""
        UPDATE knowledge.meetings
        SET acta_text = ?, acta_status = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [content, status, current_user["staff_id"], str(meeting_id)])
    return {"message": "Acta actualizada"}

@router.post("/{meeting_id}/minutes/approve")
@catch_api_errors
def approve_meeting_minutes(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.approve")),
):
    """Alias para approve-acta."""
    return approve_acta(meeting_id, db=db, current_user=current_user)

# ── Actions: aliases para frontend ─────────────────────────────────

@router.post("/{meeting_id}/actions/{action_id}/start")
@catch_api_errors
def start_action_nested(
    meeting_id: UUID,
    action_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Start action (nested path for frontend)."""
    return start_action(action_id, db=db, current_user=current_user)

@router.post("/{meeting_id}/actions/{action_id}/complete")
@catch_api_errors
def complete_action_nested(
    meeting_id: UUID,
    action_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Complete action (nested path for frontend)."""
    return complete_action(action_id, data=None, db=db, current_user=current_user)

@router.post("/{meeting_id}/actions/{action_id}/cancel")
@catch_api_errors
def cancel_action_nested(
    meeting_id: UUID,
    action_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Cancel action (nested path for frontend)."""
    action = _get_action_or_404(db, action_id)
    _validate_action_transition(action["status"], "cancelada")
    db.execute_non_query("""
        UPDATE knowledge.meeting_actions
        SET status = 'cancelada', modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [current_user["staff_id"], str(action_id)])
    return {"message": "Accion cancelada", "status": "cancelada"}

# ── Linked objects aliases ──────────────────────────────────────────

@router.get("/{meeting_id}/linked-objects")
@catch_api_errors
def list_linked_objects(
    meeting_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Alias for list_meeting_links."""
    return list_meeting_links(meeting_id, db=db, current_user=current_user)

@router.post("/{meeting_id}/linked-objects", status_code=201)
@catch_api_errors
def add_linked_object(
    meeting_id: UUID,
    data: MeetingLinkCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Alias for add_meeting_link."""
    return add_meeting_link(meeting_id, data=data, db=db, current_user=current_user)

@router.delete("/{meeting_id}/linked-objects/{link_id}")
@catch_api_errors
def remove_linked_object(
    meeting_id: UUID,
    link_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Eliminar vinculo de reunion a objeto."""
    existing = db.execute_query(
        "SELECT id FROM knowledge.meeting_links WHERE id = ? AND meeting_id = ?",
        [str(link_id), str(meeting_id)]
    )
    if not existing:
        raise HTTPException(404, "Vinculo no encontrado")
    db.execute_non_query("DELETE FROM knowledge.meeting_links WHERE id = ?", [str(link_id)])
    return {"message": "Vinculo eliminado"}
