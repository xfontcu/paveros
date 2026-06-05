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

    if tool_category:
        conds.append("ti.tool_category = ?")
        params.append(tool_category)

    if component_def_id:
        conds.append("ti.component_def_id = ?")
        params.append(component_def_id)

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT ti.id, ti.component_def_id, ti.tool_category,
                   ti.company_id,
                   ti.qty_comprado, ti.qty_afilado, ti.qty_desechado,
                   (ti.qty_comprado + ti.qty_afilado) AS qty_total,
                   ti.individual_barcode_ready,
                   ti.manufacturer_id,
                   ti.created_at, ti.modified_at
            FROM master.tools_inventory ti
            WHERE {where}
            ORDER BY ti.tool_category ASC""",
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
