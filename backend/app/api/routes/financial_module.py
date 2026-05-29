"""Rutas API para Modulo Financiero - PaverBD v27
Facturacion, cobros, cuentas por cobrar e ingresos por cliente.
Flujo: Albaran -> Factura -> Cobro.

NOTA: La BD real usa:
  - commercial.invoices (invoice_number, invoice_date, due_date, total_amount_eur,
      tax_rate_pct, tax_amount_eur, total_with_tax_eur, status, sage_reference, currency_code)
  - financial.invoice_lines (line_number, description, quantity, unit_price_eur, total_eur)
  - financial.payments (invoice_id, payment_date, amount_eur, payment_method, bank_reference, sage_reference)
  - Views: v_accounts_receivable, v_revenue_by_customer (no v_invoice_summary)
"""
import logging
from typing import Any, Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter

logger = logging.getLogger(__name__)

# Include Financial Controller sub-router
from app.api.routes.financial_controller import router as controller_router
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()
router.include_router(controller_router, prefix="/controller", tags=["Controller Financiero"])

# -- Constantes --
_VALID_INVOICE_STATUSES = {
    "borrador", "emitida", "enviada", "cobrada_parcial", "cobrada", "vencida", "anulada",
}
_VALID_PAYMENT_METHODS = {
    "transferencia", "domiciliacion", "pagare", "cheque", "efectivo", "compensacion",
}


# -- Schemas --
class InvoiceCreate(BaseModel):
    company_id: Optional[Any] = None
    customer_id: UUID
    order_id: Optional[UUID] = None
    delivery_note_id: Optional[UUID] = None
    total_amount_eur: float = Field(0, ge=0)
    tax_rate_pct: float = Field(21.00, ge=0, le=100)
    currency_code: str = Field("EUR", max_length=3)
    notes: Optional[str] = None


class PaymentCreate(BaseModel):
    invoice_id: UUID
    amount_eur: float = Field(..., gt=0)
    payment_method: str
    bank_reference: Optional[str] = None
    payment_date: Optional[str] = None
    notes: Optional[str] = None


# ── 1. GET /invoices ────────────────────────────────────────────
@router.get("/invoices")
@catch_api_errors
async def list_invoices(
    status: Optional[str] = Query(None),
    customer_id: Optional[UUID] = Query(None),
    year: Optional[int] = Query(None),
    page: int = Query(1, ge=1),
    page_size: int = Query(30, ge=1, le=100),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Listar facturas con filtros."""
    rls_sql, rls_params = rls_company_filter(user, "i.")
    sql = """
        SELECT i.*, c.customer_name, c.customer_code, comp.name AS empresa
        FROM commercial.invoices i
        JOIN engineering.customers c ON c.id = i.customer_id
        JOIN box00_adn.companies comp ON comp.id = i.company_id
        WHERE i.is_active = 1
    """
    params: list = []
    if rls_sql != "1=1":
        sql += f" AND {rls_sql}"
        params.extend(rls_params)
    if status:
        sql += " AND i.status = ?"
        params.append(status)
    if customer_id:
        sql += " AND i.customer_id = ?"
        params.append(str(customer_id))
    if year:
        sql += " AND YEAR(i.invoice_date) = ?"
        params.append(year)
    sql += " ORDER BY i.invoice_number DESC"
    offset = (page - 1) * page_size
    sql += f" OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, page_size])
    rows = db.execute_query(sql, params)
    return {"items": rows, "page": page, "page_size": page_size}


# ── 2. POST /invoices ───────────────────────────────────────────
@router.post("/invoices", status_code=201)
@catch_api_errors
async def create_invoice(
    body: InvoiceCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Crear factura (desde albaran o manualmente)."""
    # Generar numero de factura
    num_row = db.execute_query(
        "SELECT ISNULL(MAX(CAST(SUBSTRING(invoice_number, 5, 6) AS INT)), 0) + 1 AS n FROM commercial.invoices",
        None,
    )
    next_num = num_row[0]["n"] if num_row else 1
    number = f"FAC-{next_num:06d}"

    subtotal = body.total_amount_eur
    tax_amount = round(subtotal * body.tax_rate_pct / 100, 4)
    total_with_tax = round(subtotal + tax_amount, 4)

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO commercial.invoices
            (invoice_number, company_id, customer_id, order_id, delivery_note_id,
             invoice_date, due_date,
             total_amount_eur, tax_rate_pct, tax_amount_eur, total_with_tax_eur,
             currency_code, notes, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?,
                CAST(SYSDATETIME() AS DATE), DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)),
                ?, ?, ?, ?,
                ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        number,
        current_user["company_id"],
        str(body.customer_id),
        str(body.order_id) if body.order_id else None,
        str(body.delivery_note_id) if body.delivery_note_id else None,
        subtotal,
        body.tax_rate_pct,
        tax_amount,
        total_with_tax,
        body.currency_code,
        body.notes,
        user.get("staff_id"),
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(500, "Error al crear factura")
    return {"id": result[0]["id"], "invoice_number": number, "total_with_tax_eur": total_with_tax, "message": "Factura creada"}


# ── 3. GET /invoices/{id} ───────────────────────────────────────
@router.get("/invoices/{invoice_id}")
@catch_api_errors
async def get_invoice(
    invoice_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Detalle de factura con lineas y cobros."""
    rls_sql, rls_params = rls_company_filter(user, "i.")
    sql = f"""
        SELECT i.*, c.customer_name, c.customer_code, comp.name AS empresa
        FROM commercial.invoices i
        JOIN engineering.customers c ON c.id = i.customer_id
        JOIN box00_adn.companies comp ON comp.id = i.company_id
        WHERE i.id = ? AND i.is_active = 1 AND {rls_sql}
    """
    rows = db.execute_query(sql, [str(invoice_id)] + list(rls_params))
    if not rows:
        raise HTTPException(404, "Factura no encontrada")
    row = rows[0]

    lines_sql = """
        SELECT il.*
        FROM financial.invoice_lines il
        WHERE il.invoice_id = ? AND il.is_active = 1
        ORDER BY il.line_number
    """
    lines = db.execute_query(lines_sql, [str(invoice_id)])

    payments_sql = """
        SELECT id, invoice_id, payment_date, amount_eur, payment_method, bank_reference,
               sage_reference, notes, created_at, created_by, is_active, modified_at
        FROM financial.payments
        WHERE invoice_id = ? AND is_active = 1
        ORDER BY payment_date DESC
    """
    payments = db.execute_query(payments_sql, [str(invoice_id)])

    row["lines"] = lines
    row["payments"] = payments
    return row


# ── 4. POST /invoices/{id}/send ─────────────────────────────────
@router.post("/invoices/{invoice_id}/send")
@catch_api_errors
async def send_invoice(
    invoice_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Marcar factura como enviada."""
    sql = """
        UPDATE commercial.invoices
        SET status = 'enviada',
            modified_at = SYSDATETIME(),
            modified_by = ?
        WHERE id = ? AND status IN ('borrador', 'emitida')
    """
    affected = db.execute_non_query(sql, [user.get("staff_id"), str(invoice_id)])
    if not affected:
        raise HTTPException(400, "No se pudo marcar como enviada (estado invalido o no encontrada)")
    return {"message": "Factura marcada como enviada"}


# ── 5. POST /invoices/{id}/pay ──────────────────────────────────
@router.post("/invoices/{invoice_id}/pay")
@catch_api_errors
async def register_payment(
    invoice_id: UUID,
    body: PaymentCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Registrar cobro en factura."""
    if body.payment_method not in _VALID_PAYMENT_METHODS:
        raise HTTPException(400, f"payment_method invalido. Validos: {sorted(_VALID_PAYMENT_METHODS)}")

    # Verificar factura
    inv = db.execute_query(
        "SELECT id, total_with_tax_eur, status FROM commercial.invoices WHERE id = ? AND is_active = 1",
        [str(invoice_id)],
    )
    if not inv:
        raise HTTPException(404, "Factura no encontrada")
    if inv[0]["status"] == "anulada":
        raise HTTPException(400, "No se puede cobrar una factura anulada")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO financial.payments
            (invoice_id, payment_date, amount_eur,
             payment_method, bank_reference, notes, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ISNULL(?, CAST(SYSDATETIME() AS DATE)), ?,
                ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(invoice_id),
        body.payment_date,
        body.amount_eur,
        body.payment_method,
        body.bank_reference,
        body.notes,
        user.get("staff_id"),
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(500, "Error al registrar cobro")
    return {"id": result[0]["id"], "message": "Cobro registrado"}


# ── 6. GET /payments ────────────────────────────────────────────
@router.get("/payments")
@catch_api_errors
async def list_payments(
    invoice_id: Optional[UUID] = Query(None),
    year: Optional[int] = Query(None),
    page: int = Query(1, ge=1),
    page_size: int = Query(30, ge=1, le=100),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Listar cobros."""
    rls_sql, rls_params = rls_company_filter(user, "i.")
    sql = f"""
        SELECT p.*, i.invoice_number, c.customer_name
        FROM financial.payments p
        JOIN commercial.invoices i ON i.id = p.invoice_id
        JOIN engineering.customers c ON c.id = i.customer_id
        WHERE p.is_active = 1 AND {rls_sql}
    """
    params: list = list(rls_params)
    if invoice_id:
        sql += " AND p.invoice_id = ?"
        params.append(str(invoice_id))
    if year:
        sql += " AND YEAR(p.payment_date) = ?"
        params.append(year)
    sql += " ORDER BY p.payment_date DESC"
    offset = (page - 1) * page_size
    sql += f" OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, page_size])
    rows = db.execute_query(sql, params)
    return {"items": rows, "page": page, "page_size": page_size}


# ── 7. GET /accounts-receivable ─────────────────────────────────
@router.get("/accounts-receivable")
@catch_api_errors
async def accounts_receivable(
    company_id: Optional[int] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(4)),
):
    """Cuentas por cobrar con vencimientos."""
    rls_sql, rls_params = rls_company_filter(user)
    sql = "SELECT * FROM financial.v_accounts_receivable WHERE 1=1"
    params: list = []
    if rls_sql != "1=1":
        sql += f" AND {rls_sql}"
        params.extend(rls_params)
    elif company_id:
        sql += " AND company_id = ?"
        params.append(company_id)
    sql += " ORDER BY outstanding_eur DESC"
    rows = db.execute_query(sql, params or None)
    totals = {
        "total_pendiente": sum(r.get("outstanding_eur", 0) or 0 for r in rows),
        "clientes_con_deuda": len(rows),
    }
    return {"items": rows, "totals": totals}


# ── 8. GET /revenue-by-customer ─────────────────────────────────
@router.get("/revenue-by-customer")
@catch_api_errors
async def revenue_by_customer(
    year: Optional[int] = Query(None),
    company_id: Optional[int] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Ingresos por cliente."""
    rls_sql, rls_params = rls_company_filter(user)
    sql = "SELECT * FROM financial.v_revenue_by_customer WHERE 1=1"
    params: list = []
    if rls_sql != "1=1":
        sql += f" AND {rls_sql}"
        params.extend(rls_params)
    if year:
        sql += " AND fiscal_year = ?"
        params.append(year)
    elif company_id:
        sql += " AND company_id = ?"
        params.append(company_id)
    sql += " ORDER BY total_gross_eur DESC"
    rows = db.execute_query(sql, params or None)
    return {"items": rows, "total": len(rows)}


# ── 9. GET /dashboard ───────────────────────────────────────────
@router.get("/dashboard")
@catch_api_errors
async def financial_dashboard(
    company_id: Optional[int] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Dashboard financiero completo."""
    rls_sql, rls_params = rls_company_filter(user)

    # KPIs generales
    kpi_sql = """
        SELECT
            COUNT(*) AS total_facturas,
            SUM(CASE WHEN status NOT IN ('borrador','anulada') THEN total_with_tax_eur ELSE 0 END) AS facturado_total,
            AVG(CASE WHEN status NOT IN ('borrador','anulada') THEN total_with_tax_eur ELSE NULL END) AS factura_media
        FROM commercial.invoices
        WHERE is_active = 1 AND YEAR(invoice_date) = YEAR(GETDATE())
    """
    kpi_params: list = []
    if rls_sql != "1=1":
        kpi_sql = kpi_sql.replace("WHERE is_active", f"WHERE {rls_sql} AND is_active")
        kpi_params.extend(rls_params)
    elif company_id:
        kpi_sql = kpi_sql.replace("WHERE is_active", "WHERE company_id = ? AND is_active")
        kpi_params.append(company_id)
    kpis_rows = db.execute_query(kpi_sql, kpi_params or None)
    kpis = kpis_rows[0] if kpis_rows else {}

    # Facturas recientes
    recent_sql = """
        SELECT TOP 10 i.*, c.customer_name
        FROM commercial.invoices i
        JOIN engineering.customers c ON c.id = i.customer_id
        WHERE i.is_active = 1
    """
    recent_params: list = []
    if rls_sql != "1=1":
        recent_sql += f" AND i.{rls_sql}"
        recent_params.extend(rls_params)
    elif company_id:
        recent_sql += " AND i.company_id = ?"
        recent_params.append(company_id)
    recent_sql += " ORDER BY i.invoice_date DESC"
    recent = db.execute_query(recent_sql, recent_params or None)

    # Cuentas por cobrar
    ar_sql = "SELECT * FROM financial.v_accounts_receivable WHERE 1=1"
    ar_params: list = []
    if rls_sql != "1=1":
        ar_sql += f" AND {rls_sql}"
        ar_params.extend(rls_params)
    elif company_id:
        ar_sql += " AND company_id = ?"
        ar_params.append(company_id)
    ar_sql += " ORDER BY outstanding_eur DESC"
    ar = db.execute_query(ar_sql, ar_params or None)

    # Ingresos por cliente (anio actual)
    rev_sql = "SELECT TOP 10 * FROM financial.v_revenue_by_customer WHERE fiscal_year = YEAR(GETDATE())"
    rev_params: list = []
    if rls_sql != "1=1":
        rev_sql += f" AND {rls_sql}"
        rev_params.extend(rls_params)
    elif company_id:
        rev_sql += " AND company_id = ?"
        rev_params.append(company_id)
    rev_sql += " ORDER BY total_gross_eur DESC"
    revenue = db.execute_query(rev_sql, rev_params or None)

    return {
        "kpis": kpis,
        "recent_invoices": recent,
        "accounts_receivable": ar,
        "revenue_by_customer": revenue,
    }
