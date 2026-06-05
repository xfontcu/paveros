"""Rutas API para Modulo Logistica - PaverBD v27
Gestion de envios, albaranes y devoluciones.
Flujo: Pedido -> Envio -> Albaran -> Factura.

NOTA: La BD real usa:
  - logistics.shipment_orders (no 'shipments')
  - logistics.shipment_lines
  - commercial.delivery_notes
  - logistics.returns (reason, no return_reason; no shipment_id)
  - No hay sequences ni vistas v_shipment_tracking / v_delivery_notes_overview
"""
import logging
from typing import Any, Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# -- Constantes --
_VALID_SHIPMENT_STATUSES = {
    "preparando", "preparado", "expedido", "en_transito", "entregado", "incidencia", "devuelto",
}
_VALID_RETURN_STATUSES = {
    "recibida", "en_inspeccion", "aceptada", "rechazada", "resuelta", "cerrada",
}

# -- Schemas --
class ShipmentCreate(BaseModel):
    company_id: Optional[Any] = None
    customer_id: UUID
    order_id: Optional[UUID] = None
    carrier: Optional[str] = None
    estimated_delivery: Optional[str] = None
    shipping_cost_eur: Optional[float] = None
    notes: Optional[str] = None

class DeliveryNoteCreate(BaseModel):
    company_id: Optional[Any] = None
    customer_id: UUID
    shipment_id: Optional[UUID] = None
    delivery_date: Optional[str] = None
    notes: Optional[str] = None

class ReturnCreate(BaseModel):
    company_id: Optional[Any] = None
    customer_id: UUID
    delivery_note_id: Optional[UUID] = None
    reason: str = Field(..., min_length=5, max_length=500)
    quantity_returned: int = Field(1, ge=1)

# ── 0. GET /dashboard ──────────────────────────────────────────
@router.get("/dashboard")
@catch_api_errors
async def logistics_dashboard(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Dashboard logístico: entregas pendientes, urgentes, expediciones, stock warnings."""
    rls_sql, rls_params = rls_company_filter(user, "so.")

    # Entregas pendientes (status NOT entregado/devuelto)
    pending_sql = f"""
        SELECT COUNT(*) AS cnt
        FROM logistics.shipment_orders so
        WHERE so.is_active = 1
          AND so.status NOT IN ('entregado', 'devuelto')
          AND {rls_sql}
    """
    pending = db.execute_query(pending_sql, list(rls_params))
    pending_count = pending[0]["cnt"] if pending else 0

    # Urgentes: entregas pendientes con estimated_delivery <= hoy + 2 días
    urgent_sql = f"""
        SELECT COUNT(*) AS cnt
        FROM logistics.shipment_orders so
        WHERE so.is_active = 1
          AND so.status NOT IN ('entregado', 'devuelto')
          AND so.estimated_delivery IS NOT NULL
          AND so.estimated_delivery <= DATEADD(DAY, 2, CAST(SYSDATETIME() AS DATE))
          AND {rls_sql}
    """
    urgent = db.execute_query(urgent_sql, list(rls_params))
    urgent_count = urgent[0]["cnt"] if urgent else 0

    # Expediciones en curso (expedido / en_transito)
    in_transit_sql = f"""
        SELECT COUNT(*) AS cnt
        FROM logistics.shipment_orders so
        WHERE so.is_active = 1
          AND so.status IN ('expedido', 'en_transito')
          AND {rls_sql}
    """
    in_transit = db.execute_query(in_transit_sql, list(rls_params))
    in_transit_count = in_transit[0]["cnt"] if in_transit else 0

    # Entregadas últimos 7 días
    delivered_sql = f"""
        SELECT COUNT(*) AS cnt
        FROM logistics.shipment_orders so
        WHERE so.is_active = 1
          AND so.status = 'entregado'
          AND so.actual_delivery >= DATEADD(DAY, -7, CAST(SYSDATETIME() AS DATE))
          AND {rls_sql}
    """
    delivered = db.execute_query(delivered_sql, list(rls_params))
    delivered_7d = delivered[0]["cnt"] if delivered else 0

    # Stock warnings: piezas con stock disponible por debajo del mínimo
    stock_sql = """
        SELECT COUNT(*) AS cnt
        FROM maintenance.stock_levels sl
        JOIN engineering.die_components dc ON dc.id = sl.component_def_id
        WHERE dc.min_stock_level > 0
          AND sl.available_quantity < dc.min_stock_level
    """
    stock = db.execute_query(stock_sql, [])
    stock_warnings = stock[0]["cnt"] if stock else 0

    # Entregas pendientes detalle (top 10 más urgentes)
    pending_detail_sql = f"""
        SELECT TOP 10 so.id, so.shipment_number, so.status, so.carrier,
               so.estimated_delivery, so.created_at,
               c.customer_name, c.customer_code
        FROM logistics.shipment_orders so
        JOIN engineering.customers c ON c.id = so.customer_id
        WHERE so.is_active = 1
          AND so.status NOT IN ('entregado', 'devuelto')
          AND {rls_sql}
        ORDER BY ISNULL(so.estimated_delivery, '2099-12-31') ASC
    """
    pending_detail = db.execute_query(pending_detail_sql, list(rls_params))

    return {
        "pending_count": pending_count,
        "urgent_count": urgent_count,
        "in_transit_count": in_transit_count,
        "delivered_7d": delivered_7d,
        "stock_warnings": stock_warnings,
        "pending_shipments": pending_detail,
    }


# ── 1. GET /shipments ──────────────────────────────────────────
@router.get("/shipments")
@catch_api_errors
async def list_shipments(
    status: Optional[str] = Query(None),
    customer_id: Optional[UUID] = Query(None),
    page: int = Query(1, ge=1),
    page_size: int = Query(30, ge=1, le=100),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Listar envios con filtros."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "so.")
    sql = """
        SELECT so.*, c.customer_name, c.customer_code, comp.name AS empresa
        FROM logistics.shipment_orders so
        JOIN engineering.customers c ON c.id = so.customer_id
        JOIN box00_adn.companies comp ON comp.id = so.company_id
        WHERE so.is_active = 1
    """
    params: list = []
    if rls_sql != "1=1":
        sql += f" AND {rls_sql}"
    if status:
        sql += " AND so.status = ?"
        params.append(status)
    if customer_id:
        sql += " AND so.customer_id = ?"
        params.append(str(customer_id))
    sql += " ORDER BY so.created_at DESC"
    offset = (page - 1) * page_size
    sql += f" OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, page_size])
    rows = db.execute_query(sql, params)
    return {"items": rows, "page": page, "page_size": page_size}

# ── 2. POST /shipments ─────────────────────────────────────────
@router.post("/shipments", status_code=201)
@catch_api_errors
async def create_shipment(
    body: ShipmentCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(2)),
):
    """Crear envio."""
    # Generate shipment number
    num_row = db.execute_query(
        "SELECT ISNULL(MAX(CAST(SUBSTRING(shipment_number, 5, 6) AS INT)), 0) + 1 AS n FROM logistics.shipment_orders",
        None,
    )
    next_num = num_row[0]["n"] if num_row else 1
    number = f"ENV-{next_num:06d}"
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO logistics.shipment_orders
            (shipment_number, company_id, customer_id, order_id,
             carrier, estimated_delivery, shipping_cost_eur, notes, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        number,
        current_user["company_id"],
        str(body.customer_id),
        str(body.order_id) if body.order_id else None,
        body.carrier,
        body.estimated_delivery,
        body.shipping_cost_eur,
        body.notes,
        user.get("staff_id"),
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(500, "Error al crear envio")
    return {"id": result[0]["id"], "shipment_number": number, "message": "Envio creado"}

# ── 3. GET /shipments/{id} ─────────────────────────────────────
@router.get("/shipments/{shipment_id}")
@catch_api_errors
async def get_shipment(
    shipment_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "so.")
    f"""Detalle de envio con lineas."""
    sql = f"""
        SELECT so.*, c.customer_name, c.customer_code, comp.name AS empresa
        FROM logistics.shipment_orders so
        JOIN engineering.customers c ON c.id = so.customer_id
        JOIN box00_adn.companies comp ON comp.id = so.company_id
        WHERE so.id = ? AND so.is_active = 1
    AND {rls_sql}
    """
    rows = db.execute_query(sql, [str(shipment_id)] + rls_params)
    if not rows:
        raise HTTPException(404, "Envio no encontrado")
    row = rows[0]

    lines_sql = """
        SELECT sl.*, p.internal_code AS product_code
        FROM logistics.shipment_lines sl
        LEFT JOIN engineering.products p ON p.id = sl.product_id
        WHERE sl.shipment_id = ? AND sl.is_active = 1
    """
    lines = db.execute_query(lines_sql, [str(shipment_id)])
    row["lines"] = lines
    return row

# ── 4. POST /shipments/{id}/dispatch ───────────────────────────
@router.post("/shipments/{shipment_id}/dispatch")
@catch_api_errors
async def dispatch_shipment(
    shipment_id: UUID,
    tracking_number: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(2)),
):
    """Marcar envio como expedido."""
    sql = """
        UPDATE logistics.shipment_orders
        SET status = 'expedido',
            tracking_number = ISNULL(?, tracking_number),
            modified_at = SYSDATETIME(),
            modified_by = ?
        WHERE id = ? AND status IN ('preparando', 'preparado')
    """
    affected = db.execute_non_query(sql, [tracking_number, user.get("staff_id"), str(shipment_id)])
    if not affected:
        raise HTTPException(400, "No se pudo marcar como expedido (estado invalido o no encontrado)")
    return {"message": "Envio marcado como expedido"}

# ── 5. POST /shipments/{id}/deliver ────────────────────────────
@router.post("/shipments/{shipment_id}/deliver")
@catch_api_errors
async def deliver_shipment(
    shipment_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(2)),
):
    """Marcar envio como entregado."""
    sql = """
        UPDATE logistics.shipment_orders
        SET status = 'entregado',
            actual_delivery = CAST(SYSDATETIME() AS DATE),
            modified_at = SYSDATETIME(),
            modified_by = ?
        WHERE id = ? AND status IN ('expedido', 'en_transito')
    """
    affected = db.execute_non_query(sql, [user.get("staff_id"), str(shipment_id)])
    if not affected:
        raise HTTPException(400, "No se pudo marcar como entregado (estado invalido o no encontrado)")
    return {"message": "Envio marcado como entregado"}

# ── 6. GET /delivery-notes ─────────────────────────────────────
@router.get("/delivery-notes")
@catch_api_errors
async def list_delivery_notes(
    customer_id: Optional[UUID] = Query(None),
    page: int = Query(1, ge=1),
    page_size: int = Query(30, ge=1, le=100),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Listar albaranes."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "dn.")
    sql = """
        SELECT dn.*, c.customer_name, c.customer_code, comp.name AS empresa,
               so.shipment_number
        FROM commercial.delivery_notes dn
        JOIN engineering.customers c ON c.id = dn.customer_id
        JOIN box00_adn.companies comp ON comp.id = dn.company_id
        LEFT JOIN logistics.shipment_orders so ON so.id = dn.shipment_id
        WHERE dn.is_active = 1
    """
    params: list = []
    if rls_sql != "1=1":
        sql += f" AND {rls_sql}"
    if customer_id:
        sql += " AND dn.customer_id = ?"
        params.append(str(customer_id))
    sql += " ORDER BY dn.delivery_note_number DESC"
    offset = (page - 1) * page_size
    sql += f" OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, page_size])
    rows = db.execute_query(sql, params)
    return {"items": rows, "page": page, "page_size": page_size}

# ── 7. POST /delivery-notes ────────────────────────────────────
@router.post("/delivery-notes", status_code=201)
@catch_api_errors
async def create_delivery_note(
    body: DeliveryNoteCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(2)),
):
    """Crear albaran."""
    num_row = db.execute_query(
        "SELECT ISNULL(MAX(CAST(SUBSTRING(delivery_note_number, 5, 6) AS INT)), 0) + 1 AS n FROM commercial.delivery_notes",
        None,
    )
    next_num = num_row[0]["n"] if num_row else 1
    number = f"ALB-{next_num:06d}"
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO commercial.delivery_notes
            (delivery_note_number, company_id, shipment_id, customer_id,
             delivery_date, notes, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ISNULL(?, CAST(SYSDATETIME() AS DATE)), ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        number,
        current_user["company_id"],
        str(body.shipment_id) if body.shipment_id else None,
        str(body.customer_id),
        body.delivery_date,
        body.notes,
        user.get("staff_id"),
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(500, "Error al crear albaran")
    return {"id": result[0]["id"], "delivery_note_number": number, "message": "Albaran creado"}

# ── 8. GET /returns ─────────────────────────────────────────────
@router.get("/returns")
@catch_api_errors
async def list_returns(
    status: Optional[str] = Query(None),
    customer_id: Optional[UUID] = Query(None),
    page: int = Query(1, ge=1),
    page_size: int = Query(30, ge=1, le=100),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Listar devoluciones."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "r.")
    sql = """
        SELECT r.*, c.customer_name, c.customer_code,
            dn.delivery_note_number, comp.name AS empresa
        FROM logistics.returns r
        JOIN engineering.customers c ON c.id = r.customer_id
        JOIN box00_adn.companies comp ON comp.id = r.company_id
        LEFT JOIN commercial.delivery_notes dn ON dn.id = r.delivery_note_id
        WHERE r.is_active = 1
    """
    params: list = []
    if rls_sql != "1=1":
        sql += f" AND {rls_sql}"
    if status:
        sql += " AND r.status = ?"
        params.append(status)
    if customer_id:
        sql += " AND r.customer_id = ?"
        params.append(str(customer_id))
    sql += " ORDER BY r.return_date DESC"
    offset = (page - 1) * page_size
    sql += f" OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, page_size])
    rows = db.execute_query(sql, params)
    return {"items": rows, "page": page, "page_size": page_size}

# ── 9. POST /returns ────────────────────────────────────────────
@router.post("/returns", status_code=201)
@catch_api_errors
async def create_return(
    body: ReturnCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(2)),
):
    """Crear devolucion."""
    num_row = db.execute_query(
        "SELECT ISNULL(MAX(CAST(SUBSTRING(return_number, 5, 6) AS INT)), 0) + 1 AS n FROM logistics.returns",
        None,
    )
    next_num = num_row[0]["n"] if num_row else 1
    number = f"DEV-{next_num:06d}"
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO logistics.returns
            (return_number, company_id, delivery_note_id, customer_id,
             reason, quantity_returned, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        number,
        current_user["company_id"],
        str(body.delivery_note_id) if body.delivery_note_id else None,
        str(body.customer_id),
        body.reason,
        body.quantity_returned,
        user.get("staff_id"),
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(500, "Error al crear devolucion")
    return {"id": result[0]["id"], "return_number": number, "message": "Devolucion creada"}
