"""spare_parts/lots_certs.py — extraído de spare_parts.py monolítico (split sin parches)."""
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


@router.get("/certificates")
@handle_api_error
@catch_api_errors
def list_certificates(
    supplier_id: Optional[str] = Query(None),
    certificate_type: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.read")),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "c.")
    f"""Lista certificados de calidad de proveedores."""
    company_id = current_user.get("company_id")
    sql = f"""
        SELECT c.id, c.certificate_type, c.certificate_number,
               c.supplier_id, c.issue_date, c.expiry_date,
               c.file_path, c.verification_status, c.notes,
               FORMAT(c.verified_at, 'yyyy-MM-ddTHH:mm:ss') AS verified_at,
               s.name AS supplier_name
        FROM quality.certificates c
        LEFT JOIN master.suppliers s ON s.id = c.supplier_id
        WHERE c.is_active = 1 AND c.company_id = ?
    AND {rls_sql}
    """
    params = [company_id]
    if supplier_id:
        sql += " AND c.supplier_id = ?"
        params.append(supplier_id)
    if certificate_type:
        sql += " AND c.certificate_type = ?"
        params.append(certificate_type)
    sql += " ORDER BY c.created_at DESC"
    return db.execute_query(sql, params)


@router.post("/certificates", status_code=201)
@handle_api_error
@catch_api_errors
def create_certificate(
    data: CertificateCreateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Crear certificado de calidad."""
    company_id = current_user.get("company_id")
    staff_id = current_user.get("staff_id")
    cert_id = db.execute_scalar("""
        INSERT INTO quality.certificates
            (company_id, certificate_type, certificate_number, supplier_id,
             issue_date, expiry_date, file_path, notes, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36))
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, [
        company_id, data.certificate_type, data.certificate_number,
        data.supplier_id, data.issue_date, data.expiry_date,
        data.file_path, data.notes, staff_id,
    ])
    return {"id": cert_id, "certificate_number": data.certificate_number}


@router.put("/certificates/{cert_id}/verify")
@handle_api_error
@catch_api_errors
def verify_certificate(
    cert_id: str,
    status: str = Query(..., description="verified|rejected"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Verificar o rechazar certificado."""
    if status not in ("verified", "rejected"):
        raise HTTPException(status_code=400, detail="status debe ser verified o rejected")
    staff_id = current_user.get("staff_id")
    db.execute_non_query("""
        UPDATE quality.certificates
        SET verification_status = ?, verified_by = ?, verified_at = SYSDATETIME(),
            modified_at = SYSDATETIME()
        WHERE id = ? AND is_active = 1
    """, [status, staff_id, cert_id])
    return {"id": cert_id, "verification_status": status}

# ── GAP 5: Cost by wear class ────────────────────────────────────────────


