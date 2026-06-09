"""
Finished Goods Warehouse API — PaverBD Migration 121
Inventory, Picking Orders, Stock overview, Expedition tracking.
~15 endpoints for the complete finished goods workflow.
"""
import logging
from typing import Any, Optional
from uuid import UUID
from datetime import datetime

from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Pydantic Models ──────────────────────────────────────────────────

class InventoryCreate(BaseModel):
    company_id: Optional[Any] = None
    product_id: Optional[UUID] = None
    of_id: Optional[UUID] = None
    lot_code: str = Field(..., min_length=1, max_length=30)
    quantity: int = Field(..., ge=0)
    location_code: Optional[str] = None
    pallet_id: Optional[str] = None
    quality_approved: bool = False
    weight_kg: Optional[float] = None
    boxes_count: Optional[int] = None

class InventoryUpdate(BaseModel):
    quantity: Optional[int] = None
    location_code: Optional[str] = None
    pallet_id: Optional[str] = None
    status: Optional[str] = None
    quality_approved: Optional[bool] = None
    weight_kg: Optional[float] = None
    boxes_count: Optional[int] = None

class PickingCreate(BaseModel):
    company_id: Optional[Any] = None
    order_id: Optional[UUID] = None
    delivery_note_id: Optional[UUID] = None
    assigned_to: Optional[UUID] = None
    carrier: Optional[str] = None
    notes: Optional[str] = None

class PickingLineCreate(BaseModel):
    inventory_id: UUID
    requested_qty: int = Field(..., ge=1)

class PickingConfirmLine(BaseModel):
    picked_qty: int = Field(..., ge=0)

# ── Inventory ────────────────────────────────────────────────────────

@router.get("/inventory")
@handle_api_error
@catch_api_errors
async def list_inventory(
    status: Optional[str] = None,
    product_id: Optional[UUID] = None,
    location: Optional[str] = None,
    search: Optional[str] = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "fgi.")
    f"""List finished goods inventory."""
    q = """SELECT fgi.*, p.name AS product_name
           FROM logistics.finished_goods_inventory fgi
           LEFT JOIN engineering.products p ON p.id = fgi.product_id
           WHERE fgi.is_active = 1"""
    params: list = []
    if status:
        q += " AND fgi.status = ?"
        params.append(status)
    if product_id:
        q += " AND fgi.product_id = ?"
        params.append(str(product_id))
    if location:
        q += " AND fgi.location_code = ?"
        params.append(location)
    if search:
        q += " AND (fgi.lot_code LIKE ? OR p.name LIKE ?)"
        params.extend([f"%{search}%", f"%{search}%"])
    q += f" AND {rls_sql}"
    params.extend(rls_params)
    q += " ORDER BY fgi.received_at DESC"
    rows = db.execute_query(q, params)
    return {"items": rows or [], "total": len(rows or [])}

@router.get("/inventory/stock-summary")
@handle_api_error
@catch_api_errors
async def stock_summary(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Aggregated stock summary by product."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "v.")
    sql_stock_summary = (
        "SELECT v.*, p.name AS product_name"
        " FROM logistics.v_finished_goods_stock v"
        " LEFT JOIN engineering.products p ON p.id = v.product_id"
        " WHERE " + rls_sql +
        " ORDER BY v.qty_total DESC"
    )
    rows = db.execute_query(sql_stock_summary, rls_params)
    return {"items": rows or []}

@router.get("/inventory/{item_id}")
@handle_api_error
@catch_api_errors
async def get_inventory_item(
    item_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "fgi.")
    """Get a single inventory item."""
    sql_inv_item = (
        "SELECT fgi.*, p.name AS product_name"
        " FROM logistics.finished_goods_inventory fgi"
        " LEFT JOIN engineering.products p ON p.id = fgi.product_id"
        " WHERE fgi.id = ? AND " + rls_sql
    )
    rows = db.execute_query(sql_inv_item, [str(item_id)] + list(rls_params))
    if not rows:
        raise HTTPException(404, "Item no encontrado")
    return rows[0]

@router.post("/inventory")
@handle_api_error
@catch_api_errors
async def create_inventory_item(
    body: InventoryCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Register new finished goods in warehouse."""
    db.execute_query(
        """INSERT INTO logistics.finished_goods_inventory
           (company_id, product_id, of_id, lot_code, quantity, location_code,
            pallet_id, quality_approved, weight_kg, boxes_count)
           VALUES (?,?,?,?,?,?,?,?,?,?)""",
        [
            current_user["company_id"],
            str(body.product_id) if body.product_id else None,
            str(body.of_id) if body.of_id else None,
            body.lot_code, body.quantity, body.location_code,
            body.pallet_id, body.quality_approved,
            body.weight_kg, body.boxes_count,
        ],
    )
    return {"message": "Entrada registrada en almacen"}

@router.put("/inventory/{item_id}")
@handle_api_error
@catch_api_errors
async def update_inventory_item(
    item_id: UUID,
    body: InventoryUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update inventory item."""
    sets = []
    params: list = []
    for field, val in body.dict(exclude_unset=True).items():
        sets.append(f"{field} = ?")
        params.append(str(val) if isinstance(val, UUID) else val)
    if not sets:
        raise HTTPException(400, "No hay campos para actualizar")
    params.append(str(item_id))
    db.execute_query(
        f"UPDATE logistics.finished_goods_inventory SET {', '.join(sets)} WHERE id = ?",
        params,
    )
    return {"message": "Item actualizado"}

# ── Picking Orders ───────────────────────────────────────────────────

@router.get("/picking")
@handle_api_error
@catch_api_errors
async def list_picking_orders(
    status: Optional[str] = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "po.")
    f"""List picking orders."""
    q = """SELECT po.*, s.first_name + ' ' + s.last_name AS assigned_name
           FROM logistics.picking_orders po
           LEFT JOIN box00_adn.staff s ON s.id = po.assigned_to
           WHERE po.is_active = 1"""
    params: list = []
    if status:
        q += " AND po.status = ?"
        params.append(status)
    q += f" AND {rls_sql}"
    params.extend(rls_params)
    q += " ORDER BY po.created_at DESC"
    rows = db.execute_query(q, params)
    return {"items": rows or [], "total": len(rows or [])}

@router.get("/picking/{picking_id}")
@handle_api_error
@catch_api_errors
async def get_picking_order(
    picking_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "po.")
    f"""Get picking order with lines."""
    rows = db.execute_query(
        f"""SELECT po.*, s.first_name + ' ' + s.last_name AS assigned_name
           FROM logistics.picking_orders po
           LEFT JOIN box00_adn.staff s ON s.id = po.assigned_to
           WHERE po.id = ? AND {rls_sql}""",
        [str(picking_id)],
    )
    if not rows:
        raise HTTPException(404, "Picking no encontrado")
    order = rows[0]
    lines = db.execute_query(
        """SELECT pl.*, fgi.lot_code, fgi.location_code, p.name AS product_name
           FROM logistics.picking_lines pl
           JOIN logistics.finished_goods_inventory fgi ON fgi.id = pl.inventory_id
           LEFT JOIN engineering.products p ON p.id = fgi.product_id
           WHERE pl.picking_id = ?""",
        [str(picking_id)],
    )
    order["lines"] = lines or []
    return order

@router.post("/picking")
@handle_api_error
@catch_api_errors
async def create_picking_order(
    body: PickingCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Create a new picking order."""
    count_rows = db.execute_query(
        "SELECT COUNT(*) AS cnt FROM logistics.picking_orders"
    )
    seq = (count_rows[0]["cnt"] if count_rows else 0) + 1
    code = f"PK-{seq:05d}"

    db.execute_query(
        """INSERT INTO logistics.picking_orders
           (company_id, picking_code, order_id, delivery_note_id, assigned_to, carrier, notes)
           VALUES (?,?,?,?,?,?,?)""",
        [
            current_user["company_id"], code,
            str(body.order_id) if body.order_id else None,
            str(body.delivery_note_id) if body.delivery_note_id else None,
            str(body.assigned_to) if body.assigned_to else None,
            body.carrier, body.notes,
        ],
    )
    return {"picking_code": code, "message": "Picking creado"}

@router.post("/picking/{picking_id}/lines")
@handle_api_error
@catch_api_errors
async def add_picking_line(
    picking_id: UUID,
    body: PickingLineCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Add a line to a picking order."""
    # Get location from inventory
    inv = db.execute_query(
        "SELECT location_code FROM logistics.finished_goods_inventory WHERE id = ?",
        [str(body.inventory_id)],
    )
    loc = inv[0]["location_code"] if inv else None
    db.execute_query(
        """INSERT INTO logistics.picking_lines (picking_id, inventory_id, requested_qty, location_code)
           VALUES (?,?,?,?)""",
        [str(picking_id), str(body.inventory_id), body.requested_qty, loc],
    )
    # Update counts
    db.execute_query(
        """UPDATE logistics.picking_orders
           SET items_count = (SELECT COUNT(*) FROM logistics.picking_lines WHERE picking_id = ?),
               total_boxes = (SELECT ISNULL(SUM(requested_qty), 0) FROM logistics.picking_lines WHERE picking_id = ?)
           WHERE id = ?""",
        [str(picking_id), str(picking_id), str(picking_id)],
    )
    return {"message": "Linea anadida al picking"}

@router.put("/picking/{picking_id}/lines/{line_id}/confirm")
@handle_api_error
@catch_api_errors
async def confirm_picking_line(
    picking_id: UUID,
    line_id: UUID,
    body: PickingConfirmLine,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Confirm a picking line as picked."""
    db.execute_query(
        """UPDATE logistics.picking_lines
           SET picked_qty = ?, picked_at = SYSUTCDATETIME(), picked_by = ?
           WHERE id = ? AND picking_id = ?""",
        [body.picked_qty, user.get("staff_id"), str(line_id), str(picking_id)],
    )
    return {"message": "Linea confirmada"}

@router.put("/picking/{picking_id}/status")
@handle_api_error
@catch_api_errors
async def update_picking_status(
    picking_id: UUID,
    status: str = Query(...),
    tracking_number: Optional[str] = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update picking order status."""
    extra = ""
    params: list = [status]
    if status == "en_preparacion":
        extra = ", started_at = ISNULL(started_at, SYSUTCDATETIME())"
    elif status == "preparado":
        extra = ", completed_at = SYSUTCDATETIME()"
    elif status == "expedido":
        extra = ", shipped_at = SYSUTCDATETIME()"
        if tracking_number:
            extra += ", tracking_number = ?"
            params.append(tracking_number)
    params.append(str(picking_id))
    db.execute_query(
        f"UPDATE logistics.picking_orders SET status = ?{extra} WHERE id = ?",
        params,
    )
    return {"message": f"Picking actualizado a {status}"}

# ── Dashboard stats ──────────────────────────────────────────────────

@router.get("/dashboard/stats")
@handle_api_error
@catch_api_errors
async def warehouse_dashboard(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Warehouse KPIs."""
    # RLS: company_id filter — injected into each subquery's WHERE (no outer FROM here)
    rls_sql, rls_params = rls_company_filter(user, "")
    inv_filter = f" AND {rls_sql}"
    sql_warehouse_dashboard = (
        "SELECT"
        " (SELECT COUNT(*) FROM logistics.finished_goods_inventory WHERE is_active = 1 AND status = 'disponible'" + inv_filter + ") AS items_available,"
        " (SELECT SUM(quantity) FROM logistics.finished_goods_inventory WHERE is_active = 1 AND status = 'disponible'" + inv_filter + ") AS qty_available,"
        " (SELECT COUNT(*) FROM logistics.finished_goods_inventory WHERE is_active = 1 AND status = 'reservado'" + inv_filter + ") AS items_reserved,"
        " (SELECT COUNT(*) FROM logistics.picking_orders WHERE is_active = 1 AND status = 'pendiente'" + inv_filter + ") AS picking_pending,"
        " (SELECT COUNT(*) FROM logistics.picking_orders WHERE is_active = 1 AND status = 'en_preparacion'" + inv_filter + ") AS picking_in_progress,"
        " (SELECT SUM(ISNULL(weight_kg,0)) FROM logistics.finished_goods_inventory WHERE is_active = 1 AND status IN ('disponible','reservado')" + inv_filter + ") AS total_weight_kg"
    )
    params = list(rls_params) * 6
    rows = db.execute_query(sql_warehouse_dashboard, params)
    return rows[0] if rows else {}
