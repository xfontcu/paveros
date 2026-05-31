"""
GAP 3 Schemas - Integrated Traceability (Piece + Batch + Machine)
Complete supply chain visibility: item → batch → machine → operator
"""

from pydantic import BaseModel, Field, validator, ConfigDict
from typing import Optional, List
from datetime import datetime
from enum import Enum
from uuid import UUID


# ============================================================================
# ENUMS
# ============================================================================
class EventTypeEnum(str, Enum):
    RECEIVED = "RECEIVED"
    PROCESSED = "PROCESSED"
    SHIPPED = "SHIPPED"
    SCRAPPED = "SCRAPPED"
    REWORKED = "REWORKED"
    INSPECTED = "INSPECTED"


class EventStatusEnum(str, Enum):
    OK = "OK"
    DEFECT = "DEFECT"
    PENDING_INSPECTION = "PENDING_INSPECTION"
    ON_HOLD = "ON_HOLD"


class MachineStatusEnum(str, Enum):
    RUNNING = "RUNNING"
    IDLE = "IDLE"
    MAINTENANCE = "MAINTENANCE"
    DOWN = "DOWN"
    STOPPED = "STOPPED"


class ActionTypeEnum(str, Enum):
    START_JOB = "START_JOB"
    PAUSE_JOB = "PAUSE_JOB"
    RESUME_JOB = "RESUME_JOB"
    END_JOB = "END_JOB"
    QUALITY_CHECK = "QUALITY_CHECK"
    ADJUSTMENT = "ADJUSTMENT"
    TOOL_CHANGE = "TOOL_CHANGE"
    ERROR = "ERROR"


class ChainStatusEnum(str, Enum):
    ACTIVE = "ACTIVE"
    COMPLETED = "COMPLETED"
    SCRAPPED = "SCRAPPED"
    RECALLED = "RECALLED"


# ============================================================================
# REQUEST MODELS
# ============================================================================
class LogTraceabilityEventRequest(BaseModel):
    item_instance_id: Optional[UUID] = None
    batch_id: Optional[UUID] = None
    machine_id: Optional[UUID] = None
    event_type: EventTypeEnum
    location: Optional[str] = Field(None, max_length=100)
    operator_id: Optional[UUID] = None
    status: Optional[EventStatusEnum] = None
    quantity_processed: Optional[int] = Field(None, ge=0)
    quantity_defect: Optional[int] = Field(None, ge=0)
    notes: Optional[str] = Field(None, max_length=500)

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "item_instance_id": "550e8400-e29b-41d4-a716-446655440000",
                "batch_id": "550e8400-e29b-41d4-a716-446655440001",
                "machine_id": "550e8400-e29b-41d4-a716-446655440002",
                "event_type": "PROCESSED",
                "location": "Machine A-01",
                "status": "OK",
                "quantity_processed": 100,
                "quantity_defect": 2,
                "notes": "Routine processing completed"
            }
        }
    )


class MapItemToBatchRequest(BaseModel):
    item_instance_id: UUID
    batch_id: UUID
    quantity_received: int = Field(..., gt=0)
    material_usage_code: str = Field(default="ALLOCATED", description="CONSUMED, RESERVED, ALLOCATED, SCRAPED")

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "item_instance_id": "550e8400-e29b-41d4-a716-446655440000",
                "batch_id": "550e8400-e29b-41d4-a716-446655440001",
                "quantity_received": 500,
                "material_usage_code": "ALLOCATED"
            }
        }
    )


class LogMachineUsageRequest(BaseModel):
    machine_id: UUID
    work_order_id: Optional[UUID] = None
    operator_id: Optional[UUID] = None
    start_datetime: datetime
    end_datetime: Optional[datetime] = None
    items_processed: Optional[int] = Field(None, ge=0)
    items_defect: Optional[int] = Field(None, ge=0)
    machine_status: Optional[MachineStatusEnum] = None

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "machine_id": "550e8400-e29b-41d4-a716-446655440002",
                "start_datetime": "2026-05-09T14:00:00",
                "end_datetime": "2026-05-09T18:00:00",
                "items_processed": 1000,
                "items_defect": 5,
                "machine_status": "RUNNING"
            }
        }
    )


class LogOperatorActionRequest(BaseModel):
    operator_id: UUID
    machine_id: UUID
    action_type: ActionTypeEnum
    work_order_id: Optional[UUID] = None
    batch_id: Optional[UUID] = None
    quantity_produced: Optional[int] = Field(None, ge=0)
    quantity_defect: Optional[int] = Field(None, ge=0)
    notes: Optional[str] = Field(None, max_length=500)
    performance_rating: Optional[float] = Field(None, ge=1.0, le=5.0)

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "operator_id": "550e8400-e29b-41d4-a716-446655440003",
                "machine_id": "550e8400-e29b-41d4-a716-446655440002",
                "action_type": "START_JOB",
                "quantity_produced": 500,
                "performance_rating": 4.5
            }
        }
    )


# ============================================================================
# RESPONSE MODELS
# ============================================================================
class TraceabilityEventResponse(BaseModel):
    event_id: int
    event_type: EventTypeEnum
    event_timestamp: datetime
    location: Optional[str]
    operator_id: Optional[UUID]
    status: Optional[EventStatusEnum]
    quantity_processed: Optional[int]
    quantity_defect: Optional[int]
    item_code: Optional[str]
    batch_code: Optional[str]
    machine_code: Optional[str]
    notes: Optional[str]

    model_config = ConfigDict(
        from_attributes=True,
        json_schema_extra={
            "example": {
                "event_id": 12345,
                "event_type": "PROCESSED",
                "event_timestamp": "2026-05-09T14:30:00",
                "location": "Machine A-01",
                "status": "OK",
                "quantity_processed": 100,
                "quantity_defect": 2,
                "item_code": "COMP001",
                "batch_code": "BATCH-2026-001",
                "machine_code": "M-A01"
            }
        }
    )


class TraceabilityChainResponse(BaseModel):
    events: List[TraceabilityEventResponse]
    total_events: int
    chain_status: Optional[str]
    quality_score: Optional[float]
    start_timestamp: Optional[datetime]
    end_timestamp: Optional[datetime]
    total_duration_hours: Optional[float]

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "events": [],
                "total_events": 5,
                "chain_status": "COMPLETED",
                "quality_score": 98.5,
                "start_timestamp": "2026-05-09T08:00:00",
                "end_timestamp": "2026-05-09T16:00:00",
                "total_duration_hours": 8.0
            }
        }
    )


class ItemBatchMappingResponse(BaseModel):
    mapping_id: UUID
    item_instance_id: UUID
    batch_id: UUID
    received_date: datetime
    quantity_received: int
    quantity_used: int
    quantity_scrap: int
    material_usage_code: str

    model_config = ConfigDict(from_attributes=True)


class MachineUsageResponse(BaseModel):
    usage_id: int
    machine_id: UUID
    machine_code: Optional[str]
    work_order_id: Optional[UUID]
    operator_id: Optional[UUID]
    start_datetime: datetime
    end_datetime: Optional[datetime]
    duration_minutes: Optional[int]
    items_processed: Optional[int]
    items_defect: Optional[int]
    machine_status: Optional[MachineStatusEnum]

    model_config = ConfigDict(from_attributes=True)


class OperatorActionResponse(BaseModel):
    action_id: int
    operator_id: UUID
    operator_name: Optional[str]
    machine_id: UUID
    action_type: ActionTypeEnum
    action_timestamp: datetime
    quantity_produced: Optional[int]
    quantity_defect: Optional[int]
    performance_rating: Optional[float]
    notes: Optional[str]

    model_config = ConfigDict(from_attributes=True)


class ImpactAnalysisResponse(BaseModel):
    """Analysis of downstream impact from an event or batch"""
    source_batch_id: UUID
    source_batch_code: str
    affected_items_count: int
    affected_machines: List[str]
    affected_operators: List[str]
    defect_rate: float
    rework_rate: float
    scrap_rate: float
    timeline: str
    remediation_status: str

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "source_batch_id": "550e8400-e29b-41d4-a716-446655440001",
                "source_batch_code": "BATCH-2026-001",
                "affected_items_count": 1500,
                "affected_machines": ["M-A01", "M-A02", "M-B01"],
                "affected_operators": ["OP001", "OP002"],
                "defect_rate": 3.2,
                "rework_rate": 2.1,
                "scrap_rate": 1.1,
                "timeline": "2026-05-09 08:00 to 16:00",
                "remediation_status": "COMPLETED"
            }
        }
    )


class LogEventResponse(BaseModel):
    event_id: int
    event_type: EventTypeEnum
    event_timestamp: datetime
    message: str = "Event logged successfully"

    model_config = ConfigDict(from_attributes=True)
