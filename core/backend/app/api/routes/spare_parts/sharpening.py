"""spare_parts/sharpening.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/{spare_id}/cost-per-regrind")
@handle_api_error
@catch_api_errors
def cost_per_regrind(
    spare_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.read")),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Desglose de costes por ciclo de afilado de un recambio."""
    return db.execute_query(f"""
        SELECT * FROM maintenance.v_cost_per_regrind_cycle
        WHERE spare_id = ?
        AND {rls_sql}
        ORDER BY regrind_cycle
    """, [spare_id] + rls_params)

# ── EXTRA: Supplier quality performance ───────────────────────────────────


@router.get("/{spare_id}/sharpening-history")
@handle_api_error
@catch_api_errors
def get_sharpening_history(
    spare_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Returns sharpening history for a specific spare part."""
    # NOTE: la vista maintenance.v_sharpening_history_traced NO tiene columna
    # `sharpened_at`. Las columnas de fecha reales (verificadas en sys.columns
    # de PaverBD_STAGING) son `sharpening_date` (date) y `created_at` (datetime2).
    # Ordenamos por la fecha del evento de afilado y desempatamos por el timestamp
    # de creación para un orden estable.
    return db.execute_query(
        "SELECT * FROM maintenance.v_sharpening_history_traced "
        "WHERE spare_part_id = ? "
        "ORDER BY sharpening_date DESC, created_at DESC",
        [spare_id],
    )


@router.post("/{spare_id}/register-sharpening")
@handle_api_error
@catch_api_errors
def register_sharpening(
    spare_id: str,
    data: RegisterSharpeningRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Registers a sharpening event via sp_register_sharpening."""
    operator_id = current_user.get("staff_id")
    db.execute_non_query(
        "EXEC maintenance.sp_register_sharpening @spare_part_id=?, @operator_id=?, @material_removed_mm=?, @surface_roughness_ra=?, @result=?, @notes=?",
        [spare_id, operator_id, data.material_removed_mm, data.surface_roughness_ra, data.result, data.notes],
    )
    return {"status": "ok", "message": "Sharpening registered", "spare_id": spare_id}


