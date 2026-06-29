"""
RRHH Payroll Integration Endpoints (5 endpoints)
Endpoints para:
- Calculate monthly payroll from CHR + salary
- Retrieve payroll records
- Payroll history per employee
- Approval workflow (accounting only)
- Export to CSV/PDF
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime, date
from io import BytesIO

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handling_standard import _log_exception_safely
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/rrhh/payroll", tags=["RRHH - Payroll"])


# ══════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ══════════════════════════════════════════════════════════════════════════

class PayrollCalculateRequest(BaseModel):
    """Request to calculate payroll"""
    year: int = Field(..., ge=2000, le=2100)
    month: int = Field(..., ge=1, le=12)
    include_overtime: bool = True
    include_bonuses: bool = True


class PayrollLine(BaseModel):
    """Individual payroll line item"""
    id: str
    employee_id: str
    employee_name: str
    salary_base: float
    hours_worked: float
    overtime_hours: float
    overtime_amount: float
    bonuses: float
    deductions: float
    net_pay: float
    status: str  # "pending", "approved", "paid"


class PayrollRecord(BaseModel):
    """Payroll record with details"""
    id: str
    employee_id: str
    year: int
    month: int
    salary_base: float
    hours_worked: float
    overtime_hours: float
    overtime_amount: float
    bonuses: float
    iva_amount: float
    irpf_amount: float
    other_deductions: float
    total_deductions: float
    net_pay: float
    gross_pay: float
    status: str
    approved_at: Optional[str]
    approved_by: Optional[str]
    notes: Optional[str]
    created_at: str


class PayrollHistoryResponse(BaseModel):
    """Payroll history for employee"""
    employee_id: str
    records: List[PayrollRecord]
    total_records: int
    date_range_start: Optional[str]
    date_range_end: Optional[str]


class PayrollApprovalRequest(BaseModel):
    """Approve payroll"""
    status: str = Field(..., regex="^(approved|rejected)$")
    notes: Optional[str] = None


class PayrollExportRequest(BaseModel):
    """Export payroll"""
    year: int
    month: int
    format: str = Field(default="csv", regex="^(csv|pdf)$")
    include_details: bool = True


# ══════════════════════════════════════════════════════════════════════════
# 21. POST /rrhh/payroll/calculate - Calculate monthly payroll
# ══════════════════════════════════════════════════════════════════════════

@router.post("/calculate", status_code=201, response_model=dict)
@catch_api_errors
def calculate_payroll(
    data: PayrollCalculateRequest,
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db)
):
    """
    Calculate monthly payroll for all employees.
    - Retrieves CHR data (hours worked, overtime)
    - Reads encrypted salary from empleados
    - Calculates gross pay, deductions, net pay
    - Creates payroll records (status: pending, requires approval)

    Respects company_id isolation (only calculates for user's company).
    """
    try:
        company_id = current_user.get("company_id")

        # Validate period not already calculated
        exists = db.execute_scalar(
            "SELECT COUNT(*) FROM rrhh.payroll WHERE company_id = ? AND year = ? AND month = ? AND status != 'rejected'",
            (company_id, data.year, data.month)
        )
        if exists and exists > 0:
            raise HTTPException(status_code=409, detail="Payroll para este período ya fue calculado")

        # Get all active employees
        employees = db.execute_query(
            "SELECT id, numero_empleado, nombre, apellido1, salario_encrypted, salario_iv, salario_tag "
            "FROM rrhh.empleados WHERE company_id = ? AND activo = 1",
            (company_id,)
        )

        if not employees:
            raise HTTPException(status_code=404, detail="No hay empleados activos en la empresa")

        # Import encryption service
        from app.services.encryption import biometric_encryption_v2_secure

        created_count = 0
        decryption_errors = []
        failed_employees = []
        date_from = f"{data.year}-{data.month:02d}-01"
        if data.month == 12:
            date_to = f"{data.year+1}-01-01"
        else:
            date_to = f"{data.year}-{data.month+1:02d}-01"

        for emp in employees:
            try:
                # Decrypt salary
                salary_bruto = float(biometric_encryption_v2_secure.decrypt_aes256gcm(
                    emp["salario_encrypted"],
                    emp["salario_iv"],
                    emp["salario_tag"]
                ))

                # VALIDATION: Salary nunca puede ser 0 (46E: regla de negocio)
                if salary_bruto <= 0:
                    raise ValueError(f"Invalid salary amount: {salary_bruto}")

            except Exception as e:
                from app.api.error_handling_standard import handle_decryption_failure
                error_log = handle_decryption_failure(db, emp['id'], "salary_decrypt", e, "REJECT")

                failed_employees.append(emp['id'])
                decryption_errors.append({
                    "employee_id": emp['id'],
                    "error_reason": "salary_decryption_failed",
                    "error_msg": str(e)[:100],
                    "timestamp": datetime.now()
                })
                continue  # NO procesamos este empleado

            # Get CHR data
            chr_data = db.execute_query(
                """
                SELECT
                    SUM(duration_minutes) as total_minutes,
                    SUM(CASE WHEN duration_minutes > 480 THEN duration_minutes - 480 ELSE 0 END) as overtime_minutes,
                    COUNT(DISTINCT CAST(check_in_time AS DATE)) as work_days
                FROM rrhh.chr_records
                WHERE employee_id = ? AND company_id = ?
                AND CAST(check_in_time AS DATE) >= ? AND CAST(check_in_time AS DATE) < ?
                AND check_out_time IS NOT NULL
                """,
                (emp["id"], company_id, date_from, date_to)
            )[0]

            total_minutes = chr_data["total_minutes"] or 0
            hours_worked = total_minutes / 60
            overtime_minutes = chr_data["overtime_minutes"] or 0
            overtime_hours = overtime_minutes / 60

            # Calculate amounts
            daily_rate = salary_bruto / 22  # 22 work days per month
            hourly_rate = daily_rate / 8    # 8 hours per day
            overtime_amount = overtime_hours * (hourly_rate * 1.25)  # 25% premium

            bonuses = 0
            if data.include_bonuses:
                # Could check for performance bonuses, attendance bonuses, etc.
                pass

            # Calculate deductions (simplified)
            irpf_pct = 0.19  # ~19% IRPF for average salary
            iva_pct = 0.21   # VAT (if applicable)

            irpf_amount = salary_bruto * irpf_pct
            iva_amount = salary_bruto * iva_pct
            other_deductions = 0  # Could add social security, etc.

            total_deductions = irpf_amount + iva_amount + other_deductions
            gross_pay = salary_bruto + overtime_amount + bonuses
            net_pay = gross_pay - total_deductions

            # Insert payroll record
            payroll_id = db.execute_scalar("SELECT CONVERT(VARCHAR(36), NEWID())")

            query = """
            INSERT INTO rrhh.payroll (
                id, company_id, employee_id, year, month,
                salary_base, hours_worked, overtime_hours, overtime_amount,
                bonuses, iva_amount, irpf_amount, other_deductions,
                total_deductions, gross_pay, net_pay,
                status, notes, created_by, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, GETDATE())
            """

            db.execute_update(
                query,
                (
                    payroll_id, company_id, emp["id"], data.year, data.month,
                    salary_bruto, hours_worked, overtime_hours, overtime_amount,
                    bonuses, iva_amount, irpf_amount, other_deductions,
                    total_deductions, gross_pay, net_pay,
                    "pending", f"CHR: {hours_worked}h, OT: {overtime_hours}h",
                    current_user.get("staff_id")
                )
            )

            created_count += 1

        # POST-LOOP VALIDATION: Rechaza nómina si hay errores de descifrado (46E: protege negocio)
        if decryption_errors:
            from app.api.error_handling_standard import audit_critical_operation

            # ALERT: Finance team
            logger.critical(f"PAYROLL BLOCKED: {len(failed_employees)} employees with salary issues")

            # AUDIT: Detailed trail
            audit_critical_operation(
                db=db,
                user_id=current_user.get("staff_id"),
                company_id=company_id,
                action="PAYROLL_BLOCKED",
                resource_id=f"{data.year}-{data.month:02d}",
                status="FAILED",
                details=f"Failed employees: {', '.join(failed_employees)}. Reason: salary decryption failure"
            )

            # USER MESSAGE: Clear + actionable
            raise HTTPException(
                status_code=422,
                detail=f"PAYROLL CANNOT BE PROCESSED: {len(failed_employees)} employees with salary issues. "
                       f"Finance team has been alerted. Expected resolution: 24 hours."
            )

        # SUCCESS PATH
        from app.api.error_handling_standard import audit_critical_operation

        audit_critical_operation(
            db=db,
            user_id=current_user.get("staff_id"),
            company_id=company_id,
            action="PAYROLL_CALCULATED",
            resource_id=f"{data.year}-{data.month:02d}",
            status="SUCCESS",
            details=f"Calculated payroll for {len(employees)} employees, {created_count} processed successfully"
        )

        return {
            "status": "calculated",
            "year": data.year,
            "month": data.month,
            "employees_processed": created_count,
            "requires_approval": True
        }

    except HTTPException:
        raise
    except Exception as e:
        logger.exception("rrhh_payroll: error calculating payroll")
        raise HTTPException(status_code=500, detail="Internal error")


# ══════════════════════════════════════════════════════════════════════════
# 22. GET /rrhh/payroll/{id} - Get payroll record
# ══════════════════════════════════════════════════════════════════════════

@router.get("/{id}", response_model=PayrollRecord)
@catch_api_errors
def get_payroll(
    id: str,
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db)
):
    """Get single payroll record"""
    try:
        company_id = current_user.get("company_id")

        query = """
        SELECT id, employee_id, year, month,
               salary_base, hours_worked, overtime_hours, overtime_amount,
               bonuses, iva_amount, irpf_amount, other_deductions,
               total_deductions, gross_pay, net_pay,
               status, approved_at, approved_by, notes, created_at
        FROM rrhh.payroll
        WHERE id = ? AND company_id = ?
        """

        result = db.execute_query(query, (id, company_id))
        if not result:
            raise HTTPException(status_code=404, detail="Payroll no encontrado")

        row = result[0]

        return PayrollRecord(
            id=row["id"],
            employee_id=row["employee_id"],
            year=row["year"],
            month=row["month"],
            salary_base=row["salary_base"],
            hours_worked=row["hours_worked"],
            overtime_hours=row["overtime_hours"],
            overtime_amount=row["overtime_amount"],
            bonuses=row["bonuses"],
            iva_amount=row["iva_amount"],
            irpf_amount=row["irpf_amount"],
            other_deductions=row["other_deductions"],
            total_deductions=row["total_deductions"],
            gross_pay=row["gross_pay"],
            net_pay=row["net_pay"],
            status=row["status"],
            approved_at=row["approved_at"].isoformat() if row["approved_at"] else None,
            approved_by=row["approved_by"],
            notes=row["notes"],
            created_at=row["created_at"].isoformat()
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error getting payroll: {e}")
        raise HTTPException(status_code=500, detail="Error retrieving payroll")


# ══════════════════════════════════════════════════════════════════════════
# 23. GET /rrhh/payroll/employee/{emp_id}/history
# ══════════════════════════════════════════════════════════════════════════

@router.get("/employee/{emp_id}/history", response_model=PayrollHistoryResponse)
@catch_api_errors
def get_payroll_history(
    emp_id: str,
    year_from: Optional[int] = Query(None),
    month_from: Optional[int] = Query(None),
    year_to: Optional[int] = Query(None),
    month_to: Optional[int] = Query(None),
    skip: int = Query(0, ge=0),
    limit: int = Query(120, ge=1, le=120),
    current_user: dict = Depends(require_security_level(2)),
    db: Database = Depends(get_db)
):
    """
    Get payroll history for employee (up to 10 years / 120 months).
    Manager+ can view employees, employees can view their own.
    """
    try:
        company_id = current_user.get("company_id")
        security_level = current_user.get("security_level", 0)

        # Check access: employee can only view their own
        if security_level < 2 and emp_id != current_user.get("staff_id"):
            raise HTTPException(status_code=403, detail="No tiene acceso a los registros de este empleado")

        # Validate employee exists
        exists = db.execute_scalar(
            "SELECT 1 FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (emp_id, company_id)
        )
        if not exists:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        where_parts = ["company_id = ?", "employee_id = ?"]
        params = [company_id, emp_id]

        if year_from and month_from:
            where_parts.append("(year > ? OR (year = ? AND month >= ?))")
            params.extend([year_from, year_from, month_from])

        if year_to and month_to:
            where_parts.append("(year < ? OR (year = ? AND month <= ?))")
            params.extend([year_to, year_to, month_to])

        where_sql = " AND ".join(where_parts)

        # Count
        total = db.execute_scalar(
            f"SELECT COUNT(*) FROM rrhh.payroll WHERE {where_sql}",
            params
        ) or 0

        # Get records
        query = f"""
        SELECT id, employee_id, year, month,
               salary_base, hours_worked, overtime_hours, overtime_amount,
               bonuses, iva_amount, irpf_amount, other_deductions,
               total_deductions, gross_pay, net_pay,
               status, approved_at, approved_by, notes, created_at
        FROM rrhh.payroll
        WHERE {where_sql}
        ORDER BY year DESC, month DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
        """

        params.extend([skip, limit])
        records_data = db.execute_query(query, params)

        records = []
        for row in records_data:
            records.append(PayrollRecord(
                id=row["id"],
                employee_id=row["employee_id"],
                year=row["year"],
                month=row["month"],
                salary_base=row["salary_base"],
                hours_worked=row["hours_worked"],
                overtime_hours=row["overtime_hours"],
                overtime_amount=row["overtime_amount"],
                bonuses=row["bonuses"],
                iva_amount=row["iva_amount"],
                irpf_amount=row["irpf_amount"],
                other_deductions=row["other_deductions"],
                total_deductions=row["total_deductions"],
                gross_pay=row["gross_pay"],
                net_pay=row["net_pay"],
                status=row["status"],
                approved_at=row["approved_at"].isoformat() if row["approved_at"] else None,
                approved_by=row["approved_by"],
                notes=row["notes"],
                created_at=row["created_at"].isoformat()
            ))

        return PayrollHistoryResponse(
            employee_id=emp_id,
            records=records,
            total_records=total,
            date_range_start=f"{year_from}-{month_from:02d}" if year_from and month_from else None,
            date_range_end=f"{year_to}-{month_to:02d}" if year_to and month_to else None
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error getting payroll history: {e}")
        raise HTTPException(status_code=500, detail="Error retrieving history")


# ══════════════════════════════════════════════════════════════════════════
# 24. PUT /rrhh/payroll/{id}/approve - Approve payroll (accounting only)
# ══════════════════════════════════════════════════════════════════════════

@router.put("/{id}/approve", response_model=dict)
@catch_api_errors
def approve_payroll(
    id: str,
    data: PayrollApprovalRequest,
    current_user: dict = Depends(require_security_level(5)),
    db: Database = Depends(get_db)
):
    """
    Approve or reject payroll (accounting director only).
    Requires security_level 5.
    """
    try:
        company_id = current_user.get("company_id")

        # Get payroll
        payroll = db.execute_query(
            "SELECT id, status FROM rrhh.payroll WHERE id = ? AND company_id = ?",
            (id, company_id)
        )
        if not payroll:
            raise HTTPException(status_code=404, detail="Payroll no encontrado")

        if payroll[0]["status"] != "pending":
            raise HTTPException(status_code=409, detail="Solo payrolls pendientes pueden ser aprobados")

        query = """
        UPDATE rrhh.payroll
        SET status = ?,
            approved_at = GETDATE(),
            approved_by = ?,
            modified_by = ?,
            modified_at = GETDATE()
        WHERE id = ?
        """

        db.execute_update(
            query,
            (data.status, current_user.get("staff_id"), current_user.get("staff_id"), id)
        )

        # Audit
        db.execute_update(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "PAYROLL_APPROVE", "payroll", id,
             f"Payroll {data.status}: {data.notes}")
        )

        return {
            "status": "updated",
            "payroll_id": id,
            "approval_status": data.status
        }

    except HTTPException:
        raise
    except Exception as e:
        logger.exception("rrhh_payroll: error approving payroll")
        raise HTTPException(status_code=500, detail="Internal error")


# ══════════════════════════════════════════════════════════════════════════
# 25. POST /rrhh/payroll/export - Export payroll as CSV/PDF
# ══════════════════════════════════════════════════════════════════════════

@router.post("/export", response_model=dict)
@catch_api_errors
def export_payroll(
    data: PayrollExportRequest,
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db)
):
    """
    Export payroll records to CSV or PDF.
    Returns download link or file content.
    """
    try:
        company_id = current_user.get("company_id")

        # Get payroll records
        query = """
        SELECT
            p.id, p.employee_id, e.numero_empleado, e.nombre, e.apellido1,
            p.year, p.month, p.salary_base, p.hours_worked,
            p.overtime_hours, p.overtime_amount, p.bonuses,
            p.iva_amount, p.irpf_amount, p.other_deductions,
            p.total_deductions, p.gross_pay, p.net_pay, p.status
        FROM rrhh.payroll p
        JOIN rrhh.empleados e ON e.id = p.employee_id
        WHERE p.company_id = ? AND p.year = ? AND p.month = ?
        ORDER BY e.nombre, e.apellido1
        """

        records = db.execute_query(query, (company_id, data.year, data.month))
        if not records:
            raise HTTPException(status_code=404, detail="No payroll records found for this period")

        if data.format == "csv":
            csv_content = _generate_payroll_csv(records, data.include_details)
        else:
            csv_content = _generate_payroll_pdf(records, data.year, data.month, data.include_details)

        # Audit
        db.execute_update(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "PAYROLL_EXPORT", "payroll", "batch",
             f"Exported payroll {data.year}-{data.month:02d} as {data.format.upper()}")
        )

        return {
            "status": "exported",
            "format": data.format,
            "year": data.year,
            "month": data.month,
            "record_count": len(records),
            "file_size": len(csv_content)
        }

    except HTTPException:
        raise
    except Exception as e:
        logger.exception("rrhh_payroll: error exporting payroll")
        raise HTTPException(status_code=500, detail="Internal error")


# ══════════════════════════════════════════════════════════════════════════
# UTILITY FUNCTIONS
# ══════════════════════════════════════════════════════════════════════════

@catch_api_errors
def _generate_payroll_csv(records: list, include_details: bool) -> str:
    """Generate CSV content from payroll records"""
    lines = []

    if include_details:
        header = "Numero,Empleado,Salario Base,Horas,OT Horas,OT Monto,Bonos,IVA,IRPF,Otros,Total Deducido,Bruto,Neto,Estado"
    else:
        header = "Numero,Empleado,Bruto,Neto,Estado"

    lines.append(header)

    for row in records:
        if include_details:
            line = f"{row['numero_empleado']},\"{row['nombre']} {row['apellido1']}\",{row['salary_base']:.2f},{row['hours_worked']:.2f},{row['overtime_hours']:.2f},{row['overtime_amount']:.2f},{row['bonuses']:.2f},{row['iva_amount']:.2f},{row['irpf_amount']:.2f},{row['other_deductions']:.2f},{row['total_deductions']:.2f},{row['gross_pay']:.2f},{row['net_pay']:.2f},{row['status']}"
        else:
            line = f"{row['numero_empleado']},\"{row['nombre']} {row['apellido1']}\",{row['gross_pay']:.2f},{row['net_pay']:.2f},{row['status']}"
        lines.append(line)

    return "\n".join(lines)


@catch_api_errors
def _generate_payroll_pdf(records: list, year: int, month: int, include_details: bool) -> str:
    """Generate PDF content (simplified - returns placeholder)"""
    # In production: use reportlab or similar
    return f"PDF Report - Payroll {year}-{month:02d} ({len(records)} records)"
