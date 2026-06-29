"""
paveros/component_instances_paveros.py — Extensiones PaverOS sobre engineering.component_instances.

ADR-004 anade a component_instances los campos:
  - quality_status  (quality_hold | approved | rejected) — default quality_hold (Decision 10)
  - manufacturer_id NOT NULL (Decision 13)
  - grinding_offset_mm (Decision 12: regrind requiere medicion)

Este modulo NO reemplaza el router existente de /components; solo expone
los endpoints especificos PaverOS sobre la misma tabla.

Endpoints:
  GET  /paveros/component-instances          — lista filtrable por quality_status
  POST /paveros/component-instances/{id}/release — libera quality_hold (Calidad)
"""
import logging
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import (
    ComponentInstanceQualityReleaseRequest,
    ComponentInstanceResponse,
    QualityStatusEnum,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/component-instances",
    response_model=List[ComponentInstanceResponse],
    summary="Listar instancias de componente (vista PaverOS)",
    description=(
        "Devuelve instancias de engineering.component_instances con los campos "
        "PaverOS: quality_status, manufacturer_id, grinding_offset_mm. "
        "Filtra por quality_status=quality_hold para ver cola de liberacion Calidad. "
        "Aplica RLS por company_id."
    ),
)
@handle_api_error
@catch_api_errors
def list_component_instances(
    quality_status: Optional[str] = Query(
        None,
        description="Filtrar por estado de calidad: quality_hold | approved | rejected",
    ),
    component_def_id: Optional[str] = Query(None, description="UUID definicion de componente"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista instancias de componente con campos PaverOS, filtrable por quality_status."""
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")

    conds = [rls_sql, "ci.is_active = 1"]
    params: list = list(rls_params)

    if quality_status:
        # quality_status real es nvarchar; normalizamos a minusculas para
        # casar con el enum QualityStatusEnum (quality_hold|approved|rejected).
        conds.append("LOWER(ci.quality_status) = LOWER(?)")
        params.append(quality_status)

    if component_def_id:
        conds.append("ci.component_def_id = ?")
        params.append(component_def_id)

    where = " AND ".join(conds)
    # Esquema real engineering.component_instances (STAGING):
    #   - 'barcode'           -> columna real barcode_id
    #   - 'lifecycle_status'  -> columna real status
    #   - 'manufacturer_id'   -> nullable en BD; el modelo exige UUID no-nulo,
    #                            por eso COALESCE a GUID cero (default seguro).
    #   - 'company_id'        -> es uniqueidentifier/NULL en BD; el modelo exige
    #                            int no-nulo, por eso default seguro 0.
    #   - 'quality_status'    -> LOWER para casar con el enum del response_model.
    return db.execute_query(
        f"""SELECT ci.id, ci.component_def_id,
                   ci.barcode_id AS barcode,
                   LOWER(ci.quality_status) AS quality_status,
                   COALESCE(ci.manufacturer_id,
                            CAST('00000000-0000-0000-0000-000000000000' AS uniqueidentifier))
                       AS manufacturer_id,
                   ci.current_length_mm, ci.minimum_safe_length_mm,
                   ci.grinding_offset_mm,
                   ci.status AS lifecycle_status,
                   CAST(0 AS int) AS company_id,
                   ci.created_at
            FROM engineering.component_instances ci
            WHERE {where}
            ORDER BY ci.created_at DESC""",
        params,
    )


@router.post(
    "/component-instances/{instance_id}/release",
    summary="Liberar instancia de quality_hold (Calidad)",
    description=(
        "Cambia quality_status de quality_hold a approved. "
        "Requiere permiso quality.approve (Rol 8 Calidad o Rol 24 Calidad Automotriz IATF). "
        "El trigger tr_quality_release_requires_certificate en BD bloquea la liberacion "
        "si el componente es de origen externo y no tiene certificado adjunto."
    ),
)
@handle_api_error
@catch_api_errors
def release_component_instance(
    instance_id: str,
    data: ComponentInstanceQualityReleaseRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("quality.approve")),
):
    """Libera un component_instance de quality_hold a approved (Calidad)."""
    rows = db.execute_query(
        """SELECT id, LOWER(quality_status) AS quality_status, manufacturer_id
           FROM engineering.component_instances
           WHERE id = ?""",
        [instance_id],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Instancia de componente no encontrada")

    instance = rows[0]
    if instance["quality_status"] != QualityStatusEnum.QUALITY_HOLD.value:
        raise HTTPException(
            status_code=400,
            detail=f"La instancia ya tiene quality_status='{instance['quality_status']}'. "
                   "Solo se puede liberar desde 'quality_hold'.",
        )

    # Actualizar quality_status en BD (el trigger tr_quality_release_requires_role
    # y tr_quality_release_requires_certificate verifican en el nivel SQL).
    # Columnas reales (STAGING): released_by_user_id, released_at,
    # released_certificate_path, modified_at, modified_by.
    db.execute_non_query(
        """UPDATE engineering.component_instances
           SET quality_status = 'approved',
               released_by_user_id = ?,
               released_at = SYSUTCDATETIME(),
               released_certificate_path = ?,
               modified_at = SYSUTCDATETIME(),
               modified_by = ?
           WHERE id = ?""",
        [
            current_user.get("staff_id"),
            str(data.certificate_id) if data.certificate_id else None,
            current_user.get("staff_id"),
            instance_id,
        ],
    )
    return {
        "status": "released",
        "instance_id": instance_id,
        "new_quality_status": "approved",
        "released_by": current_user.get("staff_id"),
    }
