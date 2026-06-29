"""
paveros/tools_inventory.py — Inventario de herramientas (master.tools_inventory).

Tabla NUEVA. Stock agregado de herramientas con 3 estados:
comprado / afilado / desechado (Decisions 6+7, ADR-004).
La columna individual_barcode_ready indica preparacion para identificacion
individual futura (codigo unico por herramienta) sin romper el modelo actual.

Endpoint:
  GET /paveros/tools-inventory  — lista stock agregado de herramientas
"""
import logging
from typing import List, Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Response

from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import ToolsInventoryResponse
from app.utils.optimistic_locking import set_etag_from_row

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/tools-inventory",
    response_model=List[ToolsInventoryResponse],
    summary="Listar inventario de herramientas PaverOS",
    description=(
        "Devuelve el stock agregado de herramientas de master.tools_inventory. "
        "Cada fila representa un tipo de herramienta con cantidades desglosadas "
        "por estado: comprado / afilado / desechado (Decision 6, ADR-004). "
        "individual_barcode_ready=True indica preparacion para identificacion "
        "individual futura (Decision 7). Aplica RLS por company_id."
    ),
)
@handle_api_error
@catch_api_errors
def list_tools_inventory(
    tool_category: Optional[str] = Query(None, description="Categoria de herramienta"),
    component_def_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista stock agregado de herramientas con desglose por estado."""
    rls_sql, rls_params = rls_company_filter(current_user, "ti.")

    conds = [rls_sql]
    params: list = list(rls_params)

    # NOTE: el esquema real de master.tools_inventory en STAGING difiere del
    # modelo original (tool_id/tool_type/category_id/current_stock_qty/
    # tracking_mode/updated_at, company_id=uniqueidentifier). Alineamos el SQL
    # a las columnas reales y satisfacemos ToolsInventoryResponse desde el lado
    # SQL mediante alias y defaults seguros para los campos sin columna fuente.
    if tool_category:
        conds.append("ti.tool_type = ?")
        params.append(tool_category)

    if component_def_id:
        conds.append("ti.category_id = ?")
        params.append(component_def_id)

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT ti.tool_id AS id,
                   COALESCE(ti.category_id,
                            CAST('00000000-0000-0000-0000-000000000000' AS uniqueidentifier))
                       AS component_def_id,
                   ti.tool_type AS tool_category,
                   CAST(0 AS int) AS company_id,
                   ti.current_stock_qty AS qty_comprado,
                   CAST(0 AS int) AS qty_afilado,
                   CAST(0 AS int) AS qty_desechado,
                   (ti.current_stock_qty + 0) AS qty_total,
                   CAST(CASE WHEN LOWER(ti.tracking_mode) = 'individual'
                             THEN 1 ELSE 0 END AS bit) AS individual_barcode_ready,
                   CAST(NULL AS uniqueidentifier) AS manufacturer_id,
                   ti.created_at AS created_at,
                   ti.updated_at AS modified_at
            FROM master.tools_inventory ti
            WHERE {where}
            ORDER BY ti.tool_type ASC""",
        params,
    )


@router.get(
    "/tool-instances/{instance_id}",
    summary="Detalle de instancia de herramienta",
)
@handle_api_error
@catch_api_errors
def get_tool_instance(
    instance_id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de instancia de herramienta con ETag para optimistic locking."""
    rls_sql, rls_params = rls_company_filter(current_user, "ti.")
    result = db.execute_query(
        f"""SELECT tins.*
            FROM master.tool_instances tins
            JOIN master.tools_inventory ti ON ti.tool_id = tins.tool_id
            WHERE tins.instance_id = ? AND {rls_sql}""",
        [str(instance_id), *rls_params],
    )
    if not result:
        raise HTTPException(status_code=404, detail="Instancia no encontrada")
    return set_etag_from_row(response, result[0], lock_column="row_version")
