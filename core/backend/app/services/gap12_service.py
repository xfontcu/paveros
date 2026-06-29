"""
GAP 12 Service Layer - Predictive Maintenance
Wraps SSMS stored procedures for failure forecasting, MTBF calculation, maintenance scheduling
"""

import logging
from typing import Optional, List, Dict, Any
from datetime import datetime, date
from uuid import UUID
from fastapi import HTTPException, status

from app.database import db

logger = logging.getLogger(__name__)


class Gap12Service:
    """Service class for GAP 12 predictive maintenance operations"""

    @staticmethod
    async def record_equipment_failure(
        company_id: UUID,
        machine_id: str,
        failure_date: datetime,
        failure_type: str,
        root_cause_description: Optional[str] = None,
        repair_start_datetime: Optional[datetime] = None,
        repair_end_datetime: Optional[datetime] = None,
        cost_of_repair: float = 0,
        severity_level: int = 1
    ) -> Dict[str, Any]:
        """Record an equipment failure"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    failure_id = 0
                    await cursor.execute("""
                        DECLARE @failure_id INT

                        EXEC maintenance.sp_record_equipment_failure
                            @company_id = ?,
                            @machine_id = ?,
                            @failure_date = ?,
                            @failure_type = ?,
                            @root_cause_description = ?,
                            @repair_start_datetime = ?,
                            @repair_end_datetime = ?,
                            @cost_of_repair = ?,
                            @severity_level = ?,
                            @failure_id = @failure_id OUTPUT

                        SELECT @failure_id
                    """, (
                        str(company_id),
                        machine_id,
                        failure_date,
                        failure_type,
                        root_cause_description,
                        repair_start_datetime,
                        repair_end_datetime,
                        cost_of_repair,
                        severity_level
                    ))

                    row = await cursor.fetchone()
                    if row and row[0]:
                        downtime = 0
                        if repair_start_datetime and repair_end_datetime:
                            downtime = (repair_end_datetime - repair_start_datetime).total_seconds() // 60

                        return {
                            "failure_id": row[0],
                            "machine_id": machine_id,
                            "failure_date": failure_date,
                            "failure_type": failure_type,
                            "severity_level": severity_level,
                            "downtime_minutes": int(downtime),
                            "cost_of_repair": cost_of_repair,
                            "created_date": datetime.utcnow()
                        }
        except Exception as e:
            logger.error(f"Error in record_equipment_failure: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def calculate_mtbf(
        company_id: UUID,
        machine_id: str,
        failure_type: str
    ) -> Dict[str, Any]:
        """Calculate MTBF using Weibull distribution"""
        # Validar machine_id como UUID ANTES del try (un 400 limpio no debe quedar atrapado por el except→500)
        try:
            UUID(str(machine_id))
        except (ValueError, AttributeError, TypeError):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail={"error": "machine_id no es un UUID válido"}
            )
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    mtbf_id = 0
                    await cursor.execute("""
                        DECLARE @mtbf_id INT

                        EXEC maintenance.sp_calculate_weibull_mtbf
                            @company_id = ?,
                            @machine_id = ?,
                            @failure_type = ?,
                            @mtbf_id = @mtbf_id OUTPUT

                        SELECT @mtbf_id
                    """, (
                        str(company_id),
                        machine_id,
                        failure_type
                    ))

                    row = await cursor.fetchone()
                    if row and row[0]:
                        # Fetch updated MTBF record
                        await cursor.execute("""
                            SELECT mtbf_id, machine_id, failure_type, total_failures,
                                   total_operating_hours, mtbf_hours, weibull_shape,
                                   weibull_scale, failure_rate, next_expected_failure,
                                   confidence_level, last_recalculation, data_status
                            FROM maintenance.equipment_mtbf
                            WHERE mtbf_id = ? AND company_id = ?
                        """, (row[0], str(company_id)))

                        mtbf_row = await cursor.fetchone()
                        if mtbf_row:
                            # NULL-safe: en INSUFFICIENT_DATA/UNSTABLE_FIT las métricas son NULL (honesto, #7)
                            def _f(v):
                                return float(v) if v is not None else None
                            return {
                                "mtbf_id": mtbf_row[0],
                                "machine_id": mtbf_row[1],
                                "failure_type": mtbf_row[2],
                                "total_failures": mtbf_row[3],
                                "total_operating_hours": _f(mtbf_row[4]),
                                "mtbf_hours": _f(mtbf_row[5]),
                                "weibull_shape": _f(mtbf_row[6]),
                                "weibull_scale": _f(mtbf_row[7]),
                                "failure_rate": _f(mtbf_row[8]),
                                "next_expected_failure": mtbf_row[9],
                                "confidence_level": _f(mtbf_row[10]),
                                "last_recalculation": mtbf_row[11],
                                "data_status": mtbf_row[12]
                            }
        except Exception as e:
            logger.error(f"Error in calculate_mtbf: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_failure_forecasts(
        company_id: UUID,
        limit: int = 50
    ) -> Dict[str, Any]:
        """Get failure forecasts for all machines"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    await cursor.execute("""
                        SELECT TOP (?)
                            mtbf_id, machine_id, failure_type, total_failures,
                            mtbf_hours, weibull_shape, weibull_scale,
                            next_expected_failure, confidence_level,
                            DATEDIFF(HOUR, GETUTCDATE(), next_expected_failure) AS hours_until_failure,
                            CASE
                                WHEN next_expected_failure <= DATEADD(DAY, 7, GETUTCDATE()) THEN 'CRITICAL'
                                WHEN next_expected_failure <= DATEADD(DAY, 14, GETUTCDATE()) THEN 'HIGH'
                                WHEN next_expected_failure <= DATEADD(DAY, 30, GETUTCDATE()) THEN 'MEDIUM'
                                ELSE 'LOW'
                            END AS risk_level
                        FROM maintenance.v_failure_forecast
                        ORDER BY hours_until_failure ASC
                    """, (limit,))

                    rows = await cursor.fetchall()
                    forecasts = []

                    for row in rows:
                        forecasts.append({
                            "mtbf_id": row[0],
                            "machine_id": row[1],
                            "failure_type": row[2],
                            "total_failures": row[3],
                            "mtbf_hours": float(row[4]),
                            "weibull_shape": float(row[5]),
                            "weibull_scale": float(row[6]),
                            "next_expected_failure": row[7],
                            "hours_until_failure": row[9],
                            "confidence_level": float(row[8]),
                            "risk_level": row[10]
                        })

                    return {
                        "total_forecasts": len(forecasts),
                        "forecasts": forecasts
                    }
        except Exception as e:
            logger.error(f"Error in get_failure_forecasts: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def schedule_maintenance(
        company_id: UUID,
        machine_id: str,
        maintenance_type: str,
        scheduled_date: datetime,
        scheduled_duration_minutes: int = 120,
        priority_level: int = 3,
        assigned_technician_id: Optional[str] = None
    ) -> Dict[str, Any]:
        """Schedule preventive maintenance"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    schedule_id = 0
                    await cursor.execute("""
                        DECLARE @schedule_id INT

                        EXEC maintenance.sp_schedule_maintenance
                            @company_id = ?,
                            @machine_id = ?,
                            @maintenance_type = ?,
                            @scheduled_date = ?,
                            @scheduled_duration_minutes = ?,
                            @priority_level = ?,
                            @assigned_technician_id = ?,
                            @schedule_id = @schedule_id OUTPUT

                        SELECT @schedule_id
                    """, (
                        str(company_id),
                        machine_id,
                        maintenance_type,
                        scheduled_date,
                        scheduled_duration_minutes,
                        priority_level,
                        assigned_technician_id
                    ))

                    row = await cursor.fetchone()
                    if row and row[0]:
                        return {
                            "schedule_id": row[0],
                            "machine_id": machine_id,
                            "maintenance_type": maintenance_type,
                            "scheduled_date": scheduled_date,
                            "scheduled_duration_minutes": scheduled_duration_minutes,
                            "priority_level": priority_level,
                            "assigned_technician_id": assigned_technician_id,
                            "status": "SCHEDULED",
                            "created_date": datetime.utcnow()
                        }
        except Exception as e:
            logger.error(f"Error in schedule_maintenance: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_equipment_health_scores(
        company_id: UUID,
        limit: int = 50
    ) -> Dict[str, Any]:
        """Get equipment health scores"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    await cursor.execute("""
                        SELECT TOP (?)
                            machine_id, failure_count_30d, avg_downtime,
                            maintenance_cost_30d, avg_mtbf, health_score
                        FROM maintenance.v_equipment_health_score
                        ORDER BY health_score ASC
                    """, (limit,))

                    rows = await cursor.fetchall()
                    machines = []

                    for row in rows:
                        machines.append({
                            "machine_id": row[0],
                            "failure_count_30d": row[1],
                            "avg_downtime": float(row[2]) if row[2] else 0,
                            "maintenance_cost_30d": float(row[3]) if row[3] else 0,
                            "avg_mtbf": float(row[4]) if row[4] else 0,
                            "health_score": float(row[5]) if row[5] else 0
                        })

                    return {
                        "total_machines": len(machines),
                        "machines": machines
                    }
        except Exception as e:
            logger.error(f"Error in get_equipment_health_scores: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )
