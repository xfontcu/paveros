"""spare_parts/kiosk.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/kiosk-check/{die_id}")
@handle_api_error
@catch_api_errors
def kiosk_spare_check(die_id: str, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Quick stock check for kiosk — die components with available stock and locations."""
    # RLS: company_id filter (goes INSIDE the WHERE, before any ORDER BY)
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(f"""
        SELECT *
        FROM maintenance.v_kiosk_spare_check
        WHERE die_id = ?
          AND {rls_sql}
        ORDER BY CASE stock_status WHEN 'sin_stock' THEN 0 WHEN 'bajo' THEN 1 ELSE 2 END,
                 position_code
    """, [die_id] + rls_params)


@router.post("/kiosk-change", status_code=201)
@handle_api_error
@catch_api_errors
def kiosk_register_change(data: KioskSpareMove, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Quick spare change from kiosk — registers consumption movement."""
    # Validate spare exists and is available
    spare = db.execute_query("""
        SELECT spi.id, spi.status, spi.die_id, spi.component_def_id
        FROM maintenance.spare_part_inventory spi
        WHERE spi.id = ? AND spi.is_active = 1 AND spi.status = 'disponible'
    """, [data.spare_id])
    if not spare:
        raise HTTPException(status_code=400, detail="Recambio no disponible para cambio")
    try:
        result = db.execute_query(
            """EXEC maintenance.sp_move_spare_part
                @spare_id=?,@movement_type='salida_montaje',@to_location_id=NULL,
                @to_status='chatarra',@wo_id=NULL,@of_id=NULL,
                @die_id=?,@reason=?,@performed_by=?,@authorized_by=NULL""",
            [data.spare_id, spare[0].get("die_id"), data.reason, current_user.get("staff_id")])
        return result[0] if result else {"status": "changed", "spare_id": data.spare_id}
    except (TypeError, ValueError, KeyError, IndexError):
        logger.warning("Spare status change: invalid data structure for spare %s", data.spare_id)
        raise HTTPException(status_code=400, detail="Datos invalidos para cambiar estado")
    except Exception as e:
        logger.exception("Spare status change: unexpected error for spare %s", data.spare_id)
        raise HTTPException(status_code=500, detail="Error interno al cambiar estado del recambio")


