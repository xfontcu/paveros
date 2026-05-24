"""Rutas API para Stock - PaverBD v27"""
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, Query, Depends
from app.database import Database, get_db
from app.schemas.stock import StockMovementCreate
from app.services.stock_service import check_low_stock, register_movement
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()


@router.get("/levels")
@handle_api_error
@catch_api_errors
def get_stock_levels(
    location_id: Optional[UUID] = None,
    below_minimum: bool = False,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Niveles de stock actuales (RLS por company_id)"""
    conditions = ["1=1"]
    params = []

    # RLS: filtro por company_id del JWT
    rls_sql, rls_params = rls_company_filter(current_user, "sl.")
    conditions.append(rls_sql)
    params.extend(rls_params)
    if location_id:
        conditions.append("sl.location_id = ?")
        params.append(str(location_id))
    if below_minimum:
        conditions.append("dc.min_stock_level > 0 AND sl.available_quantity < dc.min_stock_level")

    where = " AND ".join(conditions)
    sql = f"""
        SELECT sl.*, dc.position_code, dc.component_category,
               ISNULL(dc.min_stock_level, 0) AS min_stock_level, dc.reorder_quantity,
               d.die_number, l.name AS location_name,
               m.name AS material_name
        FROM maintenance.stock_levels sl
        JOIN engineering.die_components dc ON dc.id = sl.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN master.locations l ON l.id = sl.location_id
        LEFT JOIN master.materials m ON m.id = dc.material_id
        WHERE {where}
        ORDER BY sl.available_quantity ASC
    """
    return db.execute_query(sql, params)


@router.get("/alerts")
@handle_api_error
@catch_api_errors
def get_stock_alerts(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Alertas de stock bajo (RLS por company_id)"""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rls_company = rls_params[0] if rls_params else None
    return check_low_stock(db, rls_company)


@router.post("/movements", status_code=201)
@handle_api_error
@catch_api_errors
def create_movement(data: StockMovementCreate, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Registrar movimiento de stock"""
    result = register_movement(db, data.model_dump(), current_user["staff_id"])
    return result


@router.get("/movements")
@handle_api_error
@catch_api_errors
def list_movements(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    component_def_id: Optional[UUID] = None,
    movement_type: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar movimientos de stock (RLS por company_id)"""
    conditions = ["1=1"]
    params = []

    # RLS: filtro por company_id del JWT
    rls_sql, rls_params = rls_company_filter(current_user, "sm.")
    conditions.append(rls_sql)
    params.extend(rls_params)
    if component_def_id:
        conditions.append("sm.component_def_id = ?")
        params.append(str(component_def_id))
    if movement_type:
        conditions.append("sm.movement_type = ?")
        params.append(movement_type)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size
    sql = f"""
        SELECT sm.id, sm.company_id, sm.component_def_id, sm.component_instance_id,
               sm.movement_type, sm.quantity, sm.from_location_id, sm.to_location_id,
               sm.reference_document, sm.unit_cost_eur, sm.performed_by,
               sm.created_at, sm.created_by, sm.modified_at, sm.modified_by, sm.is_active,
               dc.position_code, d.die_number,
               fl.name AS from_location_name, tl.name AS to_location_name,
               CONCAT(s.first_name, ' ', s.last_name) AS performed_by_name
        FROM maintenance.stock_movements sm
        JOIN engineering.die_components dc ON dc.id = sm.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN master.locations fl ON fl.id = sm.from_location_id
        LEFT JOIN master.locations tl ON tl.id = sm.to_location_id
        LEFT JOIN box00_adn.staff s ON s.id = sm.performed_by
        WHERE {where}
        ORDER BY sm.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)
