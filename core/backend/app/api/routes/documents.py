"""Rutas API para Gestion Documental - PaverBD v27
Sistema polimorfico tipo Docuware: documentos vinculados a cualquier entidad
(componentes, fases, OFs, incidencias, troqueles).
Soporta versionado, tags, busqueda y multiples tipos de archivo."""
import os
import re
import hashlib
import mimetypes
import logging
from typing import Optional
from uuid import UUID, uuid4
from datetime import datetime
from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File, Form
from fastapi.responses import FileResponse
from pydantic import BaseModel
from app.config import settings
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.services.file_naming_service import FileNamingService
from pathlib import Path
import shutil
import uuid as uuid_mod
from app.api.error_handler_fixed import catch_api_errors
from app.services.retry_patterns import NetworkRecoveryStrategy, FileIORecoveryStrategy
from app.exceptions import DependencyFailureError, FileIOError

logger = logging.getLogger(__name__)
router = APIRouter()
network_retry_strategy = NetworkRecoveryStrategy()
fileio_retry_strategy = FileIORecoveryStrategy()

VALID_ENTITY_TYPES = {
    "component_def", "component_instance", "of_component",
    "of_component_phase", "of_incident", "manufacturing_order", "die"
}

VALID_DOCUMENT_TYPES = {
    "drawing", "process_sheet", "certificate", "photo", "video",
    "quality_report", "delivery_note", "purchase_order", "material_cert",
    "route_sheet", "inspection_report", "subcontract_order", "other"
}

ALLOWED_EXTENSIONS = {
    ".pdf", ".jpg", ".jpeg", ".png", ".gif", ".bmp", ".tiff",
    ".mp4", ".avi", ".mov", ".mkv",
    ".doc", ".docx", ".xls", ".xlsx", ".ppt", ".pptx",
    ".txt", ".csv", ".zip", ".rar", ".7z",
    ".dwg", ".dxf", ".step", ".stp", ".stl", ".wkf",
}


class DocumentUpdate(BaseModel):
    tags: Optional[str] = None
    description: Optional[str] = None
    document_type: Optional[str] = None


@router.post("/upload", status_code=201)
@catch_api_errors
async def upload_document(
    entity_type: str = Form(...),
    entity_id: str = Form(...),
    document_type: str = Form(...),
    file: UploadFile = File(...),
    tags: Optional[str] = Form(None),
    description: Optional[str] = Form(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Subir documento vinculado a una entidad."""
    # Validate entity_type
    if entity_type not in VALID_ENTITY_TYPES:
        raise HTTPException(400, f"entity_type invalido. Validos: {VALID_ENTITY_TYPES}")

    # Validate document_type
    if document_type not in VALID_DOCUMENT_TYPES:
        raise HTTPException(400, f"document_type invalido. Validos: {VALID_DOCUMENT_TYPES}")

    # Validate extension
    _, ext = os.path.splitext(file.filename or "")
    ext = ext.lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(400, f"Extension no permitida: {ext}")

    # Read content with hard size limit
    MAX_FILE_SIZE = 50 * 1024 * 1024  # 50MB hard limit
    content = await file.read()
    file_size = len(content)
    if file_size > MAX_FILE_SIZE:
        raise HTTPException(400, f"Archivo demasiado grande: {file_size} bytes (máximo {MAX_FILE_SIZE})")
    await file.seek(0)  # Reset file pointer

    # Validate size (configurable)
    max_bytes = getattr(settings, "MAX_DOCUMENT_SIZE_MB", 50) * 1024 * 1024
    if file_size > max_bytes:
        raise HTTPException(
            400,
            f"Archivo demasiado grande: {file_size / (1024*1024):.1f}MB. "
            f"Maximo: {getattr(settings, 'MAX_DOCUMENT_SIZE_MB', 500)}MB"
        )

    # SHA-256
    file_hash = hashlib.sha256(content).hexdigest()

    # Determine MIME type
    mime_type = file.content_type or mimetypes.guess_type(file.filename or "")[0] or "application/octet-stream"

    # Create directory
    doc_dir = os.path.join(
        settings.STORAGE_ROOT,
        getattr(settings, "DOCUMENTS_DIR", "documents"),
        entity_type,
        entity_id
    )
    os.makedirs(doc_dir, exist_ok=True)

    # Write file — sanitize filename
    safe_name = re.sub(r'[^\w\-_. ]', '', (file.filename or "file"))
    safe_name = safe_name.strip()[:200]  # max 200 chars
    if not safe_name or safe_name.startswith('.'):
        safe_name = f"upload_{uuid4().hex[:8]}"
    disk_name = f"{file_hash[:12]}_{safe_name}"
    file_path_relative = f"{entity_type}/{entity_id}/{disk_name}"
    full_path = os.path.join(doc_dir, disk_name)

    with open(full_path, "wb") as f:
        f.write(content)

    # Insert record with retry
    async def perform_insert_document():
        company_id = current_user.get("company_id", 20)
        result = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO maintenance.documents
                (company_id, entity_type, entity_id, file_name, file_path,
                 file_size_bytes, file_hash_sha256, mime_type, file_extension,
                 document_type, tags, description, uploaded_by)
            OUTPUT INSERTED.id INTO @tmp
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    SELECT id FROM @tmp;
        """, [
            company_id, entity_type, entity_id, file.filename, file_path_relative,
            file_size, file_hash, mime_type, ext,
            document_type, tags, description, current_user["staff_id"],
        ])
        logger.info("Document uploaded: %s for %s/%s (%d bytes)",
                    file.filename, entity_type, entity_id, file_size)
        return {
            "id": result[0]["id"],
            "file_name": file.filename,
            "file_size_bytes": file_size,
            "file_hash": file_hash,
            "document_type": document_type,
            "entity_type": entity_type,
            "entity_id": entity_id,
            "version": 1,
        }

    try:
        result = await fileio_retry_strategy.execute_with_retry(
            perform_insert_document,
            operation_name="upload_document"
        )
    except FileIOError as e:
        logger.error(f"Document upload failed: {e.detail}")
        raise HTTPException(status_code=503, detail="File I/O unavailable")

    return result


@router.get("/")
@catch_api_errors
def list_documents(
    entity_type: Optional[str] = None,
    entity_id: Optional[str] = None,
    document_type: Optional[str] = None,
    tags: Optional[str] = None,
    search: Optional[str] = None,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Buscar documentos con filtros."""
    conditions = ["d.is_active = 1", "d.is_current_version = 1"]
    params = []

    # RLS: filtro por company_id
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if entity_type:
        conditions.append("d.entity_type = ?")
        params.append(entity_type)
    if entity_id:
        conditions.append("d.entity_id = ?")
        params.append(entity_id)
    if document_type:
        conditions.append("d.document_type = ?")
        params.append(document_type)
    if tags:
        conditions.append("d.tags LIKE ?")
        params.append(f"%{tags}%")
    if search:
        conditions.append("(d.file_name LIKE ? OR d.description LIKE ?)")
        params.extend([f"%{search}%", f"%{search}%"])

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    # Count
    count = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.documents d WHERE " + where, params
    )

    # Fetch
    params_fetch = params + [offset, page_size]
    sql_docs_list = (
        "SELECT d.id, d.entity_type, d.entity_id, d.file_name, d.file_size_bytes,"
        " d.mime_type, d.file_extension, d.document_type, d.tags, d.description,"
        " d.version, d.is_current_version,"
        " d.uploaded_by,"
        " ISNULL(st.first_name, '') + ' ' + ISNULL(st.last_name, '') AS uploaded_by_name,"
        " d.created_at"
        " FROM maintenance.documents d"
        " LEFT JOIN box00_adn.staff st ON st.id = d.uploaded_by"
        " WHERE " + where +
        " ORDER BY d.created_at DESC"
        " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    )
    rows = db.execute_query(sql_docs_list, params_fetch)

    return {"total": count or 0, "page": page, "page_size": page_size, "items": rows}


@router.get("/{doc_id}")
@catch_api_errors
def get_document(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener metadatos de un documento."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    sql_doc_detail = (
        "SELECT d.*, ISNULL(st.first_name, '') + ' ' + ISNULL(st.last_name, '') AS uploaded_by_name"
        " FROM maintenance.documents d"
        " LEFT JOIN box00_adn.staff st ON st.id = d.uploaded_by"
        " WHERE d.id = ? AND d.is_active = 1 AND " + rls_sql
    )
    doc = db.execute_query(sql_doc_detail, [str(doc_id)] + rls_params)
    if not doc:
        raise HTTPException(404, "Documento no encontrado")
    return doc[0]


@router.get("/{doc_id}/download")
@catch_api_errors
def download_document(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Descargar archivo de documento."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    doc = db.execute_query(
        "SELECT d.file_name, d.file_path, d.mime_type FROM maintenance.documents d WHERE d.id = ? AND d.is_active = 1 AND " + rls_sql,
        [str(doc_id)] + rls_params
    )
    if not doc:
        raise HTTPException(404, "Documento no encontrado")

    full_path = os.path.join(
        settings.STORAGE_ROOT,
        getattr(settings, "DOCUMENTS_DIR", "documents"),
        doc[0]["file_path"]
    )

    if not os.path.exists(full_path):
        raise HTTPException(404, "Archivo no encontrado en disco")

    return FileResponse(
        full_path,
        filename=doc[0]["file_name"],
        media_type=doc[0]["mime_type"],
    )


@router.put("/{doc_id}")
@catch_api_errors
def update_document(
    doc_id: UUID,
    data: DocumentUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar metadatos de documento (tags, descripcion, tipo)."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    existing = db.execute_query(
        f"SELECT d.id FROM maintenance.documents d WHERE d.id = ? AND d.is_active = 1 AND {rls_sql}",
        [str(doc_id)] + rls_params
    )
    if not existing:
        raise HTTPException(404, "Documento no encontrado")

    updates = []
    params = []
    if data.tags is not None:
        updates.append("tags = ?")
        params.append(data.tags)
    if data.description is not None:
        updates.append("description = ?")
        params.append(data.description)
    if data.document_type is not None:
        if data.document_type not in VALID_DOCUMENT_TYPES:
            raise HTTPException(400, f"document_type invalido")
        updates.append("document_type = ?")
        params.append(data.document_type)

    if not updates:
        raise HTTPException(400, "No hay campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    params.append(str(doc_id))

    db.execute_non_query(
        f"UPDATE maintenance.documents SET {', '.join(updates)} WHERE id = ?",
        params
    )
    return {"message": "Documento actualizado"}


@router.delete("/{doc_id}")
@catch_api_errors
def delete_document(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Eliminar documento (soft-delete)."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    existing = db.execute_query(
        f"SELECT d.id FROM maintenance.documents d WHERE d.id = ? AND d.is_active = 1 AND {rls_sql}",
        [str(doc_id)] + rls_params
    )
    if not existing:
        raise HTTPException(404, "Documento no encontrado")

    db.execute_non_query(
        "UPDATE maintenance.documents SET is_active = 0, modified_at = SYSDATETIME() WHERE id = ?",
        [str(doc_id)]
    )
    return {"message": "Documento eliminado"}


@router.post("/{doc_id}/new-version", status_code=201)
@catch_api_errors
async def upload_new_version(
    doc_id: UUID,
    file: UploadFile = File(...),
    description: Optional[str] = Form(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Subir nueva version de un documento existente."""
    # Get current document
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    current_doc = db.execute_query(
        f"""SELECT d.id, d.entity_type, d.entity_id, d.document_type, d.tags, d.version
           FROM maintenance.documents d WHERE d.id = ? AND d.is_active = 1 AND {rls_sql}""",
        [str(doc_id)] + rls_params
    )
    if not current_doc:
        raise HTTPException(404, "Documento no encontrado")

    doc = current_doc[0]

    # Validate extension
    _, ext = os.path.splitext(file.filename or "")
    ext = ext.lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(400, f"Extension no permitida: {ext}")

    # Read and hash
    content = await file.read()
    file_size = len(content)
    file_hash = hashlib.sha256(content).hexdigest()
    mime_type = file.content_type or mimetypes.guess_type(file.filename or "")[0] or "application/octet-stream"

    # Write file
    doc_dir = os.path.join(
        settings.STORAGE_ROOT,
        getattr(settings, "DOCUMENTS_DIR", "documents"),
        doc["entity_type"],
        str(doc["entity_id"])
    )
    os.makedirs(doc_dir, exist_ok=True)
    safe_name = re.sub(r'[^\w\-_. ]', '', (file.filename or "file"))
    safe_name = safe_name.strip()[:200]
    if not safe_name or safe_name.startswith('.'):
        safe_name = f"upload_{uuid4().hex[:8]}"
    disk_name = f"{file_hash[:12]}_{safe_name}"
    file_path_relative = f"{doc['entity_type']}/{doc['entity_id']}/{disk_name}"
    full_path = os.path.join(doc_dir, disk_name)

    with open(full_path, "wb") as f:
        f.write(content)

    # Mark current version as not current & insert new version with retry
    async def perform_new_version():
        db.execute_non_query(
            "UPDATE maintenance.documents SET is_current_version = 0, modified_at = SYSDATETIME() WHERE id = ?",
            [str(doc_id)]
        )

        # Insert new version
        new_version = doc["version"] + 1
        company_id = current_user.get("company_id", 20)
        result = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO maintenance.documents
                (company_id, entity_type, entity_id, file_name, file_path,
                 file_size_bytes, file_hash_sha256, mime_type, file_extension,
                 document_type, tags, description, version, is_current_version,
                 previous_version_id, uploaded_by)
            OUTPUT INSERTED.id INTO @tmp
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)
                    SELECT id FROM @tmp;
        """, [
            company_id, doc["entity_type"], str(doc["entity_id"]),
            file.filename, file_path_relative,
            file_size, file_hash, mime_type, ext,
            doc["document_type"], doc["tags"], description,
            new_version, str(doc_id), current_user["staff_id"],
        ])

        logger.info("New version %d uploaded for document %s", new_version, doc_id)

        return {
            "id": result[0]["id"],
            "file_name": file.filename,
            "version": new_version,
            "previous_version_id": str(doc_id),
        }

    try:
        result = await fileio_retry_strategy.execute_with_retry(
            perform_new_version,
            operation_name="upload_new_version"
        )
    except FileIOError as e:
        logger.error(f"New version upload failed: {e.detail}")
        raise HTTPException(status_code=503, detail="File I/O unavailable")

    return result


@router.get("/{doc_id}/versions")
@catch_api_errors
def list_versions(
    doc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar todas las versiones de un documento."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")

    # Find the root document (follow previous_version_id chain or find by entity)
    doc = db.execute_query(
        "SELECT d.entity_type, d.entity_id, d.file_name FROM maintenance.documents d WHERE d.id = ? AND d.is_active = 1 AND " + rls_sql,
        [str(doc_id)] + rls_params
    )
    if not doc:
        raise HTTPException(404, "Documento no encontrado")

    # Find all versions for same entity + similar filename
    sql_versions = (
        "SELECT d.id, d.file_name, d.file_size_bytes, d.version, d.is_current_version,"
        " d.previous_version_id,"
        " ISNULL(st.first_name, '') + ' ' + ISNULL(st.last_name, '') AS uploaded_by_name,"
        " d.created_at"
        " FROM maintenance.documents d"
        " LEFT JOIN box00_adn.staff st ON st.id = d.uploaded_by"
        " WHERE d.entity_type = ? AND d.entity_id = ? AND d.is_active = 1"
        " AND (d.id = ? OR d.previous_version_id = ? OR"
        " d.id IN (SELECT previous_version_id FROM maintenance.documents WHERE id = ?))"
        " AND " + rls_sql +
        " ORDER BY d.version DESC"
    )
    return db.execute_query(sql_versions, [doc[0]["entity_type"], str(doc[0]["entity_id"]),
          str(doc_id), str(doc_id), str(doc_id)] + rls_params)


@router.post("/upload-with-approval", tags=["documents"])
@catch_api_errors
async def upload_with_approval(
    file: UploadFile = File(...),
    entity_type: str = Form(...),
    entity_id: str = Form(...),
    document_type: str = Form(...),
    current_user: dict = Depends(require_security_level(1)),
    db: Database = Depends(get_db),
):
    """Upload archivo con sugerencia automatica de nombre y aprobación"""
    try:
        # Validate input
        entity_id_uuid = UUID(entity_id)
        valid_types = ["die", "component", "work_order", "component_instance"]
        if entity_type not in valid_types:
            raise HTTPException(400, "Invalid entity_type")

        if document_type not in VALID_DOCUMENT_TYPES:
            raise HTTPException(400, "Invalid document_type")

        # Read file
        content = await file.read()
        file_size_bytes = len(content)

        if file_size_bytes > settings.MAX_UPLOAD_SIZE_MB * 1024 * 1024:
            raise HTTPException(413, "File exceeds max upload size")

        # Extract context and generate suggestion
        naming_service = FileNamingService(db)
        context = naming_service.extract_context_from_request(
            file, entity_type, entity_id_uuid, document_type, current_user,
            file_content=content, file_size=file_size_bytes
        )
        suggested_filename = naming_service.generate_suggested_filename(context, current_user)

        # Save to temp directory
        temp_dir = Path(settings.STORAGE_ROOT) / settings.TEMP_UPLOADS_DIR
        temp_dir.mkdir(parents=True, exist_ok=True)

        upload_attempt_id = str(uuid_mod.uuid4())
        temp_file_path = temp_dir / upload_attempt_id / context.original_filename
        temp_file_path.parent.mkdir(parents=True, exist_ok=True)

        with open(temp_file_path, "wb") as f:
            f.write(content)

        file_submission_id = str(uuid_mod.uuid4())
        company_id = current_user.get("company_id")

        # Insert file_submission record (PENDING)
        insert_query = """
            INSERT INTO maintenance.file_submissions (
                id, company_id, upload_attempt_id, original_filename, mime_type,
                file_size_bytes, file_hash_sha256, die_id, die_code, document_type,
                entity_type, entity_id, suggested_filename, suggested_at,
                suggested_by_user_id, temporary_file_path, approval_status, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, GETDATE(), GETDATE())
        """

        db.execute_non_query(insert_query, (
            file_submission_id, str(company_id), upload_attempt_id,
            context.original_filename, context.mime_type, file_size_bytes,
            context.file_hash_sha256, str(context.die_id) if context.die_id else None,
            context.die_code, document_type, entity_type, str(entity_id_uuid),
            suggested_filename, datetime.now(), str(current_user.get("staff_id")),
            str(temp_file_path), "PENDING",
        ))

        logger.info("File submission created: %s for %s/%s", file_submission_id, entity_type, entity_id)

        return {
            "file_submission_id": file_submission_id,
            "suggested_filename": suggested_filename,
            "original_filename": context.original_filename,
            "context": {
                "die_code": context.die_code,
                "document_type": document_type,
                "entity_type": entity_type,
                "uploader": current_user.get("username"),
            }
        }
    except HTTPException:
        raise
    except Exception as e:
        logger.error("Upload error: %s", str(e))
        raise HTTPException(500, "Upload failed")


@router.post("/{file_submission_id}/approve", tags=["documents"])
@catch_api_errors
async def approve_file_submission(
    file_submission_id: str,
    approved_filename: str = Form(...),
    current_user: dict = Depends(require_security_level(2)),
    db: Database = Depends(get_db),
):
    """Aprueba upload y mueve archivo a storage final. Requiere security_level 2+"""
    try:
        company_id = current_user.get("company_id")

        # Fetch submission with RLS check
        submission_rows = db.execute_query("""
            SELECT id, company_id, entity_type, entity_id, temporary_file_path,
                   file_size_bytes, mime_type, document_type, original_filename
            FROM maintenance.file_submissions
            WHERE id = ? AND company_id = ? AND approval_status = 'PENDING'
        """, (file_submission_id, str(company_id)))

        if not submission_rows:
            raise HTTPException(404, "File submission not found")

        submission = submission_rows[0]

        # Sanitize and validate approved filename
        naming_service = FileNamingService(db)
        approved_filename = naming_service.sanitize_filename(approved_filename)
        is_valid, error_msg = naming_service.validate_filename(approved_filename)

        if not is_valid:
            raise HTTPException(400, f"Invalid filename: {error_msg}")

        # Ensure path safety - prevent ".." traversal
        safe_filename = Path(approved_filename).name

        # Create destination directory (YYYY/MM structure)
        now = datetime.now()
        year = now.strftime("%Y")
        month = now.strftime("%m")
        final_dir = Path(settings.STORAGE_ROOT) / settings.DOCUMENTS_DIR / year / month
        final_dir.mkdir(parents=True, exist_ok=True)

        # Handle filename collision with timestamp suffix (not counter)
        final_file_path = final_dir / safe_filename
        if final_file_path.exists():
            name, ext = safe_filename.rsplit(".", 1) if "." in safe_filename else (safe_filename, "")
            timestamp = now.strftime("%Y%m%d_%H%M%S")
            safe_filename = f"{name}_{timestamp}.{ext}" if ext else f"{name}_{timestamp}"
            final_file_path = final_dir / safe_filename

        # Move file from temp to final
        temp_path = Path(submission["temporary_file_path"])
        if not temp_path.exists():
            raise HTTPException(400, "Temporary file not found")

        shutil.move(str(temp_path), str(final_file_path))

        # Calculate final hash
        with open(final_file_path, "rb") as f:
            final_hash = hashlib.sha256(f.read()).hexdigest()

        # Insert maintenance.documents record
        doc_id = str(uuid_mod.uuid4())
        file_extension = safe_filename.split(".")[-1].lower() if "." in safe_filename else ""
        relative_path = f"{year}/{month}/{safe_filename}"

        # SCHEMA FIX (Group D): Column name mapping for maintenance.documents
        # The table has 'modified_at' instead of 'updated_at' in the actual schema
        insert_doc_query = """
            INSERT INTO maintenance.documents (
                id, company_id, entity_type, entity_id, file_name, file_path,
                file_size_bytes, file_hash_sha256, mime_type, file_extension,
                document_type, uploaded_by, created_at, file_submission_id
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, GETDATE(), ?)
        """

        db.execute_non_query(insert_doc_query, (
            doc_id, str(company_id), submission["entity_type"],
            submission["entity_id"], safe_filename, relative_path,
            submission["file_size_bytes"], final_hash, submission["mime_type"],
            file_extension, submission["document_type"],
            str(current_user.get("staff_id")), file_submission_id,
        ))

        # Update file_submission with RLS filter (AND company_id = ?)
        update_query = """
            UPDATE maintenance.file_submissions
            SET approval_status = 'APPROVED', approved_filename = ?,
                approved_at = GETDATE(), approved_by_user_id = ?, final_file_path = ?,
                updated_at = GETDATE()
            WHERE id = ? AND company_id = ?
        """

        db.execute_non_query(update_query, (
            safe_filename, str(current_user.get("staff_id")), relative_path,
            file_submission_id, str(company_id),
        ))

        logger.info("File submission approved: %s -> %s", file_submission_id, safe_filename)

        return {"document_id": doc_id, "approved_filename": safe_filename}

    except HTTPException:
        raise
    except Exception as e:
        logger.error("Approval error: %s", str(e))
        raise HTTPException(500, "Approval failed")


@router.delete("/{file_submission_id}", tags=["documents"])
@catch_api_errors
async def reject_file_submission(
    file_submission_id: str,
    current_user: dict = Depends(require_security_level(2)),
    db: Database = Depends(get_db),
):
    """Rechaza upload y elimina archivo temporal. Requiere security_level 2+"""
    try:
        company_id = current_user.get("company_id")

        # Fetch submission with RLS check
        submission_rows = db.execute_query("""
            SELECT id, company_id, temporary_file_path
            FROM maintenance.file_submissions
            WHERE id = ? AND company_id = ? AND approval_status = 'PENDING'
        """, (file_submission_id, str(company_id)))

        if not submission_rows:
            raise HTTPException(404, "File submission not found")

        submission = submission_rows[0]

        # Delete temporary file if exists
        temp_path = Path(submission["temporary_file_path"])
        if temp_path.exists():
            try:
                os.remove(temp_path)
                # Try to clean up empty parent directory
                try:
                    temp_path.parent.rmdir()
                except:
                    pass
            except (OSError, IOError, ValueError, TypeError) as e:
                logger.debug("Temp file cleanup data error: %s", str(e))
            except Exception as e:
                logger.warning("Could not delete temp file: %s", e)

        # Update file_submission with RLS filter (AND company_id = ?)
        update_query = """
            UPDATE maintenance.file_submissions
            SET approval_status = 'REJECTED', rejection_reason = ?,
                updated_at = GETDATE()
            WHERE id = ? AND company_id = ?
        """

        db.execute_non_query(update_query, (
            "User rejection", file_submission_id, str(company_id)
        ))

        logger.info("File submission rejected: %s", file_submission_id)
        return {"message": "File submission rejected"}

    except HTTPException:
        raise
    except Exception as e:
        logger.error("Rejection error: %s", str(e))
        raise HTTPException(500, "Rejection failed")


@router.get("/pending-approvals", tags=["documents"])
@catch_api_errors
async def list_pending_approvals(
    page: int = Query(1, ge=1),
    limit: int = Query(20, ge=1, le=100),
    current_user: dict = Depends(require_security_level(1)),
    db: Database = Depends(get_db),
):
    """Lista archivos pendientes de aprobacion para la empresa del usuario actual"""
    try:
        company_id = current_user.get("company_id")
        offset = (page - 1) * limit

        # Get total count
        count_result = db.execute_scalar("""
            SELECT COUNT(*) FROM maintenance.file_submissions
            WHERE company_id = ? AND approval_status = 'PENDING'
        """, (str(company_id),))

        total = count_result or 0

        # Get paginated results
        submissions = db.execute_query("""
            SELECT fs.id, fs.suggested_filename, fs.die_code, fs.document_type,
                   fs.entity_type, fs.original_filename, fs.file_size_bytes,
                   fs.suggested_at, s.first_name, s.last_name
            FROM maintenance.file_submissions fs
            LEFT JOIN box00_adn.staff s ON s.id = fs.suggested_by_user_id
            WHERE fs.company_id = ? AND fs.approval_status = 'PENDING'
            ORDER BY fs.created_at DESC
            OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
        """, (str(company_id), offset, limit))

        return {
            "total": total,
            "page": page,
            "limit": limit,
            "items": [
                {
                    "file_submission_id": str(s["id"]),
                    "suggested_filename": s["suggested_filename"],
                    "die_code": s["die_code"],
                    "document_type": s["document_type"],
                    "original_filename": s["original_filename"],
                    "file_size_bytes": s["file_size_bytes"],
                    "suggested_at": s["suggested_at"],
                    "uploader_name": f"{s.get('first_name', '')} {s.get('last_name', '')}".strip(),
                }
                for s in submissions
            ]
        }

    except HTTPException:
        raise
    except Exception as e:
        logger.error("Error listing pending approvals: %s", str(e))
        raise HTTPException(500, "Error listing pending approvals")


@router.post("/ai/analyze-document/{document_id}", tags=["ai"])
@catch_api_errors
async def analyze_document(
    document_id: str,
    requested_model: str = Form("7b"),
    current_user: dict = Depends(require_security_level(1)),
    db: Database = Depends(get_db),
):
    """Solicita análisis de documento por IA local (7b, 32b, vision). Comparte archivo centralizado"""
    try:
        company_id = current_user.get("company_id")

        # Validate requested_model
        valid_models = ["7b", "32b", "vision", "all"]
        if requested_model not in valid_models:
            raise HTTPException(400, f"Invalid model: {requested_model}")

        # Fetch document with RLS check
        async def fetch_document():
            doc_rows = db.execute_query("""
                SELECT id, company_id, file_path, file_name
                FROM maintenance.documents
                WHERE id = ? AND company_id = ? AND is_active = 1
            """, (document_id, str(company_id)))
            return doc_rows

        try:
            doc_rows = await network_retry_strategy.execute_with_retry(
                fetch_document,
                operation_name="analyze_document_fetch"
            )
        except DependencyFailureError as e:
            logger.error(f"Document fetch failed after retries: {e.detail}")
            raise HTTPException(status_code=503, detail="Document service temporarily unavailable")

        if not doc_rows:
            raise HTTPException(404, "Document not found")

        doc = doc_rows[0]

        # Insert analysis task (PENDING)
        task_id = str(uuid_mod.uuid4())
        insert_query = """
            INSERT INTO ai.document_analysis_tasks (
                id, company_id, document_id, requested_model, status,
                requested_by_user_id, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, GETDATE(), GETDATE())
        """

        async def create_task():
            db.execute_non_query(insert_query, (
                task_id, str(company_id), document_id,
                requested_model, "PENDING", str(current_user.get("staff_id"))
            ))
            return task_id

        try:
            created_task_id = await network_retry_strategy.execute_with_retry(
                create_task,
                operation_name="analyze_document_create_task"
            )
        except DependencyFailureError as e:
            logger.error(f"Task creation failed after retries: {e.detail}")
            raise HTTPException(status_code=503, detail="Task creation service temporarily unavailable")

        logger.info("Analysis task created: %s for document %s (model: %s)",
                   created_task_id, document_id, requested_model)

        return {
            "analysis_task_id": created_task_id,
            "status": "PENDING",
            "document_id": document_id,
            "file_name": doc["file_name"],
            "file_path": doc["file_path"],
            "requested_model": requested_model,
        }

    except HTTPException:
        raise
    except Exception as e:
        logger.error("Error creating analysis task: %s", str(e))
        raise HTTPException(500, "Error creating analysis task")


@router.get("/ai/analysis-result/{analysis_task_id}", tags=["ai"])
@catch_api_errors
async def get_analysis_result(
    analysis_task_id: str,
    current_user: dict = Depends(require_security_level(1)),
    db: Database = Depends(get_db),
):
    """Obtiene resultado del análisis de documento por IA"""
    try:
        company_id = current_user.get("company_id")

        async def fetch_result():
            result_rows = db.execute_query("""
                SELECT id, company_id, document_id, requested_model, status,
                       analysis_result, confidence_score, error_message, processing_time_ms,
                       completed_at
                FROM ai.document_analysis_tasks
                WHERE id = ? AND company_id = ?
            """, (analysis_task_id, str(company_id)))
            return result_rows

        try:
            result_rows = await network_retry_strategy.execute_with_retry(
                fetch_result,
                operation_name="get_analysis_result_fetch"
            )
        except DependencyFailureError as e:
            logger.error(f"Analysis result fetch failed after retries: {e.detail}")
            raise HTTPException(status_code=503, detail="Analysis result service temporarily unavailable")

        if not result_rows:
            raise HTTPException(404, "Analysis task not found")

        result = result_rows[0]

        return {
            "analysis_task_id": str(result["id"]),
            "document_id": str(result["document_id"]),
            "requested_model": result["requested_model"],
            "status": result["status"],
            "analysis_result": result["analysis_result"],
            "confidence_score": result["confidence_score"],
            "error_message": result["error_message"],
            "processing_time_ms": result["processing_time_ms"],
            "completed_at": result["completed_at"],
        }

    except HTTPException:
        raise
    except Exception as e:
        logger.error("Error fetching analysis result: %s", str(e))
        raise HTTPException(500, "Error fetching analysis result")
