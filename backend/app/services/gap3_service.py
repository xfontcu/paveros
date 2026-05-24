"""
GAP 3 Service - Integrated Traceability
Business logic layer wrapping SSMS stored procedures
"""

from typing import Optional, List
from datetime import datetime, timedelta
from uuid import UUID
import logging

from app.database import get_db
from app.schemas.gap3_schemas import (
    LogTraceabilityEventRequest, MapItemToBatchRequest, LogMachineUsageRequest,
    LogOperatorActionRequest, TraceabilityEventResponse, TraceabilityChainResponse,
    ItemBatchMappingResponse, MachineUsageResponse, OperatorActionResponse,
    ImpactAnalysisResponse, LogEventResponse,
    EventTypeEnum, EventStatusEnum, MachineStatusEnum, ActionTypeEnum
)

logger = logging.getLogger(__name__)


class Gap3TraceabilityService:
    """Service for integrated traceability across pieces, batches, and machines"""

    async def log_traceability_event(
        self,
        request: LogTraceabilityEventRequest,
        company_id: UUID,
        user_id: UUID
    ) -> LogEventResponse:
        """Log a traceability event in the chain"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Call SSMS SP
            await cursor.execute("""
                EXEC production.sp_log_traceability_event
                    @company_id = ?,
                    @item_instance_id = ?,
                    @batch_id = ?,
                    @machine_id = ?,
                    @event_type = ?,
                    @location = ?,
                    @operator_id = ?,
                    @status = ?,
                    @quantity_processed = ?,
                    @quantity_defect = ?,
                    @notes = ?,
                    @user_id = ?,
                    @event_id = ? OUTPUT,
                    @error_code = ? OUTPUT,
                    @error_message = ? OUTPUT
            """, (
                str(company_id),
                str(request.item_instance_id) if request.item_instance_id else None,
                str(request.batch_id) if request.batch_id else None,
                str(request.machine_id) if request.machine_id else None,
                request.event_type.value,
                request.location,
                str(request.operator_id) if request.operator_id else None,
                request.status.value if request.status else None,
                request.quantity_processed,
                request.quantity_defect,
                request.notes,
                str(user_id)
            ))

            # Get error codes
            error_code = cursor.get_proc_var(0, 'error_code')
            error_message = cursor.get_proc_var(0, 'error_message')

            if error_code != 0:
                raise Exception(f"SSMS Error {error_code}: {error_message}")

            event_id = cursor.get_proc_var(0, 'event_id')
            await cursor.close()

            return LogEventResponse(
                event_id=event_id,
                event_type=request.event_type,
                event_timestamp=datetime.utcnow(),
                message="Event logged successfully"
            )

        except Exception as e:
            logger.error(f"Error logging traceability event: {str(e)}")
            raise

    async def get_traceability_chain(
        self,
        company_id: UUID,
        item_instance_id: Optional[UUID] = None,
        batch_id: Optional[UUID] = None
    ) -> TraceabilityChainResponse:
        """Get complete traceability chain for an item or batch"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Call SSMS SP
            await cursor.execute("""
                EXEC production.sp_get_traceability_chain
                    @company_id = ?,
                    @item_instance_id = ?,
                    @batch_id = ?,
                    @error_code = ? OUTPUT,
                    @error_message = ? OUTPUT
            """, (
                str(company_id),
                str(item_instance_id) if item_instance_id else None,
                str(batch_id) if batch_id else None
            ))

            error_code = cursor.get_proc_var(0, 'error_code')
            error_message = cursor.get_proc_var(0, 'error_message')

            if error_code != 0:
                raise Exception(f"SSMS Error {error_code}: {error_message}")

            # Fetch events
            events = []
            rows = await cursor.fetchall()

            total_duration = 0
            start_ts = None
            end_ts = None

            for row in rows:
                event = TraceabilityEventResponse(
                    event_id=row[0],
                    event_type=EventTypeEnum(row[1]),
                    event_timestamp=row[2],
                    location=row[3],
                    operator_id=UUID(row[4]) if row[4] else None,
                    status=EventStatusEnum(row[5]) if row[5] else None,
                    quantity_processed=row[6],
                    quantity_defect=row[7],
                    item_code=None,  # Would be row[9]
                    batch_code=None,  # Would be row[10]
                    machine_code=None,  # Would be row[11]
                    notes=row[13]
                )
                events.append(event)

                if start_ts is None:
                    start_ts = row[2]
                end_ts = row[2]

            # Calculate duration
            if start_ts and end_ts:
                duration_hours = (end_ts - start_ts).total_seconds() / 3600
            else:
                duration_hours = None

            await cursor.close()

            return TraceabilityChainResponse(
                events=events,
                total_events=len(events),
                chain_status="COMPLETED" if len(events) > 0 else "ACTIVE",
                quality_score=100.0 - (sum(e.quantity_defect or 0 for e in events) / max(sum(e.quantity_processed or 0 for e in events), 1) * 100) if events else None,
                start_timestamp=start_ts,
                end_timestamp=end_ts,
                total_duration_hours=duration_hours
            )

        except Exception as e:
            logger.error(f"Error fetching traceability chain: {str(e)}")
            raise

    async def map_item_to_batch(
        self,
        company_id: UUID,
        request: MapItemToBatchRequest,
        user_id: UUID
    ) -> ItemBatchMappingResponse:
        """Map an item instance to a material batch"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Call SSMS SP
            await cursor.execute("""
                EXEC production.sp_map_item_to_batch
                    @company_id = ?,
                    @item_instance_id = ?,
                    @batch_id = ?,
                    @quantity_received = ?,
                    @material_usage_code = ?,
                    @user_id = ?,
                    @error_code = ? OUTPUT,
                    @error_message = ? OUTPUT
            """, (
                str(company_id),
                str(request.item_instance_id),
                str(request.batch_id),
                request.quantity_received,
                request.material_usage_code,
                str(user_id)
            ))

            error_code = cursor.get_proc_var(0, 'error_code')
            error_message = cursor.get_proc_var(0, 'error_message')

            if error_code != 0:
                raise Exception(f"SSMS Error {error_code}: {error_message}")

            # Fetch created mapping
            await cursor.execute("""
                SELECT mapping_id, item_instance_id, batch_id,
                       received_date, quantity_received, quantity_used,
                       quantity_scrap, material_usage_code
                FROM production.item_batch_mapping
                WHERE company_id = ? AND item_instance_id = ? AND batch_id = ?
                ORDER BY created_at DESC
            """, (str(company_id), str(request.item_instance_id), str(request.batch_id)))

            row = await cursor.fetchone()
            await cursor.close()

            return ItemBatchMappingResponse(
                mapping_id=UUID(row[0]),
                item_instance_id=UUID(row[1]),
                batch_id=UUID(row[2]),
                received_date=row[3],
                quantity_received=row[4],
                quantity_used=row[5],
                quantity_scrap=row[6],
                material_usage_code=row[7]
            )

        except Exception as e:
            logger.error(f"Error mapping item to batch: {str(e)}")
            raise

    async def log_machine_usage(
        self,
        company_id: UUID,
        request: LogMachineUsageRequest,
        user_id: UUID
    ) -> MachineUsageResponse:
        """Log machine usage record"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Call SSMS SP
            await cursor.execute("""
                EXEC production.sp_log_machine_usage
                    @company_id = ?,
                    @machine_id = ?,
                    @work_order_id = ?,
                    @operator_id = ?,
                    @start_datetime = ?,
                    @end_datetime = ?,
                    @items_processed = ?,
                    @items_defect = ?,
                    @machine_status = ?,
                    @user_id = ?,
                    @error_code = ? OUTPUT,
                    @error_message = ? OUTPUT
            """, (
                str(company_id),
                str(request.machine_id),
                str(request.work_order_id) if request.work_order_id else None,
                str(request.operator_id) if request.operator_id else None,
                request.start_datetime,
                request.end_datetime,
                request.items_processed,
                request.items_defect,
                request.machine_status.value if request.machine_status else None,
                str(user_id)
            ))

            error_code = cursor.get_proc_var(0, 'error_code')
            error_message = cursor.get_proc_var(0, 'error_message')

            if error_code != 0:
                raise Exception(f"SSMS Error {error_code}: {error_message}")

            # Fetch latest machine usage record
            await cursor.execute("""
                SELECT usage_id, machine_id, work_order_id, operator_id,
                       start_datetime, end_datetime, duration_minutes,
                       items_processed, items_defect, machine_status
                FROM production.machine_usage
                WHERE company_id = ? AND machine_id = ?
                ORDER BY created_at DESC
            """, (str(company_id), str(request.machine_id)))

            row = await cursor.fetchone()
            await cursor.close()

            return MachineUsageResponse(
                usage_id=row[0],
                machine_id=UUID(row[1]),
                machine_code=None,
                work_order_id=UUID(row[2]) if row[2] else None,
                operator_id=UUID(row[3]) if row[3] else None,
                start_datetime=row[4],
                end_datetime=row[5],
                duration_minutes=row[6],
                items_processed=row[7],
                items_defect=row[8],
                machine_status=MachineStatusEnum(row[9]) if row[9] else None
            )

        except Exception as e:
            logger.error(f"Error logging machine usage: {str(e)}")
            raise

    async def log_operator_action(
        self,
        company_id: UUID,
        request: LogOperatorActionRequest,
        user_id: UUID
    ) -> OperatorActionResponse:
        """Log operator action during production"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Insert directly (no SP needed for this)
            action_id = None
            await cursor.execute("""
                INSERT INTO production.operator_actions (
                    company_id, operator_id, machine_id,
                    action_type, action_timestamp, work_order_id, batch_id,
                    quantity_produced, quantity_defect, notes, performance_rating
                ) VALUES (?, ?, ?, ?, GETDATE(), ?, ?, ?, ?, ?, ?)
            """, (
                str(company_id),
                str(request.operator_id),
                str(request.machine_id),
                request.action_type.value,
                str(request.work_order_id) if request.work_order_id else None,
                str(request.batch_id) if request.batch_id else None,
                request.quantity_produced,
                request.quantity_defect,
                request.notes,
                request.performance_rating
            ))

            await db.commit()

            # Fetch inserted action
            await cursor.execute("""
                SELECT action_id, operator_id, machine_id,
                       action_type, action_timestamp,
                       quantity_produced, quantity_defect,
                       performance_rating, notes
                FROM production.operator_actions
                WHERE company_id = ? AND operator_id = ?
                ORDER BY created_at DESC
            """, (str(company_id), str(request.operator_id)))

            row = await cursor.fetchone()
            await cursor.close()

            return OperatorActionResponse(
                action_id=row[0],
                operator_id=UUID(row[1]),
                operator_name=None,
                machine_id=UUID(row[2]),
                action_type=ActionTypeEnum(row[3]),
                action_timestamp=row[4],
                quantity_produced=row[5],
                quantity_defect=row[6],
                performance_rating=row[7],
                notes=row[8]
            )

        except Exception as e:
            logger.error(f"Error logging operator action: {str(e)}")
            raise

    async def analyze_impact(
        self,
        company_id: UUID,
        batch_id: UUID
    ) -> ImpactAnalysisResponse:
        """Analyze downstream impact of a batch"""
        db = await get_db()
        try:
            cursor = await db.cursor()

            # Get batch info
            await cursor.execute("""
                SELECT batch_id, batch_code FROM compliance.material_batches
                WHERE company_id = ? AND batch_id = ?
            """, (str(company_id), str(batch_id)))

            batch_row = await cursor.fetchone()
            if not batch_row:
                raise ValueError("Batch not found")

            batch_code = batch_row[1]

            # Get affected items
            await cursor.execute("""
                SELECT COUNT(DISTINCT item_instance_id)
                FROM production.traceability_events
                WHERE company_id = ? AND batch_id = ?
            """, (str(company_id), str(batch_id)))

            affected_items = await cursor.fetchone()
            affected_items_count = affected_items[0] if affected_items else 0

            # Get defect/rework/scrap stats
            await cursor.execute("""
                SELECT
                    COUNT(*) as total_events,
                    ISNULL(SUM(quantity_defect), 0) as total_defect,
                    ISNULL(SUM(CASE WHEN event_type = 'REWORKED' THEN quantity_processed ELSE 0 END), 0) as total_rework,
                    ISNULL(SUM(CASE WHEN event_type = 'SCRAPPED' THEN quantity_processed ELSE 0 END), 0) as total_scrap,
                    ISNULL(SUM(quantity_processed), 0) as total_processed
                FROM production.traceability_events
                WHERE company_id = ? AND batch_id = ?
            """, (str(company_id), str(batch_id)))

            stats_row = await cursor.fetchone()
            total_processed = stats_row[4] if stats_row and stats_row[4] > 0 else 1

            defect_rate = (stats_row[1] / total_processed * 100) if stats_row and stats_row[1] else 0
            rework_rate = (stats_row[2] / total_processed * 100) if stats_row and stats_row[2] else 0
            scrap_rate = (stats_row[3] / total_processed * 100) if stats_row and stats_row[3] else 0

            # Get affected machines and operators
            await cursor.execute("""
                SELECT DISTINCT machine_code FROM master.machines m
                WHERE m.machine_id IN (
                    SELECT DISTINCT machine_id FROM production.traceability_events
                    WHERE company_id = ? AND batch_id = ?
                )
            """, (str(company_id), str(batch_id)))

            machines = [row[0] for row in await cursor.fetchall()]

            await cursor.execute("""
                SELECT DISTINCT u.user_id FROM dome_iam.users u
                WHERE u.user_id IN (
                    SELECT DISTINCT operator_id FROM production.traceability_events
                    WHERE company_id = ? AND batch_id = ?
                )
            """, (str(company_id), str(batch_id)))

            operators = [str(row[0]) for row in await cursor.fetchall()]

            await cursor.close()

            return ImpactAnalysisResponse(
                source_batch_id=batch_id,
                source_batch_code=batch_code,
                affected_items_count=affected_items_count,
                affected_machines=machines,
                affected_operators=operators,
                defect_rate=round(defect_rate, 2),
                rework_rate=round(rework_rate, 2),
                scrap_rate=round(scrap_rate, 2),
                timeline="2026-05-09 (Analysis)",
                remediation_status="COMPLETED"
            )

        except Exception as e:
            logger.error(f"Error analyzing impact: {str(e)}")
            raise
