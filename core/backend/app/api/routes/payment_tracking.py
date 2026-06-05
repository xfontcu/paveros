"""
Payment Tracking API — PaverBD Migration 122
Control de Cobros: Aging report, Payment entries, Overdue invoices, Reminders.
~10 endpoints integrated with commercial.invoices.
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


# ── Pydantic Models ──────────────────────────────────────────────────

class PaymentCreate(BaseModel):
    invoice_id: UUID
    amount_eur: float = Field(..., gt=0)
    payment_date: date
    payment_method: str = "transferencia"
    reference: Optional[str] = None
    notes: Optional[str] = None


class ReminderSend(BaseModel):
    invoice_id: UUID
    notes: Optional[str] = None


# ── Aging Report ─────────────────────────────────────────────────────

@router.get("/aging")
@handle_api_error
@catch_api_errors
async def aging_report(
    bucket: Optional[str] = None,
    customer_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Payment aging report with bucket breakdown."""
    rls_sql, rls_params = rls_company_filter(user)
    q = f"SELECT * FROM commercial.v_payment_aging WHERE {rls_sql}"
    params: list = list(rls_params)
    if bucket:
        q += " AND aging_bucket = ?"
        params.append(bucket)
    if customer_id:
        q += " AND customer_id = ?"
        params.append(str(customer_id))
    q += " ORDER BY days_since_invoice DESC"
    rows = db.execute_query(q, params)
    return {"items": rows or [], "total": len(rows or [])}


@router.get("/aging/summary")
@handle_api_error
@catch_api_errors
async def aging_summary(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Aging summary by bucket."""
    rls_sql, rls_params = rls_company_filter(user)
    rows = db.execute_query("""
        SELECT
            aging_bucket,
            COUNT(*) AS invoice_count,
            SUM(remaining_eur) AS total_remaining_eur
        FROM commercial.v_payment_aging
        WHERE remaining_eur > 0 AND """ + rls_sql + """
        GROUP BY aging_bucket
        ORDER BY CASE aging_bucket
            WHEN 'al_dia' THEN 1
            WHEN '30_60_dias' THEN 2
            WHEN '60_90_dias' THEN 3
            WHEN 'mas_90_dias' THEN 4
            ELSE 5 END
    """, list(rls_params))
    return {"buckets": rows or []}


# ── Payment Entries ──────────────────────────────────────────────────

@router.get("/entries")
@handle_api_error
@catch_api_errors
async def list_payments(
    invoice_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List payment entries, optionally filtered by invoice."""
    rls_sql, rls_params = rls_company_filter(user, "i.")
    q = """SELECT pe.*, i.invoice_code,
                  s.first_name + ' ' + s.last_name AS registered_by_name
           FROM commercial.payment_entries pe
           JOIN commercial.invoices i ON i.id = pe.invoice_id
           LEFT JOIN box00_adn.staff s ON s.id = pe.registered_by
           WHERE """ + rls_sql
    params: list = list(rls_params)
    if invoice_id:
        q += " AND pe.invoice_id = ?"
        params.append(str(invoice_id))
    q += " ORDER BY pe.payment_date DESC"
    rows = db.execute_query(q, params)
    return {"items": rows or []}


@router.post("/entries")
@handle_api_error
@catch_api_errors
async def register_payment(
    body: PaymentCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Register a payment for an invoice."""
    # Insert payment entry
    db.execute_query(
        """INSERT INTO commercial.payment_entries
           (invoice_id, amount_eur, payment_date, payment_method, reference, notes, registered_by)
           VALUES (?,?,?,?,?,?,?)""",
        [
            str(body.invoice_id), body.amount_eur, str(body.payment_date),
            body.payment_method, body.reference, body.notes,
            user.get("staff_id"),
        ],
    )
    # Update invoice paid_amount and status
    db.execute_query(
        """UPDATE commercial.invoices
           SET paid_amount_eur = ISNULL((
                   SELECT SUM(amount_eur) FROM commercial.payment_entries WHERE invoice_id = ?
               ), 0),
               last_payment_at = SYSUTCDATETIME(),
               payment_status = CASE
                   WHEN ISNULL((SELECT SUM(amount_eur) FROM commercial.payment_entries WHERE invoice_id = ?), 0)
                        >= ISNULL(total_eur, 0) THEN 'cobrada'
                   WHEN ISNULL((SELECT SUM(amount_eur) FROM commercial.payment_entries WHERE invoice_id = ?), 0) > 0
                        THEN 'parcial'
                   ELSE 'pendiente'
               END
           WHERE id = ?""",
        [str(body.invoice_id), str(body.invoice_id), str(body.invoice_id), str(body.invoice_id)],
    )
    return {"message": "Pago registrado"}


# ── Overdue ──────────────────────────────────────────────────────────

@router.get("/overdue")
@handle_api_error
@catch_api_errors
async def overdue_invoices(
    min_days: int = Query(default=30),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List overdue invoices (older than min_days with remaining balance)."""
    rls_sql, rls_params = rls_company_filter(user)
    rows = db.execute_query(
        f"""SELECT * FROM commercial.v_payment_aging
           WHERE remaining_eur > 0 AND days_since_invoice >= ? AND {rls_sql}
           ORDER BY days_since_invoice DESC""",
        [min_days] + list(rls_params),
    )
    return {"items": rows or [], "total": len(rows or [])}


# ── Reminders ────────────────────────────────────────────────────────

@router.post("/reminders")
@handle_api_error
@catch_api_errors
async def send_reminder(
    body: ReminderSend,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Mark a payment reminder as sent."""
    db.execute_query(
        """UPDATE commercial.invoices
           SET reminder_sent_at = SYSUTCDATETIME(),
               reminder_count = ISNULL(reminder_count, 0) + 1,
               payment_status = CASE WHEN payment_status = 'pendiente' THEN 'reclamada' ELSE payment_status END
           WHERE id = ?""",
        [str(body.invoice_id)],
    )
    return {"message": "Recordatorio registrado"}


# ── Dashboard ────────────────────────────────────────────────────────

@router.get("/dashboard")
@handle_api_error
@catch_api_errors
async def payment_dashboard(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Payment tracking KPIs."""
    rls_sql, rls_params = rls_company_filter(user)
    # Each subquery needs its own copy of rls_params (5 subqueries)
    all_params = list(rls_params) * 5
    rows = db.execute_query("""
        SELECT
            (SELECT COUNT(*) FROM commercial.invoices WHERE is_active = 1 AND """ + rls_sql + """ AND ISNULL(payment_status,'pendiente') = 'pendiente') AS pending_count,
            (SELECT SUM(ISNULL(total_eur,0) - ISNULL(paid_amount_eur,0)) FROM commercial.invoices
             WHERE is_active = 1 AND """ + rls_sql + """ AND ISNULL(payment_status,'pendiente') IN ('pendiente','parcial','reclamada')) AS total_pending_eur,
            (SELECT COUNT(*) FROM commercial.invoices WHERE is_active = 1 AND """ + rls_sql + """ AND payment_status = 'cobrada') AS paid_count,
            (SELECT SUM(ISNULL(paid_amount_eur,0)) FROM commercial.invoices WHERE is_active = 1 AND """ + rls_sql + """) AS total_collected_eur,
            (SELECT COUNT(*) FROM commercial.invoices WHERE is_active = 1 AND """ + rls_sql + """
             AND DATEDIFF(DAY, created_at, GETDATE()) > 90
             AND (ISNULL(total_eur,0) - ISNULL(paid_amount_eur,0)) > 0) AS critical_overdue_count
    """, all_params)
    return rows[0] if rows else {}
