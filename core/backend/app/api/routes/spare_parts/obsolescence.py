"""spare_parts/obsolescence.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/obsolescence")
@handle_api_error
@catch_api_errors
def get_obsolescence_candidates(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Candidatos a obsolescencia (excluyendo activos sin riesgo)."""
    return db.execute_query("""
        SELECT * FROM maintenance.v_spare_obsolescence_candidates
        WHERE obsolescence_status != 'ACTIVE'
        ORDER BY months_without_movement DESC
    """)

# ── 5. Obsolescence Detect ────────────────────────────────────────────────────


@router.post("/obsolescence/detect")
@handle_api_error
@catch_api_errors
def detect_obsolescence(
    data: ObsolescenceDetectionRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Ejecuta sp_detect_obsolescence con los umbrales indicados."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(status_code=403, detail="Requiere nivel de seguridad 3 o superior")
    result = db.execute_query(
        "EXEC maintenance.sp_detect_obsolescence @months_threshold = ?, @min_value_eur = ?",
        [data.months_threshold, data.min_value_eur]
    )
    return result if result else {"status": "detected", "rows": 0}

# ── 6. Obsolescence Review Decision ──────────────────────────────────────────


@router.put("/obsolescence/{review_id}/decide")
@handle_api_error
@catch_api_errors
def decide_obsolescence(
    review_id: str,
    data: ObsolescenceDecisionRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Registra la decisión sobre una revisión de obsolescencia."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(status_code=403, detail="Requiere nivel de seguridad 3 o superior")
    valid_decisions = {"keep", "write_off", "donate", "return_supplier"}
    if data.decision not in valid_decisions:
        raise HTTPException(status_code=400, detail=f"Decisión inválida. Valores: {valid_decisions}")
    db.execute_non_query("""
        UPDATE maintenance.spare_obsolescence_reviews
        SET decision = ?, decision_reason = ?, decided_by = ?,
            decided_at = SYSUTCDATETIME(), modified_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [data.decision, data.decision_reason, current_user.get("staff_id"), review_id])
    return {"status": "decided", "id": review_id, "decision": data.decision}

# ── 7. Press Semaphore ────────────────────────────────────────────────────────


