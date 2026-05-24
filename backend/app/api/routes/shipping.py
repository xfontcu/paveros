"""
Shipping / Expeditions API — PaverBD Migration 128
Shipments CRUD, lines, tracking, delivery confirmation.
~10 endpoints for logistics shipping management.
"""
import logging
from typing import Optional
from uuid import UUID
from datetime import date

from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# -- Pydantic Models --------------------------------------------------------

class ShipmentCreate(BaseModel):
    delivery_note_id: Optional[UUID] = None
    order_id: Optional[UUID] = None
    customer_id: Optional[UUID] = None
    carrier_name: Optional[str] = None
    carrier_phone: Optional[str] = None
    tracking_number: Optional[str] = None
    vehicle_plate: Optional[str] = None
    total_pallets: int = Field(default=0, ge=0)
    total_boxes: int = Field(default=0, ge=0)
    total_weight_kg: float = Field(default=0, ge=0)
    estimated_delivery: Optional[date] = None
    notes: Optional[str] = None

class ShipmentUpdate(BaseModel):
    carrier_name: Optional[str] = None
    carrier_phone: Optional[str] = None
    tracking_number: Optional[str] = None
    vehicle_plate: Optional[str] = None
    total_pallets: Optional[int] = None
    total_boxes: Optional[int] = None
    total_weight_kg: Optional[float] = None
    estimated_delivery: Optional[date] = None
    actual_delivery: Optional[date] = None
    status: Optional[str] = None
    notes: Optional[str] = None

class ShipmentLineCreate(BaseModel):
    product_id: Optional[UUID] = None
    description: str = Field(..., min_length=1, max_length=300)
    quantity: int = Field(default=1, ge=1)
    weight_kg: Optional[float] = None
    pallet_number: Optional[int] = None

class DeliveryConfirm(BaseModel):
    signed_by: str = Field(..., min_length=1, max_length=100)
    actual_delivery: Optional[date] = None

# -- Dashboard ---------------------------------------------------------------

@router.get("/dashboard")
@handle_api_error
@catch_api_errors
async def shipping_dashboard(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Shipping KPIs: status counts, on-time rate."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    kpis = db.execute_query(f"""
        SELECT
            COUNT(*) AS total,
            SUM(CASE WHEN status = 'preparando' THEN 1 ELSE 0 END) AS preparing,
            SUM(CASE WHEN status = 'cargado' THEN 1 ELSE 0 END) AS loaded,
            SUM(CASE WHEN status = 'en_transito' THEN 1 ELSE 0 END) AS in_transit,
            SUM(CASE WHEN status = 'entregado' THEN 1 ELSE 0 END) AS delivered,
            SUM(CASE WHEN status = 'incidencia' THEN 1 ELSE 0 END) AS incidents,
            SUM(total_weight_kg) AS total_weight_kg,
            SUM(total_pallets) AS total_pallets
        FROM logistics.shipments_v2 WHERE is_active = 1
        AND {rls_sql}
    """, rls_params)
    on_time = db.execute_query(f"""
        SELECT
            COUNT(*) AS total_delivered,
            SUM(CASE WHEN on_time = 1 THEN 1 ELSE 0 END) AS on_time_count,
            CASE WHEN COUNT(*) > 0
                THEN CAST(SUM(CASE WHEN on_time = 1 THEN 1 ELSE 0 END) AS FLOAT) * 100.0 / COUNT(*)
                ELSE 100 END AS on_time_pct
        FROM logistics.v_shipping_dashboard
        WHERE status = 'entregado'
        AND {rls_sql}
    """, rls_params)
    return {
        "kpis": kpis[0] if kpis else {},
        "on_time": on_time[0] if on_time else {},
    }

# -- List shipments ----------------------------------------------------------

@router.get("/")
@handle_api_error
@catch_api_errors
async def list_shipments(
    status: Optional[str] = None,
    customer_id: Optional[UUID] = None,
    carrier: Optional[str] = None,
    search: Optional[str] = None,
    limit: int = Query(default=50, le=200),
    offset: int = Query(default=0, ge=0),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""List shipments with filters."""
    q = "SELECT * FROM logistics.v_shipping_dashboard WHERE 1=1"
    params: list = []
    if status:
        q += " AND status = ?"
        params.append(status)
    if customer_id:
        q += " AND customer_id = ?"
        params.append(str(customer_id))
    if carrier:
        q += " AND carrier_name LIKE ?"
        params.append(f"%{carrier}%")
    if search:
        q += " AND (shipment_code LIKE ? OR carrier_name LIKE ? OR tracking_number LIKE ?)"
        params.extend([f"%{search}%", f"%{search}%", f"%{search}%"])
    q += " ORDER BY created_at DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, limit])
    q += f" AND {rls_sql}"
    params.extend(rls_params)
    rows = db.execute_query(q, params)
    return {"items": rows or [], "offset": offset, "limit": limit}

# -- Get shipment detail -----------------------------------------------------

@router.get("/{shipment_id}")
@handle_api_error
@catch_api_errors
async def get_shipment(
    shipment_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Get shipment with lines."""
    shipment = db.execute_query(
        "SELECT * FROM logistics.v_shipping_dashboard WHERE id = ?",
        [str(shipment_id)]
    )
    if not shipment:
        raise HTTPException(404, "Expedicion no encontrada")
    lines = db.execute_query(
        f"""SELECT id, shipment_id, product_id, die_id, quantity, description, packaging_type,
               weight_kg, dimensions_json, created_at, is_active
        FROM logistics.shipment_lines WHERE shipment_id = ? ORDER BY description AND {rls_sql}""",
        [str(shipment_id)]
    )
    return {"shipment": shipment[0], "lines": lines or []}

# -- Create shipment ---------------------------------------------------------

@router.post("/")
@handle_api_error
@catch_api_errors
async def create_shipment(
    body: ShipmentCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Create a new shipment with auto-generated code."""
    seq = db.execute_query("SELECT NEXT VALUE FOR logistics.seq_shipment_code AS n")
    code = f"EXP-{seq[0]['n']:04d}"
    db.execute_query("""
        INSERT INTO logistics.shipments_v2
            (shipment_code, delivery_note_id, order_id, customer_id,
             carrier_name, carrier_phone, tracking_number, vehicle_plate,
             total_pallets, total_boxes, total_weight_kg, estimated_delivery, notes)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, [
        code,
        str(body.delivery_note_id) if body.delivery_note_id else None,
        str(body.order_id) if body.order_id else None,
        str(body.customer_id) if body.customer_id else None,
        body.carrier_name, body.carrier_phone, body.tracking_number, body.vehicle_plate,
        body.total_pallets, body.total_boxes, body.total_weight_kg,
        body.estimated_delivery.isoformat() if body.estimated_delivery else None,
        body.notes,
    ])
    created = db.execute_query(
        "SELECT * FROM logistics.v_shipping_dashboard WHERE shipment_code = ?", [code]
    )
    return {"item": created[0] if created else {"shipment_code": code}, "message": "Expedicion creada"}

# -- Update shipment ---------------------------------------------------------

@router.put("/{shipment_id}")
@handle_api_error
@catch_api_errors
async def update_shipment(
    shipment_id: UUID,
    body: ShipmentUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update shipment fields."""
    sets: list[str] = []
    params: list = []
    for field in [
        "carrier_name", "carrier_phone", "tracking_number", "vehicle_plate",
        "total_pallets", "total_boxes", "total_weight_kg", "status", "notes"
    ]:
        val = getattr(body, field, None)
        if val is not None:
            sets.append(f"{field} = ?")
            params.append(val)
    for date_field in ["estimated_delivery", "actual_delivery"]:
        val = getattr(body, date_field, None)
        if val is not None:
            sets.append(f"{date_field} = ?")
            params.append(val.isoformat())
    if body.status == 'cargado':
        sets.append("pickup_date = SYSUTCDATETIME()")
    if not sets:
        raise HTTPException(400, "Sin campos para actualizar")
    params.append(str(shipment_id))
    db.execute_query(
        f"UPDATE logistics.shipments_v2 SET {', '.join(sets)} WHERE id = ?", params
    )
    updated = db.execute_query(
        "SELECT * FROM logistics.v_shipping_dashboard WHERE id = ?", [str(shipment_id)]
    )
    return {"item": updated[0] if updated else {}, "message": "Expedicion actualizada"}

# -- Delete (soft) -----------------------------------------------------------

@router.delete("/{shipment_id}")
@handle_api_error
@catch_api_errors
async def delete_shipment(
    shipment_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Soft-delete a shipment."""
    db.execute_query(
        "UPDATE logistics.shipments_v2 SET is_active = 0 WHERE id = ?",
        [str(shipment_id)]
    )
    return {"message": "Expedicion eliminada"}

# -- Add line ----------------------------------------------------------------

@router.post("/{shipment_id}/lines")
@handle_api_error
@catch_api_errors
async def add_line(
    shipment_id: UUID,
    body: ShipmentLineCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Add a line item to a shipment."""
    db.execute_query("""
        INSERT INTO logistics.shipment_lines
            (shipment_id, product_id, description, quantity, weight_kg, pallet_number)
        VALUES (?, ?, ?, ?, ?, ?)
    """, [
        str(shipment_id),
        str(body.product_id) if body.product_id else None,
        body.description, body.quantity, body.weight_kg, body.pallet_number,
    ])
    return {"message": "Linea anadida"}

# -- Confirm delivery --------------------------------------------------------

@router.post("/{shipment_id}/confirm-delivery")
@handle_api_error
@catch_api_errors
async def confirm_delivery(
    shipment_id: UUID,
    body: DeliveryConfirm,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Confirm delivery with signature."""
    delivery_date = body.actual_delivery.isoformat() if body.actual_delivery else "CAST(GETDATE() AS DATE)"
    if body.actual_delivery:
        db.execute_query("""
            UPDATE logistics.shipments_v2
            SET status = 'entregado', delivery_confirmed = 1, delivery_signed_by = ?,
                actual_delivery = ?
            WHERE id = ?
        """, [body.signed_by, body.actual_delivery.isoformat(), str(shipment_id)])
    else:
        db.execute_query("""
            UPDATE logistics.shipments_v2
            SET status = 'entregado', delivery_confirmed = 1, delivery_signed_by = ?,
                actual_delivery = CAST(GETDATE() AS DATE)
            WHERE id = ?
        """, [body.signed_by, str(shipment_id)])
    return {"message": "Entrega confirmada"}
