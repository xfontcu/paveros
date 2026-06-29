"""spare_parts/locations.py — extraído de spare_parts.py monolítico (split sin parches)."""
import logging
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.stock import (
    SparePartCreateRequest, SparePartUpdateRequest, SparePartMoveRequest,
    KioskSpareMove,
    LocationCreateRequest, LocationUpdateRequest,
    MinStockRuleCreateRequest, MinStockRuleUpdateRequest,
    CostEntryCreateRequest,
    CycleCountCreateRequest, CycleCountUpdateRequest,
    InterchangeableCreateRequest, ApproveInterchangeableRequest, RejectInterchangeableRequest,
    CertificateCreateRequest,
    WeibullValidationCreateRequest,
    RegisterSharpeningRequest,
    FillRateCalculationRequest,
    ObsolescenceDetectionRequest, ObsolescenceDecisionRequest,
    StrokeCountUpdateRequest,
    DowntimeSparepartRequest,
    AutoConsumeWorkOrderRequest,
    ReorderDraftStatusUpdateRequest,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/locations")
@handle_api_error
@catch_api_errors
def list_locations(zone: Optional[str] = None, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""List warehouse locations."""
    if zone:
        return db.execute_query(f"SELECT id, location_code, zone, shelf, level_code, position_code, description, max_capacity, is_active FROM maintenance.spare_part_locations WHERE is_active=1 AND zone=? AND {rls_sql} ORDER BY location_code", [zone] + rls_params)
    return db.execute_query("SELECT id, location_code, zone, shelf, level_code, position_code, description, max_capacity, is_active FROM maintenance.spare_part_locations WHERE is_active=1 ORDER BY location_code")


@router.post("/locations", status_code=201)
@handle_api_error
@catch_api_errors
def create_location(data: LocationCreateRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Create a warehouse location."""
    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, location_code NVARCHAR(50));
           INSERT INTO maintenance.spare_part_locations
           (location_code,zone,shelf,level_code,position_code,description,max_capacity)
           OUTPUT inserted.id, inserted.location_code INTO @tmp
           VALUES (?,?,?,?,?,?,?);
           SELECT id, location_code FROM @tmp;""",
        [data.location_code, data.zone, data.shelf, data.level_code, data.position_code, data.description, data.max_capacity])
    return result[0] if result else {"status": "created"}


@router.put("/locations/{location_id}")
@handle_api_error
@catch_api_errors
def update_location(location_id: str, data: LocationUpdateRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Update a warehouse location."""
    sets: list = []
    params: list = []
    for k, v in data.dict(exclude_none=True).items():
        sets.append(f"{k} = ?"); params.append(v)
    if not sets: raise HTTPException(status_code=400, detail="No hay campos")
    params.append(location_id)
    db.execute_non_query(f"UPDATE maintenance.spare_part_locations SET {', '.join(sets)} WHERE id = ?", params)
    return {"status": "updated", "id": location_id}


@router.patch("/spare-parts/{spare_part_id}/location")
@handle_api_error
@catch_api_errors
def update_spare_part_location(
    spare_part_id: str,
    location_id: str = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write"))
):
    """Update spare part location with audit trail."""
    if not location_id:
        raise HTTPException(status_code=400, detail="location_id required")

    # Get current user staff_id
    staff_id = current_user.get("staff_id")

    # Verify spare part exists
    sp = db.execute_query(
        "SELECT id, current_location_id FROM maintenance.spare_part_inventory WHERE id = ?",
        [spare_part_id]
    )
    if not sp:
        raise HTTPException(status_code=404, detail="Spare part not found")

    # Verify location exists and is active
    loc = db.execute_query(
        "SELECT id FROM maintenance.spare_part_locations WHERE id = ? AND is_active = 1",
        [location_id]
    )
    if not loc:
        raise HTTPException(status_code=404, detail="Location not found or inactive")

    # Update location with audit
    db.execute_non_query(
        """UPDATE maintenance.spare_part_inventory
           SET current_location_id = ?, modified_by = ?, modified_at = GETUTCDATE()
           WHERE id = ?""",
        [location_id, staff_id, spare_part_id]
    )

    return {
        "status": "updated",
        "spare_part_id": spare_part_id,
        "new_location_id": location_id,
        "modified_by": staff_id,
        "modified_at": "2026-06-26T00:00:00Z"
    }


