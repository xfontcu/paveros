"""Rutas API para Gestión de Imágenes - PaverBD v27
Subida, listado y gestión de imágenes asociadas a entidades del sistema
(troqueles, componentes, piezas, máquinas, etc.)."""
import hashlib
import logging
import os
import uuid as uuid_mod
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File, Form
from fastapi.responses import FileResponse
from app.database import Database, get_db
from app.config import settings
from app.api.dependencies import get_current_user, require_permission
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Tipos válidos ─────────────────────────────────────────────────────────
_VALID_ENTITY_TYPES = {"troquel", "componente", "pieza", "maquina", "instancia", "componente_normalizado"}
_VALID_IMAGE_TYPES = {"foto", "render_3d", "plano", "esquema", "miniatura"}

# Directorio base de almacenamiento de imágenes
_IMAGES_BASE_DIR = os.path.join(settings.STORAGE_ROOT, "images")

# Extensiones permitidas
_ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".tiff", ".svg"}
# Tamaño máximo: 20 MB
_MAX_FILE_SIZE = 20 * 1024 * 1024


@catch_api_errors
def _validate_entity_type(entity_type: str):
    """Valida que el tipo de entidad es válido."""
    if entity_type not in _VALID_ENTITY_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de entidad no válido: '{entity_type}'. "
                   f"Válidos: {', '.join(sorted(_VALID_ENTITY_TYPES))}",
        )


@catch_api_errors
def _get_file_extension(filename: str) -> str:
    """Obtiene y valida la extensión del archivo."""
    _, ext = os.path.splitext(filename.lower())
    if ext not in _ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=400,
            detail=f"Extensión no permitida: '{ext}'. "
                   f"Permitidas: {', '.join(sorted(_ALLOWED_EXTENSIONS))}",
        )
    return ext


@catch_api_errors
def _compute_sha256(data: bytes) -> str:
    """Calcula hash SHA-256 de los datos binarios."""
    return hashlib.sha256(data).hexdigest()


# ── Endpoints ─────────────────────────────────────────────────────────────

@router.get("/{entity_type}/{entity_id}")
@catch_api_errors
def list_images(
    entity_type: str,
    entity_id: UUID,
    image_type: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar imágenes asociadas a una entidad."""
    _validate_entity_type(entity_type)

    conditions = ["ei.entity_type = ?", "ei.entity_id = ?", "ei.is_active = 1"]
    params = [entity_type, str(entity_id)]

    if image_type:
        if image_type not in _VALID_IMAGE_TYPES:
            raise HTTPException(
                status_code=400,
                detail=f"Tipo de imagen no válido: '{image_type}'. "
                       f"Válidos: {', '.join(sorted(_VALID_IMAGE_TYPES))}",
            )
        conditions.append("ei.image_type = ?")
        params.append(image_type)

    where = " AND ".join(conditions)

    sql = f"""
        SELECT ei.id, ei.entity_type, ei.entity_id, ei.image_type,
               ei.file_name, ei.file_path, ei.file_size_bytes,
               ei.mime_type, ei.sha256_hash, ei.is_primary,
               ei.alt_text, ei.sort_order, ei.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS uploaded_by_name
        FROM master.entity_images ei
        LEFT JOIN box00_adn.staff s ON s.id = ei.created_by
        WHERE {where}
        ORDER BY ei.is_primary DESC, ei.sort_order ASC, ei.created_at DESC
    """
    return db.execute_query(sql, params)


@router.post("/{entity_type}/{entity_id}", status_code=201)
@catch_api_errors
async def upload_image(
    entity_type: str,
    entity_id: UUID,
    file: UploadFile = File(..., description="Archivo de imagen"),
    image_type: str = Form("foto", description="Tipo de imagen"),
    alt_text: Optional[str] = Form(None, description="Texto alternativo"),
    is_primary: bool = Form(False, description="Marcar como imagen principal"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("masters.write")),
):
    """Subir una imagen asociada a una entidad.

    El archivo se almacena en storage/images/{entity_type}/{entity_id}/
    Se calcula sha256_hash para detectar duplicados."""
    _validate_entity_type(entity_type)

    if image_type not in _VALID_IMAGE_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de imagen no válido: '{image_type}'. "
                   f"Válidos: {', '.join(sorted(_VALID_IMAGE_TYPES))}",
        )

    # Validar extensión
    if not file.filename:
        raise HTTPException(status_code=400, detail="Nombre de archivo requerido")
    ext = _get_file_extension(file.filename)

    # Leer contenido del archivo
    content = await file.read()
    if len(content) == 0:
        raise HTTPException(status_code=400, detail="Archivo vacío")
    if len(content) > _MAX_FILE_SIZE:
        raise HTTPException(
            status_code=400,
            detail=f"Archivo demasiado grande ({len(content)} bytes). Máximo: {_MAX_FILE_SIZE} bytes"
        )

    # Calcular hash SHA-256
    sha256 = _compute_sha256(content)

    # Verificar duplicado por hash
    existing = db.execute_scalar(
        """SELECT COUNT(*) FROM master.entity_images
           WHERE entity_type = ? AND entity_id = ? AND sha256_hash = ? AND is_active = 1""",
        [entity_type, str(entity_id), sha256]
    )
    if existing and existing > 0:
        raise HTTPException(
            status_code=409,
            detail="Esta imagen ya existe (mismo SHA-256 hash)"
        )

    # Crear directorio de destino
    entity_dir = os.path.join(_IMAGES_BASE_DIR, entity_type, str(entity_id))
    os.makedirs(entity_dir, exist_ok=True)

    # Generar nombre único para el archivo
    unique_name = f"{uuid_mod.uuid4().hex[:12]}{ext}"
    file_path = os.path.join(entity_dir, unique_name)
    relative_path = f"storage/images/{entity_type}/{str(entity_id)}/{unique_name}"

    # Escribir archivo en disco
    try:
        with open(file_path, "wb") as f:
            f.write(content)
    except OSError as e:
        logger.error("Error al guardar imagen en %s: %s", file_path, e)
        raise HTTPException(status_code=500, detail="Error al guardar el archivo")

    # Si es primary, quitar primary de las demás
    if is_primary:
        db.execute_non_query(
            """UPDATE master.entity_images
               SET is_primary = 0, modified_at = SYSDATETIME(), modified_by = ?
               WHERE entity_type = ? AND entity_id = ? AND is_active = 1""",
            [current_user["staff_id"], entity_type, str(entity_id)]
        )

    # Insertar registro en BD
    # SCHEMA FIX (Group D): Removed non-existent alt_text column from master.entity_images insert
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO master.entity_images
            (entity_type, entity_id, image_type, file_name, file_path,
             file_size_bytes, mime_type, sha256_hash, is_primary,
             created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        entity_type, str(entity_id), image_type,
        file.filename, relative_path,
        len(content), file.content_type or "application/octet-stream",
        sha256, 1 if is_primary else 0,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)

    logger.info(
        "Imagen subida: %s/%s/%s (%d bytes, SHA=%s) por %s",
        entity_type, entity_id, unique_name, len(content), sha256[:16],
        current_user["staff_id"],
    )
    return {
        "id": result[0]["id"],
        "file_path": relative_path,
        "sha256_hash": sha256,
        "message": "Imagen subida correctamente",
    }


@router.delete("/{image_id}")
@catch_api_errors
def deactivate_image(
    image_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("masters.write")),
):
    """Desactivar una imagen (soft delete). No borra el archivo físico."""
    # Verificar que existe
    image = db.execute_query(
        "SELECT id, file_path FROM master.entity_images WHERE id = ? AND is_active = 1",
        [str(image_id)]
    )
    if not image:
        raise HTTPException(status_code=404, detail="Imagen no encontrada")

    sql = """
        UPDATE master.entity_images
        SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(image_id)])

    logger.info("Imagen %s desactivada por %s", image_id, current_user["staff_id"])
    return {"message": "Imagen desactivada"}


@router.put("/{image_id}/primary")
@catch_api_errors
def set_primary_image(
    image_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("masters.write")),
):
    """Marcar una imagen como principal. Desmarca las demás de la misma entidad."""
    # Obtener datos de la imagen
    image = db.execute_query(
        """SELECT id, entity_type, entity_id
           FROM master.entity_images WHERE id = ? AND is_active = 1""",
        [str(image_id)]
    )
    if not image:
        raise HTTPException(status_code=404, detail="Imagen no encontrada")

    img = image[0]
    staff_id = current_user["staff_id"]

    # Quitar primary de todas las imágenes de esta entidad
    db.execute_non_query(
        """UPDATE master.entity_images
           SET is_primary = 0, modified_at = SYSDATETIME(), modified_by = ?
           WHERE entity_type = ? AND entity_id = ? AND is_active = 1""",
        [staff_id, img["entity_type"], str(img["entity_id"])]
    )

    # Marcar esta como primary
    db.execute_non_query(
        """UPDATE master.entity_images
           SET is_primary = 1, modified_at = SYSDATETIME(), modified_by = ?
           WHERE id = ? AND is_active = 1""",
        [staff_id, str(image_id)]
    )

    logger.info(
        "Imagen %s marcada como principal para %s/%s por %s",
        image_id, img["entity_type"], img["entity_id"], staff_id,
    )
    return {"message": "Imagen marcada como principal"}


@router.get("/file/{image_id}")
@catch_api_errors
def serve_image_file(
    image_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Servir el archivo de imagen por su ID."""
    image = db.execute_query(
        "SELECT file_path, mime_type, file_name FROM master.entity_images WHERE id = ? AND is_active = 1",
        [str(image_id)]
    )
    if not image:
        raise HTTPException(status_code=404, detail="Imagen no encontrada")

    img = image[0]
    # file_path es relativo: storage/images/componente/{entity_id}/{name}.ext
    # Resolver a ruta absoluta desde el directorio del backend
    backend_root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
    abs_path = os.path.join(backend_root, img["file_path"])

    if not os.path.isfile(abs_path):
        raise HTTPException(status_code=404, detail="Archivo no encontrado en disco")

    return FileResponse(
        path=abs_path,
        media_type=img.get("mime_type", "image/jpeg"),
        filename=img.get("file_name", "image.jpg"),
    )
