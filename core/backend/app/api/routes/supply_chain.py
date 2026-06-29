from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from typing import Any, Optional
from app.database import db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()

# ── Pydantic models ──────────────────────────────────────────────────────────

class SupplierCreate(BaseModel):
    company_id: Optional[Any] = None
    name: str
    tax_id: Optional[str] = None
    tier_level: int = 1
    country: Optional[str] = None
    city: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    website: Optional[str] = None
    is_approved: bool = False
    notes: Optional[str] = None

class SupplierUpdate(BaseModel):
    name: Optional[str] = None
    tax_id: Optional[str] = None
    tier_level: Optional[int] = None
    country: Optional[str] = None
    city: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    website: Optional[str] = None
    is_approved: Optional[bool] = None
    is_active: Optional[bool] = None
    notes: Optional[str] = None

class MaterialCreate(BaseModel):
    supplier_id: int
    material_name: str
    material_category: Optional[str] = None
    unit_price: Optional[float] = None
    currency: str = "EUR"
    lead_time_days: Optional[int] = None
    min_order_qty: Optional[float] = None
    criticality: str = "standard"
    notes: Optional[str] = None

class MaterialUpdate(BaseModel):
    material_name: Optional[str] = None
    material_category: Optional[str] = None
    unit_price: Optional[float] = None
    currency: Optional[str] = None
    lead_time_days: Optional[int] = None
    min_order_qty: Optional[float] = None
    criticality: Optional[str] = None
    is_active: Optional[bool] = None
    notes: Optional[str] = None

class RiskEventCreate(BaseModel):
    supplier_id: int
    event_type: str
    severity: str = "medium"
    description: Optional[str] = None
    affected_materials: Optional[str] = None
    estimated_impact_eur: Optional[float] = None

class RiskEventUpdate(BaseModel):
    status: Optional[str] = None
    severity: Optional[str] = None
    mitigation: Optional[str] = None
    resolved_at: Optional[str] = None
    notes: Optional[str] = None

class PerformanceCreate(BaseModel):
    supplier_id: int
    evaluation_period: str
    quality_score: Optional[float] = None
    delivery_score: Optional[float] = None
    price_score: Optional[float] = None
    communication_score: Optional[float] = None
    overall_score: Optional[float] = None
    notes: Optional[str] = None

class CriticalityCreate(BaseModel):
    material_name: str
    material_category: Optional[str] = None
    criticality_level: str = "standard"
    single_source: bool = False
    substitution_difficulty: str = "easy"
    stock_days: Optional[int] = None
    notes: Optional[str] = None

# ── Suppliers ─────────────────────────────────────────────────────────────────

@router.get("/supply/suppliers")
@catch_api_errors
async def list_suppliers(
    tier_level: int = Query(None),
    is_approved: bool = Query(None),
    is_active: bool = Query(True),
    user: dict = Depends(get_current_user),
):
    # master.suppliers has no company_id — shared master data, no RLS filter
    where_parts = []
    params = []
    if is_active is not None:
        where_parts.append("is_active = ?")
        params.append(1 if is_active else 0)
    if tier_level is not None:
        where_parts.append("tier_level = ?")
        params.append(tier_level)
    if is_approved is not None:
        where_parts.append("is_approved = ?")
        params.append(1 if is_approved else 0)
    where = ("WHERE " + " AND ".join(where_parts)) if where_parts else ""
    rows = db.execute_query(
        f"""SELECT id, code, name, tax_id, country_code, is_homologated, supplier_type,
               lead_time_days, payment_terms_days, contact_name, contact_email, contact_phone,
               quality_score, delivery_score, price_score, overall_score, homologation_status,
               kraljic_category, tier_level, is_approved, risk_level, is_active,
               created_at, modified_at
        FROM master.suppliers {where} ORDER BY name""",
        params,
    )
    return rows or []

@router.get("/supply/suppliers/scorecard")
@catch_api_errors
async def supplier_scorecard(user: dict = Depends(get_current_user)):
    # supply.v_supplier_scorecard has no company_id — shared master data, no RLS filter
    # Correct sort column is latest_score (overall_score does not exist in this view)
    rows = db.execute_query(
        "SELECT * FROM supply.v_supplier_scorecard ORDER BY latest_score DESC"
    )
    return rows or []

@router.get("/supply/suppliers/{supplier_id}")
@catch_api_errors
async def get_supplier(supplier_id: str, user: dict = Depends(get_current_user)):
    # master.suppliers is shared master data (no company_id) — no RLS filter
    rows = db.execute_query(
        """SELECT id, code, name, tax_id, country_code, is_homologated, supplier_type,
               lead_time_days, payment_terms_days, contact_name, contact_email, contact_phone,
               quality_score, delivery_score, price_score, overall_score, homologation_status,
               kraljic_category, tier_level, is_approved, risk_level, is_active,
               created_at, modified_at
        FROM master.suppliers WHERE id = ?""", [supplier_id]
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Supplier not found")
    return rows[0]

@router.post("/supply/suppliers", status_code=201)
@catch_api_errors
async def create_supplier(body: SupplierCreate, user: dict = Depends(require_permission(2))):
    data = body.dict(exclude_none=True)
    cols = ", ".join(data.keys())
    placeholders = ", ".join(["?"] * len(data))
    affected = db.execute_non_query(
        f"INSERT INTO master.suppliers ({cols}) VALUES ({placeholders})",
        list(data.values()),
    )
    if not affected:
        raise HTTPException(status_code=500, detail="Failed to create supplier")
    rows = db.execute_query(
        "SELECT TOP 1 * FROM master.suppliers ORDER BY created_at DESC"
    )
    return rows[0] if rows else {"ok": True}

@router.put("/supply/suppliers/{supplier_id}")
@catch_api_errors
async def update_supplier(supplier_id: str, body: SupplierUpdate, user: dict = Depends(require_permission(2))):
    data = body.dict(exclude_none=True)
    if not data:
        raise HTTPException(status_code=400, detail="No fields to update")
    # Convert booleans to int for SQL Server
    for k in ("is_approved", "is_active"):
        if k in data and isinstance(data[k], bool):
            data[k] = 1 if data[k] else 0
    set_clause = ", ".join(f"{k} = ?" for k in data.keys())
    params = list(data.values()) + [supplier_id]
    affected = db.execute_non_query(
        f"UPDATE master.suppliers SET {set_clause} WHERE id = ?", params
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Supplier not found")
    return await get_supplier(supplier_id)

# ── Materials ─────────────────────────────────────────────────────────────────

@router.get("/supply/materials")
@catch_api_errors
async def list_materials(
    supplier_id: str = Query(None),
    criticality: str = Query(None),
    material_category: str = Query(None),
    user: dict = Depends(get_current_user),
):
    # supply.supplier_materials has no company_id — shared master data, no RLS filter
    where_parts = []
    params = []
    if supplier_id is not None:
        where_parts.append("supplier_id = ?")
        params.append(supplier_id)
    if criticality is not None:
        where_parts.append("criticality = ?")
        params.append(criticality)
    if material_category is not None:
        where_parts.append("material_category = ?")
        params.append(material_category)
    where = ("WHERE " + " AND ".join(where_parts)) if where_parts else ""
    rows = db.execute_query(
        f"""SELECT sm_id, supplier_id, material_name, material_code, material_category,
               unit_price, currency, moq, lead_time_days, alternative_supplier_id,
               alternative_priority, criticality, last_price_date, price_trend,
               is_active, created_at, master_supplier_id, master_alt_supplier_id, modified_at
        FROM supply.supplier_materials {where} ORDER BY material_name""",
        params,
    )
    return rows or []

@router.post("/supply/materials", status_code=201)
@catch_api_errors
async def create_material(body: MaterialCreate, user: dict = Depends(require_permission(2))):
    data = body.dict(exclude_none=True)
    cols = ", ".join(data.keys())
    placeholders = ", ".join(["?"] * len(data))
    affected = db.execute_non_query(
        f"INSERT INTO supply.supplier_materials ({cols}) VALUES ({placeholders})",
        list(data.values()),
    )
    if not affected:
        raise HTTPException(status_code=500, detail="Failed to create material")
    return {"ok": True}

@router.put("/supply/materials/{sm_id}")
@catch_api_errors
async def update_material(sm_id: int, body: MaterialUpdate, user: dict = Depends(require_permission(2))):
    data = body.dict(exclude_none=True)
    if not data:
        raise HTTPException(status_code=400, detail="No fields to update")
    if "is_active" in data and isinstance(data["is_active"], bool):
        data["is_active"] = 1 if data["is_active"] else 0
    set_clause = ", ".join(f"{k} = ?" for k in data.keys())
    params = list(data.values()) + [sm_id]
    affected = db.execute_non_query(
        f"UPDATE supply.supplier_materials SET {set_clause} WHERE sm_id = ?", params
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Material not found")
    return {"ok": True, "sm_id": sm_id}

# ── Risk Events ───────────────────────────────────────────────────────────────

@router.get("/supply/risks")
@catch_api_errors
async def list_risks(
    status: str = Query(None),
    severity: str = Query(None),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter (supply_risk_events has company_id)
    rls_sql, rls_params = rls_company_filter(user, "")
    where_parts = [rls_sql]
    params = list(rls_params)
    if status is not None:
        where_parts.append("status = ?")
        params.append(status)
    if severity is not None:
        where_parts.append("severity = ?")
        params.append(severity)
    where = "WHERE " + " AND ".join(where_parts)
    rows = db.execute_query(
        f"""SELECT event_id, event_code, event_type, severity, supplier_id, affected_materials,
               description, impact_assessment, mitigation_actions, estimated_recovery,
               actual_recovery, financial_impact_eur, status, reported_by,
               created_at, updated_at, master_supplier_id, modified_at, company_id
        FROM supply.supply_risk_events {where} ORDER BY created_at DESC""",
        params,
    )
    return rows or []

@router.post("/supply/risks", status_code=201)
@catch_api_errors
async def create_risk(body: RiskEventCreate, user: dict = Depends(require_permission(2))):
    data = body.dict(exclude_none=True)
    cols = ", ".join(data.keys())
    placeholders = ", ".join(["?"] * len(data))
    affected = db.execute_non_query(
        f"INSERT INTO supply.supply_risk_events ({cols}) VALUES ({placeholders})",
        list(data.values()),
    )
    if not affected:
        raise HTTPException(status_code=500, detail="Failed to create risk event")
    return {"ok": True}

@router.put("/supply/risks/{event_id}")
@catch_api_errors
async def update_risk(event_id: int, body: RiskEventUpdate, user: dict = Depends(require_permission(2))):
    data = body.dict(exclude_none=True)
    if not data:
        raise HTTPException(status_code=400, detail="No fields to update")
    set_clause = ", ".join(f"{k} = ?" for k in data.keys())
    params = list(data.values()) + [event_id]
    affected = db.execute_non_query(
        f"UPDATE supply.supply_risk_events SET {set_clause} WHERE event_id = ?", params
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Risk event not found")
    return {"ok": True, "event_id": event_id}

# ── Performance ───────────────────────────────────────────────────────────────

@router.get("/supply/performance/{supplier_id}")
@catch_api_errors
async def list_performance(supplier_id: int, user: dict = Depends(get_current_user)):
    # supply.supplier_performance has no company_id — shared master data, no RLS filter
    rows = db.execute_query(
        """SELECT perf_id, supplier_id, period_year, period_month, on_time_delivery_pct,
               quality_ppm, quality_reject_pct, responsiveness_score, flexibility_score,
               documentation_score, overall_score, total_orders, total_value_eur, notes,
               evaluated_by, evaluated_at, created_at, master_supplier_id
        FROM supply.supplier_performance
        WHERE supplier_id = ?
        ORDER BY period_year DESC, period_month DESC""",
        [supplier_id],
    )
    return rows or []

@router.post("/supply/performance", status_code=201)
@catch_api_errors
async def create_performance(body: PerformanceCreate, user: dict = Depends(require_permission(2))):
    data = body.dict(exclude_none=True)
    cols = ", ".join(data.keys())
    placeholders = ", ".join(["?"] * len(data))
    affected = db.execute_non_query(
        f"INSERT INTO supply.supplier_performance ({cols}) VALUES ({placeholders})",
        list(data.values()),
    )
    if not affected:
        raise HTTPException(status_code=500, detail="Failed to create performance record")
    return {"ok": True}

# ── Criticality ───────────────────────────────────────────────────────────────

@router.get("/supply/criticality")
@catch_api_errors
async def list_criticality(user: dict = Depends(get_current_user)):
    # RLS: company_id filter (material_criticality has company_id)
    rls_sql, rls_params = rls_company_filter(user, "")
    rows = db.execute_query(
        f"""SELECT mc_id, material_name, material_category, supply_risk_score, business_impact_score,
               quadrant, num_suppliers, safety_stock_days, annual_spend_eur, substitution_possible,
               strategy, last_reviewed, reviewed_by, created_at, company_id
        FROM supply.material_criticality
        WHERE {rls_sql}
        ORDER BY supply_risk_score DESC, material_name""",
        rls_params,
    )
    return rows or []

@router.post("/supply/criticality", status_code=201)
@catch_api_errors
async def create_criticality(body: CriticalityCreate, user: dict = Depends(require_permission(2))):
    data = body.dict(exclude_none=True)
    if "single_source" in data and isinstance(data["single_source"], bool):
        data["single_source"] = 1 if data["single_source"] else 0
    cols = ", ".join(data.keys())
    placeholders = ", ".join(["?"] * len(data))
    affected = db.execute_non_query(
        f"INSERT INTO supply.material_criticality ({cols}) VALUES ({placeholders})",
        list(data.values()),
    )
    if not affected:
        raise HTTPException(status_code=500, detail="Failed to create criticality record")
    return {"ok": True}

# ── Dashboard ─────────────────────────────────────────────────────────────────

@router.get("/supply/dashboard")
@catch_api_errors
async def risk_dashboard(user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    rows = db.execute_query(
        f"SELECT * FROM supply.v_risk_dashboard WHERE {rls_sql}", rls_params
    )
    return rows or []
