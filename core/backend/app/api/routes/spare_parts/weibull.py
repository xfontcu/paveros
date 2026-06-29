"""spare_parts/weibull.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/weibull-validations")
@handle_api_error
@catch_api_errors
def list_weibull_validations(
    spare_id: Optional[str] = Query(None),
    component_def_id: Optional[str] = Query(None),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista registros de validación Weibull con paginación."""
    conds = ["is_active = 1"]
    params: list = []
    if spare_id:
        conds.append("spare_id = ?")
        params.append(spare_id)
    if component_def_id:
        conds.append("component_def_id = ?")
        params.append(component_def_id)
    w = " AND ".join(conds)
    params.extend([offset, limit])
    return db.execute_query(f"""
        SELECT * FROM maintenance.weibull_validation_log
        WHERE {w}
        ORDER BY validated_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """, params)


@router.post("/weibull-validations", status_code=201)
@handle_api_error
@catch_api_errors
def create_weibull_validation(
    data: WeibullValidationCreateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Registra una nueva validación Weibull."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(status_code=403, detail="Requiere nivel de seguridad 3 o superior")
    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.weibull_validation_log
            (spare_id, component_def_id, beta_shape, eta_scale,
             r_squared, sample_size, validation_notes, validated_by)
        OUTPUT inserted.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [
        data.spare_id, data.component_def_id, data.beta_shape, data.eta_scale,
        data.r_squared, data.sample_size, data.validation_notes, current_user.get("staff_id")
    ])
    return result[0] if result else {"status": "created"}

# ── 11. Update Stroke Count (manual) ─────────────────────────────────────────


