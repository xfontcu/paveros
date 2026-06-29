"""spare_parts/cost.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/next-lot/{die_number}/{position_code}")
@handle_api_error
@catch_api_errors
def get_next_lot(die_number: str, position_code: str, revision_code: str = "//", db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):  # MDCT 4.3.35: // = original
    """Get next lot number for V6.4 code generation."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Get next lot number for V6.4 code generation."""
    # die_number here is the 4-digit number (e.g., '2003')
    rows = db.execute_query(f"""
        SELECT ISNULL(MAX(CAST(lot_number AS INT)), -1) + 1 AS next_lot
        FROM maintenance.spare_part_inventory
        WHERE position_code = ? AND revision_code = ? AND die_number_v64 = ? AND is_active = 1
        AND {rls_sql}
    """, [position_code, revision_code, die_number] + rls_params)
    next_lot = rows[0]["next_lot"] if rows else 0
    lot_str = f"{next_lot:02d}"
    v64_code = f"{position_code}-{revision_code}-{die_number}-{lot_str}"
    return {"next_lot": lot_str, "v64_code": v64_code, "position_code": position_code, "revision_code": revision_code, "die_number": die_number}


@router.get("/{spare_id}/cost-breakdown")
@handle_api_error
@catch_api_errors
def get_cost_breakdown(spare_id: str, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ce.")
    f"""Full cost history with source links for a spare part."""
    # Summary from inventory
    summary = db.execute_query(f"""
        SELECT v64_code, cost_material_eur, cost_machining_eur, cost_subcontract_eur,
            cost_sharpenings_eur, cost_coatings_eur, cost_total_live_eur
        FROM maintenance.spare_part_inventory WHERE id = ? AND is_active = 1
        AND {rls_sql}
    """, [spare_id] + rls_params)
    if not summary:
        raise HTTPException(status_code=404, detail="Recambio no encontrado")
    # Detailed entries
    entries = db.execute_query(f"""
        SELECT ce.id, ce.cost_type, ce.description, ce.amount_eur,
            ce.source_wo_id, ce.source_subcontract_id, ce.source_phase_id,
            ce.source_movement_id, ce.registered_at, ce.registered_by
        FROM maintenance.spare_part_cost_entries ce
        WHERE ce.spare_id = ? AND ce.is_active = 1
        AND {rls_sql}
        ORDER BY ce.registered_at ASC
    """, [spare_id] + rls_params)
    return {"summary": summary[0], "entries": entries}


@router.post("/{spare_id}/add-cost", status_code=201)
@handle_api_error
@catch_api_errors
def add_cost_entry(spare_id: str, data: CostEntryCreateRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Add a cost entry via sp_add_cost_entry."""
    valid_types = ['material', 'mecanizado', 'subcontratacion', 'afilado', 'recubrimiento', 'ajuste', 'otro']
    if data.cost_type not in valid_types:
        raise HTTPException(status_code=400, detail=f"cost_type must be one of: {', '.join(valid_types)}")
    try:
        result = db.execute_query(
            """EXEC maintenance.sp_add_cost_entry
                @spare_id=?, @cost_type=?, @description=?, @amount_eur=?,
                @source_wo_id=?, @source_subcontract_id=?, @source_phase_id=?,
                @source_movement_id=?, @registered_by=?""",
            [spare_id, data.cost_type, data.description, data.amount_eur,
             data.source_wo_id, data.source_subcontract_id, data.source_phase_id,
             data.source_movement_id, current_user.get("staff_id")])
        return result[0] if result else {"status": "created", "spare_id": spare_id}
    except (TypeError, ValueError, KeyError, IndexError):
        logger.warning("Cost entry: invalid data structure for spare %s", spare_id)
        raise HTTPException(status_code=400, detail="Datos invalidos para registrar coste")
    except Exception as e:
        logger.exception("Cost entry: unexpected error registering cost for spare %s", spare_id)
        raise HTTPException(status_code=500, detail="Error interno al registrar coste")


@router.get("/{spare_id}/cost-sources")
@handle_api_error
@catch_api_errors
def get_cost_sources(spare_id: str, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """For each cost entry, return source detail (WO, subcontract order, etc.)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ce.")
    return db.execute_query(f"""
        SELECT ce.id, ce.cost_type, ce.description, ce.amount_eur, ce.registered_at,
            ce.source_wo_id,
            wo.wo_number AS wo_number,
            wo.description AS wo_description,
            ce.source_subcontract_id,
            so.order_code AS subcontract_number,
            so.specification AS subcontract_description,
            ce.source_phase_id,
            ce.source_movement_id
        FROM maintenance.spare_part_cost_entries ce
        LEFT JOIN maintenance.work_orders wo ON wo.id = ce.source_wo_id
        LEFT JOIN procurement.subcontract_orders so ON so.id = ce.source_subcontract_id
        WHERE ce.spare_id = ? AND ce.is_active = 1
        AND {rls_sql}
        ORDER BY ce.registered_at ASC
    """, [spare_id] + rls_params)


@router.get("/{spare_id}/movement-costs")
@handle_api_error
@catch_api_errors
def get_movement_costs(
    spare_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Returns cost breakdown for a spare part from v_spare_movement_costs."""
    return db.execute_query(
        "SELECT * FROM maintenance.v_spare_movement_costs WHERE spare_id = ? ORDER BY last_movement DESC",
        [spare_id],
    )


