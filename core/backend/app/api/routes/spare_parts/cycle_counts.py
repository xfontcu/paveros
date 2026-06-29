"""spare_parts/cycle_counts.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/cycle-counts")
@handle_api_error
@catch_api_errors
def list_cycle_counts(status_filter: Optional[str] = None, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """List cycle counts with schedule info."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "icc.")
    conds = ["icc.is_active = 1"]
    params: list = []
    if status_filter:
        conds.append("icc.status = ?")
        params.append(status_filter)
    w = " AND ".join(conds)
    return db.execute_query(f"""
        SELECT icc.*, loc.location_code, loc.zone, loc.description AS location_description
        FROM maintenance.inventory_cycle_counts icc
        JOIN maintenance.spare_part_locations loc ON loc.id = icc.location_id
        WHERE {w}
        AND {rls_sql}
        ORDER BY icc.scheduled_date DESC
    """, params + rls_params)


@router.get("/cycle-counts/schedule")
@handle_api_error
@catch_api_errors
def get_cycle_count_schedule(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """View which locations are due for cycle count (every 90 days)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(f"""
        SELECT * FROM maintenance.v_cycle_count_schedule
        WHERE {rls_sql}
        ORDER BY CASE count_urgency WHEN 'vencido' THEN 0 WHEN 'proximo' THEN 1 ELSE 2 END,
            days_since_last_count DESC
    """, rls_params)


@router.post("/cycle-counts", status_code=201)
@handle_api_error
@catch_api_errors
def create_cycle_count(data: CycleCountCreateRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Schedule a new cycle count for a location."""
    # Calculate expected items
    expected = db.execute_query("""
        SELECT COUNT(*) AS cnt FROM maintenance.spare_part_inventory
        WHERE location_id = ? AND is_active = 1 AND status <> 'chatarra'
    """, [data.location_id])
    expected_count = expected[0]["cnt"] if expected else 0
    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.inventory_cycle_counts
            (location_id, scheduled_date, total_items_expected, notes)
        OUTPUT inserted.id INTO @tmp
        VALUES (?,?,?,?)
                SELECT id FROM @tmp;
    """, [data.location_id, data.scheduled_date, expected_count, data.notes])
    return result[0] if result else {"status": "created"}


@router.put("/cycle-counts/{count_id}")
@handle_api_error
@catch_api_errors
def update_cycle_count(count_id: str, data: CycleCountUpdateRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Update a cycle count (mark in progress, complete, record discrepancies)."""
    sets: list = []
    params: list = []
    for k, v in data.dict(exclude_none=True).items():
        sets.append(f"{k} = ?")
        params.append(v)
    if not sets:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")
    if data.status == "completado":
        sets.append("completed_date = SYSUTCDATETIME()")
        sets.append("counted_by = ?")
        params.append(current_user.get("staff_id"))
    params.append(count_id)
    db.execute_non_query(f"""
        UPDATE maintenance.inventory_cycle_counts SET {', '.join(sets)} WHERE id = ?
    """, params)
    return {"status": "updated", "id": count_id}

# ── GAP 2: Reorder Drafts (reaprovisionamiento automático) ────────────────


