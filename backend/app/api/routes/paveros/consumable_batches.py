"""
paveros/consumable_batches.py — Lotes de consumibles (master.consumable_batches).

Tabla NUEVA. Distingue consumibles DIRECTOS (lote fabricante) de INDIRECTOS
(lote de compra) segun Decision 5 del ADR-004.
Ciclo de vida 4 estados: recibido -> abierto -> agotado | caducado
(Decision 8, ADR-004).
El job nocturno sp_mark_expired_consumables marca automaticamente los
caducados que superan expiry_date.

Endpoint:
  GET /paveros/consumable-batches  — lista filtrable por lifecycle_status
"""
import logging
from typing import List, Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Response

from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import ConsumableBatchResponse
from app.utils.optimistic_locking import set_etag_from_row

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/consumable-batches",
    response_model=List[ConsumableBatchResponse],
    summary="Listar lotes de consumibles PaverOS",
    description=(
        "Devuelve lotes de consumibles de master.consumable_batches. "
        "Filtrar por lifecycle_status=recibido para ver pendientes de apertura. "
        "El campo consumable_type distingue direct (lote fabricante) de indirect (lote compra). "
        "El trigger tr_prevent_use_of_expired_consumable bloquea en BD cualquier "
        "operacion sobre un lote en estado caducado."
    ),
)
@handle_api_error
@catch_api_errors
def list_consumable_batches(
    lifecycle_status: Optional[str] = Query(
        None,
        description="Filtrar por estado: recibido | abierto | agotado | caducado",
    ),
    consumable_type: Optional[str] = Query(None, description="direct | indirect"),
    component_def_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista lotes de consumibles con filtros opcionales de estado y tipo."""
    rls_sql, rls_params = rls_company_filter(current_user, "cb.")

    conds = [rls_sql]
    params: list = list(rls_params)

    if lifecycle_status:
        conds.append("cb.lifecycle_status = ?")
        params.append(lifecycle_status)

    if consumable_type:
        conds.append("cb.consumable_type = ?")
        params.append(consumable_type)

    if component_def_id:
        conds.append("cb.component_def_id = ?")
        params.append(component_def_id)

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT cb.id, cb.component_def_id, cb.consumable_type,
                   cb.lifecycle_status, cb.batch_ref,
                   cb.quantity_received, cb.quantity_remaining,
                   cb.expiry_date, cb.received_date, cb.opened_date,
                   cb.company_id, cb.supplier_id, cb.quality_status,
                   cb.created_at
            FROM master.consumable_batches cb
            WHERE {where}
            ORDER BY cb.expiry_date ASC, cb.received_date ASC""",
        params,
    )


@router.get(
    "/consumable-batches/{batch_id}",
    summary="Detalle de lote de consumible",
)
@handle_api_error
@catch_api_errors
def get_consumable_batch(
    batch_id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de lote de consumible con ETag para optimistic locking."""
    rls_sql, rls_params = rls_company_filter(current_user, "cb.")
    result = db.execute_query(
        f"""SELECT cb.*
            FROM master.consumable_batches cb
            WHERE cb.batch_id = ? AND {rls_sql}""",
        [str(batch_id), *rls_params],
    )
    if not result:
        raise HTTPException(status_code=404, detail="Lote no encontrado")
    return set_etag_from_row(response, result[0], lock_column="row_version")
