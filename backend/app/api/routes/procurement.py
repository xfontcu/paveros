"""
Procurement Router — PaverBD (Migración 038)
Endpoints para Compras: proveedores, pedidos, recepciones, revisión de precios.

Rol 36 (Jefe Compras): gestión integral de aprovisionamiento
Rol 3  (Ciberseguridad): trazabilidad de operaciones
"""
import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from typing import Any, Optional
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.database import db
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Modelos ──────────────────────────────────────────────────────────────────

class SupplierRatingUpdate(BaseModel):
    quality_score: Optional[float] = None
    delivery_score: Optional[float] = None
    price_score: Optional[float] = None
    communication_score: Optional[float] = None

class PurchaseOrderCreate(BaseModel):
    supplier_id: str
    company_id: Optional[Any] = None
    currency: str = "EUR"
    notes: Optional[str] = None

class POLineCreate(BaseModel):
    material_desc: str
    quantity: float
    unit: str = "ud"
    unit_price: float

class GoodsReceiptCreate(BaseModel):
    purchase_order_id: str
    received_by: Optional[str] = None
    notes: Optional[str] = None

class GRLineCreate(BaseModel):
    po_line_id: str
    qty_received: float
    qty_rejected: float = 0
    lot_number: Optional[str] = None

# ── Proveedores ──────────────────────────────────────────────────────────────

@router.get("/suppliers")
@catch_api_errors
async def list_suppliers(
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Lista proveedores con ratings."""
    rows = db.execute_query(
        """SELECT id, supplier_code, supplier_name, tax_id, country, category,
                  quality_score, delivery_score, price_score, communication_score,
                  overall_score, is_approved, is_active
           FROM procurement.supplier_ratings
           WHERE is_active = 1
           AND {rls_sql}
           ORDER BY supplier_name"""
    )
    return {"suppliers": rows, "count": len(rows)}

@router.get("/suppliers/{supplier_id}")
@catch_api_errors
async def get_supplier(
    supplier_id: str,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Detalle de un proveedor."""
    rows = db.execute_query(
        f"""SELECT id, supplier_id, evaluation_date, quality_score, delivery_score, price_score,
               communication_score, overall_score, evaluator_id, period_start, period_end,
               is_active, created_at, modified_at, company_id
        FROM procurement.supplier_ratings WHERE id = ? AND {rls_sql}""",
        (supplier_id,),
    )
    if not rows:
        raise HTTPException(404, "Proveedor no encontrado")
    return rows[0]

@router.put("/suppliers/{supplier_id}/rating")
@catch_api_errors
async def update_supplier_rating(
    supplier_id: str,
    rating: SupplierRatingUpdate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualiza las puntuaciones de un proveedor."""
    sets = []
    params = []
    if rating.quality_score is not None:
        sets.append("quality_score = ?")
        params.append(rating.quality_score)
    if rating.delivery_score is not None:
        sets.append("delivery_score = ?")
        params.append(rating.delivery_score)
    if rating.price_score is not None:
        sets.append("price_score = ?")
        params.append(rating.price_score)
    if rating.communication_score is not None:
        sets.append("communication_score = ?")
        params.append(rating.communication_score)
    if not sets:
        raise HTTPException(400, "Nada que actualizar")
    sets.append("modified_at = GETDATE()")
    params.append(supplier_id)
    db.execute_non_query(
        f"UPDATE procurement.supplier_ratings SET {', '.join(sets)} WHERE id = ?",
        tuple(params),
    )
    return {"status": "updated", "supplier_id": supplier_id}

# ── Pedidos de Compra ────────────────────────────────────────────────────────

@router.get("/purchase-orders")
@catch_api_errors
async def list_purchase_orders(
    status: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "po.")
    f"""Lista pedidos de compra con filtro por estado."""
    base = """SELECT po.id, po.po_number, po.supplier_id, sr.supplier_name,
                     po.order_date, po.expected_delivery, po.status,
                     po.currency, po.total_amount, po.company_id
              FROM procurement.purchase_orders po
              JOIN procurement.supplier_ratings sr ON sr.id = po.supplier_id
              WHERE po.is_active = 1"""
    params = []
    if status:
        base += " AND po.status = ?"
        params.append(status)
    base += f" AND {rls_sql}"
    params.extend(rls_params)
    base += " ORDER BY po.order_date DESC"
    rows = db.execute_query(base, tuple(params) if params else None)
    return {"orders": rows, "count": len(rows)}

@router.get("/purchase-orders/open")
@catch_api_errors
async def list_open_purchase_orders(
    current_user: dict = Depends(require_security_level(2)),
):
    """Vista de pedidos abiertos."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(f"SELECT * FROM procurement.v_open_purchase_orders WHERE {rls_sql}", rls_params)
    return {"orders": rows, "count": len(rows)}

@router.post("/purchase-orders")
@catch_api_errors
async def create_purchase_order(
    po: PurchaseOrderCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Crea un nuevo pedido de compra."""
    result = db.execute_query(
        """DECLARE @id UNIQUEIDENTIFIER = NEWID();
           DECLARE @num VARCHAR(20) = 'PO-' + FORMAT(GETDATE(), 'yyyyMMdd') + '-' + LEFT(CAST(@id AS VARCHAR(36)), 4);
           INSERT INTO procurement.purchase_orders (id, po_number, supplier_id, company_id, currency, notes, created_by)
           VALUES (@id, @num, ?, ?, ?, ?, ?);
           SELECT CAST(@id AS VARCHAR(36)) AS id, @num AS po_number""",
        (po.supplier_id, po.company_id, po.currency, po.notes, current_user.get("staff_id")),
    )
    return {"status": "created", "order": result[0] if result else {}}

@router.post("/purchase-orders/{po_id}/lines")
@catch_api_errors
async def add_po_line(
    po_id: str,
    line: POLineCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Añade una línea a un pedido de compra."""
    # Get next line number
    rows = db.execute_query(
        "SELECT ISNULL(MAX(line_number), 0) + 1 AS next_line FROM procurement.purchase_order_lines WHERE purchase_order_id = ?",
        (po_id,),
    )
    next_line = rows[0]["next_line"] if rows else 1
    db.execute_non_query(
        """INSERT INTO procurement.purchase_order_lines
           (id, purchase_order_id, line_number, material_desc, quantity, unit, unit_price)
           VALUES (NEWID(), ?, ?, ?, ?, ?, ?)""",
        (po_id, next_line, line.material_desc, line.quantity, line.unit, line.unit_price),
    )
    return {"status": "created", "line_number": next_line}

# ── Recepciones ──────────────────────────────────────────────────────────────

@router.get("/goods-receipts")
@catch_api_errors
async def list_goods_receipts(
    po_id: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Lista recepciones de mercancía."""
    base = """SELECT id, purchase_order_id, receipt_date, received_by, status, notes
              FROM procurement.goods_receipts WHERE is_active = 1"""
    params = []
    if po_id:
        base += " AND purchase_order_id = ?"
        params.append(po_id)
    base += f" AND {rls_sql}"
    params.extend(rls_params)
    base += " ORDER BY receipt_date DESC"
    rows = db.execute_query(base, tuple(params) if params else None)
    return {"receipts": rows, "count": len(rows)}

# ── Fórmulas de revisión de precios ──────────────────────────────────────────

@router.get("/price-formulas")
@catch_api_errors
async def list_price_formulas(
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista fórmulas de revisión de precios contractuales."""
    rows = db.execute_query(
        """SELECT id, formula_code, formula_name, base_index, current_index,
                  revision_pct, max_annual_increase, contract_reference, valid_from, valid_to
           FROM procurement.price_revision_formulas
           WHERE is_active = 1
           ORDER BY formula_name"""
    )
    return {"formulas": rows, "count": len(rows)}

# ── Vendor References ────────────────────────────────────────────────────────

@router.get("/vendor-references")
@catch_api_errors
async def list_vendor_references(
    supplier_id: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista referencias de proveedor."""
    base = """SELECT id, supplier_id, vendor_part_number, internal_part_number,
                     description, moq, lead_time_days, last_price, currency
              FROM procurement.vendor_references WHERE is_active = 1"""
    params = []
    if supplier_id:
        base += " AND supplier_id = ?"
        params.append(supplier_id)
    base += " ORDER BY vendor_part_number"
    rows = db.execute_query(base, tuple(params) if params else None)
    return {"references": rows, "count": len(rows)}
