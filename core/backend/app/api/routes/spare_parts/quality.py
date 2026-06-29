"""spare_parts/quality.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.post("/{spare_id}/quality-release", status_code=200)
@handle_api_error
@catch_api_errors
def quality_release(spare_id: str, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("quality.approve"))):
    """Release a spare part from pendiente_calidad to disponible (L4+ only)."""
    rows = db.execute_query("""
        SELECT id, status FROM maintenance.spare_part_inventory
        WHERE id = ? AND is_active = 1
    """, [spare_id])
    if not rows:
        raise HTTPException(status_code=404, detail="Recambio no encontrado")
    if rows[0]["status"] != "pendiente_calidad":
        raise HTTPException(status_code=400, detail=f"Estado actual es '{rows[0]['status']}', solo se puede liberar desde 'pendiente_calidad'")
    db.execute_non_query("""
        UPDATE maintenance.spare_part_inventory
        SET status = 'disponible', dimensional_status = 'OK', modified_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [spare_id])
    cid = current_user.get("company_id", 1) or 1
    db.execute_non_query("""INSERT INTO maintenance.spare_part_movements
        (company_id, spare_id, movement_type, from_status, to_status,
         quantity, reason, performed_by) VALUES (?,?,'liberacion_calidad','pendiente_calidad','disponible',
         1,'Liberacion calidad aprobada',?)""",
        [cid, spare_id, current_user.get("staff_id")])
    return {"status": "released", "id": spare_id, "new_status": "disponible"}


