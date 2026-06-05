"""
GAP 7 Service - Advanced Audit Log + Compliance System
Business logic for audit trail management, compliance reporting, and GDPR handling
"""

from typing import Optional, List, Tuple
from datetime import datetime, timedelta
from uuid import UUID
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.schemas.gap7_schemas import (
    AuditRecordResponse,
    AuditTrailRequest,
    AuditTrailResponse,
    ComplianceReportRequest,
    ComplianceReportResponse,
    ComplianceReportStatistics,
    ComplianceReportListResponse,
    HashChainVerificationRequest,
    HashChainVerificationResponse,
    GDPRDataSubjectRequestRequest,
    GDPRDataSubjectRequestResponse,
    GDPRRequestListResponse,
    LogAuditChangeRequest,
    LogAuditChangeResponse,
    AuditComplianceStatsResponse,
    OperationTypeEnum,
    ApprovalStatusEnum,
    ReportTypeEnum,
    GDPRRequestTypeEnum
)


class Gap7AuditService:
    """Service for audit trail management, compliance reporting, and GDPR handling"""

    def __init__(self, db_session: Session):
        self.db = db_session

    async def log_audit_change(
        self,
        company_id: UUID,
        user_id: UUID,
        request: LogAuditChangeRequest,
        ip_address: Optional[str] = None,
        session_id: Optional[UUID] = None,
        change_reason: Optional[str] = None
    ) -> LogAuditChangeResponse:
        """Log an individual change to audit ledger with hash chain"""
        try:
            result = self.db.execute(
                text("""
                    EXEC compliance.sp_log_audit_change
                        @company_id = :company_id,
                        @user_id = :user_id,
                        @affected_table = :affected_table,
                        @affected_record_id = :affected_record_id,
                        @operation_type = :operation_type,
                        @column_name = :column_name,
                        @old_value = :old_value,
                        @new_value = :new_value,
                        @change_reason = :change_reason,
                        @is_sensitive_data = :is_sensitive_data,
                        @ip_address = :ip_address,
                        @session_id = :session_id,
                        @audit_id = :audit_id OUTPUT,
                        @error_code = :error_code OUTPUT,
                        @error_message = :error_message OUTPUT
                """),
                {
                    "company_id": str(company_id),
                    "user_id": str(user_id),
                    "affected_table": request.affected_table,
                    "affected_record_id": request.affected_record_id,
                    "operation_type": request.operation_type.value,
                    "column_name": request.column_name,
                    "old_value": request.old_value,
                    "new_value": request.new_value,
                    "change_reason": change_reason or request.change_reason,
                    "is_sensitive_data": int(request.is_sensitive_data),
                    "ip_address": ip_address,
                    "session_id": str(session_id) if session_id else None,
                    "audit_id": 0,
                    "error_code": 0,
                    "error_message": ""
                }
            )

            row = result.mappings().first()
            audit_id = row.get("audit_id", 0) if row else 0

            return LogAuditChangeResponse(
                audit_id=audit_id,
                success=audit_id > 0,
                error_code=row.get("error_code", 0) if row else 0,
                error_message=row.get("error_message", "") if row else ""
            )

        except Exception as e:
            raise Exception(f"Failed to log audit change: {str(e)}")

    async def get_audit_trail(
        self,
        company_id: UUID,
        request: AuditTrailRequest
    ) -> AuditTrailResponse:
        """Retrieve audit trail for company with filtering"""
        try:
            result = self.db.execute(
                text("""
                    EXEC compliance.sp_get_audit_trail
                        @company_id = :company_id,
                        @affected_table = :affected_table,
                        @affected_record_id = :affected_record_id,
                        @start_date = :start_date,
                        @end_date = :end_date,
                        @limit = :limit,
                        @error_code = :error_code OUTPUT,
                        @error_message = :error_message OUTPUT
                """),
                {
                    "company_id": str(company_id),
                    "affected_table": request.affected_table,
                    "affected_record_id": request.affected_record_id,
                    "start_date": request.start_date or datetime.now() - timedelta(days=365),
                    "end_date": request.end_date or datetime.now(),
                    "limit": request.limit,
                    "error_code": 0,
                    "error_message": ""
                }
            )

            records = []
            for row in result.mappings():
                # Filter sensitive data if not requested
                if row.get("is_sensitive_data") and not request.include_sensitive:
                    row["old_value"] = "[SENSITIVE DATA MASKED]"
                    row["new_value"] = "[SENSITIVE DATA MASKED]"

                records.append(AuditRecordResponse(
                    audit_id=row.get("audit_id"),
                    company_id=company_id,
                    change_timestamp=row.get("change_timestamp"),
                    affected_table=row.get("affected_table"),
                    affected_record_id=row.get("affected_record_id"),
                    operation_type=OperationTypeEnum(row.get("operation_type")),
                    column_name=row.get("column_name"),
                    old_value=row.get("old_value"),
                    new_value=row.get("new_value"),
                    value_type=row.get("value_type"),
                    user_email=row.get("user_email"),
                    change_reason=row.get("change_reason"),
                    is_sensitive_data=bool(row.get("is_sensitive_data")),
                    is_system_generated=False,
                    approval_status=ApprovalStatusEnum(row.get("approval_status", "AUTO_APPROVED")),
                    hash_chain_valid=bool(row.get("hash_chain_valid")),
                    ip_address=row.get("ip_address"),
                    session_id=row.get("session_id")
                ))

            return AuditTrailResponse(
                total_records=len(records),
                records=records,
                has_more=len(records) >= request.limit,
                query_timestamp=datetime.now()
            )

        except Exception as e:
            raise Exception(f"Failed to retrieve audit trail: {str(e)}")

    async def verify_hash_chain(
        self,
        company_id: UUID,
        request: HashChainVerificationRequest
    ) -> HashChainVerificationResponse:
        """Verify hash chain integrity for tampering detection"""
        try:
            result = self.db.execute(
                text("""
                    EXEC compliance.sp_verify_hash_chain
                        @company_id = :company_id,
                        @start_date = :start_date,
                        @end_date = :end_date,
                        @tampering_detected = :tampering_detected OUTPUT,
                        @error_code = :error_code OUTPUT,
                        @error_message = :error_message OUTPUT
                """),
                {
                    "company_id": str(company_id),
                    "start_date": request.start_date,
                    "end_date": request.end_date,
                    "tampering_detected": 0,
                    "error_code": 0,
                    "error_message": ""
                }
            )

            row = result.mappings().first()
            tampering_detected = bool(row.get("tampering_detected", 0)) if row else False

            # Get list of affected audit IDs if tampering detected
            affected_ids = []
            if tampering_detected:
                tampered = self.db.execute(
                    text("""
                        SELECT audit_id FROM compliance.audit_ledger
                        WHERE company_id = :company_id
                          AND change_timestamp BETWEEN :start_date AND :end_date
                          AND hash_chain_valid = 0
                        ORDER BY audit_id ASC
                    """),
                    {
                        "company_id": str(company_id),
                        "start_date": request.start_date,
                        "end_date": request.end_date
                    }
                )
                affected_ids = [r.get("audit_id") for r in tampered.mappings()]

            # Count total records checked
            count_result = self.db.execute(
                text("""
                    SELECT COUNT(*) as total_records FROM compliance.audit_ledger
                    WHERE company_id = :company_id
                      AND change_timestamp BETWEEN :start_date AND :end_date
                """),
                {
                    "company_id": str(company_id),
                    "start_date": request.start_date,
                    "end_date": request.end_date
                }
            )
            total_checked = count_result.mappings().first().get("total_records", 0) if count_result else 0

            return HashChainVerificationResponse(
                company_id=company_id,
                period=f"{request.start_date.date()} to {request.end_date.date()}",
                total_records_checked=total_checked,
                tampered_records=len(affected_ids),
                tampering_detected=tampering_detected,
                verification_timestamp=datetime.now(),
                remediation_needed=tampering_detected,
                affected_audit_ids=affected_ids
            )

        except Exception as e:
            raise Exception(f"Failed to verify hash chain: {str(e)}")

    async def generate_compliance_report(
        self,
        company_id: UUID,
        user_id: UUID,
        request: ComplianceReportRequest
    ) -> ComplianceReportResponse:
        """Generate compliance report with statistics"""
        try:
            result = self.db.execute(
                text("""
                    EXEC compliance.sp_generate_audit_report
                        @company_id = :company_id,
                        @report_type = :report_type,
                        @date_from = :date_from,
                        @date_to = :date_to,
                        @created_by = :created_by,
                        @report_id = :report_id OUTPUT,
                        @error_code = :error_code OUTPUT,
                        @error_message = :error_message OUTPUT
                """),
                {
                    "company_id": str(company_id),
                    "report_type": request.report_type.value,
                    "date_from": request.date_from,
                    "date_to": request.date_to,
                    "created_by": str(user_id),
                    "report_id": "",
                    "error_code": 0,
                    "error_message": ""
                }
            )

            row = result.mappings().first()
            report_id = row.get("report_id") if row else None

            if not report_id:
                raise Exception(f"Failed to generate report: {row.get('error_message') if row else 'Unknown error'}")

            # Retrieve the created report
            report_result = self.db.execute(
                text("""
                    SELECT report_id, company_id, report_type, report_name,
                           date_from, date_to, generated_at,
                           total_changes, insert_count, update_count, delete_count,
                           sensitive_data_count, hash_chain_integrity_ok,
                           retention_until, report_format, report_location, file_size_bytes
                    FROM compliance.audit_reports
                    WHERE report_id = :report_id
                """),
                {"report_id": str(report_id)}
            )

            report_row = report_result.mappings().first()

            return ComplianceReportResponse(
                report_id=report_row.get("report_id"),
                company_id=company_id,
                report_type=ReportTypeEnum(report_row.get("report_type")),
                date_from=report_row.get("date_from"),
                date_to=report_row.get("date_to"),
                generated_at=report_row.get("generated_at"),
                statistics=ComplianceReportStatistics(
                    total_changes=report_row.get("total_changes", 0),
                    insert_count=report_row.get("insert_count", 0),
                    update_count=report_row.get("update_count", 0),
                    delete_count=report_row.get("delete_count", 0),
                    sensitive_data_count=report_row.get("sensitive_data_count", 0),
                    suspicious_changes=0,
                    hash_chain_integrity_ok=bool(report_row.get("hash_chain_integrity_ok"))
                ),
                report_format=request.report_format,
                report_location=report_row.get("report_location"),
                file_size_bytes=report_row.get("file_size_bytes"),
                retention_until=report_row.get("retention_until")
            )

        except Exception as e:
            raise Exception(f"Failed to generate compliance report: {str(e)}")

    async def get_compliance_reports(
        self,
        company_id: UUID,
        limit: int = 50
    ) -> ComplianceReportListResponse:
        """Retrieve recent compliance reports"""
        try:
            result = self.db.execute(
                text("""
                    SELECT TOP (:limit) report_id, company_id, report_type, report_name,
                           date_from, date_to, generated_at,
                           total_changes, insert_count, update_count, delete_count,
                           sensitive_data_count, hash_chain_integrity_ok,
                           retention_until, report_format, report_location, file_size_bytes
                    FROM compliance.audit_reports
                    WHERE company_id = :company_id
                    ORDER BY generated_at DESC
                """),
                {
                    "company_id": str(company_id),
                    "limit": limit
                }
            )

            reports = []
            for row in result.mappings():
                reports.append(ComplianceReportResponse(
                    report_id=row.get("report_id"),
                    company_id=company_id,
                    report_type=ReportTypeEnum(row.get("report_type")),
                    date_from=row.get("date_from"),
                    date_to=row.get("date_to"),
                    generated_at=row.get("generated_at"),
                    statistics=ComplianceReportStatistics(
                        total_changes=row.get("total_changes", 0),
                        insert_count=row.get("insert_count", 0),
                        update_count=row.get("update_count", 0),
                        delete_count=row.get("delete_count", 0),
                        sensitive_data_count=row.get("sensitive_data_count", 0),
                        suspicious_changes=0,
                        hash_chain_integrity_ok=bool(row.get("hash_chain_integrity_ok"))
                    ),
                    report_format="JSON",
                    report_location=row.get("report_location"),
                    file_size_bytes=row.get("file_size_bytes"),
                    retention_until=row.get("retention_until")
                ))

            most_recent = reports[0] if reports else None

            return ComplianceReportListResponse(
                total_reports=len(reports),
                reports=reports,
                most_recent=most_recent
            )

        except Exception as e:
            raise Exception(f"Failed to retrieve compliance reports: {str(e)}")

    async def handle_gdpr_data_subject_request(
        self,
        company_id: UUID,
        user_id: UUID,
        request: GDPRDataSubjectRequestRequest
    ) -> GDPRDataSubjectRequestResponse:
        """Handle GDPR Data Subject Request (export, erasure, rectification)"""
        try:
            result = self.db.execute(
                text("""
                    EXEC compliance.sp_gdpr_data_subject_request
                        @company_id = :company_id,
                        @subject_user_id = :subject_user_id,
                        @request_type = :request_type,
                        @request_id = :request_id OUTPUT,
                        @error_code = :error_code OUTPUT,
                        @error_message = :error_message OUTPUT
                """),
                {
                    "company_id": str(company_id),
                    "subject_user_id": str(request.subject_user_id),
                    "request_type": request.request_type.value,
                    "request_id": "",
                    "error_code": 0,
                    "error_message": ""
                }
            )

            row = result.mappings().first()
            request_id = row.get("request_id") if row else None

            if not request_id:
                raise Exception(f"Failed to create GDPR request: {row.get('error_message') if row else 'Unknown error'}")

            # Get audit records count
            count_result = self.db.execute(
                text("""
                    SELECT COUNT(*) as record_count FROM compliance.audit_ledger
                    WHERE company_id = :company_id AND user_id = :subject_user_id
                """),
                {
                    "company_id": str(company_id),
                    "subject_user_id": str(request.subject_user_id)
                }
            )
            record_count = count_result.mappings().first().get("record_count", 0) if count_result else 0

            response_deadline = datetime.now() + timedelta(days=30)

            return GDPRDataSubjectRequestResponse(
                request_id=request_id,
                company_id=company_id,
                subject_user_id=request.subject_user_id,
                request_type=request.request_type,
                status="SUBMITTED",
                created_at=datetime.now(),
                response_deadline=response_deadline,
                audit_records_count=record_count,
                download_url=None,
                expiry_timestamp=None
            )

        except Exception as e:
            raise Exception(f"Failed to handle GDPR request: {str(e)}")

    async def get_audit_compliance_stats(
        self,
        company_id: UUID
    ) -> AuditComplianceStatsResponse:
        """Get audit compliance statistics"""
        try:
            # Total records
            total_result = self.db.execute(
                text("""
                    SELECT COUNT(*) as total FROM compliance.audit_ledger
                    WHERE company_id = :company_id
                """),
                {"company_id": str(company_id)}
            )
            total_records = total_result.mappings().first().get("total", 0) if total_result else 0

            # Last 30 days
            last_30_result = self.db.execute(
                text("""
                    SELECT COUNT(*) as total FROM compliance.audit_ledger
                    WHERE company_id = :company_id
                      AND change_timestamp >= DATEADD(DAY, -30, GETDATE())
                """),
                {"company_id": str(company_id)}
            )
            last_30 = last_30_result.mappings().first().get("total", 0) if last_30_result else 0

            # Last 7 days
            last_7_result = self.db.execute(
                text("""
                    SELECT COUNT(*) as total FROM compliance.audit_ledger
                    WHERE company_id = :company_id
                      AND change_timestamp >= DATEADD(DAY, -7, GETDATE())
                """),
                {"company_id": str(company_id)}
            )
            last_7 = last_7_result.mappings().first().get("total", 0) if last_7_result else 0

            # Sensitive records
            sensitive_result = self.db.execute(
                text("""
                    SELECT COUNT(*) as total FROM compliance.audit_ledger
                    WHERE company_id = :company_id AND is_sensitive_data = 1
                """),
                {"company_id": str(company_id)}
            )
            sensitive_count = sensitive_result.mappings().first().get("total", 0) if sensitive_result else 0

            # Hash chain violations
            violations_result = self.db.execute(
                text("""
                    SELECT COUNT(*) as total FROM compliance.audit_ledger
                    WHERE company_id = :company_id AND hash_chain_valid = 0
                """),
                {"company_id": str(company_id)}
            )
            violations = violations_result.mappings().first().get("total", 0) if violations_result else 0

            # Pending approvals
            pending_result = self.db.execute(
                text("""
                    SELECT COUNT(*) as total FROM compliance.audit_ledger
                    WHERE company_id = :company_id AND approval_status = 'PENDING'
                """),
                {"company_id": str(company_id)}
            )
            pending_approvals = pending_result.mappings().first().get("total", 0) if pending_result else 0

            # Last audit timestamp
            last_audit_result = self.db.execute(
                text("""
                    SELECT TOP 1 change_timestamp FROM compliance.audit_ledger
                    WHERE company_id = :company_id
                    ORDER BY change_timestamp DESC
                """),
                {"company_id": str(company_id)}
            )
            last_audit = last_audit_result.mappings().first().get("change_timestamp") if last_audit_result else None

            return AuditComplianceStatsResponse(
                company_id=company_id,
                total_audit_records=total_records,
                records_last_30_days=last_30,
                records_last_7_days=last_7,
                sensitive_records_count=sensitive_count,
                hash_chain_violations=violations,
                pending_approvals=pending_approvals,
                pending_gdpr_requests=0,
                storage_used_gb=0.0,
                last_audit_timestamp=last_audit or datetime.now(),
                next_scheduled_report=None
            )

        except Exception as e:
            raise Exception(f"Failed to retrieve audit statistics: {str(e)}")
