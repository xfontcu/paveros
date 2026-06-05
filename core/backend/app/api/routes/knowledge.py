"""Rutas API para Know-How Universal - PaverBD v27
Gestión de entradas de conocimiento, vínculos, valoraciones y adjuntos.
Búsqueda full-text y know-how contextual para IA."""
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
_VALID_DOMAINS = {
    "diseno", "fabricacion", "mecanizado", "mantenimiento",
    "comercial", "calidad", "produccion", "logistica", "general",
}
_VALID_CATEGORIES = {
    "solucion", "error_recurrente", "truco", "decision",
    "procedimiento", "advertencia", "mejora", "leccion_aprendida",
}
_VALID_SEVERITIES = {"informativa", "importante", "critica"}
_VALID_SOURCE_TYPES = {
    "manual", "cierre_ot", "cierre_incidencia", "reunion",
    "cambio_diseno", "ia", "importacion",
}
_VALID_ENTITY_TYPES = {
    "troquel", "componente", "instancia", "maquina", "cliente",
    "material", "pieza", "proveedor", "of", "ot", "fase", "proceso",
}
_VALID_RELEVANCES = {"directa", "relacionada", "contexto"}
_VALID_ATTACHMENT_TYPES = {
    "documento", "video", "plano_cad", "archivo_visi", "programa_cnc",
    "informe", "foto", "hoja_calculo", "presentacion", "otro",
}

# Directorio base de almacenamiento de adjuntos de know-how
_KNOWLEDGE_STORAGE_DIR = os.path.join(settings.STORAGE_ROOT, "knowledge")
# Tamaño máximo de adjunto: 50 MB
_MAX_FILE_SIZE = 50 * 1024 * 1024

# ── Schemas ───────────────────────────────────────────────────────────────

class KnowledgeEntryCreate(BaseModel):
    """Datos para crear una entrada de conocimiento."""
    company_id: Optional[Any] = None
    title: str = Field(..., min_length=5, max_length=300)
    content: str = Field(..., min_length=10)
    domain: str = Field(..., description="Dominio del conocimiento")
    category: str = Field(..., description="Categoría del conocimiento")
    severity: str = Field("informativa", description="Severidad")
    source_type: str = Field("manual", description="Origen del conocimiento")
    source_id: Optional[UUID] = None
    search_tags: Optional[str] = Field(None, max_length=500)

class KnowledgeEntryUpdate(BaseModel):
    """Datos para actualizar una entrada de conocimiento."""
    title: Optional[str] = Field(None, min_length=5, max_length=300)
    content: Optional[str] = Field(None, min_length=10)
    domain: Optional[str] = None
    category: Optional[str] = None
    severity: Optional[str] = None
    search_tags: Optional[str] = Field(None, max_length=500)

class RatingCreate(BaseModel):
    """Valoración de utilidad de una entrada."""
    score: int = Field(..., ge=1, le=5)
    comment: Optional[str] = Field(None, max_length=300)

class LinkCreate(BaseModel):
    """Vínculo de una entrada a un objeto de negocio."""
    entity_type: str
    entity_id: UUID
    relevance: str = Field("directa")

# ── Helpers ───────────────────────────────────────────────────────────────

@catch_api_errors
def _get_entry_or_404(db: Database, entry_id: UUID) -> dict:
    """Obtiene entrada activa o lanza 404."""
    result = db.execute_query(
        "SELECT id, company_id FROM knowledge.entries WHERE id = ? AND is_active = 1",
        [str(entry_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Entrada de conocimiento no encontrada")
    return result[0]

@catch_api_errors
def _compute_sha256(data: bytes) -> str:
    """Calcula hash SHA-256 de los datos binarios."""
    return hashlib.sha256(data).hexdigest()

# ── Endpoints: CRUD de entradas ──────────────────────────────────────────

@router.get("/")
@catch_api_errors
def list_entries(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    domain: Optional[str] = None,
    category: Optional[str] = None,
    severity: Optional[str] = None,
    is_verified: Optional[bool] = None,
    q: Optional[str] = Query(None, description="Búsqueda por texto en título/contenido/tags"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar entradas de conocimiento con filtros (RLS por company_id)."""
    conditions = ["e.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "e.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # RLS: filtro por company_id del JWT

    if domain:
        if domain not in _VALID_DOMAINS:
            raise HTTPException(status_code=400, detail=f"Dominio no válido: {domain}")
        conditions.append("e.domain = ?")
        params.append(domain)
    if category:
        if category not in _VALID_CATEGORIES:
            raise HTTPException(status_code=400, detail=f"Categoría no válida: {category}")
        conditions.append("e.category = ?")
        params.append(category)
    if severity:
        if severity not in _VALID_SEVERITIES:
            raise HTTPException(status_code=400, detail=f"Severidad no válida: {severity}")
        conditions.append("e.severity = ?")
        params.append(severity)
    if is_verified is not None:
        conditions.append("e.is_verified = ?")
        params.append(1 if is_verified else 0)
    if q:
        # Búsqueda por texto: LIKE como fallback seguro
        like_pattern = f"%{q}%"
        conditions.append("(e.title LIKE ? OR e.content LIKE ? OR e.search_tags LIKE ?)")
        params.extend([like_pattern, like_pattern, like_pattern])

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT e.id, e.title, e.domain, e.category, e.severity,
               e.source_type, e.is_verified, e.usefulness_score, e.rating_count,
               e.view_count, e.search_tags, e.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS autor,
               comp.name AS empresa
        FROM knowledge.entries e
        JOIN box00_adn.staff s ON s.id = e.created_by
        JOIN box00_adn.companies comp ON comp.id = e.company_id
        WHERE {where}
        ORDER BY e.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.get("/search")
@catch_api_errors
def search_entries(
    q: str = Query(..., min_length=2, description="Texto de búsqueda"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Búsqueda full-text de know-how.
    Intenta CONTAINS (full-text index), fallback a LIKE si no está disponible."""
    conditions = ["e.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "e.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # RLS

    # Intentar full-text search con CONTAINS
    # Si falla (catálogo no disponible), fallback a LIKE
    use_fulltext = False
    try:
        ft_check = db.execute_scalar(
            """SELECT COUNT(*) FROM sys.fulltext_indexes
               WHERE object_id = OBJECT_ID('knowledge.entries')"""
        )
        if ft_check and ft_check > 0:
            use_fulltext = True
    except (TypeError, ValueError, KeyError, IndexError) as e:
        logger.debug("Full-text index check error: %s", str(e))
    except Exception as e:
        logger.warning("Knowledge route non-critical error: %s", str(e))

    if use_fulltext:
        # Escapar comillas dobles para CONTAINS
        safe_q = q.replace('"', '""')
        conditions.append(f'CONTAINS((e.title, e.content, e.search_tags), ?)')
        params.append(f'"{safe_q}"')
    else:
        like_pattern = f"%{q}%"
        conditions.append("(e.title LIKE ? OR e.content LIKE ? OR e.search_tags LIKE ?)")
        params.extend([like_pattern, like_pattern, like_pattern])

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT e.id, e.title, e.domain, e.category, e.severity,
               e.source_type, e.is_verified, e.usefulness_score, e.rating_count,
               e.search_tags, e.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS autor
        FROM knowledge.entries e
        JOIN box00_adn.staff s ON s.id = e.created_by
        WHERE {where}
        ORDER BY e.usefulness_score DESC, e.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.get("/context/{entity_type}/{entity_id}")
@catch_api_errors
def get_contextual_knowledge(
    entity_type: str,
    entity_id: UUID,
    limit: int = Query(10, ge=1, le=50),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Know-how contextual para un objeto de negocio (para IA).
    Devuelve entradas vinculadas a la entidad especificada, ordenadas por utilidad."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "el.")
    if entity_type not in _VALID_ENTITY_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de entidad no válido: {entity_type}")

    sql = f"""
        SELECT e.id, e.title, e.content, e.domain, e.category, e.severity,
               e.is_verified, e.usefulness_score, e.rating_count,
               el.relevance,
               CONCAT(s.first_name, ' ', s.last_name) AS autor
        FROM knowledge.entry_links el
        JOIN knowledge.entries e ON e.id = el.entry_id AND e.is_active = 1
        JOIN box00_adn.staff s ON s.id = e.created_by
        WHERE el.entity_type = ? AND el.entity_id = ?
        AND {rls_sql}
        ORDER BY
            CASE el.relevance WHEN 'directa' THEN 1 WHEN 'relacionada' THEN 2 ELSE 3 END,
            ISNULL(e.usefulness_score, 0) DESC,
            e.created_at DESC
        OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY
    """
    return db.execute_query(sql, [entity_type, str(entity_id), limit] + rls_params)

@router.post("/", status_code=201)
@catch_api_errors
def create_entry(
    data: KnowledgeEntryCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.write")),
):
    """Crear nueva entrada de conocimiento."""
    # Validar dominio y categoría
    if data.domain not in _VALID_DOMAINS:
        raise HTTPException(status_code=400, detail=f"Dominio no válido: {data.domain}")
    if data.category not in _VALID_CATEGORIES:
        raise HTTPException(status_code=400, detail=f"Categoría no válida: {data.category}")
    if data.severity not in _VALID_SEVERITIES:
        raise HTTPException(status_code=400, detail=f"Severidad no válida: {data.severity}")
    if data.source_type not in _VALID_SOURCE_TYPES:
        raise HTTPException(status_code=400, detail=f"Origen no válido: {data.source_type}")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO knowledge.entries
            (company_id, title, content, domain, category, severity,
             source_type, source_id, search_tags, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        current_user["company_id"], data.title, data.content,
        data.domain, data.category, data.severity,
        data.source_type, str(data.source_id) if data.source_id else None,
        data.search_tags, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Know-how creado: '%s' (dominio=%s, categoría=%s) por %s",
        data.title, data.domain, data.category, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "message": "Entrada de conocimiento creada"}

# ── Parameterized {entry_id} routes AFTER all specific string routes ────

@router.get("/{entry_id}")
@catch_api_errors
def get_entry(
    entry_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "el.")
    f"""Detalle de una entrada de conocimiento con vínculos y adjuntos."""
    sql = f"""
        SELECT e.*,
               CONCAT(s.first_name, ' ', s.last_name) AS autor,
               CONCAT(sv.first_name, ' ', sv.last_name) AS verificado_por_nombre,
               comp.name AS empresa,
               (SELECT COUNT(*) FROM knowledge.entry_links el WHERE el.entry_id = e.id) AS links_count,
               (SELECT COUNT(*) FROM knowledge.entry_attachments ea WHERE ea.entry_id = e.id AND ea.is_active = 1) AS attachments_count
        FROM knowledge.entries e
        JOIN box00_adn.staff s ON s.id = e.created_by
        LEFT JOIN box00_adn.staff sv ON sv.id = e.verified_by
        JOIN box00_adn.companies comp ON comp.id = e.company_id
        WHERE e.id = ? AND e.is_active = 1
    AND {rls_sql}
    """
    result = db.execute_query(sql, [str(entry_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Entrada de conocimiento no encontrada")

    # Incrementar contador de visualizaciones
    db.execute_non_query(
        "UPDATE knowledge.entries SET view_count = view_count + 1 WHERE id = ?",
        [str(entry_id)]
    )

    return result[0]

@router.put("/{entry_id}")
@catch_api_errors
def update_entry(
    entry_id: UUID,
    data: KnowledgeEntryUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.write")),
):
    """Actualizar entrada de conocimiento."""
    _get_entry_or_404(db, entry_id)

    updates = []
    params = []

    if data.title is not None:
        updates.append("title = ?")
        params.append(data.title)
    if data.content is not None:
        updates.append("content = ?")
        params.append(data.content)
    if data.domain is not None:
        if data.domain not in _VALID_DOMAINS:
            raise HTTPException(status_code=400, detail=f"Dominio no válido: {data.domain}")
        updates.append("domain = ?")
        params.append(data.domain)
    if data.category is not None:
        if data.category not in _VALID_CATEGORIES:
            raise HTTPException(status_code=400, detail=f"Categoría no válida: {data.category}")
        updates.append("category = ?")
        params.append(data.category)
    if data.severity is not None:
        if data.severity not in _VALID_SEVERITIES:
            raise HTTPException(status_code=400, detail=f"Severidad no válida: {data.severity}")
        updates.append("severity = ?")
        params.append(data.severity)
    if data.search_tags is not None:
        updates.append("search_tags = ?")
        params.append(data.search_tags)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(entry_id))

    sql = f"UPDATE knowledge.entries SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Know-how %s actualizado por %s", entry_id, current_user["staff_id"])
    return {"message": "Entrada actualizada"}

@router.delete("/{entry_id}", status_code=204)
@catch_api_errors
def delete_entry(
    entry_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.write")),
):
    """Soft-delete de una entrada de conocimiento (is_active=0)."""
    # Verificar que existe y pertenece a la company del usuario (RLS)
    rls_sql, rls_params = rls_company_filter(current_user, "e.")
    existing = db.execute_query(
        f"SELECT e.id FROM knowledge.entries e WHERE e.id = ? AND e.is_active = 1 AND {rls_sql}",
        [str(entry_id)] + rls_params,
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Entrada de conocimiento no encontrada")

    db.execute_non_query(
        "UPDATE knowledge.entries SET is_active = 0 WHERE id = ? AND is_active = 1",
        [str(entry_id)],
    )
    logger.info("Know-how %s eliminado (soft-delete) por %s", entry_id, current_user["staff_id"])
    # 204 No Content — sin cuerpo de respuesta

# ── Verificación ─────────────────────────────────────────────────────────

@router.post("/{entry_id}/verify")
@catch_api_errors
def verify_entry(
    entry_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.approve")),
):
    """Marcar una entrada como verificada. Requiere permiso knowledge.approve."""
    _get_entry_or_404(db, entry_id)

    sql = """
        UPDATE knowledge.entries
        SET is_verified = 1, verified_by = ?, verified_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        current_user["staff_id"], current_user["staff_id"], str(entry_id),
    ])
    logger.info("Know-how %s verificado por %s", entry_id, current_user["staff_id"])
    return {"message": "Entrada verificada"}

# ── Valoraciones ─────────────────────────────────────────────────────────

@router.post("/{entry_id}/rate")
@catch_api_errors
def rate_entry(
    entry_id: UUID,
    data: RatingCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Valorar la utilidad de una entrada (1-5). Un usuario solo puede valorar una vez."""
    _get_entry_or_404(db, entry_id)

    # Verificar si ya valoró (constraint uq_ker_one_per_user)
    existing = db.execute_scalar(
        "SELECT COUNT(*) FROM knowledge.entry_ratings WHERE entry_id = ? AND staff_id = ?",
        [str(entry_id), current_user["staff_id"]]
    )
    if existing and existing > 0:
        # Actualizar valoración existente
        sql = """
            UPDATE knowledge.entry_ratings
            SET score = ?, comment = ?
            WHERE entry_id = ? AND staff_id = ?
        """
        db.execute_non_query(sql, [
            data.score, data.comment, str(entry_id), current_user["staff_id"],
        ])
        return {"message": "Valoración actualizada"}

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO knowledge.entry_ratings (entry_id, staff_id, score, comment)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    result = db.execute_query(sql, [
        str(entry_id), current_user["staff_id"], data.score, data.comment,
    ])
    return {"id": result[0]["id"], "message": "Valoración registrada"}

# ── Adjuntos ─────────────────────────────────────────────────────────────

@router.get("/{entry_id}/attachments")
@catch_api_errors
def list_attachments(
    entry_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ea.")
    f"""Listar adjuntos de una entrada de conocimiento."""
    _get_entry_or_404(db, entry_id)

    sql = f"""
        SELECT ea.id, ea.file_name, ea.file_path, ea.file_extension,
               ea.file_size_bytes, ea.mime_type, ea.sha256_hash,
               ea.attachment_type, ea.description, ea.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS uploaded_by_name
        FROM knowledge.entry_attachments ea
        JOIN box00_adn.staff s ON s.id = ea.uploaded_by
        WHERE ea.entry_id = ? AND ea.is_active = 1
        AND {rls_sql}
        ORDER BY ea.created_at DESC
    """
    return db.execute_query(sql, [str(entry_id)] + rls_params)

@router.post("/{entry_id}/attachments", status_code=201)
@catch_api_errors
async def upload_attachment(
    entry_id: UUID,
    file: UploadFile = File(..., description="Archivo adjunto"),
    attachment_type: str = Form("documento", description="Tipo de adjunto"),
    description: Optional[str] = Form(None, description="Descripción del adjunto"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.write")),
):
    """Subir adjunto a una entrada de conocimiento.
    El archivo se almacena en storage/knowledge/{entry_id}/ con hash SHA-256."""
    _get_entry_or_404(db, entry_id)

    if attachment_type not in _VALID_ATTACHMENT_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de adjunto no válido: '{attachment_type}'. "
                   f"Válidos: {', '.join(sorted(_VALID_ATTACHMENT_TYPES))}",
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
            detail=f"Archivo demasiado grande ({len(content)} bytes). Máximo: {_MAX_FILE_SIZE} bytes"
        )

    # Calcular SHA-256
    sha256 = _compute_sha256(content)

    # Verificar duplicado
    existing = db.execute_scalar(
        """SELECT COUNT(*) FROM knowledge.entry_attachments
           WHERE entry_id = ? AND sha256_hash = ? AND is_active = 1""",
        [str(entry_id), sha256]
    )
    if existing and existing > 0:
        raise HTTPException(
            status_code=409,
            detail="Este archivo ya existe (mismo SHA-256 hash)"
        )

    # Crear directorio de destino
    entry_dir = os.path.join(_KNOWLEDGE_STORAGE_DIR, str(entry_id))
    os.makedirs(entry_dir, exist_ok=True)

    # Nombre único para el archivo
    unique_name = f"{uuid_mod.uuid4().hex[:12]}{ext}"
    file_path = os.path.join(entry_dir, unique_name)
    relative_path = f"storage/knowledge/{str(entry_id)}/{unique_name}"

    # Escribir archivo en disco
    try:
        with open(file_path, "wb") as f:
            f.write(content)
    except OSError as e:
        logger.error("Error al guardar adjunto en %s: %s", file_path, e)
        raise HTTPException(status_code=500, detail="Error al guardar el archivo")

    # Insertar registro en BD
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO knowledge.entry_attachments
            (entry_id, file_path, file_name, file_extension,
             file_size_bytes, mime_type, sha256_hash,
             attachment_type, description, uploaded_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(entry_id), relative_path, file.filename, ext if ext else None,
        len(content), file.content_type or "application/octet-stream",
        sha256, attachment_type, description, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)

    logger.info(
        "Adjunto subido a know-how %s: %s (%d bytes, SHA=%s) por %s",
        entry_id, unique_name, len(content), sha256[:16], current_user["staff_id"],
    )
    return {
        "id": result[0]["id"],
        "file_path": relative_path,
        "sha256_hash": sha256,
        "message": "Adjunto subido correctamente",
    }

@router.delete("/{entry_id}/attachments/{att_id}")
@catch_api_errors
def deactivate_attachment(
    entry_id: UUID,
    att_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.write")),
):
    """Desactivar adjunto (soft delete). No borra el archivo físico."""
    # Verificar que el adjunto existe y pertenece a la entrada
    attachment = db.execute_query(
        """SELECT id FROM knowledge.entry_attachments
           WHERE id = ? AND entry_id = ? AND is_active = 1""",
        [str(att_id), str(entry_id)]
    )
    if not attachment:
        raise HTTPException(status_code=404, detail="Adjunto no encontrado")

    sql = """
        UPDATE knowledge.entry_attachments
        SET is_active = 0
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [str(att_id)])
    logger.info("Adjunto %s desactivado de know-how %s por %s", att_id, entry_id, current_user["staff_id"])
    return {"message": "Adjunto desactivado"}

# ── Vínculos ─────────────────────────────────────────────────────────────

@router.get("/{entry_id}/links")
@catch_api_errors
def list_links(
    entry_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "el.")
    f"""Listar vínculos de una entrada a objetos de negocio."""
    _get_entry_or_404(db, entry_id)

    sql = f"""
        SELECT el.id, el.entity_type, el.entity_id, el.relevance, el.created_at
        FROM knowledge.entry_links el
        WHERE el.entry_id = ?
        AND {rls_sql}
        ORDER BY
            CASE el.relevance WHEN 'directa' THEN 1 WHEN 'relacionada' THEN 2 ELSE 3 END,
            el.created_at DESC
    """
    return db.execute_query(sql, [str(entry_id)] + rls_params)

@router.post("/{entry_id}/links", status_code=201)
@catch_api_errors
def add_link(
    entry_id: UUID,
    data: LinkCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.write")),
):
    """Añadir vínculo de una entrada a un objeto de negocio."""
    _get_entry_or_404(db, entry_id)

    if data.entity_type not in _VALID_ENTITY_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de entidad no válido: {data.entity_type}")
    if data.relevance not in _VALID_RELEVANCES:
        raise HTTPException(status_code=400, detail=f"Relevancia no válida: {data.relevance}")

    # Verificar duplicado (constraint uq_kel_unique_link)
    existing = db.execute_scalar(
        """SELECT COUNT(*) FROM knowledge.entry_links
           WHERE entry_id = ? AND entity_type = ? AND entity_id = ?""",
        [str(entry_id), data.entity_type, str(data.entity_id)]
    )
    if existing and existing > 0:
        raise HTTPException(status_code=409, detail="Este vínculo ya existe")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO knowledge.entry_links (entry_id, entity_type, entity_id, relevance)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    result = db.execute_query(sql, [
        str(entry_id), data.entity_type, str(data.entity_id), data.relevance,
    ])
    logger.info(
        "Vínculo creado: know-how %s → %s:%s por %s",
        entry_id, data.entity_type, data.entity_id, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "message": "Vínculo creado"}

@router.delete("/{entry_id}/links/{link_id}")
@catch_api_errors
def remove_link(
    entry_id: UUID,
    link_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("knowledge.write")),
):
    """Quitar vínculo de una entrada."""
    # Verificar que el vínculo existe y pertenece a la entrada
    link = db.execute_query(
        "SELECT id FROM knowledge.entry_links WHERE id = ? AND entry_id = ?",
        [str(link_id), str(entry_id)]
    )
    if not link:
        raise HTTPException(status_code=404, detail="Vínculo no encontrado")

    db.execute_non_query("DELETE FROM knowledge.entry_links WHERE id = ?", [str(link_id)])
    logger.info("Vínculo %s eliminado de know-how %s por %s", link_id, entry_id, current_user["staff_id"])
    return {"message": "Vínculo eliminado"}
