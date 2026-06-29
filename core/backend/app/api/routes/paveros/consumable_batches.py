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
    """Lista lotes de consumibles con filtros opcionales de estado y tipo.

    Alineado al esquema REAL de master.consumable_batches en PaverBD_STAGING:
      - id              <- batch_id (uniqueidentifier)
      - consumable_type <- sub_type (real: 'directo'/'indirecto' -> enum 'direct'/'indirect')
      - lifecycle_status<- lifecycle_status (real ya en es: recibido/abierto/agotado/caducado)
      - batch_ref       <- COALESCE(manufacturer_batch_code, consumable_code) (non-null)
      - quantity_received <- received_quantity ; quantity_remaining <- current_stock
      - expiry_date  <- expires_at  ; received_date <- received_at ; opened_date <- opened_at
      - created_at   <- created_at
    Campos del response_model sin columna fuente real -> default seguro del tipo:
      - component_def_id (UUID, no-opt): no existe FK en la tabla -> NULL uuid
      - company_id (int): la columna real es uniqueidentifier -> 0 (el filtrado RLS
        sigue operando sobre la columna real cb.company_id en el WHERE)
      - supplier_id (UUID, opt): no existe -> NULL ; quality_status (opt): no existe -> NULL
    """
    rls_sql, rls_params = rls_company_filter(current_user, "cb.")

    # Expresion que normaliza el sub_type real (es) al miembro del enum (en).
    consumable_type_expr = (
        "CASE LOWER(cb.sub_type) "
        "WHEN 'indirecto' THEN 'indirect' WHEN 'indirect' THEN 'indirect' "
        "WHEN 'directo' THEN 'direct' WHEN 'direct' THEN 'direct' "
        "ELSE 'direct' END"
    )

    conds = [rls_sql]
    params: list = list(rls_params)

    if lifecycle_status:
        # La columna real ya almacena los valores del enum (recibido/abierto/...).
        conds.append("LOWER(cb.lifecycle_status) = LOWER(?)")
        params.append(lifecycle_status)

    if consumable_type:
        # Filtra contra la expresion normalizada (direct/indirect).
        conds.append(f"{consumable_type_expr} = LOWER(?)")
        params.append(consumable_type)

    if component_def_id:
        # No existe columna fuente real para component_def_id en la tabla.
        # Sin columna que filtrar -> el filtro no puede coincidir con ninguna fila.
        conds.append("1 = 0")

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT cb.batch_id AS id,
                   CAST(0x0 AS uniqueidentifier) AS component_def_id,
                   {consumable_type_expr} AS consumable_type,
                   LOWER(cb.lifecycle_status) AS lifecycle_status,
                   COALESCE(cb.manufacturer_batch_code, cb.consumable_code, '') AS batch_ref,
                   cb.received_quantity AS quantity_received,
                   cb.current_stock AS quantity_remaining,
                   CAST(cb.expires_at AS date) AS expiry_date,
                   CAST(cb.received_at AS date) AS received_date,
                   CAST(cb.opened_at AS date) AS opened_date,
                   CAST(0 AS int) AS company_id,
                   CAST(NULL AS uniqueidentifier) AS supplier_id,
                   CAST(NULL AS nvarchar(20)) AS quality_status,
                   cb.created_at
            FROM master.consumable_batches cb
            WHERE {where}
            ORDER BY cb.expires_at ASC, cb.received_at ASC""",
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
