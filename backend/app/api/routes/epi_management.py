"""
EPI Management API — PaverBD Migration 123
Safety Equipment: Catalog CRUD, Deliveries, Stock alerts, Staff EPI history.
~15 endpoints for comprehensive PPE/EPI management.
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

class EpiCreate(BaseModel):
    epi_code: str = Field(..., min_length=1, max_length=20)
    name: str = Field(..., min_length=2, max_length=200)
    category: str
    description: Optional[str] = None
    brand: Optional[str] = None
    model: Optional[str] = None
    certification: Optional[str] = None
    expiry_months: Optional[int] = None
    stock_minimum: int = 5
    stock_current: int = 0
    unit_cost_eur: Optional[float] = None
    supplier_id: Optional[UUID] = None


class EpiUpdate(BaseModel):
    name: Optional[str] = None
    category: Optional[str] = None
    description: Optional[str] = None
    brand: Optional[str] = None
    model: Optional[str] = None
    certification: Optional[str] = None
    expiry_months: Optional[int] = None
    stock_minimum: Optional[int] = None
    stock_current: Optional[int] = None
    unit_cost_eur: Optional[float] = None
    supplier_id: Optional[UUID] = None


class DeliveryCreate(BaseModel):
    epi_id: UUID
    staff_id: UUID
    quantity: int = Field(default=1, ge=1)
    expiry_date: Optional[date] = None
    size: Optional[str] = None
    signature_obtained: bool = False
    notes: Optional[str] = None


class StockAdjust(BaseModel):
    adjustment: int  # positive = add, negative = subtract
    reason: Optional[str] = None


# ── EPI Catalog ──────────────────────────────────────────────────────

@router.get("/catalog")
@handle_api_error
@catch_api_errors
async def list_epis(
    category: Optional[str] = None,
    stock_status: Optional[str] = None,
    search: Optional[str] = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List EPI catalog with stock status."""
    q = "SELECT * FROM safety.v_epi_stock_alert WHERE 1=1"
    params: list = []
    if category:
        q += " AND category = ?"
        params.append(category)
    if stock_status:
        q += " AND stock_status = ?"
        params.append(stock_status)
    if search:
        q += " AND (epi_code LIKE ? OR name LIKE ? OR brand LIKE ?)"
        params.extend([f"%{search}%", f"%{search}%", f"%{search}%"])
    q += " ORDER BY CASE stock_status WHEN 'sin_stock' THEN 0 WHEN 'bajo_minimo' THEN 1 ELSE 2 END, name"
    rows = db.execute_query(q, params)
    return {"items": rows or [], "total": len(rows or [])}


@router.get("/catalog/{epi_id}")
@handle_api_error
@catch_api_errors
async def get_epi(
    epi_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get EPI detail with recent deliveries."""
    rows = db.execute_query(
        "SELECT * FROM safety.v_epi_stock_alert WHERE id = ?",
        [str(epi_id)],
    )
    if not rows:
        raise HTTPException(404, "EPI no encontrado")
    epi = rows[0]
    deliveries = db.execute_query(
        """SELECT d.*, s.first_name + ' ' + s.last_name AS staff_name
           FROM safety.epi_deliveries d
           LEFT JOIN box00_adn.staff s ON s.id = d.staff_id
           WHERE d.epi_id = ?
           ORDER BY d.delivered_at DESC""",
        [str(epi_id)],
    )
    epi["deliveries"] = deliveries or []
    return epi


@router.post("/catalog")
@handle_api_error
@catch_api_errors
async def create_epi(
    body: EpiCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Add a new EPI to the catalog."""
    db.execute_query(
        """INSERT INTO safety.epi_catalog
           (epi_code, name, category, description, brand, model, certification,
            expiry_months, stock_minimum, stock_current, unit_cost_eur, supplier_id)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?)""",
        [
            body.epi_code, body.name, body.category, body.description,
            body.brand, body.model, body.certification,
            body.expiry_months, body.stock_minimum, body.stock_current,
            body.unit_cost_eur,
            str(body.supplier_id) if body.supplier_id else None,
        ],
    )
    return {"message": "EPI creado", "epi_code": body.epi_code}


@router.put("/catalog/{epi_id}")
@handle_api_error
@catch_api_errors
async def update_epi(
    epi_id: UUID,
    body: EpiUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update EPI catalog entry."""
    sets = []
    params: list = []
    for field, val in body.dict(exclude_unset=True).items():
        sets.append(f"{field} = ?")
        params.append(str(val) if isinstance(val, UUID) else val)
    if not sets:
        raise HTTPException(400, "No hay campos para actualizar")
    params.append(str(epi_id))
    db.execute_query(
        f"UPDATE safety.epi_catalog SET {', '.join(sets)} WHERE id = ?",
        params,
    )
    return {"message": "EPI actualizado"}


@router.delete("/catalog/{epi_id}")
@handle_api_error
@catch_api_errors
async def deactivate_epi(
    epi_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Soft-delete EPI from catalog."""
    db.execute_query(
        "UPDATE safety.epi_catalog SET is_active = 0 WHERE id = ?",
        [str(epi_id)],
    )
    return {"message": "EPI desactivado"}


@router.post("/catalog/{epi_id}/adjust-stock")
@handle_api_error
@catch_api_errors
async def adjust_stock(
    epi_id: UUID,
    body: StockAdjust,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Adjust stock for an EPI (reception, correction, etc.)."""
    db.execute_query(
        """UPDATE safety.epi_catalog
           SET stock_current = stock_current + ?
           WHERE id = ? AND (stock_current + ?) >= 0""",
        [body.adjustment, str(epi_id), body.adjustment],
    )
    return {"message": "Stock ajustado"}


# ── Deliveries ───────────────────────────────────────────────────────

@router.get("/deliveries")
@handle_api_error
@catch_api_errors
async def list_deliveries(
    epi_id: Optional[UUID] = None,
    staff_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List EPI deliveries with optional filters."""
    rls_sql, rls_params = rls_company_filter(user, "s.")
    q = f"""SELECT d.*, e.epi_code, e.name AS epi_name, e.category,
                  s.first_name + ' ' + s.last_name AS staff_name
           FROM safety.epi_deliveries d
           JOIN safety.epi_catalog e ON e.id = d.epi_id
           LEFT JOIN box00_adn.staff s ON s.id = d.staff_id
           WHERE {rls_sql}"""
    params: list = list(rls_params)
    if epi_id:
        q += " AND d.epi_id = ?"
        params.append(str(epi_id))
    if staff_id:
        q += " AND d.staff_id = ?"
        params.append(str(staff_id))
    q += " ORDER BY d.delivered_at DESC"
    rows = db.execute_query(q, params)
    return {"items": rows or []}


@router.post("/deliveries")
@handle_api_error
@catch_api_errors
async def create_delivery(
    body: DeliveryCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Register an EPI delivery to a staff member."""
    db.execute_query(
        """INSERT INTO safety.epi_deliveries
           (epi_id, staff_id, quantity, expiry_date, size, delivered_by, signature_obtained, notes)
           VALUES (?,?,?,?,?,?,?,?)""",
        [
            str(body.epi_id), str(body.staff_id), body.quantity,
            str(body.expiry_date) if body.expiry_date else None,
            body.size, user.get("staff_id"),
            body.signature_obtained, body.notes,
        ],
    )
    # Decrement stock
    db.execute_query(
        "UPDATE safety.epi_catalog SET stock_current = stock_current - ? WHERE id = ? AND stock_current >= ?",
        [body.quantity, str(body.epi_id), body.quantity],
    )
    return {"message": "Entrega registrada"}


# ── Staff EPI History ────────────────────────────────────────────────

@router.get("/staff/{staff_id}/history")
@handle_api_error
@catch_api_errors
async def staff_epi_history(
    staff_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get all EPI deliveries for a specific staff member."""
    # RLS: verificar que el staff pertenece a la empresa del usuario
    rls_sql, rls_params = rls_company_filter(user, "")
    staff_check = db.execute_query(
        f"SELECT id FROM box00_adn.staff WHERE id = ? AND {rls_sql}",
        [str(staff_id)] + rls_params,
    )
    if not staff_check:
        raise HTTPException(404, "Empleado no encontrado")
    rows = db.execute_query(
        """SELECT * FROM safety.v_epi_staff_history
           WHERE staff_id = ?
           ORDER BY delivered_at DESC""",
        [str(staff_id)],
    )
    return {"items": rows or []}


# ── Stock Alerts ─────────────────────────────────────────────────────

@router.get("/alerts")
@handle_api_error
@catch_api_errors
async def stock_alerts(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get EPIs with stock below minimum or out of stock."""
    rows = db.execute_query("""
        SELECT * FROM safety.v_epi_stock_alert
        WHERE stock_status IN ('sin_stock', 'bajo_minimo')
        ORDER BY CASE stock_status WHEN 'sin_stock' THEN 0 ELSE 1 END, name
    """)
    return {"items": rows or [], "total": len(rows or [])}


# ── Categories ───────────────────────────────────────────────────────

@router.get("/categories")
@handle_api_error
@catch_api_errors
async def list_categories(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List EPI categories with counts."""
    rows = db.execute_query("""
        SELECT category, COUNT(*) AS count,
               SUM(stock_current) AS total_stock,
               SUM(CASE WHEN stock_current < stock_minimum THEN 1 ELSE 0 END) AS alerts
        FROM safety.epi_catalog
        WHERE is_active = 1
        GROUP BY category
        ORDER BY category
    """)
    return {"items": rows or []}


# ── Dashboard ────────────────────────────────────────────────────────

@router.get("/dashboard")
@handle_api_error
@catch_api_errors
async def epi_dashboard(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """EPI management dashboard KPIs."""
    rows = db.execute_query("""
        SELECT
            (SELECT COUNT(*) FROM safety.epi_catalog WHERE is_active = 1) AS total_epis,
            (SELECT COUNT(*) FROM safety.epi_catalog WHERE is_active = 1 AND stock_current <= 0) AS out_of_stock,
            (SELECT COUNT(*) FROM safety.epi_catalog WHERE is_active = 1 AND stock_current > 0 AND stock_current < stock_minimum) AS below_minimum,
            (SELECT COUNT(*) FROM safety.epi_deliveries WHERE delivered_at >= DATEADD(MONTH, -1, GETDATE())) AS deliveries_last_month,
            (SELECT SUM(stock_current * ISNULL(unit_cost_eur, 0)) FROM safety.epi_catalog WHERE is_active = 1) AS stock_value_eur,
            (SELECT COUNT(DISTINCT staff_id) FROM safety.epi_deliveries WHERE delivered_at >= DATEADD(MONTH, -1, GETDATE())) AS staff_served_last_month
    """)
    return rows[0] if rows else {}
