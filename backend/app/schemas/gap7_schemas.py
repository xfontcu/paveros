"""
GAP 7 Schemas - Advanced Audit Log + Compliance System
Pydantic models for audit trail, compliance reports, and GDPR requests
"""

from pydantic import BaseModel, Field, ConfigDict
from datetime import datetime
from typing import Optional, List
from enum import Enum
from uuid import UUID


# ============================================================================
# ENUMS
# ============================================================================
class OperationTypeEnum(str, Enum):
    INSERT = "INSERT"
    UPDATE = "UPDATE"
    DELETE = "DELETE"
    RESTORE = "RESTORE"


class ApprovalStatusEnum(str, Enum):
    PENDING = "PENDING"
    APPROVED = "APPROVED"
    REJECTED = "REJECTED"
    AUTO_APPROVED = "AUTO_APPROVED"


class ReportTypeEnum(str, Enum):
    DAILY = "DAILY"
    WEEKLY = "WEEKLY"
    MONTHLY = "MONTHLY"
    COMPLIANCE = "COMPLIANCE"
    INCIDENT = "INCIDENT"
    GDPR_DSR = "GDPR_DSR"


class GDPRRequestTypeEnum(str, Enum):
    EXPORT = "EXPORT"
    ERASURE = "ERASURE"
    RECTIFICATION = "RECTIFICATION"


class ReportFormatEnum(str, Enum):
    JSON = "JSON"
    CSV = "CSV"
    PDF = "PDF"
    EXCEL = "EXCEL"


# ============================================================================
# AUDIT RECORD MODELS
# ============================================================================
class AuditRecordResponse(BaseModel):
    audit_id: int
    company_id: UUID
    change_timestamp: datetime
    affected_table: str
    affected_record_id: Optional[str]
    operation_type: OperationTypeEnum
    column_name: Optional[str]
    old_value: Optional[str]
    new_value: Optional[str]
    value_type: Optional[str]
    user_email: Optional[str]
    change_reason: Optional[str]
    is_sensitive_data: bool
    is_system_generated: bool
    approval_status: ApprovalStatusEnum
    hash_chain_valid: bool
    ip_address: Optional[str]
    session_id: Optional[UUID]

    model_config = ConfigDict(from_attributes=True)


class AuditTrailRequest(BaseModel):
    affected_table: Optional[str] = Field(None, description="Filter by table name")
    affected_record_id: Optional[str] = Field(None, description="Filter by record ID")
    start_date: Optional[datetime] = Field(None, description="Inclusive start date (default: 12 months ago)")
    end_date: Optional[datetime] = Field(None, description="Inclusive end date (default: today)")
    limit: int = Field(1000, ge=1, le=10000, description="Max records to return")
    include_sensitive: bool = Field(False, description="Include PII/sensitive data")


class AuditTrailResponse(BaseModel):
    total_records: int
    records: List[AuditRecordResponse]
    has_more: bool
    query_timestamp: datetime


# ============================================================================
# COMPLIANCE REPORT MODELS
# ============================================================================
class ComplianceReportRequest(BaseModel):
    report_type: ReportTypeEnum = Field(..., description="Type of compliance report")
    date_from: datetime
    date_to: datetime
    report_format: Optional[ReportFormatEnum] = Field("JSON", description="Export format")
    include_recommendations: bool = Field(False, description="Include AI recommendations")


class ComplianceReportStatistics(BaseModel):
    total_changes: int
    insert_count: int
    update_count: int
    delete_count: int
    sensitive_data_count: int
    suspicious_changes: int
    hash_chain_integrity_ok: bool


class ComplianceReportResponse(BaseModel):
    report_id: UUID
    company_id: UUID
    report_type: ReportTypeEnum
    date_from: datetime
    date_to: datetime
    generated_at: datetime
    statistics: ComplianceReportStatistics
    report_format: ReportFormatEnum
    report_location: Optional[str]
    file_size_bytes: Optional[int]
    retention_until: Optional[datetime]

    model_config = ConfigDict(from_attributes=True)


class ComplianceReportListResponse(BaseModel):
    total_reports: int
    reports: List[ComplianceReportResponse]
    most_recent: Optional[ComplianceReportResponse]


# ============================================================================
# HASH CHAIN VERIFICATION MODELS
# ============================================================================
class HashChainVerificationRequest(BaseModel):
    start_date: datetime
    end_date: datetime


class HashChainVerificationResponse(BaseModel):
    company_id: UUID
    period: str
    total_records_checked: int
    tampered_records: int
    tampering_detected: bool
    verification_timestamp: datetime
    remediation_needed: bool
    affected_audit_ids: List[int] = Field(default_factory=list)


# ============================================================================
# GDPR DATA SUBJECT REQUEST MODELS
# ============================================================================
class GDPRDataSubjectRequestRequest(BaseModel):
    subject_user_id: UUID = Field(..., description="User ID of data subject")
    request_type: GDPRRequestTypeEnum
    justification: Optional[str] = Field(None, description="Reason for request")
    include_deleted_data: bool = Field(False, description="Include logically deleted records")


class GDPRDataSubjectRequestResponse(BaseModel):
    request_id: UUID
    company_id: UUID
    subject_user_id: UUID
    request_type: GDPRRequestTypeEnum
    status: str  # SUBMITTED, PROCESSING, COMPLETED, DENIED
    created_at: datetime
    response_deadline: datetime
    audit_records_count: int
    download_url: Optional[str]
    expiry_timestamp: Optional[datetime]

    model_config = ConfigDict(from_attributes=True)


class GDPRRequestListResponse(BaseModel):
    total_requests: int
    pending_requests: int
    overdue_requests: int
    requests: List[GDPRDataSubjectRequestResponse]


# ============================================================================
# AUDIT LOGGING MODELS (for internal use)
# ============================================================================
class LogAuditChangeRequest(BaseModel):
    affected_table: str
    affected_record_id: Optional[str]
    operation_type: OperationTypeEnum
    column_name: Optional[str] = None
    old_value: Optional[str] = None
    new_value: Optional[str] = None
    change_reason: Optional[str] = None
    is_sensitive_data: bool = False


class LogAuditChangeResponse(BaseModel):
    audit_id: int
    success: bool
    error_code: int
    error_message: str


# ============================================================================
# AUDIT COMPLIANCE STATISTICS
# ============================================================================
class AuditComplianceStatsResponse(BaseModel):
    company_id: UUID
    total_audit_records: int
    records_last_30_days: int
    records_last_7_days: int
    sensitive_records_count: int
    hash_chain_violations: int
    pending_approvals: int
    pending_gdpr_requests: int
    storage_used_gb: float
    last_audit_timestamp: datetime
    next_scheduled_report: Optional[datetime]

    model_config = ConfigDict(from_attributes=True)
