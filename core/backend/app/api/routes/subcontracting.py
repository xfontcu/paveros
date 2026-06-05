"""Subcontracting Module Routes — PaverBD (V447 lifecycle completo)
Endpoints for subcontract order management, shipments, and certificates.

Endpoints:
  GET    /subcontracting/orders/                     — List subcontract orders
  GET    /subcontracting/orders/{id}                 — Order detail with shipments & certs
  POST   /subcontracting/orders/                     — Create new order
  PUT    /subcontracting/orders/{id}                 — Update order
  POST   /subcontracting/orders/{id}/send            — Send order via sp_send_to_supplier
  POST   /subcontracting/orders/{id}/confirm         — Supplier confirms
  POST   /subcontracting/orders/{id}/receive         — Receive goods via sp_receive_goods
  POST   /subcontracting/orders/{id}/quality-check   — QC via sp_supplier_quality_check
  GET    /subcontracting/orders/{id}/status          — Estado completo (calc.v_subcontract_status)
  GET    /subcontracting/shipments/{order_id}        — List shipments for order
  POST   /subcontracting/shipments/                  — Create shipment (salida/entrada)
  GET    /subcontracting/certificates/{order_id}     — List certificates for order
  POST   /subcontracting/certificates/               — Create certificate
  PUT    /subcontracting/certificates/{id}/verify    — Verify certificate
  GET    /subcontracting/pending                     — Pending receipts
  GET    /subcontracting/dashboard                   — Dashboard KPIs
  GET    /subcontracting/supplier-performance        — calc.v_supplier_performance
"""
import logging
from datetime import datetime, timezone
from typing import Any, Optional
from uuid import UUID

from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field

from app.database import db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Models ────────────────────────────────────────────────────────────────

class OrderCreate(BaseModel):
    company_id: Optional[Any] = None
    wo_id: Optional[str] = None
    component_def_id: Optional[str] = None
    supplier_id: Optional[str] = None
    supplier_name: str
    service_type: str = "otro"
    specification: Optional[str] = None
    quantity: int = 1
    unit_price_eur: Optional[float] = None
    delivery_date_requested: Optional[str] = None

class OrderUpdate(BaseModel):
    supplier_name: Optional[str] = None
    service_type: Optional[str] = None
    specification: Optional[str] = None
    quantity: Optional[int] = None
    unit_price_eur: Optional[float] = None
    delivery_date_requested: Optional[str] = None
    delivery_date_confirmed: Optional[str] = None

class ShipmentCreate(BaseModel):
    order_id: str
    shipment_type: str = "salida"
    quantity: int = 1
    weight_kg: Optional[float] = None
    carrier: Optional[str] = None
    condition_notes: Optional[str] = None

class CertificateCreate(BaseModel):
    order_id: str
    shipment_id: Optional[str] = None
    certificate_type: str = "dureza"
    result_value: Optional[str] = None
    result_ok: Optional[bool] = None
    specification_met: Optional[bool] = None
    file_path: Optional[str] = None

class CertificateVerify(BaseModel):
    result_ok: bool
    specification_met: bool
    result_value: Optional[str] = None

class SendToSupplierRequest(BaseModel):
    sent_at: Optional[str] = None   # ISO datetime; NULL = now
    signed_by: Optional[str] = None  # staff_id UUID

class ReceiveGoodsRequest(BaseModel):
    received_qty: int
    rejected_qty: int = 0
    reason: Optional[str] = None

class QualityCheckRequest(BaseModel):
    verdict: str = Field(..., pattern="^(pass|fail)$")
    inspector_id: Optional[str] = None

# ── Orders ────────────────────────────────────────────────────────────────

@router.get("/subcontracting/orders/")
@catch_api_errors
async def list_orders(
    company_id: int = Query(default=1),
    status: Optional[str] = Query(default=None),
    service_type: Optional[str] = Query(default=None),
    user: dict = Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(user, "so")
    query = f"SELECT * FROM calc.v_subcontract_status so WHERE {rls_sql}"
    params: list = list(rls_params)
    if status:
        query += " AND so.status = ?"
        params.append(status)
    if service_type:
        query += " AND so.service_type = ?"
        params.append(service_type)
    query += " ORDER BY so.created_at DESC"
    rows = db.execute_query(query, params) or []
    return {"items": rows, "total": len(rows)}

@router.get("/subcontracting/orders/{order_id}")
@catch_api_errors
async def get_order(order_id: str, user: dict = Depends(get_current_user)):
    rls_sql, rls_params = rls_company_filter(user, "so")
    order = db.execute_query(
        f"SELECT * FROM calc.v_subcontract_status so WHERE so.order_id = ? AND {rls_sql}",
        [order_id] + list(rls_params),
    )
    if not order:
        raise HTTPException(404, "Order not found")

    shipments = db.execute_query(
        """SELECT id, order_id, shipment_type, shipment_code, quantity, weight_kg, carrier,
               shipped_at, received_at, received_by, condition_notes, document_chain_id, created_at
           FROM procurement.subcontract_shipments
           WHERE order_id = ? ORDER BY shipped_at DESC""",
        [order_id],
    ) or []

    certificates = db.execute_query(
        """SELECT id, order_id, shipment_id, certificate_type, certificate_code, result_value,
               result_ok, specification_met, file_path, verified_by, verified_at, document_chain_id, created_at
           FROM procurement.subcontract_certificates
           WHERE order_id = ? ORDER BY created_at DESC""",
        [order_id],
    ) or []

    tracking = db.execute_query(
        """SELECT event_type, event_at, notes
           FROM procurement.subcontract_order_tracking
           WHERE order_id = ? ORDER BY event_at ASC""",
        [order_id],
    ) or []

    return {
        "order": order[0],
        "shipments": shipments,
        "certificates": certificates,
        "tracking_history": tracking,
    }


@router.get("/subcontracting/orders/{order_id}/status")
@catch_api_errors
async def get_order_status(order_id: str, user: dict = Depends(get_current_user)):
    """Estado completo de una PO desde calc.v_subcontract_status."""
    rls_sql, rls_params = rls_company_filter(user, "so")
    row = db.execute_query(
        f"SELECT * FROM calc.v_subcontract_status so WHERE so.order_id = ? AND {rls_sql}",
        [order_id] + list(rls_params),
    )
    if not row:
        raise HTTPException(404, "Order not found")
    return row[0]

@router.post("/subcontracting/orders/")
@catch_api_errors
async def create_order(data: OrderCreate, user: dict = Depends(get_current_user)):
    """Create a new subcontract order."""
    code_row = db.execute_query(
        "SELECT 'SUB-' + FORMAT(NEXT VALUE FOR procurement.seq_subcontract_order_code, '0000') AS code"
    )
    order_code = code_row[0]["code"] if code_row else f"SUB-{datetime.now().strftime('%Y%m%d%H%M%S')}"

    total_eur = (data.unit_price_eur or 0) * data.quantity if data.unit_price_eur else None

    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
           INSERT INTO procurement.subcontract_orders
           (company_id, order_code, wo_id, component_def_id, supplier_id, supplier_name,
            service_type, specification, quantity, unit_price_eur, total_eur,
            delivery_date_requested, created_by)
           OUTPUT INSERTED.id INTO @tmp
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
           SELECT id FROM @tmp;""",
        [
            user.get("company_id"), order_code, data.wo_id, data.component_def_id,
            data.supplier_id, data.supplier_name, data.service_type,
            data.specification, data.quantity, data.unit_price_eur, total_eur,
            data.delivery_date_requested, user.get("staff_id"),
        ],
    )
    if not result:
        raise HTTPException(500, "Failed to create order")

    return {"id": str(result[0]["id"]), "order_code": order_code}

@router.put("/subcontracting/orders/{order_id}")
@catch_api_errors
async def update_order(
    order_id: str, data: OrderUpdate, user: dict = Depends(get_current_user)
):
    """Update a subcontract order."""
    sets: list[str] = ["modified_at = SYSUTCDATETIME()"]
    params: list = []

    if data.supplier_name is not None:
        sets.append("supplier_name = ?")
        params.append(data.supplier_name)
    if data.service_type is not None:
        sets.append("service_type = ?")
        params.append(data.service_type)
    if data.specification is not None:
        sets.append("specification = ?")
        params.append(data.specification)
    if data.quantity is not None:
        sets.append("quantity = ?")
        params.append(data.quantity)
    if data.unit_price_eur is not None:
        sets.append("unit_price_eur = ?")
        params.append(data.unit_price_eur)
        if data.quantity is not None:
            sets.append("total_eur = ?")
            params.append(data.unit_price_eur * data.quantity)
    if data.delivery_date_requested is not None:
        sets.append("delivery_date_requested = ?")
        params.append(data.delivery_date_requested)
    if data.delivery_date_confirmed is not None:
        sets.append("delivery_date_confirmed = ?")
        params.append(data.delivery_date_confirmed)

    params.append(order_id)
    db.execute_query(
        f"UPDATE procurement.subcontract_orders SET {', '.join(sets)} WHERE id = ?",
        params,
    )
    return {"ok": True}

@router.post("/subcontracting/orders/{order_id}/send")
@catch_api_errors
async def send_order(
    order_id: str,
    data: SendToSupplierRequest,
    user: dict = Depends(get_current_user),
):
    """Send order to supplier via sp_send_to_supplier (registra sent_at + tracking)."""
    signed_by = data.signed_by or user.get("staff_id")
    result = db.execute_query(
        "EXEC procurement.sp_send_to_supplier @order_id=?, @sent_at=?, @signed_by=?",
        [order_id, data.sent_at, signed_by],
    )
    return result[0] if result else {"ok": True, "status": "enviado"}


@router.post("/subcontracting/orders/{order_id}/confirm")
@catch_api_errors
async def confirm_order(order_id: str, user: dict = Depends(get_current_user)):
    """Supplier confirms order (delivery_date_confirmed)."""
    db.execute_query(
        """UPDATE procurement.subcontract_orders
           SET status = 'confirmado', modified_at = SYSUTCDATETIME()
           WHERE id = ? AND status = 'enviado'""",
        [order_id],
    )
    return {"ok": True, "status": "confirmado"}


@router.post("/subcontracting/orders/{order_id}/receive")
@catch_api_errors
async def receive_order(
    order_id: str,
    data: ReceiveGoodsRequest,
    user: dict = Depends(get_current_user),
):
    """Receive goods via sp_receive_goods (registra received_at, qty, rejected_qty)."""
    result = db.execute_query(
        "EXEC procurement.sp_receive_goods @order_id=?, @received_qty=?, @rejected_qty=?, @reason=?",
        [order_id, data.received_qty, data.rejected_qty, data.reason],
    )
    return result[0] if result else {"ok": True, "status": "recibido"}


@router.post("/subcontracting/orders/{order_id}/quality-check")
@catch_api_errors
async def quality_check(
    order_id: str,
    data: QualityCheckRequest,
    user: dict = Depends(get_current_user),
):
    """Quality check via sp_supplier_quality_check (registra qc_at, qc_result, inspector)."""
    inspector = data.inspector_id or user.get("staff_id")
    result = db.execute_query(
        "EXEC procurement.sp_supplier_quality_check @order_id=?, @verdict=?, @inspector_id=?",
        [order_id, data.verdict, inspector],
    )
    return result[0] if result else {"ok": True, "qc_result": data.verdict}

# ── Shipments ─────────────────────────────────────────────────────────────

@router.get("/subcontracting/shipments/{order_id}")
@catch_api_errors
async def list_shipments(order_id: str, user: dict = Depends(get_current_user)):
    rows = db.execute_query(
        """SELECT id, order_id, shipment_type, shipment_code, quantity, weight_kg, carrier,
               shipped_at, received_at, received_by, condition_notes, document_chain_id, created_at
           FROM procurement.subcontract_shipments
           WHERE order_id = ? ORDER BY shipped_at DESC""",
        [order_id],
    ) or []
    return {"items": rows, "total": len(rows)}

@router.post("/subcontracting/shipments/")
@catch_api_errors
async def create_shipment(data: ShipmentCreate, user: dict = Depends(get_current_user)):
    """Create a shipment record (outgoing or incoming)."""
    code_row = db.execute_query(
        "SELECT 'SHP-' + FORMAT(NEXT VALUE FOR procurement.seq_subcontract_shipment_code, '0000') AS code"
    )
    shipment_code = code_row[0]["code"] if code_row else f"SHP-{datetime.now().strftime('%Y%m%d%H%M%S')}"

    received_at = "SYSUTCDATETIME()" if data.shipment_type == "entrada" else "NULL"
    received_by = f"'{user.get('staff_id')}'" if data.shipment_type == "entrada" else "NULL"

    result = db.execute_query(
        f"""DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
           INSERT INTO procurement.subcontract_shipments
           (order_id, shipment_type, shipment_code, quantity, weight_kg, carrier,
            condition_notes, received_at, received_by)
           OUTPUT INSERTED.id INTO @tmp
           VALUES (?, ?, ?, ?, ?, ?, ?, {received_at}, {received_by});
           SELECT id FROM @tmp;""",
        [
            data.order_id, data.shipment_type, shipment_code,
            data.quantity, data.weight_kg, data.carrier, data.condition_notes,
        ],
    )
    if not result:
        raise HTTPException(500, "Failed to create shipment")

    # If incoming shipment, update order status
    if data.shipment_type == "entrada":
        db.execute_query(
            """UPDATE procurement.subcontract_orders
               SET status = 'recibido', modified_at = SYSUTCDATETIME()
               WHERE id = ? AND status IN ('enviado','confirmado','en_proceso')""",
            [data.order_id],
        )

    return {"id": str(result[0]["id"]), "shipment_code": shipment_code}

# ── Certificates ──────────────────────────────────────────────────────────

@router.get("/subcontracting/certificates/{order_id}")
@catch_api_errors
async def list_certificates(order_id: str, user: dict = Depends(get_current_user)):
    rows = db.execute_query(
        """SELECT id, order_id, shipment_id, certificate_type, certificate_code, result_value,
               result_ok, specification_met, file_path, verified_by, verified_at, document_chain_id, created_at
           FROM procurement.subcontract_certificates
           WHERE order_id = ? ORDER BY created_at DESC""",
        [order_id],
    ) or []
    return {"items": rows, "total": len(rows)}

@router.post("/subcontracting/certificates/")
@catch_api_errors
async def create_certificate(data: CertificateCreate, user: dict = Depends(get_current_user)):
    """Create a certificate record."""
    code_row = db.execute_query(
        "SELECT 'CRT-' + FORMAT(NEXT VALUE FOR procurement.seq_subcontract_cert_code, '0000') AS code"
    )
    cert_code = code_row[0]["code"] if code_row else f"CRT-{datetime.now().strftime('%Y%m%d%H%M%S')}"

    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
           INSERT INTO procurement.subcontract_certificates
           (order_id, shipment_id, certificate_type, certificate_code,
            result_value, result_ok, specification_met, file_path)
           OUTPUT INSERTED.id INTO @tmp
           VALUES (?, ?, ?, ?, ?, ?, ?, ?);
           SELECT id FROM @tmp;""",
        [
            data.order_id, data.shipment_id, data.certificate_type, cert_code,
            data.result_value, 1 if data.result_ok else (0 if data.result_ok is not None else None),
            1 if data.specification_met else (0 if data.specification_met is not None else None),
            data.file_path,
        ],
    )
    if not result:
        raise HTTPException(500, "Failed to create certificate")

    return {"id": str(result[0]["id"]), "certificate_code": cert_code}

@router.put("/subcontracting/certificates/{cert_id}/verify")
@catch_api_errors
async def verify_certificate(
    cert_id: str, data: CertificateVerify, user: dict = Depends(get_current_user)
):
    """Verify a certificate."""
    db.execute_query(
        """UPDATE procurement.subcontract_certificates
           SET result_ok = ?, specification_met = ?,
               result_value = COALESCE(?, result_value),
               verified_by = ?, verified_at = SYSUTCDATETIME()
           WHERE id = ?""",
        [
            1 if data.result_ok else 0,
            1 if data.specification_met else 0,
            data.result_value,
            user.get("staff_id"),
            cert_id,
        ],
    )
    return {"ok": True}

# ── Dashboard ─────────────────────────────────────────────────────────────

@router.get("/subcontracting/pending")
@catch_api_errors
async def pending_receipts(
    company_id: int = Query(default=1),
    user: dict = Depends(get_current_user),
):
    """Get pending receipts (orders sent but not yet received)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    rows = db.execute_query(
        f"SELECT * FROM procurement.v_pending_receipts WHERE {rls_sql} ORDER BY days_since_expected DESC", rls_params
    ) or []
    return {"items": rows, "total": len(rows)}

@router.get("/subcontracting/dashboard")
@catch_api_errors
async def dashboard(
    company_id: int = Query(default=1),
    user: dict = Depends(get_current_user),
):
    """Subcontracting dashboard KPIs."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    stats = db.execute_query(f"""
        SELECT
          COUNT(*) AS total_orders,
          SUM(CASE WHEN status = 'borrador' THEN 1 ELSE 0 END) AS draft,
          SUM(CASE WHEN status IN ('enviado','confirmado','en_proceso') THEN 1 ELSE 0 END) AS in_progress,
          SUM(CASE WHEN status = 'recibido' THEN 1 ELSE 0 END) AS received,
          SUM(CASE WHEN status = 'verificado' THEN 1 ELSE 0 END) AS verified,
          SUM(CASE WHEN status = 'rechazado' THEN 1 ELSE 0 END) AS rejected,
          SUM(CASE WHEN status IN ('enviado','confirmado','en_proceso')
                   AND delivery_date_requested < CAST(GETUTCDATE() AS DATE) THEN 1 ELSE 0 END) AS overdue,
          SUM(COALESCE(total_eur, 0)) AS total_cost_eur
        FROM procurement.subcontract_orders
        WHERE is_active = 1 AND company_id = ?
        AND {rls_sql}
    """, [company_id] + rls_params) or [{}]

    by_type = db.execute_query(f"""
        SELECT service_type, COUNT(*) AS cnt, SUM(COALESCE(total_eur, 0)) AS cost_eur
        FROM procurement.subcontract_orders
        WHERE is_active = 1 AND company_id = ?
        AND {rls_sql}
        GROUP BY service_type
        ORDER BY cnt DESC
    """, [company_id] + rls_params) or []

    by_supplier = db.execute_query(f"""
        SELECT TOP 10 supplier_name, COUNT(*) AS cnt, SUM(COALESCE(total_eur, 0)) AS cost_eur
        FROM procurement.subcontract_orders
        WHERE is_active = 1 AND company_id = ?
        AND {rls_sql}
        GROUP BY supplier_name
        ORDER BY cnt DESC
    """, [company_id] + rls_params) or []

    return {
        "stats": stats[0] if stats else {},
        "by_type": by_type,
        "by_supplier": by_supplier,
    }


@router.get("/subcontracting/supplier-performance")
@catch_api_errors
async def supplier_performance(
    supplier_id: Optional[str] = Query(default=None),
    user: dict = Depends(get_current_user),
):
    """Rendimiento de proveedores desde calc.v_supplier_performance."""
    rls_sql, rls_params = rls_company_filter(user, "vp")
    query = f"SELECT * FROM calc.v_supplier_performance vp WHERE {rls_sql}"
    params: list = list(rls_params)
    if supplier_id:
        query += " AND vp.supplier_id = ?"
        params.append(supplier_id)
    query += " ORDER BY vp.total_orders DESC"
    rows = db.execute_query(query, params) or []
    return {"items": rows, "total": len(rows)}
