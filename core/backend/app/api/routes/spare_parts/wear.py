"""spare_parts/wear.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/wear-prediction")
@handle_api_error
@catch_api_errors
def wear_prediction(
    die_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.read")),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Predicción de desgaste de componentes instalados."""
    sql = "SELECT * FROM maintenance.v_component_wear_prediction"
    conds = []
    params = []
    if die_id:
        conds.append("die_id = ?")
        params.append(die_id)
    conds.append(rls_sql)
    params.extend(rls_params)
    sql += " WHERE " + " AND ".join(conds)
    sql += " ORDER BY COALESCE(length_wear_pct, 0) DESC, COALESCE(regrind_pct, 0) DESC"
    return db.execute_query(sql, params)

# ── GAP 9: Cost per regrind cycle ─────────────────────────────────────────


