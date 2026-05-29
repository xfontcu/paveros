"""spare_parts/rules.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/minimum-rules")
@handle_api_error
@catch_api_errors
def list_minimum_rules(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ms.")
    f"""List minimum stock rules."""
    return db.execute_query(f"""SELECT ms.*, dc.position_code AS component_name,
        dc.component_category, d.die_number
    FROM maintenance.spare_part_minimum_stock ms
    JOIN engineering.die_components dc ON dc.id = ms.component_def_id
    JOIN engineering.dies d ON d.id = dc.die_id
    AND {rls_sql}
    WHERE ms.is_active = 1 ORDER BY d.die_number, dc.position_code""", rls_params)


@router.post("/minimum-rules", status_code=201)
@handle_api_error
@catch_api_errors
def create_minimum_rule(data: MinStockRuleCreateRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Create a minimum stock rule."""
    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
           INSERT INTO maintenance.spare_part_minimum_stock
           (component_def_id,die_id,minimum_qty,reorder_qty,criticality,lead_time_days,last_reviewed_at)
           OUTPUT inserted.id INTO @tmp
           VALUES (?,?,?,?,?,?,SYSUTCDATETIME());
           SELECT id FROM @tmp;""",
        [data.component_def_id, data.die_id, data.minimum_qty, data.reorder_qty, data.criticality, data.lead_time_days])
    return result[0] if result else {"status": "created"}


@router.put("/minimum-rules/{rule_id}")
@handle_api_error
@catch_api_errors
def update_minimum_rule(rule_id: str, data: MinStockRuleUpdateRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Update a minimum stock rule."""
    sets: list = []
    params: list = []
    for k, v in data.dict(exclude_none=True).items():
        sets.append(f"{k} = ?"); params.append(v)
    if not sets: raise HTTPException(status_code=400, detail="No hay campos")
    sets.append("last_reviewed_at = SYSUTCDATETIME()"); params.append(rule_id)
    db.execute_non_query(f"UPDATE maintenance.spare_part_minimum_stock SET {', '.join(sets)} WHERE id = ?", params)
    return {"status": "updated", "id": rule_id}


