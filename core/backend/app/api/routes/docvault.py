"""Rutas API para DocVault - PaverBD v27
Gestor documental tipo DocuWare: repositorios, documentos versionados,
vinculos polimorfico, workflow de aprobacion, tags y busqueda."""
import hashlib
import logging
import os
import uuid as uuid_mod
from datetime import datetime
from typing import Any, Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File, Form, Body
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.config import settings
from app.api.dependencies import get_current_user, require_permission, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# -- Constantes --
_VALID_DOC_TYPES = {
    "plano", "informe", "certificado", "contrato", "manual", "procedimiento",
    "instruccion", "ficha_tecnica", "foto", "video", "programa_cnc",
    "archivo_cad", "hoja_calculo", "presentacion", "acta", "oferta",
    "albaran", "factura", "pedido", "reclamacion", "otro",
}
_VALID_STATUSES = {"borrador", "en_revision", "aprobado", "publicado", "obsoleto", "archivado"}
_VALID_CONFIDENTIALITIES = {"publico", "interno", "confidencial", "restringido"}
_VALID_ENTITY_TYPES = {
    "troquel", "componente", "pieza", "cliente", "proveedor", "of", "ot",
    "proyecto_externo", "lote_material", "maquina", "personal",
    "oferta", "pedido", "ncr", "amfe", "reunion", "otro",
}
_VALID_LINK_TYPES = {"vinculado", "generado_por", "evidencia", "adjunto", "referencia"}
_MAX_FILE_SIZE = 100 * 1024 * 1024  # 100 MB

# -- Schemas --
class DocumentUpdate(BaseModel):
    title: Optional[str] = Field(None, min_length=3, max_length=300)
    description: Optional[str] = Field(None, max_length=500)
    document_type: Optional[str] = None
    confidentiality: Optional[str] = None

class LinkCreate(BaseModel):
    entity_type: str
    entity_id: UUID
    link_type: str = Field("vinculado")

class TagCreate(BaseModel):
    tag: str = Field(..., min_length=1, max_length=50)

class WorkflowStepCreate(BaseModel):
    approver_id: UUID
    role_required: Optional[str] = None

class WorkflowCreate(BaseModel):
    steps: list[WorkflowStepCreate] = Field(..., min_length=1)

# -- Helpers --
@catch_api_errors
def _compute_sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()

@catch_api_errors
def _get_document_or_404(db: Database, doc_id: UUID) -> dict:
    result = db.execute_query(
        "SELECT id, company_id, repository_id, current_version, status FROM maintenance.documents WHERE id = ? AND is_active = 1",
        [str(doc_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Documento no encontrado")
    return result[0]

@catch_api_errors
def _generate_doc_number(db: Database) -> str:
    year = datetime.now().year
    seq = db.execute_scalar("SELECT NEXT VALUE FOR docvault.seq_document_number")
    return f"DOC-{year}-{seq:05d}"

# ============================================================================
# TIPOS Y CATÁLOGOS
# ============================================================================

@router.get("/types")
@catch_api_errors
def list_document_types(
    current_user: dict = Depends(get_current_user),
):
    """Listar tipos de documento válidos, estados, confidencialidades y tipos de entidad."""
    return {
        "document_types": sorted(_VALID_DOC_TYPES),
        "statuses": sorted(_VALID_STATUSES),
        "confidentialities": sorted(_VALID_CONFIDENTIALITIES),
        "entity_types": sorted(_VALID_ENTITY_TYPES),
        "link_types": sorted(_VALID_LINK_TYPES),
    }

# ============================================================================
# REPOSITORIOS
# ============================================================================

@router.get("/repositories")
@catch_api_errors
def list_repositories(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    f"""Listar repositorios activos (archivadores)."""
    sql = f"""
        SELECT r.id, r.repo_code, r.repo_name, r.description,
               r.storage_base_path, r.icon, r.sort_order,
               r.retention_years, r.auto_archive_months,
               (SELECT COUNT(*) FROM maintenance.documents d WHERE d.repository_id = r.id AND d.is_active = 1) AS document_count
        FROM docvault.repositories r
        WHERE r.is_active = 1
        AND {rls_sql}
        ORDER BY r.sort_order
    """
    return db.execute_query(sql, [] + rls_params)

# ============================================================================
# DOCUMENTOS - CRUD
# ============================================================================

@router.get("/documents")
@catch_api_errors
def list_documents(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    repository_id: Optional[str] = None,
    document_type: Optional[str] = None,
    status: Optional[str] = None,
    confidentiality: Optional[str] = None,
    q: Optional[str] = Query(None, description="Busqueda texto en titulo/descripcion/tags"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar documentos con filtros."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "t.")
    conditions = ["d.is_active = 1"]
    params: list = []

    if repository_id:
        conditions.append("d.repository_id = ?")
        params.append(repository_id)
    if document_type:
        if document_type not in _VALID_DOC_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo no valido: {document_type}")
        conditions.append("d.document_type = ?")
        params.append(document_type)
    if status:
        if status not in _VALID_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no valido: {status}")
        conditions.append("d.status = ?")
        params.append(status)
    if confidentiality:
        if confidentiality not in _VALID_CONFIDENTIALITIES:
            raise HTTPException(status_code=400, detail=f"Confidencialidad no valida: {confidentiality}")
        conditions.append("d.confidentiality = ?")
        params.append(confidentiality)
    if q:
        like_pattern = f"%{q}%"
        conditions.append("""(d.title LIKE ? OR d.description LIKE ?
            OR EXISTS (SELECT 1 FROM docvault.document_tags t WHERE t.document_id = d.id AND t.tag LIKE ?))""")
        params.extend([like_pattern, like_pattern, like_pattern])

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT d.id, d.document_number, d.title, d.description,
               d.document_type, d.status, d.confidentiality,
               d.current_version, d.file_name, d.file_extension,
               d.file_size_bytes, d.created_at, d.modified_at,
               r.repo_code, r.repo_name,
               CONCAT(u.first_name, ' ', u.last_name) AS subido_por,
               (SELECT STRING_AGG(t.tag, ', ') FROM docvault.document_tags t WHERE t.document_id = d.id) AS tags
        FROM maintenance.documents d
        JOIN docvault.repositories r ON r.id = d.repository_id
        JOIN box00_adn.staff u ON u.id = d.uploaded_by
        WHERE {where}
        AND {rls_sql}
        ORDER BY d.modified_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])

    items = db.execute_query(sql, params)

    # Total count
    count_sql = f"SELECT COUNT(*) FROM maintenance.documents d WHERE {where}"
    total = db.execute_scalar(count_sql, params[:-2] + rls_params) or 0

    return {"items": items, "total": total, "page": page, "page_size": page_size}

@router.get("/documents/{doc_id}")
@catch_api_errors
def get_document(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de documento con versiones, vinculos, tags y workflow."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    sql = """
        SELECT d.*,
               r.repo_code, r.repo_name, r.storage_base_path,
               CONCAT(u.first_name, ' ', u.last_name) AS subido_por,
               CONCAT(a.first_name, ' ', a.last_name) AS aprobado_por_nombre,
               comp.name AS empresa
        FROM maintenance.documents d
        JOIN docvault.repositories r ON r.id = d.repository_id
        JOIN box00_adn.companies comp ON comp.id = d.company_id
        JOIN box00_adn.staff u ON u.id = d.uploaded_by
        LEFT JOIN box00_adn.staff a ON a.id = d.approved_by
        WHERE d.id = ? AND d.is_active = 1
    """
    result = db.execute_query(sql, [str(doc_id)])
    if not result:
        raise HTTPException(status_code=404, detail="Documento no encontrado")

    doc = result[0]

    # Versiones
    sql_versions = (
        "SELECT dv.id, dv.version_number, dv.change_description,"
        " dv.file_path, dv.file_name, dv.file_size_bytes, dv.sha256_hash,"
        " dv.uploaded_at,"
        " CONCAT(s.first_name, ' ', s.last_name) AS uploaded_by_name"
        " FROM docvault.document_versions dv"
        " JOIN box00_adn.staff s ON s.id = dv.uploaded_by"
        " WHERE dv.document_id = ?"
        " AND " + rls_sql +
        " ORDER BY dv.version_number DESC"
    )
    doc["versions"] = db.execute_query(sql_versions, [str(doc_id)] + rls_params)

    # Vinculos
    sql_links = (
        "SELECT dl.id, dl.entity_type, dl.entity_id, dl.link_type, dl.created_at,"
        " CONCAT(s.first_name, ' ', s.last_name) AS created_by_name"
        " FROM docvault.document_links dl"
        " LEFT JOIN box00_adn.staff s ON s.id = dl.created_by"
        " WHERE dl.document_id = ?"
        " AND " + rls_sql +
        " ORDER BY dl.created_at DESC"
    )
    doc["links"] = db.execute_query(sql_links, [str(doc_id)] + rls_params)

    # Tags
    doc["tags"] = db.execute_query(
        "SELECT id, tag FROM docvault.document_tags WHERE document_id = ? ORDER BY tag",
        [str(doc_id)]
    )

    # Workflow
    sql_workflow = (
        "SELECT aw.id, aw.step_order, aw.status, aw.decision_date, aw.comments,"
        " aw.role_required,"
        " CONCAT(s.first_name, ' ', s.last_name) AS approver_name"
        " FROM docvault.approval_workflow aw"
        " JOIN box00_adn.staff s ON s.id = aw.approver_id"
        " WHERE aw.document_id = ?"
        " AND " + rls_sql +
        " ORDER BY aw.step_order"
    )
    doc["workflow"] = db.execute_query(sql_workflow, [str(doc_id)] + rls_params)

    return doc

@router.post("/documents", status_code=201)
@catch_api_errors
async def upload_document(
    file: UploadFile = File(..., description="Archivo del documento"),
    repository_id: str = Form(..., description="UUID del repositorio"),
    title: str = Form(..., min_length=3, max_length=300),
    description: Optional[str] = Form(None),
    document_type: str = Form("otro"),
    confidentiality: str = Form("interno"),
    company_id: Optional[Any] = Form(None),
    tags: Optional[str] = Form(None, description="Tags separados por coma"),
    entity_type: Optional[str] = Form(None),
    entity_id: Optional[str] = Form(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Subir nuevo documento al DocVault."""
    if document_type not in _VALID_DOC_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo no valido: {document_type}")
    if confidentiality not in _VALID_CONFIDENTIALITIES:
        raise HTTPException(status_code=400, detail=f"Confidencialidad no valida: {confidentiality}")

    # Validar repositorio
    repo = db.execute_query(
        "SELECT id, storage_base_path FROM docvault.repositories WHERE id = ? AND is_active = 1",
        [repository_id]
    )
    if not repo:
        raise HTTPException(status_code=404, detail="Repositorio no encontrado")

    if not file.filename:
        raise HTTPException(status_code=400, detail="Nombre de archivo requerido")

    _, ext = os.path.splitext(file.filename.lower())

    content = await file.read()
    if len(content) == 0:
        raise HTTPException(status_code=400, detail="Archivo vacio")
    if len(content) > _MAX_FILE_SIZE:
        raise HTTPException(status_code=400, detail=f"Archivo demasiado grande. Maximo: {_MAX_FILE_SIZE} bytes")

    sha256 = _compute_sha256(content)
    doc_number = _generate_doc_number(db)

    # Crear directorio
    storage_base = repo[0]["storage_base_path"]
    full_storage = os.path.join(settings.STORAGE_ROOT, storage_base.replace("storage/", ""))
    os.makedirs(full_storage, exist_ok=True)

    unique_name = f"{uuid_mod.uuid4().hex[:12]}{ext}"
    file_path = os.path.join(full_storage, unique_name)
    relative_path = f"{storage_base}{unique_name}"

    try:
        with open(file_path, "wb") as f:
            f.write(content)
    except OSError as e:
        logger.error("Error al guardar documento en %s: %s", file_path, e)
        raise HTTPException(status_code=500, detail="Error al guardar el archivo")

    # Insertar documento
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.documents
            (company_id, document_number, repository_id, title, description,
             document_type, confidentiality, current_version,
             file_path, file_name, file_extension, file_size_bytes,
             mime_type, sha256_hash, status, uploaded_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?, ?, ?, 'borrador', ?)
                SELECT id FROM @tmp;
    """
    params = [
        company_id, doc_number, repository_id, title, description,
        document_type, confidentiality,
        relative_path, file.filename, ext if ext else None, len(content),
        file.content_type or "application/octet-stream", sha256,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    doc_id = result[0]["id"]

    # Insertar version 1
    db.execute_non_query("""
        INSERT INTO docvault.document_versions
            (document_id, version_number, change_description, file_path, file_name,
             file_size_bytes, sha256_hash, uploaded_by)
        VALUES (?, 1, N'Version inicial', ?, ?, ?, ?, ?)
    """, [str(doc_id), relative_path, file.filename, len(content), sha256, current_user["staff_id"]])

    # Tags
    if tags:
        for tag in [t.strip() for t in tags.split(",") if t.strip()]:
            db.execute_non_query(
                "INSERT INTO docvault.document_tags (document_id, tag) VALUES (?, ?)",
                [str(doc_id), tag[:50]]
            )

    # Vincular entidad si se proporcionó
    if entity_type and entity_id:
        if entity_type in _VALID_ENTITY_TYPES:
            db.execute_non_query("""
                INSERT INTO docvault.document_links (document_id, entity_type, entity_id, created_by)
                VALUES (?, ?, ?, ?)
            """, [str(doc_id), entity_type, entity_id, current_user["staff_id"]])

    logger.info(
        "Documento %s subido: '%s' (%s, %d bytes) por %s",
        doc_number, title, document_type, len(content), current_user["staff_id"],
    )
    return {
        "id": doc_id,
        "document_number": doc_number,
        "message": "Documento subido correctamente",
    }

@router.put("/documents/{doc_id}")
@catch_api_errors
def update_document(
    doc_id: UUID,
    data: DocumentUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Actualizar metadatos de un documento."""
    _get_document_or_404(db, doc_id)

    updates = []
    params: list = []

    if data.title is not None:
        updates.append("title = ?")
        params.append(data.title)
    if data.description is not None:
        updates.append("description = ?")
        params.append(data.description)
    if data.document_type is not None:
        if data.document_type not in _VALID_DOC_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo no valido: {data.document_type}")
        updates.append("document_type = ?")
        params.append(data.document_type)
    if data.confidentiality is not None:
        if data.confidentiality not in _VALID_CONFIDENTIALITIES:
            raise HTTPException(status_code=400, detail=f"Confidencialidad no valida: {data.confidentiality}")
        updates.append("confidentiality = ?")
        params.append(data.confidentiality)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(doc_id))

    sql = f"UPDATE maintenance.documents SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Documento %s actualizado por %s", doc_id, current_user["staff_id"])
    return {"message": "Documento actualizado"}

# ============================================================================
# NUEVA VERSION
# ============================================================================

@router.post("/documents/{doc_id}/new-version", status_code=201)
@catch_api_errors
async def upload_new_version(
    doc_id: UUID,
    file: UploadFile = File(..., description="Archivo nueva version"),
    change_description: Optional[str] = Form(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Subir nueva version de un documento."""
    doc = _get_document_or_404(db, doc_id)

    if not file.filename:
        raise HTTPException(status_code=400, detail="Nombre de archivo requerido")

    _, ext = os.path.splitext(file.filename.lower())
    content = await file.read()
    if len(content) == 0:
        raise HTTPException(status_code=400, detail="Archivo vacio")
    if len(content) > _MAX_FILE_SIZE:
        raise HTTPException(status_code=400, detail="Archivo demasiado grande")

    sha256 = _compute_sha256(content)
    new_version = doc["current_version"] + 1

    # Obtener storage path del repositorio
    repo = db.execute_query(
        "SELECT storage_base_path FROM docvault.repositories WHERE id = ?",
        [str(doc["repository_id"])]
    )
    storage_base = repo[0]["storage_base_path"]
    full_storage = os.path.join(settings.STORAGE_ROOT, storage_base.replace("storage/", ""))
    os.makedirs(full_storage, exist_ok=True)

    unique_name = f"{uuid_mod.uuid4().hex[:12]}{ext}"
    file_path = os.path.join(full_storage, unique_name)
    relative_path = f"{storage_base}{unique_name}"

    try:
        with open(file_path, "wb") as f:
            f.write(content)
    except OSError as e:
        logger.error("Error al guardar version en %s: %s", file_path, e)
        raise HTTPException(status_code=500, detail="Error al guardar el archivo")

    # Insertar version
    db.execute_non_query("""
        INSERT INTO docvault.document_versions
            (document_id, version_number, change_description, file_path, file_name,
             file_size_bytes, sha256_hash, uploaded_by)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    """, [
        str(doc_id), new_version, change_description,
        relative_path, file.filename, len(content), sha256,
        current_user["staff_id"],
    ])

    # Actualizar documento principal
    db.execute_non_query("""
        UPDATE maintenance.documents
        SET current_version = ?, file_path = ?, file_name = ?, file_extension = ?,
            file_size_bytes = ?, sha256_hash = ?, mime_type = ?,
            modified_at = SYSDATETIME(), modified_by = ?,
            status = CASE WHEN status = 'aprobado' THEN 'en_revision' ELSE status END
        WHERE id = ?
    """, [
        new_version, relative_path, file.filename, ext,
        len(content), sha256, file.content_type or "application/octet-stream",
        current_user["staff_id"], str(doc_id),
    ])

    logger.info("Documento %s: nueva version v%d por %s", doc_id, new_version, current_user["staff_id"])
    return {"version_number": new_version, "message": f"Version {new_version} subida"}

# ============================================================================
# APROBAR / ARCHIVAR
# ============================================================================

@router.post("/documents/{doc_id}/approve")
@catch_api_errors
def approve_document(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.approve")),
):
    """Aprobar un documento."""
    doc = _get_document_or_404(db, doc_id)
    if doc["status"] not in ("borrador", "en_revision"):
        raise HTTPException(status_code=400, detail=f"No se puede aprobar un documento en estado '{doc['status']}'")

    db.execute_non_query("""
        UPDATE maintenance.documents
        SET status = 'aprobado', approved_by = ?, approved_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [current_user["staff_id"], current_user["staff_id"], str(doc_id)])

    # Actualizar workflow steps del approver
    db.execute_non_query("""
        UPDATE docvault.approval_workflow
        SET status = 'aprobado', decision_date = SYSDATETIME()
        WHERE document_id = ? AND approver_id = ? AND status = 'pendiente'
    """, [str(doc_id), current_user["staff_id"]])

    logger.info("Documento %s aprobado por %s", doc_id, current_user["staff_id"])
    return {"message": "Documento aprobado"}

@router.post("/documents/{doc_id}/archive")
@catch_api_errors
def archive_document(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Archivar un documento."""
    _get_document_or_404(db, doc_id)

    db.execute_non_query("""
        UPDATE maintenance.documents
        SET status = 'archivado', archived_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [current_user["staff_id"], str(doc_id)])

    logger.info("Documento %s archivado por %s", doc_id, current_user["staff_id"])
    return {"message": "Documento archivado"}

# ============================================================================
# VERSIONES
# ============================================================================

@router.get("/documents/{doc_id}/versions")
@catch_api_errors
def list_versions(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dv.")
    f"""Listar versiones de un documento."""
    _get_document_or_404(db, doc_id)
    sql = f"""
        SELECT dv.id, dv.version_number, dv.change_description,
               dv.file_path, dv.file_name, dv.file_size_bytes, dv.sha256_hash,
               dv.uploaded_at,
               CONCAT(s.first_name, ' ', s.last_name) AS uploaded_by_name
        FROM docvault.document_versions dv
        JOIN box00_adn.staff s ON s.id = dv.uploaded_by
        WHERE dv.document_id = ?
        AND {rls_sql}
        ORDER BY dv.version_number DESC
    """
    return db.execute_query(sql, [str(doc_id)] + rls_params)

# ============================================================================
# VINCULOS
# ============================================================================

@router.get("/documents/{doc_id}/links")
@catch_api_errors
def list_links(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dl.")
    f"""Listar vinculos de un documento."""
    _get_document_or_404(db, doc_id)
    sql = f"""
        SELECT dl.id, dl.entity_type, dl.entity_id, dl.link_type, dl.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS created_by_name
        FROM docvault.document_links dl
        LEFT JOIN box00_adn.staff s ON s.id = dl.created_by
        WHERE dl.document_id = ?
        AND {rls_sql}
        ORDER BY dl.created_at DESC
    """
    return db.execute_query(sql, [str(doc_id)] + rls_params)

@router.post("/documents/{doc_id}/links", status_code=201)
@catch_api_errors
def add_link(
    doc_id: UUID,
    data: LinkCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Vincular documento a una entidad."""
    _get_document_or_404(db, doc_id)

    if data.entity_type not in _VALID_ENTITY_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de entidad no valido: {data.entity_type}")
    if data.link_type not in _VALID_LINK_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de vinculo no valido: {data.link_type}")

    existing = db.execute_scalar(
        """SELECT COUNT(*) FROM docvault.document_links
           WHERE document_id = ? AND entity_type = ? AND entity_id = ?""",
        [str(doc_id), data.entity_type, str(data.entity_id)]
    )
    if existing and existing > 0:
        raise HTTPException(status_code=409, detail="Este vinculo ya existe")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO docvault.document_links (document_id, entity_type, entity_id, link_type, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    result = db.execute_query(sql, [
        str(doc_id), data.entity_type, str(data.entity_id), data.link_type, current_user["staff_id"],
    ])
    logger.info("Vinculo creado: doc %s -> %s:%s por %s", doc_id, data.entity_type, data.entity_id, current_user["staff_id"])
    return {"id": result[0]["id"], "message": "Vinculo creado"}

# ============================================================================
# TAGS
# ============================================================================

@router.get("/documents/{doc_id}/tags")
@catch_api_errors
def list_tags(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Listar tags de un documento."""
    _get_document_or_404(db, doc_id)
    return db.execute_query(
        f"SELECT id, tag FROM docvault.document_tags WHERE document_id = ? AND {rls_sql} ORDER BY tag",
        [str(doc_id)] + rls_params
    )

@router.post("/documents/{doc_id}/tags", status_code=201)
@catch_api_errors
def add_tag(
    doc_id: UUID,
    data: TagCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Anadir tag a un documento."""
    _get_document_or_404(db, doc_id)

    existing = db.execute_scalar(
        "SELECT COUNT(*) FROM docvault.document_tags WHERE document_id = ? AND tag = ?",
        [str(doc_id), data.tag]
    )
    if existing and existing > 0:
        raise HTTPException(status_code=409, detail="Este tag ya existe")

    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
           INSERT INTO docvault.document_tags (document_id, tag)
           OUTPUT INSERTED.id INTO @tmp
           VALUES (?, ?);
           SELECT id FROM @tmp;""",
        [str(doc_id), data.tag]
    )
    return {"id": result[0]["id"], "message": "Tag anadido"}

@router.delete("/documents/{doc_id}/tags/{tag_id}")
@catch_api_errors
def remove_tag(
    doc_id: UUID,
    tag_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Quitar tag de un documento."""
    tag = db.execute_query(
        "SELECT id FROM docvault.document_tags WHERE id = ? AND document_id = ?",
        [str(tag_id), str(doc_id)]
    )
    if not tag:
        raise HTTPException(status_code=404, detail="Tag no encontrado")

    db.execute_non_query("DELETE FROM docvault.document_tags WHERE id = ?", [str(tag_id)])
    return {"message": "Tag eliminado"}

# ============================================================================
# WORKFLOW
# ============================================================================

@router.get("/documents/{doc_id}/workflow")
@catch_api_errors
def get_workflow(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "aw.")
    f"""Ver workflow de aprobacion de un documento."""
    _get_document_or_404(db, doc_id)
    sql = f"""
        SELECT aw.id, aw.step_order, aw.status, aw.decision_date, aw.comments,
               aw.role_required,
               aw.approver_id,
               CONCAT(s.first_name, ' ', s.last_name) AS approver_name
        FROM docvault.approval_workflow aw
        JOIN box00_adn.staff s ON s.id = aw.approver_id
        WHERE aw.document_id = ?
        AND {rls_sql}
        ORDER BY aw.step_order
    """
    return db.execute_query(sql, [str(doc_id)] + rls_params)

@router.post("/documents/{doc_id}/workflow", status_code=201)
@catch_api_errors
def define_workflow(
    doc_id: UUID,
    data: WorkflowCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Definir pasos de aprobacion para un documento."""
    _get_document_or_404(db, doc_id)

    # Limpiar workflow existente
    db.execute_non_query(
        "DELETE FROM docvault.approval_workflow WHERE document_id = ?",
        [str(doc_id)]
    )

    for i, step in enumerate(data.steps, start=1):
        db.execute_non_query("""
            INSERT INTO docvault.approval_workflow
                (document_id, step_order, approver_id, role_required, status)
            VALUES (?, ?, ?, ?, 'pendiente')
        """, [str(doc_id), i, str(step.approver_id), step.role_required])

    # Poner documento en revision
    db.execute_non_query(
        "UPDATE maintenance.documents SET status = 'en_revision', modified_at = SYSDATETIME(), modified_by = ? WHERE id = ?",
        [current_user["staff_id"], str(doc_id)]
    )

    logger.info("Workflow definido para doc %s: %d pasos por %s", doc_id, len(data.steps), current_user["staff_id"])
    return {"message": f"Workflow definido con {len(data.steps)} pasos"}

# ============================================================================
# BUSQUEDA
# ============================================================================

@router.get("/search")
@catch_api_errors
def search_documents(
    q: str = Query(..., min_length=2, description="Texto de busqueda"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Busqueda de documentos usando v_document_search."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    like_pattern = f"%{q}%"
    offset = (page - 1) * page_size

    sql = f"""
        SELECT document_number, title, description,
               document_type, status, confidentiality,
               current_version, file_name, file_extension,
               file_size_bytes, created_at, approved_at,
               repo_code, repo_name,
               subido_por, aprobado_por, empresa, tags,
               num_vinculos, num_versiones
        FROM docvault.v_document_search
        WHERE title LIKE ? OR description LIKE ? OR tags LIKE ?
              OR document_number LIKE ? OR file_name LIKE ?
        AND {rls_sql}
        ORDER BY created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    return db.execute_query(sql, [
        like_pattern, like_pattern, like_pattern,
        like_pattern, like_pattern,
        offset, page_size,
    ] + rls_params)

# ── Report Templates (Mig 099) ──────────────────────────────────────

@router.get("/report-templates")
@catch_api_errors
def list_report_templates(
    category: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista las plantillas de informes disponibles."""
    sql = """
        SELECT id, template_code, template_name, description, category,
               output_format, parameters_json, is_active, created_at
        FROM docvault.report_templates WHERE is_active = 1
    """
    params = []
    if category:
        sql += " AND category = ?"
        params.append(category)
    sql += " ORDER BY category, template_name"
    return db.execute_query(sql, params)

@router.get("/report-templates/{template_id}")
@catch_api_errors
def get_report_template(
    template_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtiene detalle de una plantilla de informe."""
    rows = db.execute_query(
        """SELECT id, template_code, template_name, description, category, output_format,
               template_file_path, sql_query, parameters_json, header_logo_path,
               is_active, created_by, created_at, modified_at
        FROM docvault.report_templates WHERE id = ? AND is_active = 1""",
        [template_id],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Plantilla no encontrada")
    return rows[0]

class ReportGenerateRequest(BaseModel):
    """Parametros para generar un informe desde plantilla."""
    model_config = {"extra": "allow"}

@router.post("/reports/generate", status_code=201)
@catch_api_errors
def generate_report_endpoint(
    template_id: str = Query(...),
    parameters: ReportGenerateRequest = ReportGenerateRequest(),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Genera un informe a partir de una plantilla."""
    from app.services.report_generator_service import generate_report
    result = generate_report(
        db, template_id, parameters.model_dump(),
        generated_by=current_user.get("staff_id"),
    )
    if result.get("status") == "failed":
        raise HTTPException(status_code=500, detail=result.get("error", "Error generando informe"))
    return result

@router.get("/reports/generated")
@catch_api_errors
def list_generated_reports(
    template_id: Optional[str] = Query(None),
    limit: int = Query(20, ge=1, le=100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista los informes generados."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "gr.")
    sql = f"""
        SELECT gr.id, gr.report_title, gr.output_format, gr.file_size_bytes,
               gr.generation_status, gr.generation_time_ms, gr.generated_at,
               rt.template_code, rt.template_name, rt.category
        FROM docvault.generated_reports gr
        JOIN docvault.report_templates rt ON rt.id = gr.template_id
        WHERE {rls_sql}
    """
    params = list(rls_params)
    if template_id:
        sql += " AND gr.template_id = ?"
        params.append(template_id)
    sql += " ORDER BY gr.generated_at DESC OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY"
    params.append(limit)
    return db.execute_query(sql, params)

@router.get("/reports/download/{report_id}")
@catch_api_errors
def download_report(
    report_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Descarga un informe generado."""
    from fastapi.responses import FileResponse
    # RLS: el informe debe pertenecer a la empresa del usuario (cierra IDOR; Biblia 4)
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        f"SELECT file_path, report_title, output_format FROM docvault.generated_reports WHERE id = ? AND {rls_sql}",
        [report_id, *rls_params],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Informe no encontrado")
    row = rows[0]
    file_path = row["file_path"]
    if not file_path or not os.path.exists(file_path):
        raise HTTPException(status_code=404, detail="Archivo no encontrado en disco")
    return FileResponse(
        path=file_path,
        filename=f"{row['report_title']}.{row['output_format']}",
        media_type="application/octet-stream",
    )
