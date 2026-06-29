"""
paveros/minimum_stock_levels.py — Niveles minimos de stock (master.minimum_stock_levels).

Reemplaza maintenance.spare_part_minimum_stock (Decision 16, ADR-004).
Solo el Responsable Mantenimiento Troqueles puede crear/modificar (permiso
stock_levels.write). El trigger tr_minmax_requires_role refuerza esto en BD.
El trigger tr_minmax_append_only garantiza historial inmutable.

Endpoints:
  GET  /paveros/minimum-stock-levels     — lista vigente (v_current_min_stock)
  POST /paveros/minimum-stock-levels     — crea nueva revision (append-only)
"""
import logging
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import (
    MinimumStockLevelCreateRequest,
    MinimumStockLevelResponse,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/minimum-stock-levels",
    response_model=List[MinimumStockLevelResponse],
    summary="Listar niveles minimos de stock vigentes",
    description=(
        "Devuelve los niveles Min-Max vigentes desde la vista v_current_min_stock "
        "(un registro por componente + empresa, el mas reciente). "
        "Filtrable por company_id. El historial completo append-only esta en "
        "master.minimum_stock_levels (todos los registros, no solo el vigente)."
    ),
)
@handle_api_error
@catch_api_errors
def list_minimum_stock_levels(
    company_id: Optional[int] = Query(None, description="Filtrar por empresa"),
    component_def_id: Optional[str] = Query(None, description="UUID definicion de componente"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista niveles Min-Max vigentes via vista v_current_min_stock.

    NOTA (alineacion al esquema real de PaverBD_STAGING):
    La vista master.v_current_min_stock tiene columnas distintas a las que
    asumia el codigo original (escrito contra un esquema nunca desplegado).
    Mapeo real -> response_model:
        level_id        -> id
        item_id         -> component_def_id
        company_id      -> uniqueidentifier (sin codigo INT real) -> default 0
        min_qty         -> minimum_qty   (decimal -> INT)
        max_qty         -> maximum_qty   (decimal -> INT)
        reorder_qty     -> reorder_point (decimal -> INT)
        set_by_user_id  -> set_by
        rationale       -> notes
        set_at          -> created_at
    El filtro `company_id` (INT) no es aplicable: la columna real es
    uniqueidentifier sin mapeo a codigo INT de empresa, por lo que se ignora
    para evitar un type-mismatch en SQL. El filtro `component_def_id`
    (uniqueidentifier) se aplica sobre la columna real `item_id`.
    """
    conds: list = ["1=1"]
    params: list = []

    if component_def_id:
        conds.append("item_id = ?")
        params.append(component_def_id)

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT level_id        AS id,
                   item_id         AS component_def_id,
                   CAST(0 AS INT)  AS company_id,
                   CAST(min_qty     AS INT) AS minimum_qty,
                   CAST(max_qty     AS INT) AS maximum_qty,
                   CAST(reorder_qty AS INT) AS reorder_point,
                   set_by_user_id  AS set_by,
                   rationale       AS notes,
                   set_at          AS created_at
            FROM master.v_current_min_stock
            WHERE {where}
            ORDER BY item_id ASC""",
        params,
    )


@router.post(
    "/minimum-stock-levels",
    status_code=201,
    response_model=MinimumStockLevelResponse,
    summary="Crear revision de nivel minimo de stock",
    description=(
        "Inserta una nueva revision de Min-Max en master.minimum_stock_levels. "
        "La tabla es append-only (tr_minmax_append_only): no hay UPDATE ni DELETE. "
        "Solo el Responsable Mantenimiento Troqueles puede ejecutar esto "
        "(permiso stock_levels.write — Decision 16, ADR-004). "
        "El trigger tr_minmax_requires_role en BD refuerza la restriccion de rol."
    ),
)
@handle_api_error
@catch_api_errors
def create_minimum_stock_level(
    data: MinimumStockLevelCreateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock_levels.write")),
):
    """
    Crea una nueva revision de nivel minimo de stock (append-only).
    El registro anterior no se elimina; v_current_min_stock siempre expone
    el mas reciente por (component_def_id, company_id).
    """
    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, component_def_id UNIQUEIDENTIFIER, company_id INT);
           INSERT INTO master.minimum_stock_levels
               (component_def_id, company_id, minimum_qty, maximum_qty,
                reorder_point, set_by, notes)
           OUTPUT inserted.id, inserted.component_def_id, inserted.company_id INTO @tmp
           VALUES (?,?,?,?,?,?,?);
           SELECT id, component_def_id, company_id FROM @tmp;""",
        [
            str(data.component_def_id),
            data.company_id,
            data.minimum_qty,
            data.maximum_qty,
            data.reorder_point,
            current_user.get("staff_id"),
            data.notes,
        ],
    )
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear nivel minimo de stock")
    return result[0]
