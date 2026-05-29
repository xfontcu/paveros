"""Rutas API para Control de Revisiones Pieza/Troquel - PaverBD v27
Versiones de pieza (product_versions) y revisiones de troquel (die_revisions).
Experto #24: 'Cada versión anterior accesible con su historial de producción.'
VISI es fuente de verdad para revisiones de troquel."""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, Request, Response
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.utils.optimistic_locking import validate_if_match_for, set_etag_from_row

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Constantes de validación ──────────────────────────────────────────────
_VALID_CHANGE_REQUESTED_BY = {"cliente", "ingenieria", "calidad", "produccion", "comercial", "otro"}
_VALID_PV_STATUSES = {"borrador", "aprobada", "en_produccion", "obsoleta"}
_VALID_CHANGE_TYPES = {"nueva", "modificacion_menor", "modificacion_mayor", "rediseno"}
_VALID_DR_STATUSES = {"diseno", "fabricacion", "activa", "obsoleta"}


# ── Schemas ───────────────────────────────────────────────────────────────

class ProductVersionCreate(BaseModel):
    """Datos para crear una nueva versión de pieza."""
    version_code: str = Field(..., min_length=1, max_length=20)
    change_reason: str = Field(..., min_length=5, max_length=500)
    change_requested_by: str
    version_date: Optional[str] = None
    plano_file_path: Optional[str] = None
    plano_sha256: Optional[str] = None
    tolerances_json: Optional[str] = None
    meeting_id: Optional[UUID] = None
    notes: Optional[str] = None


class ProductVersionUpdate(BaseModel):
    """Datos para actualizar una versión de pieza."""
    change_reason: Optional[str] = Field(None, min_length=5, max_length=500)
    status: Optional[str] = None
    plano_file_path: Optional[str] = None
    plano_sha256: Optional[str] = None
    tolerances_json: Optional[str] = None
    notes: Optional[str] = None


class DieRevisionCreate(BaseModel):
    """Datos para registrar una revisión de troquel (sincronizada desde VISI)."""
    revision_code: str = Field(..., min_length=1, max_length=20)
    revision_date: Optional[str] = None
    product_version_id: Optional[UUID] = None
    change_description: str = Field(..., min_length=5, max_length=500)
    change_type: str
    components_affected: Optional[str] = None  # JSON
    visi_sync_id: Optional[UUID] = None
    meeting_id: Optional[UUID] = None


# ── Endpoints: Versiones de pieza ─────────────────────────────────────────

@router.get("/products/{product_id}/versions")
@catch_api_errors
def list_product_versions(
    product_id: UUID,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar versiones de una pieza."""
    # RLS: verifica producto existe Y pertenece a la company del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "")
    prod = db.execute_query(
        f"SELECT id FROM engineering.products WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [str(product_id), *rls_params]
    )
    if not prod:
        raise HTTPException(status_code=404, detail="Producto no encontrado")

    conditions = ["pv.product_id = ?", "pv.is_active = 1"]
    params = [str(product_id)]

    if status:
        if status not in _VALID_PV_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no válido: {status}")
        conditions.append("pv.status = ?")
        params.append(status)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT pv.id, pv.change_level, pv.valid_from AS version_date,
               pv.change_reason, pv.change_requested_by, pv.approval_status AS status,
               pv.drawing_url, pv.plano_sha256,
               pv.tolerances_json,
               pv.approved_at, pv.created_at,
               CONCAT(sc.first_name, ' ', sc.last_name) AS creado_por,
               CONCAT(sa.first_name, ' ', sa.last_name) AS aprobado_por
        FROM engineering.product_versions pv
        LEFT JOIN box00_adn.staff sc ON sc.id = pv.created_by
        LEFT JOIN box00_adn.staff sa ON sa.id = pv.approved_by
        WHERE {where}
        ORDER BY pv.version_date DESC, pv.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.post("/products/{product_id}/versions", status_code=201)
@catch_api_errors
def create_product_version(
    product_id: UUID,
    data: ProductVersionCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Crear nueva versión de pieza (motivo, solicitante)."""
    # RLS: verifica producto existe Y pertenece a la company del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "")
    prod = db.execute_query(
        f"SELECT id FROM engineering.products WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [str(product_id), *rls_params]
    )
    if not prod:
        raise HTTPException(status_code=404, detail="Producto no encontrado")

    if data.change_requested_by not in _VALID_CHANGE_REQUESTED_BY:
        raise HTTPException(
            status_code=400,
            detail=f"Solicitante no válido: {data.change_requested_by}. "
                   f"Válidos: {', '.join(sorted(_VALID_CHANGE_REQUESTED_BY))}",
        )

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.product_versions
            (product_id, change_level, valid_from,
             change_reason, change_requested_by,
             drawing_url, plano_sha256, tolerances_json,
             meeting_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ISNULL(?, CAST(SYSDATETIME() AS DATE)),
                ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(product_id), data.version_code, data.version_date,
        data.change_reason, data.change_requested_by,
        data.plano_file_path, data.plano_sha256, data.tolerances_json,
        str(data.meeting_id) if data.meeting_id else None,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Versión de pieza %s creada para producto %s por %s",
        data.version_code, product_id, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "message": "Versión de pieza creada"}


@router.get("/products/versions/{version_id}")
@catch_api_errors
def get_product_version(
    version_id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de versión de pieza con ETag para optimistic locking."""
    rls_sql, rls_params = rls_company_filter(current_user, "p.")
    result = db.execute_query(
        f"""SELECT pv.*
            FROM engineering.product_versions pv
            JOIN engineering.products p ON p.id = pv.product_id
            WHERE pv.id = ? AND pv.is_active = 1 AND {rls_sql}""",
        [str(version_id), *rls_params],
    )
    if not result:
        raise HTTPException(status_code=404, detail="Versión no encontrada")
    return set_etag_from_row(response, result[0], lock_column="row_version")


@router.put("/products/versions/{version_id}")
@catch_api_errors
def update_product_version(
    version_id: UUID,
    data: ProductVersionUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Actualizar versión de pieza.

    Soporta bloqueo optimista via If-Match / ETag (ADR-014).
    Si se envia If-Match y no coincide con el token actual en BD, retorna 409.
    Si no se envia If-Match, se permite la actualizacion con warning en log.
    """
    # Bloqueo optimista: validar If-Match antes de ejecutar el UPDATE
    validate_if_match_for(request, db, "engineering.product_versions", str(version_id))

    # RLS: validar pertenencia via JOIN con engineering.products
    rls_sql, rls_params = rls_company_filter(current_user, "p.")
    existing = db.execute_query(
        f"""SELECT pv.id, pv.approval_status AS status
            FROM engineering.product_versions pv
            JOIN engineering.products p ON p.id = pv.product_id
            WHERE pv.id = ? AND pv.is_active = 1 AND {rls_sql}""",
        [str(version_id), *rls_params]
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Versión no encontrada")

    updates = []
    params = []

    if data.change_reason is not None:
        updates.append("change_reason = ?")
        params.append(data.change_reason)
    if data.status is not None:
        if data.status not in _VALID_PV_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no válido: {data.status}")
        updates.append("approval_status = ?")
        params.append(data.status)
    if data.plano_file_path is not None:
        updates.append("drawing_url = ?")
        params.append(data.plano_file_path)
    if data.plano_sha256 is not None:
        updates.append("plano_sha256 = ?")
        params.append(data.plano_sha256)
    if data.tolerances_json is not None:
        updates.append("tolerances_json = ?")
        params.append(data.tolerances_json)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(version_id))

    sql = f"UPDATE engineering.product_versions SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Versión de pieza %s actualizada por %s", version_id, current_user["staff_id"])
    return {"message": "Versión actualizada"}


@router.post("/products/versions/{version_id}/approve")
@catch_api_errors
def approve_product_version(
    version_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.approve")),
):
    """Aprobar versión de pieza. Requiere permiso engineering.approve."""
    # RLS: validar pertenencia via JOIN con engineering.products
    rls_sql, rls_params = rls_company_filter(current_user, "p.")
    existing = db.execute_query(
        f"""SELECT pv.id, pv.approval_status
            FROM engineering.product_versions pv
            JOIN engineering.products p ON p.id = pv.product_id
            WHERE pv.id = ? AND pv.is_active = 1 AND {rls_sql}""",
        [str(version_id), *rls_params]
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Versión no encontrada")
    if existing[0]["approval_status"] != "borrador":
        raise HTTPException(
            status_code=400,
            detail=f"Solo se pueden aprobar versiones en borrador (actual: {existing[0]['approval_status']})",
        )

    sql = """
        UPDATE engineering.product_versions
        SET approval_status = 'aprobada', approved_by = ?, approved_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        current_user["staff_id"], current_user["staff_id"], str(version_id),
    ])
    logger.info("Versión de pieza %s aprobada por %s", version_id, current_user["staff_id"])
    return {"message": "Versión aprobada", "status": "aprobada"}


# ── Endpoints: Revisiones de troquel ──────────────────────────────────────

@router.get("/dies/{die_id}/revisions")
@catch_api_errors
def list_die_revisions(
    die_id: UUID,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar revisiones del troquel (vienen de VISI)."""
    # RLS: verifica troquel existe Y pertenece a la company del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "")
    die = db.execute_query(
        f"SELECT id FROM engineering.dies WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [str(die_id), *rls_params]
    )
    if not die:
        raise HTTPException(status_code=404, detail="Troquel no encontrado")

    conditions = ["dv.die_id = ?", "dv.is_active = 1"]
    params = [str(die_id)]

    if status:
        if status not in _VALID_DR_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no válido: {status}")
        conditions.append("dv.status = ?")
        params.append(status)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT dv.id, dv.revision_code, dv.revision_date,
               dv.change_description, dv.change_type, dv.status,
               dv.components_affected,
               dv.product_version_id, dv.visi_sync_id,
               dv.approved_at, dv.created_at,
               pv.change_level AS product_version_code,
               CONCAT(sc.first_name, ' ', sc.last_name) AS creado_por,
               CONCAT(sa.first_name, ' ', sa.last_name) AS aprobado_por
        FROM engineering.die_revisions dv
        LEFT JOIN engineering.product_versions pv ON pv.id = dv.product_version_id
        LEFT JOIN box00_adn.staff sc ON sc.id = dv.created_by
        LEFT JOIN box00_adn.staff sa ON sa.id = dv.approved_by
        WHERE {where}
        ORDER BY dv.revision_date DESC, dv.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.post("/dies/{die_id}/revisions", status_code=201)
@catch_api_errors
def create_die_revision(
    die_id: UUID,
    data: DieRevisionCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Registrar revisión del troquel (sincronizada desde VISI)."""
    # RLS: verifica troquel existe Y pertenece a la company del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "")
    die = db.execute_query(
        f"SELECT id FROM engineering.dies WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [str(die_id), *rls_params]
    )
    if not die:
        raise HTTPException(status_code=404, detail="Troquel no encontrado")

    if data.change_type not in _VALID_CHANGE_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de cambio no válido: {data.change_type}. "
                   f"Válidos: {', '.join(sorted(_VALID_CHANGE_TYPES))}",
        )

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.die_revisions
            (die_id, revision_code, revision_date,
             product_version_id, change_description, change_type,
             components_affected, visi_sync_id, meeting_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ISNULL(?, CAST(SYSDATETIME() AS DATE)),
                ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(die_id), data.revision_code, data.revision_date,
        str(data.product_version_id) if data.product_version_id else None,
        data.change_description, data.change_type,
        data.components_affected,
        str(data.visi_sync_id) if data.visi_sync_id else None,
        str(data.meeting_id) if data.meeting_id else None,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Revisión de troquel %s creada para die %s por %s",
        data.revision_code, die_id, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "message": "Revisión de troquel registrada"}


@router.get("/dies/{die_id}/revisions/{rev_id}")
@catch_api_errors
def get_die_revision(
    die_id: UUID,
    rev_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de revisión con componentes afectados."""
    # RLS: filtra via JOIN con engineering.dies
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    sql = f"""
        SELECT dv.*,
               d.die_number,
               pv.change_level AS product_version_code,
               pv.change_reason AS product_change_reason,
               CONCAT(sc.first_name, ' ', sc.last_name) AS creado_por,
               CONCAT(sa.first_name, ' ', sa.last_name) AS aprobado_por,
               vs.visi_file_path, vs.visi_file_hash
        FROM engineering.die_revisions dv
        JOIN engineering.dies d ON d.id = dv.die_id
        LEFT JOIN engineering.product_versions pv ON pv.id = dv.product_version_id
        LEFT JOIN engineering.visi_sync_log vs ON vs.id = dv.visi_sync_id
        LEFT JOIN box00_adn.staff sc ON sc.id = dv.created_by
        LEFT JOIN box00_adn.staff sa ON sa.id = dv.approved_by
        WHERE dv.id = ? AND dv.die_id = ? AND dv.is_active = 1 AND {rls_sql}
    """
    result = db.execute_query(sql, [str(rev_id), str(die_id), *rls_params])
    if not result:
        raise HTTPException(status_code=404, detail="Revisión no encontrada")
    return result[0]


@router.get("/dies/{die_id}/revision-history")
@catch_api_errors
def get_die_revision_history(
    die_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vista completa del historial de revisiones del troquel (usa v_die_version_history)."""
    # RLS: verifica troquel existe Y pertenece a la company del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "")
    die = db.execute_query(
        f"SELECT id, die_number FROM engineering.dies WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [str(die_id), *rls_params]
    )
    if not die:
        raise HTTPException(status_code=404, detail="Troquel no encontrado")

    sql = """
        SELECT die_number, die_version, change_type, change_description,
               version_status, version_date, product_version,
               product_change_reason, product_code, customer_name,
               creado_por, empresa
        FROM engineering.v_die_version_history
        WHERE die_number = ?
        ORDER BY version_date DESC
    """
    return db.execute_query(sql, [die[0]["die_number"]])
