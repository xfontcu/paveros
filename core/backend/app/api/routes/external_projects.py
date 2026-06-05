"""Rutas API para Proyectos Externos de Ingeniería - PaverBD v27
Seguimiento de troqueles fabricados por proveedores externos (europeos/extracomunitarios).
Gestión de hitos, documentación, costes y recordatorios."""
import hashlib
import logging
import os
import uuid as uuid_mod
from typing import Any, Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File, Form
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.config import settings
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Constantes de validación ──────────────────────────────────────────────
_VALID_PROJECT_TYPES = {
    "fabricacion_completa", "modificacion", "reparacion",
    "componentes_sueltos", "prototipo", "mecanizado",
}
_VALID_RELATIONSHIP_TYPES = {"proveedor", "subcontratista"}
_VALID_STATUSES = {
    "oferta", "adjudicado", "en_fabricacion", "entrega_parcial",
    "entregado", "en_homologacion", "aprobado", "rechazado", "cancelado",
}
_VALID_MILESTONE_STATUSES = {"pendiente", "en_curso", "completado", "retrasado", "cancelado"}
_VALID_DOCUMENT_TYPES = {
    "plano", "report_dimensional", "foto_avance", "certificado_material",
    "informe_inspeccion", "video", "programa_cnc", "lista_materiales",
    "contrato", "factura", "albaran", "otro",
}
_VALID_DIRECTIONS = {"enviado", "recibido"}
_VALID_COST_CONCEPTS = {
    "material", "mecanizado", "tratamiento_termico", "tratamiento_superficie",
    "transporte", "aduanas", "inspeccion", "montaje", "ajuste", "otro",
}

# Directorio base de almacenamiento de documentos de proyectos externos
_STORAGE_DIR = os.path.join(settings.STORAGE_ROOT, "external-projects")
# Tamaño máximo de archivo: 50 MB
_MAX_FILE_SIZE = 50 * 1024 * 1024

# ── Schemas ───────────────────────────────────────────────────────────────

class ExternalProjectCreate(BaseModel):
    """Datos para crear un proyecto externo."""
    company_id: Optional[Any] = None
    project_name: str = Field(..., min_length=3, max_length=300)
    die_id: UUID
    supplier_id: UUID
    country_code: str = Field(..., min_length=2, max_length=2)
    supplier_contact: Optional[str] = None
    supplier_email: Optional[str] = None
    project_type: str
    relationship_type: str = "proveedor"
    budget_eur: Optional[float] = None
    currency_code: str = "EUR"
    exchange_rate: Optional[float] = 1.0
    payment_terms: Optional[str] = None
    planned_start: Optional[str] = None
    planned_delivery: str
    specs_version: Optional[str] = None

class ExternalProjectUpdate(BaseModel):
    """Datos para actualizar un proyecto externo."""
    project_name: Optional[str] = Field(None, min_length=3, max_length=300)
    supplier_contact: Optional[str] = None
    supplier_email: Optional[str] = None
    status: Optional[str] = None
    budget_eur: Optional[float] = None
    actual_cost_eur: Optional[float] = None
    currency_code: Optional[str] = None
    exchange_rate: Optional[float] = None
    payment_terms: Optional[str] = None
    planned_start: Optional[str] = None
    planned_delivery: Optional[str] = None
    actual_delivery: Optional[str] = None
    specs_version: Optional[str] = None
    quality_score: Optional[float] = None
    delivery_score: Optional[float] = None
    overall_notes: Optional[str] = None

class MilestoneCreate(BaseModel):
    """Datos para crear un hito de proyecto."""
    milestone_code: str = Field(..., max_length=10)
    milestone_name: str = Field(..., min_length=3, max_length=200)
    description: Optional[str] = None
    sequence_order: int = 10
    planned_date: str
    evidence_required: bool = True
    escalate_to: Optional[UUID] = None

class MilestoneUpdate(BaseModel):
    """Datos para actualizar un hito."""
    milestone_name: Optional[str] = Field(None, min_length=3, max_length=200)
    description: Optional[str] = None
    planned_date: Optional[str] = None
    status: Optional[str] = None
    evidence_received: Optional[bool] = None
    evidence_notes: Optional[str] = None
    notes: Optional[str] = None
    escalate_to: Optional[UUID] = None

class CostCreate(BaseModel):
    """Datos para añadir un concepto de coste."""
    concept: str
    description: Optional[str] = None
    estimated_eur: Optional[float] = None
    actual_eur: Optional[float] = None
    invoice_ref: Optional[str] = None
    invoice_date: Optional[str] = None

class DelayMilestone(BaseModel):
    """Body para registrar retraso en un hito."""
    new_due_date: str = Field(..., description="Nueva fecha de vencimiento (YYYY-MM-DD)")
    reason: str = Field(..., min_length=5, max_length=500, description="Motivo del retraso")

# ── Helpers ───────────────────────────────────────────────────────────────

@catch_api_errors
def _get_project_or_404(db: Database, project_id: UUID) -> dict:
    """Obtiene proyecto activo o lanza 404."""
    result = db.execute_query(
        "SELECT id, company_id FROM engineering.external_projects WHERE id = ? AND is_active = 1",
        [str(project_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Proyecto externo no encontrado")
    return result[0]

@catch_api_errors
def _compute_sha256(data: bytes) -> str:
    """Calcula hash SHA-256 de los datos binarios."""
    return hashlib.sha256(data).hexdigest()

# ── Endpoints: CRUD de proyectos externos ─────────────────────────────────

@router.get("/")
@catch_api_errors
def list_external_projects(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    country_code: Optional[str] = None,
    supplier_id: Optional[UUID] = None,
    relationship_type: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar proyectos externos (RLS por company_id)."""
    conditions = ["ep.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # RLS: filtro por company_id del JWT

    if status:
        if status not in _VALID_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no válido: {status}")
        conditions.append("ep.status = ?")
        params.append(status)
    if country_code:
        conditions.append("ep.country_code = ?")
        params.append(country_code.upper())
    if supplier_id:
        conditions.append("ep.supplier_id = ?")
        params.append(str(supplier_id))
    if relationship_type:
        if relationship_type not in _VALID_RELATIONSHIP_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo de relación no válido: {relationship_type}")
        conditions.append("ep.relationship_type = ?")
        params.append(relationship_type)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT ep.id, ep.project_code, ep.project_name, ep.status,
               ep.project_type, ep.relationship_type,
               ep.country_code, ep.budget_eur, ep.actual_cost_eur,
               ep.planned_start, ep.planned_delivery, ep.actual_delivery,
               ep.quality_score, ep.delivery_score,
               ep.created_at,
               d.die_number,
               s.name AS supplier_name,
               comp.name AS empresa,
               (SELECT COUNT(*) FROM engineering.external_project_milestones m
                WHERE m.project_id = ep.id AND m.is_active = 1) AS total_hitos,
               (SELECT COUNT(*) FROM engineering.external_project_milestones m
                WHERE m.project_id = ep.id AND m.status = 'completado' AND m.is_active = 1) AS hitos_completados
        FROM engineering.external_projects ep
        JOIN engineering.dies d ON d.id = ep.die_id
        JOIN master.suppliers s ON s.id = ep.supplier_id
        JOIN box00_adn.companies comp ON comp.id = ep.company_id
        WHERE {where}
        ORDER BY ep.planned_delivery ASC, ep.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.get("/reminders")
@catch_api_errors
def get_milestone_reminders(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Obtener hitos que necesitan recordatorio hoy (usa v_milestone_reminders)."""
    sql = f"""
        SELECT milestone_id, milestone_code, milestone_name, planned_date,
               status, last_reminder_sent, project_code, project_name,
               die_number, supplier_name, escalado_a,
               dias_restantes, alerta, debe_recordar_hoy
        FROM engineering.v_milestone_reminders
        WHERE debe_recordar_hoy = 1
        AND {rls_sql}
        ORDER BY dias_restantes ASC
    """
    return db.execute_query(sql, rls_params)

@router.get("/{project_id}")
@catch_api_errors
def get_external_project(
    project_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    f"""Detalle de proyecto externo con resumen de hitos, documentos y costes."""
    sql = f"""
        SELECT ep.*,
               d.die_number,
               s.name AS supplier_name,
               comp.name AS empresa,
               CONCAT(staff.first_name, ' ', staff.last_name) AS creado_por,
               (SELECT COUNT(*) FROM engineering.external_project_milestones m
                WHERE m.project_id = ep.id AND m.is_active = 1) AS total_hitos,
               (SELECT COUNT(*) FROM engineering.external_project_milestones m
                WHERE m.project_id = ep.id AND m.status = 'completado' AND m.is_active = 1) AS hitos_completados,
               (SELECT COUNT(*) FROM engineering.external_project_documents doc
                WHERE doc.project_id = ep.id AND doc.is_active = 1) AS total_documentos,
               (SELECT ISNULL(SUM(c.actual_eur), 0) FROM engineering.external_project_costs c
                WHERE c.project_id = ep.id AND c.is_active = 1) AS coste_real_acumulado
        FROM engineering.external_projects ep
        JOIN engineering.dies d ON d.id = ep.die_id
        JOIN master.suppliers s ON s.id = ep.supplier_id
        JOIN box00_adn.companies comp ON comp.id = ep.company_id
        LEFT JOIN box00_adn.staff staff ON staff.id = ep.created_by
        WHERE ep.id = ? AND ep.is_active = 1
    AND {rls_sql}
    """
    result = db.execute_query(sql, [str(project_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Proyecto externo no encontrado")
    return result[0]

@router.post("/", status_code=201)
@catch_api_errors
def create_external_project(
    data: ExternalProjectCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Crear nuevo proyecto externo. Genera project_code automático con secuencia."""
    # Validar tipos
    if data.project_type not in _VALID_PROJECT_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de proyecto no válido: {data.project_type}")
    if data.relationship_type not in _VALID_RELATIONSHIP_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de relación no válido: {data.relationship_type}")

    # Generar project_code con secuencia
    seq_val = db.execute_scalar("SELECT NEXT VALUE FOR engineering.seq_external_project")
    project_code = f"EXT-{seq_val:05d}"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, project_code NVARCHAR(50));
        INSERT INTO engineering.external_projects
            (company_id, project_code, project_name, die_id, supplier_id,
             country_code, supplier_contact, supplier_email,
             project_type, relationship_type, budget_eur,
             currency_code, exchange_rate, payment_terms,
             planned_start, planned_delivery, specs_version, created_by)
        OUTPUT INSERTED.id, INSERTED.project_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, project_code FROM @tmp;
    """
    params = [
        current_user["company_id"], project_code, data.project_name,
        str(data.die_id), str(data.supplier_id),
        data.country_code.upper(), data.supplier_contact, data.supplier_email,
        data.project_type, data.relationship_type, data.budget_eur,
        data.currency_code, data.exchange_rate, data.payment_terms,
        data.planned_start, data.planned_delivery, data.specs_version,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Proyecto externo creado: %s '%s' por %s",
        project_code, data.project_name, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "project_code": result[0]["project_code"]}

@router.put("/{project_id}")
@catch_api_errors
def update_external_project(
    project_id: UUID,
    data: ExternalProjectUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Actualizar proyecto externo."""
    _get_project_or_404(db, project_id)

    updates = []
    params = []

    # Campos actualizables con validación
    _simple_fields = {
        "project_name", "supplier_contact", "supplier_email",
        "budget_eur", "actual_cost_eur", "currency_code", "exchange_rate",
        "payment_terms", "planned_start", "planned_delivery", "actual_delivery",
        "specs_version", "quality_score", "delivery_score", "overall_notes",
    }

    for field, value in data.model_dump(exclude_unset=True).items():
        if field == "status":
            if value not in _VALID_STATUSES:
                raise HTTPException(status_code=400, detail=f"Estado no válido: {value}")
            updates.append("status = ?")
            params.append(value)
        elif field in _simple_fields:
            updates.append(f"{field} = ?")
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(project_id))

    sql = f"UPDATE engineering.external_projects SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Proyecto externo %s actualizado por %s", project_id, current_user["staff_id"])
    return {"message": "Proyecto actualizado"}

@router.delete("/{project_id}", status_code=204)
@catch_api_errors
def delete_external_project(
    project_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Soft-delete de un proyecto externo (is_active=0) con cascada lógica a hitos."""
    # Verificar que existe y pertenece a la company del usuario (RLS)
    rls_sql, rls_params = rls_company_filter(current_user, "ep.")
    existing = db.execute_query(
        f"SELECT ep.id FROM engineering.external_projects ep WHERE ep.id = ? AND ep.is_active = 1 AND {rls_sql}",
        [str(project_id)] + rls_params,
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Proyecto externo no encontrado")

    # Soft-delete proyecto + cascada lógica a hitos en una sola transacción
    db.execute_non_query(
        "UPDATE engineering.external_project_milestones SET is_active = 0 WHERE project_id = ? AND is_active = 1",
        [str(project_id)],
    )
    db.execute_non_query(
        "UPDATE engineering.external_projects SET is_active = 0 WHERE id = ? AND is_active = 1",
        [str(project_id)],
    )
    logger.info(
        "Proyecto externo %s eliminado (soft-delete, cascada hitos) por %s",
        project_id, current_user["staff_id"],
    )
    # 204 No Content — sin cuerpo de respuesta

# ── Endpoints: Hitos ──────────────────────────────────────────────────────

@router.get("/{project_id}/milestones")
@catch_api_errors
def list_milestones(
    project_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar hitos de un proyecto externo."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    _get_project_or_404(db, project_id)

    sql = f"""
        SELECT m.id, m.milestone_code, m.milestone_name, m.description,
               m.sequence_order, m.planned_date, m.actual_date, m.status,
               m.evidence_required, m.evidence_received, m.evidence_notes,
               m.last_reminder_sent, m.reminder_count,
               m.escalated, m.escalated_at, m.notes, m.created_at,
               CONCAT(esc.first_name, ' ', esc.last_name) AS escalado_a,
               CONCAT(s.first_name, ' ', s.last_name) AS creado_por
        FROM engineering.external_project_milestones m
        LEFT JOIN box00_adn.staff esc ON esc.id = m.escalate_to
        LEFT JOIN box00_adn.staff s ON s.id = m.created_by
        WHERE m.project_id = ? AND m.is_active = 1
        AND {rls_sql}
        ORDER BY m.sequence_order ASC, m.planned_date ASC
    """
    return db.execute_query(sql, [str(project_id)] + rls_params)

@router.post("/{project_id}/milestones", status_code=201)
@catch_api_errors
def create_milestone(
    project_id: UUID,
    data: MilestoneCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Crear hito en un proyecto externo."""
    _get_project_or_404(db, project_id)

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.external_project_milestones
            (project_id, milestone_code, milestone_name, description,
             sequence_order, planned_date, evidence_required,
             escalate_to, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(project_id), data.milestone_code, data.milestone_name,
        data.description, data.sequence_order, data.planned_date,
        1 if data.evidence_required else 0,
        str(data.escalate_to) if data.escalate_to else None,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Hito %s creado en proyecto %s por %s",
        data.milestone_code, project_id, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "message": "Hito creado"}

@router.put("/{project_id}/milestones/{ms_id}")
@catch_api_errors
def update_milestone(
    project_id: UUID,
    ms_id: UUID,
    data: MilestoneUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Actualizar hito de un proyecto externo."""
    _get_project_or_404(db, project_id)

    # Verificar que el hito pertenece al proyecto
    ms = db.execute_query(
        "SELECT id, status FROM engineering.external_project_milestones WHERE id = ? AND project_id = ? AND is_active = 1",
        [str(ms_id), str(project_id)]
    )
    if not ms:
        raise HTTPException(status_code=404, detail="Hito no encontrado")

    updates = []
    params = []

    _updatable = {
        "milestone_name", "description", "planned_date",
        "evidence_notes", "notes",
    }

    for field, value in data.model_dump(exclude_unset=True).items():
        if field == "status":
            if value not in _VALID_MILESTONE_STATUSES:
                raise HTTPException(status_code=400, detail=f"Estado de hito no válido: {value}")
            updates.append("status = ?")
            params.append(value)
        elif field == "evidence_received":
            updates.append("evidence_received = ?")
            params.append(1 if value else 0)
        elif field == "escalate_to":
            updates.append("escalate_to = ?")
            params.append(str(value) if value else None)
        elif field in _updatable:
            updates.append(f"{field} = ?")
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(ms_id))

    sql = f"UPDATE engineering.external_project_milestones SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    return {"message": "Hito actualizado"}

@router.post("/{project_id}/milestones/{ms_id}/complete")
@catch_api_errors
def complete_milestone(
    project_id: UUID,
    ms_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Completar un hito: marca status=completado y actual_date=hoy."""
    _get_project_or_404(db, project_id)

    ms = db.execute_query(
        "SELECT id, status FROM engineering.external_project_milestones WHERE id = ? AND project_id = ? AND is_active = 1",
        [str(ms_id), str(project_id)]
    )
    if not ms:
        raise HTTPException(status_code=404, detail="Hito no encontrado")
    if ms[0]["status"] in ("completado", "cancelado"):
        raise HTTPException(status_code=400, detail=f"Hito ya está en estado '{ms[0]['status']}'")

    sql = """
        UPDATE engineering.external_project_milestones
        SET status = 'completado', actual_date = CAST(SYSDATETIME() AS DATE),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(ms_id)])
    logger.info("Hito %s completado en proyecto %s por %s", ms_id, project_id, current_user["staff_id"])
    return {"message": "Hito completado", "status": "completado"}

@router.post("/{project_id}/milestones/{ms_id}/delay")
@catch_api_errors
def delay_milestone(
    project_id: UUID,
    ms_id: UUID,
    data: DelayMilestone,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Registrar retraso en un hito: actualiza planned_date y marca status=retrasado.
    # TODO migración V657 columnas delay_* — cuando existan delay_reason/delayed_at/delayed_by
    # añadir al UPDATE: delay_reason=?, delayed_at=SYSUTCDATETIME(), delayed_by=?
    """
    _get_project_or_404(db, project_id)

    ms = db.execute_query(
        "SELECT id, status FROM engineering.external_project_milestones WHERE id = ? AND project_id = ? AND is_active = 1",
        [str(ms_id), str(project_id)],
    )
    if not ms:
        raise HTTPException(status_code=404, detail="Hito no encontrado")
    if ms[0]["status"] in ("completado", "cancelado"):
        raise HTTPException(status_code=400, detail=f"No se puede retrasar un hito en estado '{ms[0]['status']}'")

    # UPDATE solo de planned_date y status=retrasado por ahora.
    # TODO migración V657: añadir columnas delay_reason, delayed_at, delayed_by
    # y extender el UPDATE con: delay_reason = ?, delayed_at = SYSUTCDATETIME(), delayed_by = ?
    sql = """
        UPDATE engineering.external_project_milestones
        SET planned_date = ?, status = 'retrasado',
            notes = ISNULL(notes + CHAR(13), '') + ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND project_id = ? AND is_active = 1
    """
    reason_note = f"Retraso registrado: {data.reason}"
    db.execute_non_query(sql, [
        data.new_due_date, reason_note,
        current_user["staff_id"],
        str(ms_id), str(project_id),
    ])
    logger.info(
        "Hito %s retrasado hasta %s en proyecto %s por %s",
        ms_id, data.new_due_date, project_id, current_user["staff_id"],
    )
    return {"ms_id": str(ms_id), "new_due_date": data.new_due_date}

# ── Endpoints: Documentos ─────────────────────────────────────────────────

@router.get("/{project_id}/documents")
@catch_api_errors
def list_documents(
    project_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar documentos de un proyecto externo."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "doc.")
    _get_project_or_404(db, project_id)

    sql = f"""
        SELECT doc.id, doc.document_type, doc.direction, doc.file_path,
               doc.file_name, doc.file_size_bytes, doc.sha256_hash,
               doc.version, doc.description, doc.created_at,
               doc.milestone_id,
               m.milestone_code,
               CONCAT(s.first_name, ' ', s.last_name) AS uploaded_by_name
        FROM engineering.external_project_documents doc
        LEFT JOIN engineering.external_project_milestones m ON m.id = doc.milestone_id
        LEFT JOIN box00_adn.staff s ON s.id = doc.uploaded_by
        WHERE doc.project_id = ? AND doc.is_active = 1
        AND {rls_sql}
        ORDER BY doc.created_at DESC
    """
    return db.execute_query(sql, [str(project_id)] + rls_params)

@router.post("/{project_id}/documents", status_code=201)
@catch_api_errors
async def upload_document(
    project_id: UUID,
    file: UploadFile = File(..., description="Archivo del documento"),
    document_type: str = Form(..., description="Tipo de documento"),
    direction: str = Form(..., description="Dirección: enviado o recibido"),
    milestone_id: Optional[str] = Form(None, description="ID del hito asociado"),
    version: Optional[str] = Form(None, description="Versión del documento"),
    description: Optional[str] = Form(None, description="Descripción"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Subir documento a un proyecto externo (multipart, sha256, direction: enviado/recibido).
    Almacena en storage/external-projects/{project_id}/."""
    _get_project_or_404(db, project_id)

    # Validar tipo y dirección
    if document_type not in _VALID_DOCUMENT_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de documento no válido: '{document_type}'. "
                   f"Válidos: {', '.join(sorted(_VALID_DOCUMENT_TYPES))}",
        )
    if direction not in _VALID_DIRECTIONS:
        raise HTTPException(
            status_code=400,
            detail=f"Dirección no válida: '{direction}'. Válidos: enviado, recibido",
        )

    # Validar archivo
    if not file.filename:
        raise HTTPException(status_code=400, detail="Nombre de archivo requerido")

    _, ext = os.path.splitext(file.filename.lower())

    # Leer contenido
    content = await file.read()
    if len(content) == 0:
        raise HTTPException(status_code=400, detail="Archivo vacío")
    if len(content) > _MAX_FILE_SIZE:
        raise HTTPException(
            status_code=400,
            detail=f"Archivo demasiado grande ({len(content)} bytes). Máximo: {_MAX_FILE_SIZE} bytes",
        )

    # Calcular SHA-256
    sha256 = _compute_sha256(content)

    # Verificar duplicado
    existing = db.execute_scalar(
        """SELECT COUNT(*) FROM engineering.external_project_documents
           WHERE project_id = ? AND sha256_hash = ? AND is_active = 1""",
        [str(project_id), sha256]
    )
    if existing and existing > 0:
        raise HTTPException(status_code=409, detail="Este archivo ya existe (mismo SHA-256 hash)")

    # Crear directorio de destino
    project_dir = os.path.join(_STORAGE_DIR, str(project_id))
    os.makedirs(project_dir, exist_ok=True)

    # Nombre único para el archivo
    unique_name = f"{uuid_mod.uuid4().hex[:12]}{ext}"
    file_path = os.path.join(project_dir, unique_name)
    relative_path = f"storage/external-projects/{str(project_id)}/{unique_name}"

    # Escribir archivo en disco
    try:
        with open(file_path, "wb") as f:
            f.write(content)
    except OSError as e:
        logger.error("Error al guardar documento en %s: %s", file_path, e)
        raise HTTPException(status_code=500, detail="Error al guardar el archivo")

    # Insertar registro en BD
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.external_project_documents
            (project_id, milestone_id, document_type, direction,
             file_path, file_name, file_size_bytes, sha256_hash,
             version, description, uploaded_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(project_id),
        milestone_id if milestone_id else None,
        document_type, direction,
        relative_path, file.filename, len(content), sha256,
        version, description, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)

    logger.info(
        "Documento subido a proyecto %s: %s (%d bytes, SHA=%s, dir=%s) por %s",
        project_id, unique_name, len(content), sha256[:16], direction, current_user["staff_id"],
    )
    return {
        "id": result[0]["id"],
        "file_path": relative_path,
        "sha256_hash": sha256,
        "message": "Documento subido correctamente",
    }

# ── Endpoints: Costes ─────────────────────────────────────────────────────

@router.get("/{project_id}/costs")
@catch_api_errors
def list_costs(
    project_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "c.")
    f"""Listar conceptos de coste de un proyecto externo."""
    _get_project_or_404(db, project_id)

    sql = f"""
        SELECT c.id, c.concept, c.description,
               c.estimated_eur, c.actual_eur,
               c.invoice_ref, c.invoice_date, c.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS creado_por
        FROM engineering.external_project_costs c
        LEFT JOIN box00_adn.staff s ON s.id = c.created_by
        WHERE c.project_id = ? AND c.is_active = 1
        AND {rls_sql}
        ORDER BY c.created_at ASC
    """
    return db.execute_query(sql, [str(project_id)] + rls_params)

@router.post("/{project_id}/costs", status_code=201)
@catch_api_errors
def create_cost(
    project_id: UUID,
    data: CostCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Añadir concepto de coste a un proyecto externo."""
    _get_project_or_404(db, project_id)

    if data.concept not in _VALID_COST_CONCEPTS:
        raise HTTPException(
            status_code=400,
            detail=f"Concepto no válido: '{data.concept}'. "
                   f"Válidos: {', '.join(sorted(_VALID_COST_CONCEPTS))}",
        )

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.external_project_costs
            (project_id, concept, description,
             estimated_eur, actual_eur,
             invoice_ref, invoice_date, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(project_id), data.concept, data.description,
        data.estimated_eur, data.actual_eur,
        data.invoice_ref, data.invoice_date, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Coste '%s' añadido a proyecto %s por %s",
        data.concept, project_id, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "message": "Concepto de coste añadido"}
