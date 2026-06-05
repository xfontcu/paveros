"""
Supplier Framework Contracts API — PaverBD Migration 127
Contracts CRUD, price lists, expiry alerts, consumed value tracking.
~10 endpoints for procurement contract management.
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

class ContractCreate(BaseModel):
    supplier_id: UUID
    title: str = Field(..., min_length=2, max_length=300)
    contract_type: str = Field(default='marco', pattern=r'^(marco|puntual|anual)$')
    start_date: date
    end_date: date
    status: str = Field(default='activo', pattern=r'^(borrador|activo|vencido|cancelado)$')
    total_value_eur: Optional[float] = None
    payment_terms_days: int = Field(default=30, ge=1)
    notes: Optional[str] = None

class ContractUpdate(BaseModel):
    title: Optional[str] = None
    contract_type: Optional[str] = None
    start_date: Optional[date] = None
    end_date: Optional[date] = None
    status: Optional[str] = None
    total_value_eur: Optional[float] = None
    consumed_value_eur: Optional[float] = None
    payment_terms_days: Optional[int] = None
    notes: Optional[str] = None

class PriceItemCreate(BaseModel):
    service_code: Optional[str] = None
    service_name: str = Field(..., min_length=1, max_length=200)
    unit_price_eur: float = Field(..., ge=0)
    price_unit: str = Field(default='hora', pattern=r'^(hora|pieza|kg|lote|unidad|m2|ml)$')
    min_quantity: Optional[int] = None
    valid_from: Optional[date] = None
    valid_to: Optional[date] = None

# -- Dashboard ---------------------------------------------------------------

@router.get("/dashboard")
@handle_api_error
@catch_api_errors
async def contracts_dashboard(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Contract KPIs: active, expiring, consumed value."""
    kpis = db.execute_query(f"""
        SELECT
            COUNT(*) AS total,
            SUM(CASE WHEN status = 'activo' THEN 1 ELSE 0 END) AS active,
            SUM(CASE WHEN status = 'vencido' THEN 1 ELSE 0 END) AS expired,
            SUM(CASE WHEN status = 'borrador' THEN 1 ELSE 0 END) AS draft,
            SUM(CASE WHEN DATEDIFF(DAY, GETDATE(), end_date) <= 30 AND status = 'activo' THEN 1 ELSE 0 END) AS expiring_soon,
            SUM(ISNULL(total_value_eur, 0)) AS total_value_eur,
            SUM(consumed_value_eur) AS consumed_value_eur
        FROM procurement.framework_contracts WHERE is_active = 1
        AND {rls_sql}
    """, rls_params)
    return {"kpis": kpis[0] if kpis else {}}

# -- List contracts ----------------------------------------------------------

@router.get("/")
@handle_api_error
@catch_api_errors
async def list_contracts(
    status: Optional[str] = None,
    contract_type: Optional[str] = None,
    supplier_id: Optional[UUID] = None,
    expiring_soon: Optional[bool] = None,
    search: Optional[str] = None,
    limit: int = Query(default=50, le=200),
    offset: int = Query(default=0, ge=0),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""List framework contracts with filters."""
    q = "SELECT * FROM procurement.v_contract_status WHERE 1=1"
    params: list = []
    if status:
        q += " AND status = ?"
        params.append(status)
    if contract_type:
        q += " AND contract_type = ?"
        params.append(contract_type)
    if supplier_id:
        q += " AND supplier_id = ?"
        params.append(str(supplier_id))
    if expiring_soon:
        q += " AND expiring_soon = 1"
    if search:
        q += " AND (title LIKE ? OR contract_code LIKE ? OR supplier_name LIKE ?)"
        params.extend([f"%{search}%", f"%{search}%", f"%{search}%"])
    q += " ORDER BY end_date ASC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, limit])
    q += f" AND {rls_sql}"
    params.extend(rls_params)
    rows = db.execute_query(q, params)
    return {"items": rows or [], "offset": offset, "limit": limit}

# -- Expiring soon -----------------------------------------------------------

@router.get("/alerts/expiring")
@handle_api_error
@catch_api_errors
async def expiring_contracts(
    days: int = Query(default=30, ge=1, le=180),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""List contracts expiring within N days."""
    rows = db.execute_query(f"""
        SELECT * FROM procurement.v_contract_status
        WHERE status = 'activo' AND days_to_expiry <= ? AND days_to_expiry >= 0
        AND {rls_sql}
        ORDER BY days_to_expiry ASC
    """, [days] + rls_params)
    return {"items": rows or [], "days_threshold": days}

# -- Get contract detail -----------------------------------------------------

@router.get("/{contract_id}")
@handle_api_error
@catch_api_errors
async def get_contract(
    contract_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Get contract with price list."""
    contract = db.execute_query(
        "SELECT * FROM procurement.v_contract_status WHERE id = ?",
        [str(contract_id)]
    )
    if not contract:
        raise HTTPException(404, "Contrato no encontrado")
    prices = db.execute_query(
        f"""SELECT id, contract_id, service_code, service_name, unit_price_eur, price_unit,
               min_quantity, valid_from, valid_to, is_active, created_at
        FROM procurement.contract_price_list WHERE contract_id = ? AND is_active = 1 ORDER BY service_name AND {rls_sql}""",
        [str(contract_id)]
    )
    return {"contract": contract[0], "price_list": prices or []}

# -- Create contract ---------------------------------------------------------

@router.post("/")
@handle_api_error
@catch_api_errors
async def create_contract(
    body: ContractCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Create a new framework contract."""
    seq = db.execute_query("SELECT NEXT VALUE FOR procurement.seq_contract_code AS n")
    code = f"CM-{seq[0]['n']:04d}"
    db.execute_query("""
        INSERT INTO procurement.framework_contracts
            (contract_code, supplier_id, title, contract_type, start_date, end_date,
             status, total_value_eur, payment_terms_days, notes)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, [
        code, str(body.supplier_id), body.title, body.contract_type,
        body.start_date.isoformat(), body.end_date.isoformat(),
        body.status, body.total_value_eur, body.payment_terms_days, body.notes,
    ])
    created = db.execute_query(
        "SELECT * FROM procurement.v_contract_status WHERE contract_code = ?", [code]
    )
    return {"item": created[0] if created else {"contract_code": code}, "message": "Contrato creado"}

# -- Update contract ---------------------------------------------------------

@router.put("/{contract_id}")
@handle_api_error
@catch_api_errors
async def update_contract(
    contract_id: UUID,
    body: ContractUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update contract fields."""
    sets: list[str] = []
    params: list = []
    for field in [
        "title", "contract_type", "status", "total_value_eur",
        "consumed_value_eur", "payment_terms_days", "notes"
    ]:
        val = getattr(body, field, None)
        if val is not None:
            sets.append(f"{field} = ?")
            params.append(val)
    for date_field in ["start_date", "end_date"]:
        val = getattr(body, date_field, None)
        if val is not None:
            sets.append(f"{date_field} = ?")
            params.append(val.isoformat())
    if not sets:
        raise HTTPException(400, "Sin campos para actualizar")
    params.append(str(contract_id))
    db.execute_query(
        f"UPDATE procurement.framework_contracts SET {', '.join(sets)} WHERE id = ?", params
    )
    updated = db.execute_query(
        "SELECT * FROM procurement.v_contract_status WHERE id = ?", [str(contract_id)]
    )
    return {"item": updated[0] if updated else {}, "message": "Contrato actualizado"}

# -- Delete (soft) -----------------------------------------------------------

@router.delete("/{contract_id}")
@handle_api_error
@catch_api_errors
async def delete_contract(
    contract_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Soft-delete a contract."""
    db.execute_query(
        "UPDATE procurement.framework_contracts SET is_active = 0 WHERE id = ?",
        [str(contract_id)]
    )
    return {"message": "Contrato eliminado"}

# -- Price list CRUD ---------------------------------------------------------

@router.post("/{contract_id}/prices")
@handle_api_error
@catch_api_errors
async def add_price_item(
    contract_id: UUID,
    body: PriceItemCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Add a price item to a contract."""
    db.execute_query("""
        INSERT INTO procurement.contract_price_list
            (contract_id, service_code, service_name, unit_price_eur, price_unit,
             min_quantity, valid_from, valid_to)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    """, [
        str(contract_id), body.service_code, body.service_name,
        body.unit_price_eur, body.price_unit, body.min_quantity,
        body.valid_from.isoformat() if body.valid_from else None,
        body.valid_to.isoformat() if body.valid_to else None,
    ])
    return {"message": "Precio anadido al contrato"}

@router.delete("/{contract_id}/prices/{price_id}")
@handle_api_error
@catch_api_errors
async def remove_price_item(
    contract_id: UUID,
    price_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Remove a price item from a contract."""
    db.execute_query(
        "UPDATE procurement.contract_price_list SET is_active = 0 WHERE id = ? AND contract_id = ?",
        [str(price_id), str(contract_id)]
    )
    return {"message": "Precio eliminado"}
