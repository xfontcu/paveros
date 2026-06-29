"""spare_parts/interchange.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/{spare_id}/interchangeable")
@handle_api_error
@catch_api_errors
def get_interchangeable(spare_id: str, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Find interchangeable components for this spare's die component."""
    # Get component_def_id for this spare
    spare = db.execute_query(f"""
        SELECT component_def_id FROM maintenance.spare_part_inventory WHERE id = ? AND is_active = 1
        AND {rls_sql}
    """, [spare_id] + rls_params)
    if not spare:
        raise HTTPException(status_code=404, detail="Recambio no encontrado")
    comp_id = spare[0]["component_def_id"]
    return db.execute_query(f"""
        SELECT * FROM engineering.v_interchangeable_spares
        WHERE component_a_id = ? OR component_b_id = ?
        AND {rls_sql}
    """, [comp_id, comp_id] + rls_params)


@router.post("/interchangeable", status_code=201)
@handle_api_error
@catch_api_errors
def create_interchangeable(data: InterchangeableCreateRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("engineering.write"))):
    """Register two components as interchangeable."""
    valid_types = ['identical', 'compatible', 'with_modification']
    if data.compatibility_type not in valid_types:
        raise HTTPException(status_code=400, detail=f"compatibility_type must be one of: {', '.join(valid_types)}")
    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.component_interchangeable
            (component_a_id, component_b_id, compatibility_type, notes, verified_by, verified_at)
        OUTPUT inserted.id INTO @tmp
        VALUES (?,?,?,?,?,SYSUTCDATETIME())
                SELECT id FROM @tmp;
    """, [data.component_a_id, data.component_b_id, data.compatibility_type, data.notes, current_user.get("staff_id")])
    return result[0] if result else {"status": "created"}


@router.put("/interchangeable/{interch_id}/approve")
@handle_api_error
@catch_api_errors
def approve_interchangeable(
    interch_id: str,
    data: ApproveInterchangeableRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Aprueba una relación de intercambiabilidad entre componentes."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(status_code=403, detail="Requiere nivel de seguridad 3 o superior")
    verifier = data.verified_by or current_user.get("staff_id")
    rows = db.execute_query(
        "SELECT id FROM engineering.component_interchangeable WHERE id = ? AND is_active = 1",
        [interch_id]
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Relación de intercambiabilidad no encontrada")
    db.execute_non_query("""
        UPDATE engineering.component_interchangeable
        SET approval_status = 'approved',
            approved_at = SYSUTCDATETIME(),
            verified_by = ?,
            modified_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [verifier, interch_id])
    return {"status": "approved", "id": interch_id}


@router.put("/interchangeable/{interch_id}/reject")
@handle_api_error
@catch_api_errors
def reject_interchangeable(
    interch_id: str,
    data: RejectInterchangeableRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Rechaza una relación de intercambiabilidad entre componentes."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(status_code=403, detail="Requiere nivel de seguridad 3 o superior")
    rows = db.execute_query(
        "SELECT id FROM engineering.component_interchangeable WHERE id = ? AND is_active = 1",
        [interch_id]
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Relación de intercambiabilidad no encontrada")
    db.execute_non_query("""
        UPDATE engineering.component_interchangeable
        SET approval_status = 'rejected',
            rejection_reason = ?,
            modified_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [data.rejection_reason, interch_id])
    return {"status": "rejected", "id": interch_id}


# ── 15. Lifecycle Blindaje (Migration 180) ────────────────────────────────────


