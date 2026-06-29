"""
RRHH CHR (Time Tracking) Endpoints (6 endpoints)
CHR = "Control Horario de Registro" - Clock in/out system
Endpoints para:
- Check-in/Check-out (validates employee, company, location)
- Time tracking records retrieval
- Monthly CHR summaries (hours, punctuality)
- Manager corrections
"""

import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime, date, timedelta

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/rrhh/chr", tags=["RRHH - CHR"])


# ══════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ══════════════════════════════════════════════════════════════════════════

class CheckInRequest(BaseModel):
    """Clock in request"""
    employee_id: str
    location_id: Optional[str] = None
    device_id: Optional[str] = None  # Biometric reader ID
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    notes: Optional[str] = None


class CheckOutRequest(BaseModel):
    """Clock out request"""
    check_in_id: str
    location_id: Optional[str] = None
    device_id: Optional[str] = None
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    notes: Optional[str] = None


class CHRRecord(BaseModel):
    """Single CHR record"""
    id: str
    employee_id: str
    check_in_time: str
    check_out_time: Optional[str]
    duration_minutes: Optional[int]
    location_id: Optional[str]
    status: str  # "checked_in", "checked_out", "corrected"
    is_corrected: bool
    notes: Optional[str]


class CHRTodayResponse(BaseModel):
    """Today's CHR records"""
    records: List[CHRRecord]
    total_duration_minutes: int
    pending_checkout: bool


class CHRRangeResponse(BaseModel):
    """CHR records for date range"""
    records: List[CHRRecord]
    total_records: int
    date_range_start: str
    date_range_end: str


class CHRCorrection(BaseModel):
    """Correct time entry (manager only)"""
    field: str = Field(..., regex="^(check_in_time|check_out_time)$")
    new_value: str  # ISO datetime or "HH:MM"
    reason: str


class MonthlySummary(BaseModel):
    """Monthly CHR summary"""
    employee_id: str
    year: int
    month: int
    total_hours: float
    work_days: int
    days_worked: int
    days_absent: int
    late_arrivals: int  # Check-in after 08:00
    early_departures: int  # Check-out before 17:00
    overtime_hours: float
    average_daily_hours: float
    compliance_percentage: float


# ══════════════════════════════════════════════════════════════════════════
# 15. POST /rrhh/chr/checkin - Clock in
# ══════════════════════════════════════════════════════════════════════════

@router.post("/checkin", status_code=201, response_model=dict)
@catch_api_errors
def check_in(
    data: CheckInRequest,
    current_user: dict = Depends(require_security_level(1)),
    db: Database = Depends(get_db)
):
    """
    Clock in (check-in).
    Validates:
    - Employee exists and is active
    - Employee belongs to user's company
    - No duplicate check-in (already checked in today)

    Returns check_in record with ID.
    """
    try:
        company_id = current_user.get("company_id")

        # Validate employee exists and is active
        employee = db.execute_query(
            "SELECT id, numero_empleado FROM rrhh.empleados "
            "WHERE id = ? AND company_id = ? AND activo = 1",
            (data.employee_id, company_id)
        )
        if not employee:
            raise HTTPException(status_code=404, detail="Empleado no encontrado o inactivo")

        # Check for duplicate check-in today
        today_start = datetime.now().date()
        existing = db.execute_query(
            "SELECT id FROM rrhh.chr_records WHERE employee_id = ? "
            "AND CAST(check_in_time AS DATE) = ? AND check_out_time IS NULL",
            (data.employee_id, today_start)
        )
        if existing:
            raise HTTPException(status_code=409, detail="Ya existe un check-in activo")

        # Insert check-in record
        check_in_id = db.execute_scalar(
            "SELECT CONVERT(VARCHAR(36), NEWID())"
        )

        query = """
        INSERT INTO rrhh.chr_records (
            id, employee_id, company_id, check_in_time, location_id, device_id,
            latitude, longitude, notes, created_by, created_at
        ) VALUES (?, ?, ?, GETDATE(), ?, ?, ?, ?, ?, ?, GETDATE())
        """

        db.execute_update(
            query,
            (
                check_in_id, data.employee_id, company_id,
                data.location_id, data.device_id,
                data.latitude, data.longitude, data.notes,
                current_user.get("staff_id")
            )
        )

        # Audit
        db.execute_update(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "CHR_CHECKIN", "empleado", data.employee_id,
             f"Checked in at {datetime.now().isoformat()}")
        )

        return {
            "status": "checked_in",
            "check_in_id": check_in_id,
            "check_in_time": datetime.now().isoformat(),
            "employee_id": data.employee_id
        }

    except HTTPException:
        raise
    except Exception as e:
        logger.exception("rrhh_chr: error checking in")
        raise HTTPException(status_code=500, detail="Internal error")


# ══════════════════════════════════════════════════════════════════════════
# 16. POST /rrhh/chr/checkout - Clock out
# ══════════════════════════════════════════════════════════════════════════

@router.post("/checkout", status_code=200, response_model=dict)
@catch_api_errors
def check_out(
    data: CheckOutRequest,
    current_user: dict = Depends(require_security_level(1)),
    db: Database = Depends(get_db)
):
    """
    Clock out (check-out).
    Validates check-in record exists and calculates duration.
    """
    try:
        company_id = current_user.get("company_id")

        # Get check-in record
        check_in = db.execute_query(
            "SELECT id, employee_id, check_in_time FROM rrhh.chr_records "
            "WHERE id = ? AND company_id = ? AND check_out_time IS NULL",
            (data.check_in_id, company_id)
        )
        if not check_in:
            raise HTTPException(status_code=404, detail="Check-in no encontrado o ya completado")

        record = check_in[0]

        # Calculate duration
        now = datetime.now()
        check_in_time = record["check_in_time"]
        duration_minutes = int((now - check_in_time).total_seconds() / 60)

        # Update check-out
        query = """
        UPDATE rrhh.chr_records
        SET check_out_time = GETDATE(),
            duration_minutes = ?,
            location_id = ?,
            device_id = ?,
            latitude = ?,
            longitude = ?,
            notes = ?,
            modified_by = ?,
            modified_at = GETDATE()
        WHERE id = ?
        """

        db.execute_update(
            query,
            (
                duration_minutes,
                data.location_id, data.device_id,
                data.latitude, data.longitude, data.notes,
                current_user.get("staff_id"),
                data.check_in_id
            )
        )

        # Audit
        db.execute_update(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "CHR_CHECKOUT", "empleado", record["employee_id"],
             f"Checked out after {duration_minutes} minutes")
        )

        return {
            "status": "checked_out",
            "check_in_id": data.check_in_id,
            "check_out_time": now.isoformat(),
            "duration_minutes": duration_minutes
        }

    except HTTPException:
        raise
    except Exception as e:
        logger.exception("rrhh_chr: error checking out")
        raise HTTPException(status_code=500, detail="Internal error")


# ══════════════════════════════════════════════════════════════════════════
# 17. GET /rrhh/chr/today - Get today's CHR records
# ══════════════════════════════════════════════════════════════════════════

@router.get("/today", response_model=CHRTodayResponse)
@catch_api_errors
def get_today_chr(
    employee_id: Optional[str] = Query(None),
    current_user: dict = Depends(require_security_level(1)),
    db: Database = Depends(get_db)
):
    """
    Get CHR records for today.
    If employee_id not provided, returns current user's records.
    """
    try:
        company_id = current_user.get("company_id")

        # Use provided employee_id or fallback to current user
        if employee_id is None:
            employee_id = current_user.get("staff_id")

        today = datetime.now().date()

        query = """
        SELECT id, employee_id, check_in_time, check_out_time, duration_minutes,
               location_id, status, is_corrected, notes
        FROM rrhh.chr_records
        WHERE employee_id = ? AND company_id = ?
        AND CAST(check_in_time AS DATE) = ?
        ORDER BY check_in_time DESC
        """

        records = db.execute_query(query, (employee_id, company_id, today))

        result = []
        total_duration = 0
        pending_checkout = False

        for row in records:
            result.append(CHRRecord(
                id=row["id"],
                employee_id=row["employee_id"],
                check_in_time=row["check_in_time"].isoformat(),
                check_out_time=row["check_out_time"].isoformat() if row["check_out_time"] else None,
                duration_minutes=row["duration_minutes"],
                location_id=row["location_id"],
                status=row["status"],
                is_corrected=bool(row["is_corrected"]),
                notes=row["notes"]
            ))

            if row["check_out_time"]:
                total_duration += row["duration_minutes"] or 0
            else:
                pending_checkout = True

        return CHRTodayResponse(
            records=result,
            total_duration_minutes=total_duration,
            pending_checkout=pending_checkout
        )

    except Exception as e:
        logger.error(f"Error getting today's CHR: {e}")
        raise HTTPException(status_code=500, detail="Error retrieving today's records")


# ══════════════════════════════════════════════════════════════════════════
# 18. GET /rrhh/chr/range - Get CHR records for date range
# ══════════════════════════════════════════════════════════════════════════

@router.get("/range", response_model=CHRRangeResponse)
@catch_api_errors
def get_chr_range(
    employee_id: str = Query(...),
    date_from: str = Query(..., description="YYYY-MM-DD"),
    date_to: str = Query(..., description="YYYY-MM-DD"),
    skip: int = Query(0, ge=0),
    limit: int = Query(500, ge=1, le=2000),
    current_user: dict = Depends(require_security_level(2)),
    db: Database = Depends(get_db)
):
    """
    Get CHR records for date range.
    Requires security_level 2+ (can view other employees' records).
    """
    try:
        company_id = current_user.get("company_id")

        # Validate employee belongs to company
        exists = db.execute_scalar(
            "SELECT 1 FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (employee_id, company_id)
        )
        if not exists:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        # Count total
        count = db.execute_scalar(
            "SELECT COUNT(*) FROM rrhh.chr_records "
            "WHERE employee_id = ? AND company_id = ? "
            "AND CAST(check_in_time AS DATE) >= ? AND CAST(check_in_time AS DATE) <= ?",
            (employee_id, company_id, date_from, date_to)
        ) or 0

        # Get records
        query = """
        SELECT id, employee_id, check_in_time, check_out_time, duration_minutes,
               location_id, status, is_corrected, notes
        FROM rrhh.chr_records
        WHERE employee_id = ? AND company_id = ?
        AND CAST(check_in_time AS DATE) >= ? AND CAST(check_in_time AS DATE) <= ?
        ORDER BY check_in_time DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
        """

        records = db.execute_query(
            query,
            (employee_id, company_id, date_from, date_to, skip, limit)
        )

        result = []
        for row in records:
            result.append(CHRRecord(
                id=row["id"],
                employee_id=row["employee_id"],
                check_in_time=row["check_in_time"].isoformat(),
                check_out_time=row["check_out_time"].isoformat() if row["check_out_time"] else None,
                duration_minutes=row["duration_minutes"],
                location_id=row["location_id"],
                status=row["status"],
                is_corrected=bool(row["is_corrected"]),
                notes=row["notes"]
            ))

        return CHRRangeResponse(
            records=result,
            total_records=count,
            date_range_start=date_from,
            date_range_end=date_to
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error getting CHR range: {e}")
        raise HTTPException(status_code=500, detail="Error retrieving records")


# ══════════════════════════════════════════════════════════════════════════
# 19. PUT /rrhh/chr/{id}/correct - Correct time entry (manager only)
# ══════════════════════════════════════════════════════════════════════════

@router.put("/{id}/correct", response_model=dict)
@catch_api_errors
def correct_chr_entry(
    id: str,
    data: CHRCorrection,
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db)
):
    """
    Correct time entry (manager+ only).
    Updates check_in_time or check_out_time and marks as corrected.
    """
    try:
        company_id = current_user.get("company_id")

        # Get record
        record = db.execute_query(
            "SELECT id, employee_id FROM rrhh.chr_records WHERE id = ? AND company_id = ?",
            (id, company_id)
        )
        if not record:
            raise HTTPException(status_code=404, detail="Registro CHR no encontrado")

        if data.field == "check_in_time":
            update_col = "check_in_time"
        elif data.field == "check_out_time":
            update_col = "check_out_time"
        else:
            raise HTTPException(status_code=400, detail="Campo inválido")

        query = f"""
        UPDATE rrhh.chr_records
        SET {update_col} = CAST(? AS DATETIME),
            is_corrected = 1,
            correction_reason = ?,
            corrected_by = ?,
            corrected_at = GETDATE()
        WHERE id = ?
        """

        db.execute_update(
            query,
            (data.new_value, data.reason, current_user.get("staff_id"), id)
        )

        # Audit
        db.execute_update(
            "INSERT INTO security.audit_trail (user_id, company_id, action, resource, resource_id, details, timestamp) "
            "VALUES (?, ?, ?, ?, ?, ?, GETDATE())",
            (current_user.get("staff_id"), company_id, "CHR_CORRECT", "chr_record", id,
             f"Corrected {data.field}: {data.reason}")
        )

        return {
            "status": "corrected",
            "field": data.field,
            "new_value": data.new_value
        }

    except HTTPException:
        raise
    except Exception as e:
        logger.exception("rrhh_chr: error correcting CHR entry")
        raise HTTPException(status_code=500, detail="Internal error")


# ══════════════════════════════════════════════════════════════════════════
# 20. GET /rrhh/chr/employee/{emp_id}/monthly - Monthly CHR summary
# ══════════════════════════════════════════════════════════════════════════

@router.get("/employee/{emp_id}/monthly", response_model=MonthlySummary)
@catch_api_errors
def get_monthly_chr_summary(
    emp_id: str,
    year: int = Query(...),
    month: int = Query(..., ge=1, le=12),
    current_user: dict = Depends(require_security_level(2)),
    db: Database = Depends(get_db)
):
    """
    Get monthly CHR summary:
    - Total hours worked
    - Work days (expected vs actual)
    - Late arrivals (check-in > 08:00)
    - Early departures (check-out < 17:00)
    - Overtime
    - Compliance %
    """
    try:
        company_id = current_user.get("company_id")

        # Validate employee
        exists = db.execute_scalar(
            "SELECT 1 FROM rrhh.empleados WHERE id = ? AND company_id = ?",
            (emp_id, company_id)
        )
        if not exists:
            raise HTTPException(status_code=404, detail="Empleado no encontrado")

        # Build date range
        date_from = f"{year}-{month:02d}-01"
        if month == 12:
            date_to = f"{year+1}-01-01"
        else:
            date_to = f"{year}-{month+1:02d}-01"

        # Query CHR records for month
        query = """
        SELECT
            COUNT(*) as total_records,
            SUM(duration_minutes) as total_minutes,
            COUNT(DISTINCT CAST(check_in_time AS DATE)) as days_worked,
            SUM(CASE WHEN CAST(check_in_time AS TIME) > '08:00' THEN 1 ELSE 0 END) as late_count,
            SUM(CASE WHEN CAST(check_out_time AS TIME) < '17:00' AND check_out_time IS NOT NULL THEN 1 ELSE 0 END) as early_count,
            SUM(CASE WHEN duration_minutes > 480 THEN duration_minutes - 480 ELSE 0 END) as overtime_minutes
        FROM rrhh.chr_records
        WHERE employee_id = ? AND company_id = ?
        AND CAST(check_in_time AS DATE) >= ? AND CAST(check_in_time AS DATE) < ?
        """

        result = db.execute_query(query, (emp_id, company_id, date_from, date_to))[0]

        total_minutes = result["total_minutes"] or 0
        total_hours = total_minutes / 60
        days_worked = result["days_worked"] or 0
        work_days = 22  # Standard work days per month (approx)
        days_absent = work_days - days_worked
        late_arrivals = result["late_count"] or 0
        early_departures = result["early_count"] or 0
        overtime_minutes = result["overtime_minutes"] or 0
        overtime_hours = overtime_minutes / 60

        # Calculate compliance (days present / expected work days)
        compliance_pct = (days_worked / work_days * 100) if work_days > 0 else 0

        return MonthlySummary(
            employee_id=emp_id,
            year=year,
            month=month,
            total_hours=round(total_hours, 2),
            work_days=work_days,
            days_worked=days_worked,
            days_absent=days_absent,
            late_arrivals=late_arrivals,
            early_departures=early_departures,
            overtime_hours=round(overtime_hours, 2),
            average_daily_hours=round(total_hours / days_worked, 2) if days_worked > 0 else 0,
            compliance_percentage=round(compliance_pct, 1)
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error getting monthly CHR: {e}")
        raise HTTPException(status_code=500, detail="Error calculating summary")
