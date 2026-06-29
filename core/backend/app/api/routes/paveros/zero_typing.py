"""
paveros/zero_typing.py — Zero-Typing IA: solicitud y resolucion de datos maestros.

Implementa la norma constitucional Zero-Typing (ADR-004 Decisions 20+21):
  - El operario NUNCA escribe texto libre en columnas FK.
  - Si el dato no existe en el maestro, la operacion se BLOQUEA.
  - El sistema escala automaticamente al responsable (SLA 15 min via
    master.notification_routes).
  - El responsable resuelve (crea el dato maestro) y desbloquea.

Ambos endpoints llaman a Stored Procedures de BD para garantizar
atomicidad y que los triggers de notificacion se disparen correctamente.

Endpoints:
  POST /paveros/zero-typing/request-master-data   -> sp_request_master_data
  POST /paveros/zero-typing/resolve/{request_id}  -> sp_resolve_master_data_request
"""
import logging

from fastapi import APIRouter, Depends, HTTPException

from app.api.dependencies import get_current_user, require_permission
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import (
    ZeroTypingRequestPayload,
    ZeroTypingRequestResponse,
    ZeroTypingResolvePayload,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/zero-typing/request-master-data",
    response_model=ZeroTypingRequestResponse,
    status_code=201,
    summary="Solicitar alta de dato maestro (Zero-Typing)",
    description=(
        "Llama a sp_request_master_data. Crea un registro en master.master_data_requests "
        "y notifica al responsable via master.notification_routes (SLA 15 min). "
        "Este endpoint es el unico camino valido cuando una operacion queda bloqueada "
        "porque un dato no existe en el maestro (norma Zero-Typing constitucional ADR-004)."
    ),
)
@handle_api_error
@catch_api_errors
def request_master_data(
    data: ZeroTypingRequestPayload,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """
    Crea una solicitud de dato maestro via SP.
    El SP sp_request_master_data:
      1. Inserta en master.master_data_requests (status=pending).
      2. Dispara notificacion al responsable segun master.notification_routes.
      3. Devuelve el request_id para seguimiento.
    """
    result = db.execute_query(
        """EXEC master.sp_request_master_data
               @table_name = ?,
               @requested_value = ?,
               @context_description = ?,
               @triggered_by_operation = ?,
               @requested_by = ?""",
        [
            data.table_name,
            data.requested_value,
            data.context_description,
            data.triggered_by_operation,
            current_user.get("staff_id"),
        ],
    )

    if result:
        row = result[0]
        return ZeroTypingRequestResponse(
            request_id=row.get("request_id"),
            status=row.get("status", "pending"),
            message=row.get("message"),
        )

    return ZeroTypingRequestResponse(
        status="pending",
        message="Solicitud registrada. El responsable sera notificado en menos de 15 minutos.",
    )


@router.post(
    "/zero-typing/resolve/{request_id}",
    response_model=ZeroTypingRequestResponse,
    summary="Resolver solicitud de dato maestro (Responsable)",
    description=(
        "Llama a sp_resolve_master_data_request. Solo el responsable designado "
        "en master.notification_routes puede resolver (permiso masters.write). "
        "Si resolution='approved', created_master_id debe contener el UUID del "
        "registro creado en la tabla maestra correspondiente. "
        "El SP cierra la solicitud y puede desbloquear operaciones pendientes."
    ),
)
@handle_api_error
@catch_api_errors
def resolve_master_data_request(
    request_id: str,
    data: ZeroTypingResolvePayload,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("masters.write")),
):
    """
    Resuelve una solicitud de dato maestro via SP.
    El SP sp_resolve_master_data_request:
      1. Valida que el request_id existe y esta en estado pending/in_review.
      2. Actualiza master.master_data_requests con la resolucion.
      3. Si approved y created_master_id != NULL, registra el vinculo.
      4. Devuelve el resultado.
    """
    result = db.execute_query(
        """EXEC master.sp_resolve_master_data_request
               @request_id = ?,
               @resolution = ?,
               @resolution_notes = ?,
               @created_master_id = ?,
               @resolved_by = ?""",
        [
            request_id,
            data.resolution,
            data.resolution_notes,
            str(data.created_master_id) if data.created_master_id else None,
            current_user.get("staff_id"),
        ],
    )

    if result:
        row = result[0]
        return ZeroTypingRequestResponse(
            request_id=row.get("request_id"),
            status=row.get("status", data.resolution),
            message=row.get("message"),
        )

    return ZeroTypingRequestResponse(
        status=data.resolution,
        message=f"Solicitud {request_id} resuelta como '{data.resolution}'.",
    )
