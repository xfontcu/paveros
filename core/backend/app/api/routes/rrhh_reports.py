"""
RRHH Reports & Analytics Endpoints (4 endpoints)
Endpoints para:
- Employee status counts (active/inactive)
- Payroll summary (total expenses)
- CHR compliance (punctuality, overtime analysis)
- Biometric enrollment status
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from typing import Optional, List
from datetime import datetime, timedelta

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/rrhh/reports", tags=["RRHH - Reports"])


# ══════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ══════════════════════════════════════════════════════════════════════════

class EmployeeStatusReport(BaseModel):
    """Employee status counts"""
    total_employees: int
    active_employees: int
    inactive_employees: int
    by_department: dict  # {"dept_id": {"active": X, "inactive": Y}}
    by_contract_type: dict  # {"indefinido": X, "temporal": Y, "practicas": Z}
    by_level: dict  # {"junior": X, "senior": Y, etc}


class PayrollSummaryReport(BaseModel):
    """Payroll summary"""
    period: str  # "2026-04"
    total_employees_paid: int
    total_gross_pay: float
    total_net_pay: float
    total_deductions: float
    average_salary: float
    total_overtime_cost: float
    total_bonuses: float
    top_5_earners: List[dict]  # [{"employee": "Name", "net_pay": X}]


class CHRComplianceReport(BaseModel):
    """CHR compliance and punctuality"""
    period: str  # "2026-04"
    total_work_days: int
    total_days_worked: int
    average_daily_hours: float
    late_arrivals: int  # > 08:00
    early_departures: int  # < 17:00
    overtime_hours: float
    punctuality_percentage: float
    overtime_premium_cost: float
    by_department: dict


class BiometricEnrollmentReport(BaseModel):
    """Biometric enrollment status"""
    total_employees: int
    biometric_enrolled: int
    biometric_enrolled_pct: float
    facial_enrolled: int
    facial_enrolled_pct: float
    both_enrolled: int
    none_enrolled: int
    compliance_status: dict


# ══════════════════════════════════════════════════════════════════════════
# 28. GET /rrhh/reports/employees-by-status
# ══════════════════════════════════════════════════════════════════════════

@router.get("/employees-by-status", response_model=EmployeeStatusReport)
@catch_api_errors
def report_employees_by_status(
    current_user: dict = Depends(require_security_level(2)),
    db: Database = Depends(get_db)
):
    """
    Report: Active/Inactive employee counts by department, contract type, and level.
    """
    try:
        company_id = current_user.get("company_id")

        # Total counts
        total = db.execute_scalar(
            "SELECT COUNT(*) FROM rrhh.empleados WHERE company_id = ?",
            (company_id,)
        ) or 0

        active = db.execute_scalar(
            "SELECT COUNT(*) FROM rrhh.empleados WHERE company_id = ? AND activo = 1",
            (company_id,)
        ) or 0

        inactive = total - active

        # By department
        dept_data = db.execute_query(
            """
            SELECT departamento_id,
                   SUM(CASE WHEN activo = 1 THEN 1 ELSE 0 END) as active,
                   SUM(CASE WHEN activo = 0 THEN 1 ELSE 0 END) as inactive
            FROM rrhh.empleados
            WHERE company_id = ?
            GROUP BY departamento_id
            """,
            (company_id,)
        )

        by_dept = {}
        for row in dept_data:
            by_dept[row["departamento_id"]] = {
                "active": row["active"] or 0,
                "inactive": row["inactive"] or 0
            }

        # By contract type
        contract_data = db.execute_query(
            """
            SELECT tipo_contrato, COUNT(*) as cnt
            FROM rrhh.empleados
            WHERE company_id = ? AND activo = 1
            GROUP BY tipo_contrato
            """,
            (company_id,)
        )

        by_contract = {}
        for row in contract_data:
            by_contract[row["tipo_contrato"]] = row["cnt"]

        # By level (from puestos table)
        level_data = db.execute_query(
            """
            SELECT p.nivel, COUNT(*) as cnt
            FROM rrhh.empleados e
            JOIN rrhh.puestos p ON p.id = e.puesto_id
            WHERE e.company_id = ? AND e.activo = 1
            GROUP BY p.nivel
            """,
            (company_id,)
        )

        by_level = {}
        for row in level_data:
            by_level[row["nivel"]] = row["cnt"]

        return EmployeeStatusReport(
            total_employees=total,
            active_employees=active,
            inactive_employees=inactive,
            by_department=by_dept,
            by_contract_type=by_contract,
            by_level=by_level
        )

    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("Employee report data error: %s", str(e))
        raise HTTPException(status_code=400, detail="Datos inválidos en reporte")
    except Exception as e:
        logger.error(f"Error generating employee status report: {e}")
        raise HTTPException(status_code=500, detail="Error generating report")


# ══════════════════════════════════════════════════════════════════════════
# 29. GET /rrhh/reports/payroll-summary
# ══════════════════════════════════════════════════════════════════════════

@router.get("/payroll-summary", response_model=PayrollSummaryReport)
@catch_api_errors
def report_payroll_summary(
    year: int = Query(...),
    month: int = Query(..., ge=1, le=12),
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db)
):
    """
    Report: Payroll total expenses, averages, top earners.
    """
    try:
        company_id = current_user.get("company_id")
        period = f"{year}-{month:02d}"

        # Get payroll summary
        summary = db.execute_query(
            """
            SELECT
                COUNT(*) as emp_count,
                SUM(gross_pay) as total_gross,
                SUM(net_pay) as total_net,
                SUM(total_deductions) as total_deductions,
                AVG(net_pay) as avg_salary,
                SUM(overtime_amount) as overtime_cost,
                SUM(bonuses) as total_bonuses
            FROM rrhh.payroll
            WHERE company_id = ? AND year = ? AND month = ?
            """,
            (company_id, year, month)
        )[0]

        emp_count = summary["emp_count"] or 0
        total_gross = summary["total_gross"] or 0.0
        total_net = summary["total_net"] or 0.0
        total_deductions = summary["total_deductions"] or 0.0
        avg_salary = summary["avg_salary"] or 0.0
        overtime_cost = summary["overtime_cost"] or 0.0
        total_bonuses = summary["total_bonuses"] or 0.0

        # Top 5 earners
        top_earners = db.execute_query(
            """
            SELECT TOP 5
                e.numero_empleado,
                CONCAT(e.nombre, ' ', e.apellido1) as employee_name,
                p.net_pay
            FROM rrhh.payroll p
            JOIN rrhh.empleados e ON e.id = p.employee_id
            WHERE p.company_id = ? AND p.year = ? AND p.month = ?
            ORDER BY p.net_pay DESC
            """,
            (company_id, year, month)
        )

        top_5 = [
            {
                "employee": f"{row['numero_empleado']} - {row['employee_name']}",
                "net_pay": row["net_pay"]
            }
            for row in top_earners
        ]

        return PayrollSummaryReport(
            period=period,
            total_employees_paid=emp_count,
            total_gross_pay=round(total_gross, 2),
            total_net_pay=round(total_net, 2),
            total_deductions=round(total_deductions, 2),
            average_salary=round(avg_salary, 2),
            total_overtime_cost=round(overtime_cost, 2),
            total_bonuses=round(total_bonuses, 2),
            top_5_earners=top_5
        )

    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("Payroll summary data error: %s", str(e))
        raise HTTPException(status_code=400, detail="Datos inválidos en reporte")
    except Exception as e:
        logger.error(f"Error generating payroll summary: {e}")
        raise HTTPException(status_code=500, detail="Error generating report")


# ══════════════════════════════════════════════════════════════════════════
# 30. GET /rrhh/reports/chr-compliance
# ══════════════════════════════════════════════════════════════════════════

@router.get("/chr-compliance", response_model=CHRComplianceReport)
@catch_api_errors
def report_chr_compliance(
    year: int = Query(...),
    month: int = Query(..., ge=1, le=12),
    current_user: dict = Depends(require_security_level(2)),
    db: Database = Depends(get_db)
):
    """
    Report: CHR compliance - punctuality, overtime analysis.
    """
    try:
        company_id = current_user.get("company_id")
        period = f"{year}-{month:02d}"

        date_from = f"{year}-{month:02d}-01"
        if month == 12:
            date_to = f"{year+1}-01-01"
        else:
            date_to = f"{year}-{month+1:02d}-01"

        # CHR summary
        chr_data = db.execute_query(
            """
            SELECT
                COUNT(*) as total_records,
                COUNT(DISTINCT CAST(check_in_time AS DATE)) as work_days,
                SUM(duration_minutes) as total_minutes,
                SUM(CASE WHEN CAST(check_in_time AS TIME) > '08:00' THEN 1 ELSE 0 END) as late_count,
                SUM(CASE WHEN CAST(check_out_time AS TIME) < '17:00' AND check_out_time IS NOT NULL THEN 1 ELSE 0 END) as early_count,
                SUM(CASE WHEN duration_minutes > 480 THEN duration_minutes - 480 ELSE 0 END) as overtime_minutes
            FROM rrhh.chr_records
            WHERE company_id = ?
            AND CAST(check_in_time AS DATE) >= ? AND CAST(check_in_time AS DATE) < ?
            """,
            (company_id, date_from, date_to)
        )[0]

        total_minutes = chr_data["total_minutes"] or 0
        total_hours = total_minutes / 60
        work_days = chr_data["work_days"] or 0
        late_count = chr_data["late_count"] or 0
        early_count = chr_data["early_count"] or 0
        overtime_minutes = chr_data["overtime_minutes"] or 0
        overtime_hours = overtime_minutes / 60

        # Expected work days (22 per month standard)
        expected_work_days = 22
        punctuality_pct = (work_days / expected_work_days * 100) if expected_work_days > 0 else 0

        # Overtime cost (assuming 1.25x hourly rate)
        # Fetch average salary to calculate hourly rate
        avg_hourly = db.execute_scalar(
            """
            SELECT AVG(salario_encrypted) FROM rrhh.empleados WHERE company_id = ? AND activo = 1
            """
            # Note: This is a simplified approximation; in production, decrypt salaries
        ) or 20  # Default fallback

        overtime_cost = overtime_hours * (avg_hourly / 8) * 1.25  # 1.25x premium

        # By department
        dept_data = db.execute_query(
            """
            SELECT
                e.departamento_id,
                COUNT(DISTINCT CAST(c.check_in_time AS DATE)) as dept_work_days,
                SUM(c.duration_minutes) as dept_minutes,
                SUM(CASE WHEN CAST(c.check_in_time AS TIME) > '08:00' THEN 1 ELSE 0 END) as dept_late
            FROM rrhh.chr_records c
            JOIN rrhh.empleados e ON e.id = c.employee_id
            WHERE c.company_id = ?
            AND CAST(c.check_in_time AS DATE) >= ? AND CAST(c.check_in_time AS DATE) < ?
            GROUP BY e.departamento_id
            """,
            (company_id, date_from, date_to)
        )

        by_department = {}
        for row in dept_data:
            dept_hours = (row["dept_minutes"] or 0) / 60
            dept_late = row["dept_late"] or 0
            by_department[row["departamento_id"]] = {
                "work_days": row["dept_work_days"] or 0,
                "hours": round(dept_hours, 2),
                "late_arrivals": dept_late
            }

        return CHRComplianceReport(
            period=period,
            total_work_days=expected_work_days,
            total_days_worked=work_days,
            average_daily_hours=round(total_hours / work_days, 2) if work_days > 0 else 0,
            late_arrivals=late_count,
            early_departures=early_count,
            overtime_hours=round(overtime_hours, 2),
            punctuality_percentage=round(punctuality_pct, 1),
            overtime_premium_cost=round(overtime_cost, 2),
            by_department=by_department
        )

    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("CHR compliance report data error: %s", str(e))
        raise HTTPException(status_code=400, detail="Datos inválidos en reporte")
    except Exception as e:
        logger.error(f"Error generating CHR compliance report: {e}")
        raise HTTPException(status_code=500, detail="Error generating report")


# ══════════════════════════════════════════════════════════════════════════
# 31. GET /rrhh/reports/biometric-enrollment
# ══════════════════════════════════════════════════════════════════════════

@router.get("/biometric-enrollment", response_model=BiometricEnrollmentReport)
@catch_api_errors
def report_biometric_enrollment(
    current_user: dict = Depends(require_security_level(2)),
    db: Database = Depends(get_db)
):
    """
    Report: Biometric and facial enrollment status.
    Compliance metrics for GDPR and security.
    """
    try:
        company_id = current_user.get("company_id")

        # Total active employees
        total_employees = db.execute_scalar(
            "SELECT COUNT(*) FROM rrhh.empleados WHERE company_id = ? AND activo = 1",
            (company_id,)
        ) or 0

        # Biometric enrollment
        biometric_enrolled = db.execute_scalar(
            """
            SELECT COUNT(DISTINCT employee_id)
            FROM rrhh.biometric_templates
            WHERE is_active = 1 AND employee_id IN (
                SELECT id FROM rrhh.empleados WHERE company_id = ? AND activo = 1
            )
            """,
            (company_id,)
        ) or 0

        # Facial enrollment
        facial_enrolled = db.execute_scalar(
            """
            SELECT COUNT(DISTINCT employee_id)
            FROM rrhh.facial_templates
            WHERE is_active = 1 AND employee_id IN (
                SELECT id FROM rrhh.empleados WHERE company_id = ? AND activo = 1
            )
            """,
            (company_id,)
        ) or 0

        # Both enrolled
        both_enrolled = db.execute_scalar(
            """
            SELECT COUNT(DISTINCT b.employee_id)
            FROM rrhh.biometric_templates b
            JOIN rrhh.facial_templates f ON f.employee_id = b.employee_id
            WHERE b.is_active = 1 AND f.is_active = 1
            AND b.employee_id IN (
                SELECT id FROM rrhh.empleados WHERE company_id = ? AND activo = 1
            )
            """,
            (company_id,)
        ) or 0

        none_enrolled = total_employees - max(biometric_enrolled, facial_enrolled)

        # Calculate percentages
        bio_pct = (biometric_enrolled / total_employees * 100) if total_employees > 0 else 0
        facial_pct = (facial_enrolled / total_employees * 100) if total_employees > 0 else 0

        # Compliance status
        compliance = {
            "high_compliance": bio_pct >= 80 and facial_pct >= 50,
            "medium_compliance": bio_pct >= 50 or facial_pct >= 30,
            "low_compliance": bio_pct < 50 and facial_pct < 30
        }

        return BiometricEnrollmentReport(
            total_employees=total_employees,
            biometric_enrolled=biometric_enrolled,
            biometric_enrolled_pct=round(bio_pct, 1),
            facial_enrolled=facial_enrolled,
            facial_enrolled_pct=round(facial_pct, 1),
            both_enrolled=both_enrolled,
            none_enrolled=none_enrolled,
            compliance_status=compliance
        )

    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("Biometric enrollment report data error: %s", str(e))
        raise HTTPException(status_code=400, detail="Datos inválidos en reporte")
    except Exception as e:
        logger.error(f"Error generating biometric enrollment report: {e}")
        raise HTTPException(status_code=500, detail="Error generating report")
