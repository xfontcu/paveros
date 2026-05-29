"""
Sustainability ESG Router — PaverBD (Migración 39)
Endpoints para Energy, Carbon, Targets/Scorecard, Waste, Water, Supplier ESG, Emission Factors.

Rol 17 (Sostenibilidad): generosidad intergeneracional
"""

import logging
from typing import Any, Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from app.database import db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ═══════════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ═══════════════════════════════════════════════════════════════════════════════


class EnergyReadingCreate(BaseModel):
    machine_id: Optional[str] = None
    energy_source: str
    kwh_consumed: float
    shift_date: str
    shift_number: Optional[int] = None
    cost_eur: Optional[float] = None
    company_id: Optional[Any] = None


class PCFCreate(BaseModel):
    product_id: Optional[str] = None
    die_id: Optional[str] = None
    calculation_date: str
    material_co2_kg: float = 0
    energy_co2_kg: float = 0
    transport_co2_kg: float = 0
    waste_co2_kg: float = 0
    recycling_credit_kg: float = 0
    total_co2_kg: float = 0
    co2_per_piece_kg: Optional[float] = None
    pieces_produced: Optional[int] = None
    company_id: Optional[Any] = None


class TargetUpdate(BaseModel):
    current_value: Optional[float] = None
    current_year: Optional[int] = None


class WasteRecordCreate(BaseModel):
    waste_type: str
    material_type: Optional[str] = None
    weight_kg: float
    destination: str
    waste_date: str
    recycler_name: Optional[str] = None
    revenue_eur: Optional[float] = None
    company_id: Optional[Any] = None


class WaterConsumptionCreate(BaseModel):
    source: Optional[str] = None
    consumption_m3: float
    reading_date: str
    area: Optional[str] = None
    cost_eur: Optional[float] = None
    company_id: Optional[Any] = None


class SupplierEsgScoreCreate(BaseModel):
    supplier_id: str
    evaluation_date: str
    environmental_score: Optional[float] = None
    social_score: Optional[float] = None
    governance_score: Optional[float] = None
    overall_score: Optional[float] = None
    certifications: Optional[str] = None
    notes: Optional[str] = None
    company_id: Optional[Any] = None


# ═══════════════════════════════════════════════════════════════════════════════
# ENERGY
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/energy")
@catch_api_errors
async def list_energy_readings(
    machine_id: Optional[str] = None,
    energy_source: Optional[str] = None,
    shift_date_from: Optional[str] = None,
    shift_date_to: Optional[str] = None,
    company_id: int = Query(20),
    user: dict = Depends(get_current_user),
):
    """List energy readings with optional filters."""
    rls_sql, rls_params = rls_company_filter(user)
    conditions = [rls_sql]
    params = list(rls_params)

    if machine_id:
        conditions.append("machine_id = ?")
        params.append(machine_id)
    if energy_source:
        conditions.append("energy_source = ?")
        params.append(energy_source)
    if shift_date_from:
        conditions.append("shift_date >= ?")
        params.append(shift_date_from)
    if shift_date_to:
        conditions.append("shift_date <= ?")
        params.append(shift_date_to)

    where = " AND ".join(conditions)
    rows = db.execute_query(
        f"""SELECT TOP 500 *
            FROM sustainability.energy_readings
            WHERE {where}
            ORDER BY shift_date DESC""",
        tuple(params),
    )
    return {"energy_readings": rows, "count": len(rows)}


@router.post("/energy")
@catch_api_errors
async def create_energy_reading(req: EnergyReadingCreate, user: dict = Depends(require_permission(2))):
    """Create a new energy reading."""
    db.execute_non_query(
        """INSERT INTO sustainability.energy_readings
               (machine_id, energy_source, kwh_consumed, shift_date,
                shift_number, cost_eur, company_id)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        (
            req.machine_id, req.energy_source, req.kwh_consumed,
            req.shift_date, req.shift_number, req.cost_eur, req.company_id,
        ),
    )
    return {"status": "created"}


@router.get("/energy/summary")
@catch_api_errors
async def energy_summary(
    company_id: int = Query(20),
    user: dict = Depends(get_current_user),
):
    """Aggregated energy consumption by source and month."""
    rls_sql, rls_params = rls_company_filter(user)
    rows = db.execute_query(
        f"""SELECT energy_source,
                  YEAR(shift_date) AS year,
                  MONTH(shift_date) AS month,
                  SUM(kwh_consumed) AS total_kwh,
                  SUM(cost_eur) AS total_cost_eur,
                  COUNT(*) AS reading_count
           FROM sustainability.energy_readings
           WHERE {rls_sql}
           GROUP BY energy_source, YEAR(shift_date), MONTH(shift_date)
           ORDER BY year DESC, month DESC, energy_source""",
        tuple(rls_params) if rls_params else None,
    )
    return {"summary": rows, "count": len(rows)}


# ═══════════════════════════════════════════════════════════════════════════════
# CARBON
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/carbon")
@catch_api_errors
async def carbon_summary(
    year: Optional[int] = None,
    company_id: Optional[int] = None,
    user: dict = Depends(get_current_user),
):
    """Carbon summary from v_carbon_summary view."""
    rls_sql, rls_params = rls_company_filter(user)
    conditions = [rls_sql]
    params = list(rls_params)

    if year:
        conditions.append("year = ?")
        params.append(year)
    if company_id:
        conditions.append("company_id = ?")
        params.append(company_id)

    where = " AND ".join(conditions)
    rows = db.execute_query(
        f"""SELECT *
            FROM sustainability.v_carbon_summary
            WHERE {where}
            ORDER BY year DESC""",
        tuple(params) if params else None,
    )
    return {"carbon_summary": rows, "count": len(rows)}


@router.get("/pcf")
@catch_api_errors
async def list_pcf(user: dict = Depends(get_current_user)):
    """List product carbon footprint records."""
    rows = db.execute_query(
        """SELECT TOP 500 id, die_id, product_id, production_order_id, calculation_date,
               material_co2_kg, energy_co2_kg, transport_co2_kg, waste_co2_kg, recycling_credit_kg,
               total_co2_kg, co2_per_piece_kg, pieces_produced, notes, created_at
           FROM sustainability.product_carbon_footprint
           ORDER BY calculation_date DESC"""
    )
    return {"pcf": rows, "count": len(rows)}


@router.post("/pcf")
@catch_api_errors
async def create_pcf(req: PCFCreate, user: dict = Depends(require_permission(2))):
    """Create a product carbon footprint record."""
    db.execute_non_query(
        """INSERT INTO sustainability.product_carbon_footprint
               (product_id, die_id, calculation_date,
                material_co2_kg, energy_co2_kg, transport_co2_kg,
                waste_co2_kg, recycling_credit_kg, total_co2_kg,
                co2_per_piece_kg, pieces_produced, company_id)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            req.product_id, req.die_id, req.calculation_date,
            req.material_co2_kg, req.energy_co2_kg, req.transport_co2_kg,
            req.waste_co2_kg, req.recycling_credit_kg, req.total_co2_kg,
            req.co2_per_piece_kg, req.pieces_produced, req.company_id,
        ),
    )
    return {"status": "created"}


# ═══════════════════════════════════════════════════════════════════════════════
# TARGETS & SCORECARD
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/targets")
@catch_api_errors
async def list_targets(user: dict = Depends(get_current_user)):
    """List sustainability targets."""
    rls_sql, rls_params = rls_company_filter(user)
    rows = db.execute_query(
        f"""SELECT target_id, target_code, category, description, metric_unit, baseline_year,
               baseline_value, target_year, target_value, current_value, current_year,
               reduction_pct, sdg_alignment, created_at, on_track, company_id
           FROM sustainability.sustainability_targets
           WHERE {rls_sql}
           ORDER BY target_year DESC""",
        tuple(rls_params) if rls_params else None
    )
    return {"targets": rows, "count": len(rows)}


@router.put("/targets/{target_id}")
@catch_api_errors
async def update_target(target_id: int, req: TargetUpdate, user: dict = Depends(require_permission(2))):
    """Update current_value and current_year on a sustainability target."""
    sets = []
    params = []

    if req.current_value is not None:
        sets.append("current_value = ?")
        params.append(req.current_value)
    if req.current_year is not None:
        sets.append("current_year = ?")
        params.append(req.current_year)

    if not sets:
        raise HTTPException(status_code=400, detail="No fields to update")

    params.append(target_id)
    db.execute_non_query(
        f"""UPDATE sustainability.sustainability_targets
            SET {', '.join(sets)}
            WHERE id = ?""",
        tuple(params),
    )
    return {"status": "updated", "target_id": target_id}


@router.get("/scorecard")
@catch_api_errors
async def esg_scorecard(user: dict = Depends(get_current_user)):
    """ESG scorecard from v_esg_scorecard view."""
    rows = db.execute_query(
        "SELECT * FROM sustainability.v_esg_scorecard"
    )
    return {"scorecard": rows, "count": len(rows)}


# ═══════════════════════════════════════════════════════════════════════════════
# WASTE
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/waste")
@catch_api_errors
async def list_waste(
    waste_type: Optional[str] = None,
    destination: Optional[str] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    user: dict = Depends(get_current_user),
):
    """List waste records with optional filters."""
    conditions = []
    params = []

    if waste_type:
        conditions.append("waste_type = ?")
        params.append(waste_type)
    if destination:
        conditions.append("destination = ?")
        params.append(destination)
    if date_from:
        conditions.append("waste_date >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("waste_date <= ?")
        params.append(date_to)

    where = " AND ".join(conditions) if conditions else "1=1"
    rows = db.execute_query(
        f"""SELECT TOP 500 *
            FROM sustainability.waste_records
            WHERE {where}
            ORDER BY waste_date DESC""",
        tuple(params) if params else None,
    )
    return {"waste": rows, "count": len(rows)}


@router.post("/waste")
@catch_api_errors
async def create_waste(req: WasteRecordCreate, user: dict = Depends(require_permission(2))):
    """Create a waste record."""
    db.execute_non_query(
        """INSERT INTO sustainability.waste_records
               (waste_type, material_type, weight_kg, destination,
                waste_date, recycler_name, revenue_eur, company_id)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            req.waste_type, req.material_type, req.weight_kg, req.destination,
            req.waste_date, req.recycler_name, req.revenue_eur, req.company_id,
        ),
    )
    return {"status": "created"}


@router.get("/waste/summary")
@catch_api_errors
async def waste_summary(user: dict = Depends(get_current_user)):
    """Waste summary from v_waste_summary view."""
    rows = db.execute_query(
        "SELECT * FROM sustainability.v_waste_summary"
    )
    return {"summary": rows, "count": len(rows)}


# ═══════════════════════════════════════════════════════════════════════════════
# WATER
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/water")
@catch_api_errors
async def list_water(user: dict = Depends(get_current_user)):
    """List water consumption records."""
    rows = db.execute_query(
        """SELECT TOP 500 *
           FROM sustainability.water_consumption
           ORDER BY reading_date DESC"""
    )
    return {"water": rows, "count": len(rows)}


@router.post("/water")
@catch_api_errors
async def create_water(req: WaterConsumptionCreate, user: dict = Depends(require_permission(2))):
    """Create a water consumption record."""
    db.execute_non_query(
        """INSERT INTO sustainability.water_consumption
               (source, consumption_m3, reading_date, area, cost_eur, company_id)
           VALUES (?, ?, ?, ?, ?, ?)""",
        (
            req.source, req.consumption_m3, req.reading_date,
            req.area, req.cost_eur, req.company_id,
        ),
    )
    return {"status": "created"}


# ═══════════════════════════════════════════════════════════════════════════════
# SUPPLIER ESG
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/supplier-esg")
@catch_api_errors
async def list_supplier_esg(user: dict = Depends(get_current_user)):
    """List supplier ESG scores."""
    rows = db.execute_query(
        """SELECT TOP 500 *
           FROM sustainability.supplier_esg_scores
           ORDER BY evaluation_date DESC"""
    )
    return {"supplier_esg": rows, "count": len(rows)}


@router.post("/supplier-esg")
@catch_api_errors
async def create_supplier_esg(req: SupplierEsgScoreCreate, user: dict = Depends(require_permission(2))):
    """Create or update a supplier ESG score."""
    db.execute_non_query(
        """INSERT INTO sustainability.supplier_esg_scores
               (supplier_id, evaluation_date, environmental_score,
                social_score, governance_score, overall_score,
                certifications, notes, company_id)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            req.supplier_id, req.evaluation_date,
            req.environmental_score, req.social_score,
            req.governance_score, req.overall_score,
            req.certifications, req.notes, req.company_id,
        ),
    )
    return {"status": "created"}


# ═══════════════════════════════════════════════════════════════════════════════
# EMISSION FACTORS
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/emission-factors")
@catch_api_errors
async def list_emission_factors(user: dict = Depends(get_current_user)):
    """List emission factors."""
    rows = db.execute_query(
        """SELECT id, factor_code, factor_name, category, unit, co2_kg_per_unit, source,
               valid_from, valid_to, is_active, created_at
           FROM sustainability.emission_factors
           ORDER BY category, factor_name"""
    )
    return {"emission_factors": rows, "count": len(rows)}
