"""
GAP 10 Service Layer - Digital Thread Traceability
Wraps SSMS stored procedures with error handling and data transformation
"""

import logging
from typing import Optional, List, Dict, Any
from datetime import date, datetime
from uuid import UUID
from fastapi import HTTPException, status

from app.database import db

logger = logging.getLogger(__name__)


class Gap10Service:
    """Service class for GAP 10 digital thread operations"""

    @staticmethod
    async def create_thread_link(
        company_id: UUID,
        source_entity_type: str,
        source_entity_id: str,
        source_entity_name: Optional[str],
        target_entity_type: str,
        target_entity_id: str,
        target_entity_name: Optional[str],
        link_type: str,
        link_strength: float = 1.0,
        is_critical: bool = False
    ) -> Dict[str, Any]:
        """Create a thread link between entities"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    link_id = 0
                    await cursor.execute("""
                        DECLARE @link_id INT

                        EXEC digital_thread.sp_create_thread_link
                            @company_id = ?,
                            @source_entity_type = ?,
                            @source_entity_id = ?,
                            @source_entity_name = ?,
                            @target_entity_type = ?,
                            @target_entity_id = ?,
                            @target_entity_name = ?,
                            @link_type = ?,
                            @link_strength = ?,
                            @is_critical = ?,
                            @link_id = @link_id OUTPUT

                        SELECT @link_id
                    """, (
                        str(company_id),
                        source_entity_type,
                        source_entity_id,
                        source_entity_name,
                        target_entity_type,
                        target_entity_id,
                        target_entity_name,
                        link_type,
                        link_strength,
                        is_critical
                    ))

                    row = await cursor.fetchone()
                    if row and row[0]:
                        return {
                            "link_id": row[0],
                            "source_entity_type": source_entity_type,
                            "source_entity_id": source_entity_id,
                            "target_entity_type": target_entity_type,
                            "target_entity_id": target_entity_id,
                            "link_type": link_type,
                            "link_strength": link_strength,
                            "is_critical": is_critical
                        }
                    else:
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail="Failed to create thread link"
                        )
        except Exception as e:
            logger.error(f"Error in create_thread_link: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_thread_graph(
        company_id: UUID,
        link_type: Optional[str] = None
    ) -> Dict[str, Any]:
        """Retrieve thread graph with all links"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    await cursor.execute("""
                        EXEC digital_thread.sp_get_thread_graph
                            @company_id = ?,
                            @link_type = ?
                    """, (str(company_id), link_type))

                    rows = await cursor.fetchall()
                    links = []
                    critical_count = 0

                    for row in rows:
                        link = {
                            "link_id": row[0],
                            "source_entity_type": row[1],
                            "source_entity_id": row[2],
                            "source_entity_name": row[3],
                            "target_entity_type": row[4],
                            "target_entity_id": row[5],
                            "target_entity_name": row[6],
                            "link_type": row[7],
                            "link_strength": float(row[8]) if row[8] else 1.0,
                            "is_critical": bool(row[9]),
                            "execution_count": row[10],
                            "last_executed": row[11]
                        }
                        links.append(link)
                        if row[9]:  # is_critical
                            critical_count += 1

                    return {
                        "total_links": len(links),
                        "critical_paths": critical_count,
                        "links": links
                    }
        except Exception as e:
            logger.error(f"Error in get_thread_graph: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def record_shift_handover(
        company_id: UUID,
        handover_date: date,
        from_shift: str,
        to_shift: str,
        area_name: Optional[str],
        machines_running: int,
        machines_down: int,
        open_incidents: int,
        production_summary: Optional[str] = None,
        issues_notes: Optional[str] = None
    ) -> Dict[str, Any]:
        """Record a shift handover"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    await cursor.execute("""
                        DECLARE @handover_id INT

                        EXEC digital_thread.sp_record_shift_handover
                            @company_id = ?,
                            @handover_date = ?,
                            @from_shift = ?,
                            @to_shift = ?,
                            @area_name = ?,
                            @machines_running = ?,
                            @machines_down = ?,
                            @open_incidents = ?,
                            @production_summary = ?,
                            @issues_notes = ?,
                            @handover_id = @handover_id OUTPUT

                        SELECT @handover_id
                    """, (
                        str(company_id),
                        handover_date,
                        from_shift,
                        to_shift,
                        area_name,
                        machines_running,
                        machines_down,
                        open_incidents,
                        production_summary,
                        issues_notes
                    ))

                    row = await cursor.fetchone()
                    if row and row[0]:
                        return {
                            "handover_id": row[0],
                            "handover_date": handover_date,
                            "from_shift": from_shift,
                            "to_shift": to_shift,
                            "area_name": area_name,
                            "machines_running": machines_running,
                            "machines_down": machines_down,
                            "open_incidents": open_incidents
                        }
        except Exception as e:
            logger.error(f"Error in record_shift_handover: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_shift_handovers(
        company_id: UUID,
        limit: int = 50,
        offset: int = 0
    ) -> Dict[str, Any]:
        """Get recent shift handovers"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    # Get total count
                    await cursor.execute("""
                        SELECT COUNT(*) FROM digital_thread.shift_handovers
                        WHERE company_id = ?
                    """, (str(company_id),))
                    total = (await cursor.fetchone())[0]

                    # Get paginated handovers
                    await cursor.execute("""
                        SELECT TOP (?) * FROM digital_thread.shift_handovers
                        WHERE company_id = ?
                        ORDER BY handover_date DESC, to_shift DESC
                        OFFSET ? ROWS
                    """, (limit, str(company_id), offset))

                    rows = await cursor.fetchall()
                    handovers = []

                    for row in rows:
                        handovers.append({
                            "handover_id": row[0],
                            "handover_date": row[2],
                            "from_shift": row[3],
                            "to_shift": row[4],
                            "area_name": row[5],
                            "machines_running": row[6],
                            "machines_down": row[7],
                            "open_incidents": row[8],
                            "production_summary": row[11],
                            "issues_notes": row[12],
                            "acknowledged": row[14],
                            "acknowledged_by": row[15],
                            "acknowledged_date": row[16]
                        })

                    # Count unacknowledged
                    await cursor.execute("""
                        SELECT COUNT(*) FROM digital_thread.shift_handovers
                        WHERE company_id = ? AND acknowledged = 0
                    """, (str(company_id),))
                    unacknowledged = (await cursor.fetchone())[0]

                    return {
                        "total": total,
                        "unacknowledged_count": unacknowledged,
                        "handovers": handovers
                    }
        except Exception as e:
            logger.error(f"Error in get_shift_handovers: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_system_census() -> Dict[str, Any]:
        """Get system database census metrics"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    await cursor.execute("""
                        SELECT
                            total_tables,
                            total_schemas,
                            total_indexes,
                            total_triggers,
                            total_views,
                            total_procedures,
                            total_sequences,
                            total_identities,
                            db_size_mb
                        FROM digital_thread.v_system_census
                    """)

                    row = await cursor.fetchone()
                    if row:
                        return {
                            "total_tables": row[0],
                            "total_schemas": row[1],
                            "total_indexes": row[2],
                            "total_triggers": row[3],
                            "total_views": row[4],
                            "total_procedures": row[5],
                            "total_sequences": row[6],
                            "total_identities": row[7],
                            "db_size_mb": row[8]
                        }
        except Exception as e:
            logger.error(f"Error in get_system_census: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_machine_capabilities(
        machine_id: str,
        company_id: Optional[UUID] = None
    ) -> Dict[str, Any]:
        """Get capabilities for a machine"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    await cursor.execute("""
                        SELECT
                            capability_id, machine_id, product_id, die_id,
                            capability_type, max_strokes_per_hour, oee_baseline,
                            operator_skill_required, certified_date, is_active, created_date
                        FROM digital_thread.machine_capabilities
                        WHERE machine_id = ? AND is_active = 1
                    """, (machine_id,))

                    rows = await cursor.fetchall()
                    capabilities = []

                    for row in rows:
                        capabilities.append({
                            "capability_id": row[0],
                            "machine_id": row[1],
                            "product_id": row[2],
                            "die_id": row[3],
                            "capability_type": row[4],
                            "max_strokes_per_hour": row[5],
                            "oee_baseline": row[6],
                            "operator_skill_required": row[7],
                            "certified_date": row[8],
                            "is_active": row[9],
                            "created_date": row[10]
                        })

                    return {
                        "machine_id": machine_id,
                        "total_capabilities": len(capabilities),
                        "capabilities": capabilities
                    }
        except Exception as e:
            logger.error(f"Error in get_machine_capabilities: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )

    @staticmethod
    async def get_process_parameters(
        machine_id: str,
        critical_only: bool = False,
        company_id: Optional[UUID] = None
    ) -> Dict[str, Any]:
        """Get process parameters for a machine"""
        try:
            async with db.connection() as conn:
                async with conn.cursor() as cursor:
                    where_clause = "WHERE machine_id = ? AND is_active = 1"
                    params = [machine_id]

                    if critical_only:
                        where_clause += " AND is_critical = 1"

                    await cursor.execute(f"""
                        SELECT
                            param_id, machine_id, param_name, param_unit, category,
                            nominal_value, tolerance_plus, tolerance_minus,
                            min_value, max_value, is_critical, is_monitored, created_date
                        FROM digital_thread.process_parameters
                        {where_clause}
                        ORDER BY is_critical DESC
                    """, params)

                    rows = await cursor.fetchall()
                    parameters = []
                    critical_count = 0

                    for row in rows:
                        param = {
                            "param_id": row[0],
                            "machine_id": row[1],
                            "param_name": row[2],
                            "param_unit": row[3],
                            "category": row[4],
                            "nominal_value": float(row[5]),
                            "tolerance_plus": float(row[6]),
                            "tolerance_minus": float(row[7]),
                            "min_value": float(row[8]) if row[8] else None,
                            "max_value": float(row[9]) if row[9] else None,
                            "is_critical": bool(row[10]),
                            "is_monitored": bool(row[11]),
                            "created_date": row[12]
                        }
                        parameters.append(param)
                        if row[10]:
                            critical_count += 1

                    return {
                        "machine_id": machine_id,
                        "total_parameters": len(parameters),
                        "critical_parameters": critical_count,
                        "parameters": parameters
                    }
        except Exception as e:
            logger.error(f"Error in get_process_parameters: {str(e)}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail={"error": str(e)}
            )
