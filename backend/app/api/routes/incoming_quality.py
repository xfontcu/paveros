"""
Incoming Quality Control API — PaverBD Migration 126
Incoming inspections CRUD, parameters, supplier quality KPIs.
~8 endpoints for goods reception quality control.
"""
import logging
from typing import Optional
from uuid import UUID
from datetime import datetime

from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# -- Pydantic Models --------------------------------------------------------

class InspectionCreate(BaseModel):
    supplier_id: Optional[UUID] = None
    purchase_order_id: Optional[UUID] = None
    material_type: Optional[str] = None
    lot_number: Optional[str] = None
    quantity_received: Optional[int] = Field(default=None, ge=0)
    quantity_inspected: Optional[int] = Field(default=None, ge=0)
    quantity_accepted: Optional[int] = Field(default=None, ge=0)
    quantity_rejected: Optional[int] = Field(default=None, ge=0)
    inspection_type: str = Field(default='visual', pattern=r'^(visual|dimensional|certificado|ensayo)$')
    result: Optional[str] = Field(default=None, pattern=r'^(aceptado|rechazado|condicional)$')
    certificate_ok: bool = False
    hardness_ok: Optional[bool] = None
    dimensions_ok: Optional[bool] = None
    visual_ok: Optional[bool] = None
    notes: Optional[str] = None


class InspectionUpdate(BaseModel):
    material_type: Optional[str] = None
    lot_number: Optional[str] = None
    quantity_received: Optional[int] = None
    quantity_inspected: Optional[int] = None
    quantity_accepted: Optional[int] = None
    quantity_rejected: Optional[int] = None
    inspection_type: Optional[str] = None
    result: Optional[str] = None
    certificate_ok: Optional[bool] = None
    hardness_ok: Optional[bool] = None
    dimensions_ok: Optional[bool] = None
    visual_ok: Optional[bool] = None
    notes: Optional[str] = None


class ParameterCreate(BaseModel):
    parameter_name: str = Field(..., min_length=1, max_length=100)
    nominal_value: Optional[float] = None
    tolerance_plus: Optional[float] = None
    tolerance_minus: Optional[float] = None
    measured_value: Optional[float] = None
    unit: str = Field(default='mm', max_length=10)
    result: Optional[str] = Field(default=None, pattern=r'^(ok|nok)$')


# -- Dashboard ---------------------------------------------------------------

@router.get("/dashboard")
@handle_api_error
@catch_api_errors
async def incoming_dashboard(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Incoming quality KPIs: acceptance rate, pending, by type."""
    kpis = db.execute_query("""
        SELECT
            COUNT(*) AS total,
            SUM(CASE WHEN result = 'aceptado' THEN 1 ELSE 0 END) AS accepted,
            SUM(CASE WHEN result = 'rechazado' THEN 1 ELSE 0 END) AS rejected,
            SUM(CASE WHEN result = 'condicional' THEN 1 ELSE 0 END) AS conditional,
            SUM(CASE WHEN result IS NULL THEN 1 ELSE 0 END) AS pending,
            SUM(ISNULL(quantity_received, 0)) AS total_received,
            SUM(ISNULL(quantity_rejected, 0)) AS total_qty_rejected,
            CASE WHEN SUM(ISNULL(quantity_received, 0)) > 0
                THEN (1.0 - CAST(SUM(ISNULL(quantity_rejected, 0)) AS FLOAT) / SUM(ISNULL(quantity_received, 0))) * 100
                ELSE 100 END AS acceptance_rate_pct
        FROM quality.incoming_inspections WHERE is_active = 1
    """)
    monthly = db.execute_query("SELECT * FROM quality.v_incoming_monthly_summary ORDER BY yr DESC, mo DESC")
    return {"kpis": kpis[0] if kpis else {}, "monthly": monthly or []}


# -- List inspections --------------------------------------------------------

@router.get("/")
@handle_api_error
@catch_api_errors
async def list_inspections(
    result: Optional[str] = None,
    inspection_type: Optional[str] = None,
    supplier_id: Optional[UUID] = None,
    search: Optional[str] = None,
    limit: int = Query(default=50, le=200),
    offset: int = Query(default=0, ge=0),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List incoming inspections with filters."""
    q = "SELECT * FROM quality.v_incoming_quality_dashboard WHERE 1=1"
    params: list = []
    if result:
        q += " AND result = ?"
        params.append(result)
    if inspection_type:
        q += " AND inspection_type = ?"
        params.append(inspection_type)
    if supplier_id:
        q += " AND supplier_id = ?"
        params.append(str(supplier_id))
    if search:
        q += " AND (inspection_code LIKE ? OR material_type LIKE ? OR lot_number LIKE ?)"
        params.extend([f"%{search}%", f"%{search}%", f"%{search}%"])
    q += " ORDER BY created_at DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, limit])
    rows = db.execute_query(q, params)
    return {"items": rows or [], "offset": offset, "limit": limit}


# -- Get single inspection ---------------------------------------------------

@router.get("/{inspection_id}")
@handle_api_error
@catch_api_errors
async def get_inspection(
    inspection_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get inspection detail with parameters."""
    insp = db.execute_query(
        "SELECT * FROM quality.v_incoming_quality_dashboard WHERE id = ?",
        [str(inspection_id)]
    )
    if not insp:
        raise HTTPException(404, "Inspeccion no encontrada")
    params = db.execute_query(
        """SELECT id, inspection_id, parameter_name, nominal_value, tolerance_plus, tolerance_minus,
               measured_value, unit, result, created_at
        FROM quality.incoming_parameters WHERE inspection_id = ? ORDER BY parameter_name""",
        [str(inspection_id)]
    )
    return {"inspection": insp[0], "parameters": params or []}


# -- Create inspection -------------------------------------------------------

@router.post("/")
@handle_api_error
@catch_api_errors
async def create_inspection(
    body: InspectionCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Create a new incoming inspection with auto-generated code."""
    seq = db.execute_query("SELECT NEXT VALUE FOR quality.seq_incoming_inspection AS n")
    code = f"IQ-{seq[0]['n']:04d}"
    db.execute_query("""
        INSERT INTO quality.incoming_inspections
            (inspection_code, supplier_id, purchase_order_id, material_type, lot_number,
             quantity_received, quantity_inspected, quantity_accepted, quantity_rejected,
             inspection_type, result, inspector_id, inspected_at,
             certificate_ok, hardness_ok, dimensions_ok, visual_ok, notes)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, SYSUTCDATETIME(), ?, ?, ?, ?, ?)
    """, [
        code,
        str(body.supplier_id) if body.supplier_id else None,
        str(body.purchase_order_id) if body.purchase_order_id else None,
        body.material_type, body.lot_number,
        body.quantity_received, body.quantity_inspected,
        body.quantity_accepted, body.quantity_rejected,
        body.inspection_type, body.result,
        user.get("user_id"),
        body.certificate_ok, body.hardness_ok, body.dimensions_ok, body.visual_ok,
        body.notes,
    ])
    created = db.execute_query(
        "SELECT * FROM quality.v_incoming_quality_dashboard WHERE inspection_code = ?", [code]
    )
    return {"item": created[0] if created else {"inspection_code": code}, "message": "Inspeccion creada"}


# -- Update inspection -------------------------------------------------------

@router.put("/{inspection_id}")
@handle_api_error
@catch_api_errors
async def update_inspection(
    inspection_id: UUID,
    body: InspectionUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update inspection fields."""
    sets: list[str] = []
    params: list = []
    for field in [
        "material_type", "lot_number", "quantity_received", "quantity_inspected",
        "quantity_accepted", "quantity_rejected", "inspection_type", "result",
        "certificate_ok", "hardness_ok", "dimensions_ok", "visual_ok", "notes"
    ]:
        val = getattr(body, field, None)
        if val is not None:
            sets.append(f"{field} = ?")
            params.append(val)
    if not sets:
        raise HTTPException(400, "Sin campos para actualizar")
    params.append(str(inspection_id))
    db.execute_query("UPDATE quality.incoming_inspections SET " + ', '.join(sets) + " WHERE id = ?", params)
    updated = db.execute_query(
        "SELECT * FROM quality.v_incoming_quality_dashboard WHERE id = ?", [str(inspection_id)]
    )
    return {"item": updated[0] if updated else {}, "message": "Inspeccion actualizada"}


# -- Delete (soft) -----------------------------------------------------------

@router.delete("/{inspection_id}")
@handle_api_error
@catch_api_errors
async def delete_inspection(
    inspection_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Soft-delete an inspection."""
    db.execute_query(
        "UPDATE quality.incoming_inspections SET is_active = 0 WHERE id = ?",
        [str(inspection_id)]
    )
    return {"message": "Inspeccion eliminada"}


# -- Add parameter -----------------------------------------------------------

@router.post("/{inspection_id}/parameters")
@handle_api_error
@catch_api_errors
async def add_parameter(
    inspection_id: UUID,
    body: ParameterCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Add a measurement parameter to an inspection."""
    db.execute_query("""
        INSERT INTO quality.incoming_parameters
            (inspection_id, parameter_name, nominal_value, tolerance_plus, tolerance_minus,
             measured_value, unit, result)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    """, [
        str(inspection_id), body.parameter_name,
        body.nominal_value, body.tolerance_plus, body.tolerance_minus,
        body.measured_value, body.unit, body.result,
    ])
    return {"message": "Parametro anadido"}
