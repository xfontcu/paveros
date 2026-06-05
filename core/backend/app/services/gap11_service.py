"""
GAP 11 Service Layer - OEE Analytics
Wraps SSMS stored procedures for OEE calculation, downtime tracking, quality issues
"""

import logging
from typing import Optional, List, Dict, Any
from datetime import date, datetime
from uuid import UUID
from fastapi import HTTPException, status

from app.database import db

logger = logging.getLogger(__name__)


class Gap11Service:
    """Service class for GAP 11 OEE analytics operations"""

    @staticmethod
    async def calculate_oee(
        company_id: UUID,
        machine_id: str,
        metric_date: date,
        period_type: str = "DAILY",
        metric_hour: Optional[int] = None,
        shift_name: Optional[str] = None,
        planned_operating_minutes: int = 0,
        actual_operating_minutes: int = 0,
        planned_output_units: int = 0,
        actual_output_units: int = 0,
        good_output_units: int = 0
    ) -> Dict[str, Any]:
        """Calculate and store OEE metrics"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    metric_id = 0
                    await cursor.execute("""
                        DECLARE @metric_id INT

                        EXEC oee.sp_calculate_oee
                            @company_id = ?,
                            @machine_id = ?,
                            @metric_date = ?,
                            @period_type = ?,
                            @metric_hour = ?,
                            @planned_operating_minutes = ?,
                            @actual_operating_minutes = ?,
                            @planned_output_units = ?,
                            @actual_output_units = ?,
                            @good_output_units = ?,
                            @metric_id = @metric_id OUTPUT

                        SELECT @metric_id
                    """, (
                        str(company_id),
                        machine_id,
                        metric_date,
                        period_type,
                        metric_hour,
                        planned_operating_minutes,
                        actual_operating_minutes,
                        planned_output_units,
                        actual_output_units,
                        good_output_units
                    ))

                    row = await cursor.fetchone()
                    if row and row[0]:
                        # Calculate percentages
                        availability = (actual_operating_minutes / planned_operating_minutes * 100) if planned_operating_minutes > 0 else 0
                        performance = (actual_output_units / planned_output_units * 100) if planned_output_units > 0 else 0
                        quality = (good_output_units / actual_output_units * 100) if actual_output_units > 0 else 0
                        oee = (availability * performance * quality) / 10000

                        return {
                            "metric_id": row[0],
                            "machine_id": machine_id,
                            "metric_date": metric_date,
                            "period_type": period_type,
                            "availability_percent": round(availability, 2),
                            "performance_percent": round(performance, 2),
                            "quality_percent": round(quality, 2),
                            "oee_percent": round(oee, 2)
                        }
        except Exception as e:
            logger.error(f"Error in calculate_oee: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def record_downtime_event(
        company_id: UUID,
        machine_id: str,
        event_start: datetime,
        event_end: Optional[datetime],
        downtime_category: str,
        downtime_reason: Optional[str] = None,
        root_cause_description: Optional[str] = None,
        severity_level: int = 1,
        is_scheduled: bool = False,
        estimated_loss_units: int = 0
    ) -> Dict[str, Any]:
        """Record a downtime event"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    event_id = 0
                    await cursor.execute("""
                        DECLARE @event_id INT

                        EXEC oee.sp_record_downtime_event
                            @company_id = ?,
                            @machine_id = ?,
                            @event_start = ?,
                            @event_end = ?,
                            @downtime_category = ?,
                            @downtime_reason = ?,
                            @root_cause_description = ?,
                            @severity_level = ?,
                            @is_scheduled = ?,
                            @estimated_loss_units = ?,
                            @event_id = @event_id OUTPUT

                        SELECT @event_id
                    """, (
                        str(company_id),
                        machine_id,
                        event_start,
                        event_end,
                        downtime_category,
                        downtime_reason,
                        root_cause_description,
                        severity_level,
                        is_scheduled,
                        estimated_loss_units
                    ))

                    row = await cursor.fetchone()
                    if row and row[0]:
                        duration = (event_end - event_start).total_seconds() // 60 if event_end else 0
                        return {
                            "event_id": row[0],
                            "machine_id": machine_id,
                            "downtime_category": downtime_category,
                            "severity_level": severity_level,
                            "duration_minutes": int(duration),
                            "estimated_loss_units": estimated_loss_units,
                            "is_scheduled": is_scheduled,
                            "created_date": datetime.utcnow()
                        }
        except Exception as e:
            logger.error(f"Error in record_downtime_event: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_downtime_events(
        company_id: UUID,
        machine_id: Optional[str] = None,
        limit: int = 50,
        offset: int = 0
    ) -> Dict[str, Any]:
        """Get downtime events"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    where_clause = "WHERE is_active = 1"
                    params = []

                    if machine_id:
                        where_clause += " AND machine_id = ?"
                        params.append(machine_id)

                    # Get total
                    await cursor.execute(f"SELECT COUNT(*) FROM oee.downtime_events {where_clause}", params)
                    total = (await cursor.fetchone())[0]

                    # Get unresolved
                    await cursor.execute(
                        f"SELECT COUNT(*) FROM oee.downtime_events {where_clause} AND resolved_date IS NULL",
                        params
                    )
                    unresolved = (await cursor.fetchone())[0]

                    # Get events
                    query = f"""
                        SELECT TOP (?) event_id, machine_id, area_name, shift_name,
                               event_start, event_end, duration_minutes, downtime_category,
                               downtime_reason, severity_level, is_scheduled, estimated_loss_units,
                               resolved_date IS NOT NULL, created_date
                        FROM oee.downtime_events
                        {where_clause}
                        ORDER BY event_start DESC
                        OFFSET ? ROWS
                    """
                    params.insert(0, limit)
                    params.append(offset)

                    await cursor.execute(query, params)
                    rows = await cursor.fetchall()

                    events = []
                    for row in rows:
                        events.append({
                            "event_id": row[0],
                            "machine_id": row[1],
                            "area_name": row[2],
                            "shift_name": row[3],
                            "event_start": row[4],
                            "event_end": row[5],
                            "duration_minutes": row[6],
                            "downtime_category": row[7],
                            "downtime_reason": row[8],
                            "severity_level": row[9],
                            "is_scheduled": row[10],
                            "estimated_loss_units": row[11],
                            "resolved": row[12],
                            "created_date": row[13]
                        })

                    return {
                        "total_events": total,
                        "unresolved_count": unresolved,
                        "events": events
                    }
        except Exception as e:
            logger.error(f"Error in get_downtime_events: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_oee_summary(
        company_id: UUID,
        machine_id: str,
        days: int = 7
    ) -> Dict[str, Any]:
        """Get OEE summary for machine"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    await cursor.execute("""
                        SELECT
                            machine_id,
                            metric_date,
                            AVG(oee_percent) AS avg_oee,
                            MIN(oee_percent) AS min_oee,
                            MAX(oee_percent) AS max_oee,
                            AVG(availability_percent) AS avg_availability,
                            AVG(performance_percent) AS avg_performance,
                            AVG(quality_percent) AS avg_quality,
                            COUNT(*) AS period_count
                        FROM oee.oee_metrics
                        WHERE machine_id = ? AND is_complete = 1
                        AND metric_date >= DATEADD(DAY, -?, GETDATE())
                        GROUP BY machine_id, metric_date
                        ORDER BY metric_date DESC
                    """, (machine_id, days))

                    rows = await cursor.fetchall()
                    metrics = []

                    for row in rows:
                        metrics.append({
                            "metric_date": row[1],
                            "avg_oee": float(row[2]) if row[2] else 0,
                            "min_oee": float(row[3]) if row[3] else 0,
                            "max_oee": float(row[4]) if row[4] else 0,
                            "avg_availability": float(row[5]) if row[5] else 0,
                            "avg_performance": float(row[6]) if row[6] else 0,
                            "avg_quality": float(row[7]) if row[7] else 0,
                            "period_count": row[8]
                        })

                    # Determine trend
                    trend = "STABLE"
                    if len(metrics) > 1:
                        first_avg = metrics[-1]["avg_oee"]
                        last_avg = metrics[0]["avg_oee"]
                        if last_avg > first_avg + 2:
                            trend = "IMPROVING"
                        elif last_avg < first_avg - 2:
                            trend = "DECLINING"

                    below_target = sum(1 for m in metrics if m["avg_oee"] < 70)

                    return {
                        "machine_id": machine_id,
                        "daily_metrics": metrics,
                        "trend_direction": trend,
                        "days_below_target": below_target,
                        "target_oee_percent": 70.0
                    }
        except Exception as e:
            logger.error(f"Error in get_oee_summary: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_equipment_health(
        company_id: UUID,
        limit: int = 50
    ) -> Dict[str, Any]:
        """Get equipment health scores"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    await cursor.execute("""
                        SELECT
                            machine_id,
                            CAST(health_score AS FLOAT) AS health_score,
                            days_monitored,
                            days_since_last_metric,
                            active_issues,
                            below_target_days
                        FROM oee.v_equipment_health
                        ORDER BY health_score ASC
                        LIMIT ?
                    """, (limit,))

                    rows = await cursor.fetchall()
                    machines = []
                    healthy = warning = critical = 0

                    for row in rows:
                        score = row[1]
                        status = "HEALTHY"
                        if score < 50:
                            status = "CRITICAL"
                            critical += 1
                        elif score < 70:
                            status = "WARNING"
                            warning += 1
                        else:
                            healthy += 1

                        machines.append({
                            "machine_id": row[0],
                            "health_score": round(score, 2),
                            "days_monitored": row[2],
                            "days_since_last_metric": row[3],
                            "active_issues": row[4],
                            "below_target_days": int(row[5]) if row[5] else 0,
                            "status": status
                        })

                    return {
                        "total_machines": len(machines),
                        "healthy_count": healthy,
                        "warning_count": warning,
                        "critical_count": critical,
                        "machines": machines
                    }
        except Exception as e:
            logger.error(f"Error in get_equipment_health: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def record_quality_issue(
        company_id: UUID,
        machine_id: str,
        product_id: str,
        issue_date: date,
        defect_type: str,
        units_affected: int = 1,
        units_reworked: int = 0,
        units_scrapped: int = 0,
        severity_level: int = 1,
        customer_impact: bool = False,
        root_cause: Optional[str] = None,
        corrective_action: Optional[str] = None
    ) -> Dict[str, Any]:
        """Record a quality issue"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    await cursor.execute("""
                        INSERT INTO oee.quality_issues
                        (company_id, machine_id, product_id, issue_date, defect_type,
                         units_affected, units_reworked, units_scrapped,
                         severity_level, customer_impact, root_cause, corrective_action, created_by)
                        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, SYSTEM_USER)

                        SELECT SCOPE_IDENTITY()
                    """, (
                        str(company_id), machine_id, product_id, issue_date, defect_type,
                        units_affected, units_reworked, units_scrapped,
                        severity_level, customer_impact, root_cause, corrective_action
                    ))

                    issue_id = (await cursor.fetchone())[0]

                    return {
                        "quality_issue_id": issue_id,
                        "machine_id": machine_id,
                        "product_id": product_id,
                        "issue_date": issue_date,
                        "defect_type": defect_type,
                        "units_affected": units_affected,
                        "severity_level": severity_level,
                        "customer_impact": customer_impact,
                        "created_date": datetime.utcnow()
                    }
        except Exception as e:
            logger.error(f"Error in record_quality_issue: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )
