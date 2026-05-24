"""spare_parts/reorder.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/reorder-drafts")
@handle_api_error
@catch_api_errors
def list_reorder_drafts(
    status: Optional[str] = Query(None),
    urgency: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.read")),
):
    """Lista borradores de pedido de reaprovisionamiento."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "pod.")
    company_id = current_user.get("company_id")
    sql = f"""
        SELECT pod.id, pod.component_def_id, pod.spare_id, pod.supplier_id,
               pod.quantity_needed, pod.unit_cost_eur, pod.total_cost_eur,
               pod.urgency, pod.status, pod.trigger_reason,
               pod.current_stock, pod.min_stock_level, pod.reorder_quantity,
               pod.supplier_lead_days, pod.estimated_delivery, pod.notes,
               FORMAT(pod.created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at,
               dc.name AS component_name, s.name AS supplier_name
        FROM maintenance.purchase_order_drafts pod
        LEFT JOIN engineering.die_components dc ON dc.id = pod.component_def_id
        LEFT JOIN master.suppliers s ON s.id = pod.supplier_id
        WHERE pod.is_active = 1 AND pod.company_id = ?
    AND {rls_sql}
    """
    params = [company_id]
    if status:
        sql += " AND pod.status = ?"
        params.append(status)
    if urgency:
        sql += " AND pod.urgency = ?"
        params.append(urgency)
    sql += " ORDER BY CASE pod.urgency WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'normal' THEN 2 ELSE 3 END, pod.created_at DESC"
    return db.execute_query(sql, params)


@router.post("/reorder-drafts/generate")
@handle_api_error
@catch_api_errors
def generate_reorder_drafts(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Ejecuta sp_generate_reorder_drafts para generar borradores automáticos."""
    result = db.execute_scalar("""
        DECLARE @n INT;
        EXEC maintenance.sp_generate_reorder_drafts @generated_count = @n OUTPUT;
        SELECT @n;
    """)
    return {"generated_count": result or 0}


@router.put("/reorder-drafts/{draft_id}/status")
@handle_api_error
@catch_api_errors
def update_draft_status(
    draft_id: str,
    status: str = Query(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Actualizar estado del borrador (draft→sent→confirmed→received)."""
    valid = {"draft", "sent", "confirmed", "received", "cancelled"}
    if status not in valid:
        raise HTTPException(status_code=400, detail=f"Estado inválido. Valores: {valid}")
    timestamp_col = {"sent": "sent_at", "confirmed": "confirmed_at", "received": "received_at"}.get(status)
    extra = f", {timestamp_col} = SYSDATETIME()" if timestamp_col else ""
    db.execute_non_query(f"""
        UPDATE maintenance.purchase_order_drafts
        SET status = ?, modified_at = SYSDATETIME(){extra}
        WHERE id = ? AND is_active = 1
    """, [status, draft_id])
    return {"status": status, "id": draft_id}

# ── GAP 4: Certificates (CoC/CoA) ────────────────────────────────────────


