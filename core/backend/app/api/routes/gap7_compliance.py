"""
GAP 7 API Routes - Advanced Audit Log + Compliance System
Audit trail retrieval, compliance reporting, hash chain verification, GDPR DSR
"""

import logging
from fastapi import APIRouter, Depends, HTTPException
from datetime import datetime

logger = logging.getLogger(__name__)

from app.config import get_db_session
from app.api.auth import get_current_user
from app.api.dependencies import require_security_level  # authz override endpoints sensibles (2026-06-24)
from app.schemas.gap7_schemas import (
    AuditTrailRequest,
    AuditTrailResponse,
    ComplianceReportRequest,
    ComplianceReportResponse,
    ComplianceReportListResponse,
    HashChainVerificationRequest,
    HashChainVerificationResponse,
    GDPRDataSubjectRequestRequest,
    GDPRDataSubjectRequestResponse,
    GDPRRequestListResponse,
    AuditComplianceStatsResponse
)
from app.services.gap7_service import Gap7AuditService


router = APIRouter(prefix="/gap7", tags=["gap7-compliance"])


# ============================================================================
# ENDPOINT 1: Audit Trail Retrieval
# ============================================================================
@router.post(
    "/audit-trail",
    response_model=AuditTrailResponse,
    summary="Retrieve audit trail with filtering",
    description="Get audit trail records for table, record ID, or date range with optional sensitive data masking"
)
async def get_audit_trail(
    request: AuditTrailRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Retrieve audit trail with comprehensive filtering options.

    **Features**:
    - Filter by table name, record ID, or date range
    - Automatic sensitive data masking (PII)
    - Hash chain integrity verification
    - Pagination with cursor support

    **Rate Limit**: 100 req/min

    **Returns**: Audit trail with records in DESC timestamp order
    """
    try:
        service = Gap7AuditService(db_session)
        return await service.get_audit_trail(
            company_id=current_user["company_id"],
            request=request
        )
    except Exception as e:
        logger.exception("gap7_compliance: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 2: Hash Chain Verification
# ============================================================================
@router.post(
    "/verify-hash-chain",
    response_model=HashChainVerificationResponse,
    summary="Verify audit hash chain integrity",
    description="Detect tampering in audit records via SHA256 hash chain validation"
)
async def verify_hash_chain(
    request: HashChainVerificationRequest,
    _authz: dict = Depends(require_security_level(4)),  # integridad forense: L4+ (#18 legal)
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Verify hash chain integrity for tampering detection.

    **Features**:
    - SHA256-based integrity verification
    - Identifies tampered records
    - Provides remediation recommendations
    - Compliance reporting

    **Rate Limit**: 50 req/min

    **Returns**: Hash chain verification status with affected audit IDs if tampering detected
    """
    try:
        service = Gap7AuditService(db_session)
        return await service.verify_hash_chain(
            company_id=current_user["company_id"],
            request=request
        )
    except Exception as e:
        logger.exception("gap7_compliance: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 3: Generate Compliance Report
# ============================================================================
@router.post(
    "/compliance-report",
    response_model=ComplianceReportResponse,
    summary="Generate compliance report",
    description="Create audit report with statistics (DAILY, WEEKLY, MONTHLY, COMPLIANCE, INCIDENT, GDPR_DSR)"
)
async def generate_compliance_report(
    request: ComplianceReportRequest,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Generate compliance-grade audit report with statistics.

    **Features**:
    - Multiple report types (DAILY, WEEKLY, MONTHLY, COMPLIANCE, INCIDENT, GDPR_DSR)
    - Change statistics (INSERT, UPDATE, DELETE, RESTORE counts)
    - Hash chain integrity verification
    - Export to JSON, CSV, PDF, Excel

    **Rate Limit**: 30 req/min

    **Returns**: Compliance report with detailed statistics and download URL
    """
    try:
        service = Gap7AuditService(db_session)
        return await service.generate_compliance_report(
            company_id=current_user["company_id"],
            user_id=current_user["staff_id"],
            request=request
        )
    except Exception as e:
        logger.exception("gap7_compliance: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 4: Get Recent Compliance Reports
# ============================================================================
@router.get(
    "/compliance-reports",
    response_model=ComplianceReportListResponse,
    summary="List recent compliance reports",
    description="Retrieve list of recent audit reports with pagination"
)
async def get_compliance_reports(
    limit: int = 50,
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Retrieve recent compliance reports.

    **Features**:
    - Sorted by generation date (DESC)
    - Includes most recent report details
    - Statistics summary

    **Rate Limit**: 100 req/min

    **Returns**: List of compliance reports with pagination
    """
    try:
        service = Gap7AuditService(db_session)
        return await service.get_compliance_reports(
            company_id=current_user["company_id"],
            limit=limit
        )
    except Exception as e:
        logger.exception("gap7_compliance: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 5: GDPR Data Subject Request
# ============================================================================
@router.post(
    "/gdpr-request",
    response_model=GDPRDataSubjectRequestResponse,
    summary="Submit GDPR Data Subject Request",
    description="Handle GDPR requests: EXPORT (data dump), ERASURE (right to be forgotten), RECTIFICATION (correct data)"
)
async def handle_gdpr_request(
    request: GDPRDataSubjectRequestRequest,
    _authz: dict = Depends(require_security_level(4)),  # GDPR erasure/rectif: L4+ (#18 legal, RGPD Art.17)
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Handle GDPR Data Subject Request.

    **Features**:
    - Request types: EXPORT, ERASURE, RECTIFICATION
    - 30-day response deadline (GDPR compliant)
    - Automated audit trail extraction
    - PII masking and encryption

    **Rate Limit**: 20 req/min

    **Returns**: GDPR request confirmation with response deadline and download URL
    """
    try:
        service = Gap7AuditService(db_session)
        return await service.handle_gdpr_data_subject_request(
            company_id=current_user["company_id"],
            user_id=current_user["staff_id"],
            request=request
        )
    except Exception as e:
        logger.exception("gap7_compliance: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")


# ============================================================================
# ENDPOINT 6: Audit Compliance Statistics
# ============================================================================
@router.get(
    "/compliance-stats",
    response_model=AuditComplianceStatsResponse,
    summary="Get audit compliance statistics",
    description="Retrieve audit system health and compliance metrics"
)
async def get_compliance_stats(
    current_user = Depends(get_current_user),
    db_session = Depends(get_db_session)
):
    """
    Get audit compliance statistics.

    **Includes**:
    - Total audit records
    - Records last 30/7 days
    - Sensitive data count
    - Hash chain violations
    - Pending approvals
    - GDPR requests pending
    - Storage usage

    **Rate Limit**: 200 req/min

    **Returns**: Compliance statistics snapshot
    """
    try:
        service = Gap7AuditService(db_session)
        return await service.get_audit_compliance_stats(
            company_id=current_user["company_id"]
        )
    except Exception as e:
        logger.exception("gap7_compliance: unhandled error")
        raise HTTPException(status_code=500, detail="Internal error")
