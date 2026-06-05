"""
paveros/master_data_paveros.py — Datos maestros complementarios PaverOS.

Agrupa endpoints de lectura para tablas maestras de soporte:
  - code_translations (reconciliacion Smart-Code <> MDCT)
  - notification_routes (rutas de escalado Zero-Typing)
  - master_data_requests (solicitudes de dato maestro + resolucion)

Los endpoints de resolucion de master_data_requests que llaman a SPs
estan en zero_typing.py. Aqui se expone solo la lectura y el historial.

Endpoints:
  GET  /paveros/code-translations
  GET  /paveros/notification-routes
  GET  /paveros/master-data-requests            ?status=pending
  POST /paveros/master-data-requests/{id}/resolve  -> llama SP (alias de zero_typing)
"""
import logging
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_current_user, require_permission
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import (
    CodeTranslationResponse,
    MasterDataRequestResponse,
    MasterDataResolveRequest,
    NotificationRouteResponse,
    ZeroTypingRequestResponse,
)

logger = logging.getLogger(__name__)
router = APIRouter()


# ── Code Translations ─────────────────────────────────────────────────────────

@router.get(
    "/code-translations",
    response_model=List[CodeTranslationResponse],
    summary="Listar traducciones Smart-Code <> MDCT",
    description=(
        "Devuelve la tabla de reconciliacion entre codigos internos V6.4 "
        "(Smart-Code) y codigos MDCT del manual contractual v6.3 para proveedores. "
        "Decision 15, ADR-004. Vista v_code_lookup disponible si se necesita busqueda "
        "bidireccional; este endpoint lista directamente master.code_translations."
    ),
)
@handle_api_error
@catch_api_errors
def list_code_translations(
    search: Optional[str] = Query(None, description="Buscar por smart_code o mdct_code"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista traducciones de codigos Smart-Code / MDCT."""
    conds = ["1=1"]
    params: list = []

    if search:
        conds.append("(smart_code LIKE ? OR mdct_code LIKE ?)")
        params.extend([f"%{search}%", f"%{search}%"])

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT id, smart_code, mdct_code, component_def_id, notes, created_at
            FROM master.code_translations
            WHERE {where}
            ORDER BY smart_code ASC""",
        params,
    )


# ── Notification Routes ───────────────────────────────────────────────────────

@router.get(
    "/notification-routes",
    response_model=List[NotificationRouteResponse],
    summary="Listar rutas de notificacion Zero-Typing",
    description=(
        "Devuelve las rutas de escalado de master.notification_routes. "
        "Cada ruta define que rol recibe la alerta para cada tipo de evento, "
        "por que canal (email/teams/in-app) y con que SLA (objetivo: 15 min). "
        "Solo lectura; configuracion de rutas se hace via migracion SQL."
    ),
)
@handle_api_error
@catch_api_errors
def list_notification_routes(
    event_type: Optional[str] = Query(None, description="Tipo de evento a filtrar"),
    company_id: Optional[int] = Query(None, description="Empresa"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista rutas de notificacion activas para escalado Zero-Typing."""
    conds = ["is_active = 1"]
    params: list = []

    if event_type:
        conds.append("event_type = ?")
        params.append(event_type)

    if company_id:
        conds.append("(company_id = ? OR company_id IS NULL)")
        params.append(company_id)

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT id, event_type, responsible_role, escalation_minutes,
                   channel, company_id, is_active, created_at
            FROM master.notification_routes
            WHERE {where}
            ORDER BY event_type ASC, escalation_minutes ASC""",
        params,
    )


# ── Master Data Requests ──────────────────────────────────────────────────────

@router.get(
    "/master-data-requests",
    response_model=List[MasterDataRequestResponse],
    summary="Listar solicitudes de dato maestro",
    description=(
        "Devuelve solicitudes de dato maestro de master.master_data_requests. "
        "Usar status=pending para ver la cola de trabajo del responsable. "
        "Las solicitudes se crean via POST /paveros/zero-typing/request-master-data."
    ),
)
@handle_api_error
@catch_api_errors
def list_master_data_requests(
    status: Optional[str] = Query(
        None,
        description="Estado: pending | in_review | resolved | rejected",
    ),
    table_name: Optional[str] = Query(None, description="Filtrar por tabla maestra"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista solicitudes de dato maestro, filtrables por estado."""
    conds: list = ["1=1"]
    params: list = []

    if status:
        conds.append("status = ?")
        params.append(status)

    if table_name:
        conds.append("table_name = ?")
        params.append(table_name)

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT id, table_name, requested_value, context_description,
                   triggered_by_operation, status, requested_by,
                   responsible_notified, resolved_by, resolved_at,
                   resolution_notes, created_at
            FROM master.master_data_requests
            WHERE {where}
            ORDER BY created_at DESC""",
        params,
    )


@router.post(
    "/master-data-requests/{request_id}/resolve",
    response_model=ZeroTypingRequestResponse,
    summary="Resolver solicitud de dato maestro (alias directo)",
    description=(
        "Alias directo de POST /paveros/zero-typing/resolve/{request_id}. "
        "Llama a sp_resolve_master_data_request. "
        "Solo el responsable con permiso masters.write puede resolver."
    ),
)
@handle_api_error
@catch_api_errors
def resolve_master_data_request_alias(
    request_id: str,
    data: MasterDataResolveRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("masters.write")),
):
    """
    Resuelve una solicitud de dato maestro via sp_resolve_master_data_request.
    Alias de POST /paveros/zero-typing/resolve/{request_id} para conveniencia.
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
            current_user.get("id"),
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
