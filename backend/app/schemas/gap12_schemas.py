"""
GAP 12 Schemas - Predictive Maintenance: Equipment failure forecasting, MTBF calculation, maintenance scheduling
Pydantic models for predictive maintenance operations
"""

from pydantic import BaseModel, Field, validator, ConfigDict
from typing import Optional, List
from datetime import datetime, date
from enum import Enum
from uuid import UUID


class FailureTypeEnum(str, Enum):
    MECHANICAL = "MECHANICAL"
    ELECTRICAL = "ELECTRICAL"
    HYDRAULIC = "HYDRAULIC"
    PNEUMATIC = "PNEUMATIC"
    CONTROL = "CONTROL"
    SOFTWARE = "SOFTWARE"
    OTHER = "OTHER"


class MaintenanceTypeEnum(str, Enum):
    PREVENTIVE = "PREVENTIVE"
    PREDICTIVE = "PREDICTIVE"
    CORRECTIVE = "CORRECTIVE"
    INSPECTION = "INSPECTION"
    REPLACEMENT = "REPLACEMENT"


class PriorityLevelEnum(str, Enum):
    LOW = "1"
    MEDIUM = "2"
    HIGH = "3"
    CRITICAL = "4"
    URGENT = "5"


class ScheduleStatusEnum(str, Enum):
    SCHEDULED = "SCHEDULED"
    IN_PROGRESS = "IN_PROGRESS"
    COMPLETED = "COMPLETED"
    CANCELLED = "CANCELLED"
    OVERDUE = "OVERDUE"


# ============================================================================
# EQUIPMENT FAILURE MODELS
# ============================================================================
class RecordEquipmentFailureRequest(BaseModel):
    machine_id: str = Field(..., min_length=1, max_length=100)
    failure_date: datetime
    failure_type: FailureTypeEnum
    root_cause_description: Optional[str] = Field(None, max_length=2000)
    repair_start_datetime: Optional[datetime] = None
    repair_end_datetime: Optional[datetime] = None
    cost_of_repair: float = Field(0, ge=0)
    severity_level: int = Field(1, ge=1, le=5)


class EquipmentFailureResponse(BaseModel):
    failure_id: int
    machine_id: str
    failure_date: datetime
    failure_type: str
    root_cause_description: Optional[str]
    repair_start_datetime: Optional[datetime]
    repair_end_datetime: Optional[datetime]
    cost_of_repair: float
    downtime_minutes: int
    severity_level: int
    is_predicted: bool
    created_date: datetime

    model_config = ConfigDict(from_attributes=True)


class EquipmentFailureListResponse(BaseModel):
    total_failures: int
    failures: List[EquipmentFailureResponse]


# ============================================================================
# MTBF & WEIBULL MODELS
# ============================================================================
class CalculateMTBFRequest(BaseModel):
    machine_id: str = Field(..., min_length=1, max_length=100)
    failure_type: FailureTypeEnum


class MTBFResponse(BaseModel):
    mtbf_id: int
    machine_id: str
    failure_type: str
    total_failures: int
    total_operating_hours: float
    mtbf_hours: float
    weibull_shape: float
    weibull_scale: float
    failure_rate: float
    next_expected_failure: Optional[datetime]
    confidence_level: float
    last_recalculation: datetime

    model_config = ConfigDict(from_attributes=True)


class FailureForecastResponse(BaseModel):
    mtbf_id: int
    machine_id: str
    failure_type: str
    total_failures: int
    mtbf_hours: float
    weibull_shape: float
    weibull_scale: float
    next_expected_failure: Optional[datetime]
    hours_until_failure: Optional[int]
    confidence_level: float
    risk_level: str

    model_config = ConfigDict(from_attributes=True)


class FailureForecastListResponse(BaseModel):
    total_forecasts: int
    forecasts: List[FailureForecastResponse]


# ============================================================================
# EQUIPMENT HEALTH MODELS
# ============================================================================
class EquipmentHealthScoreResponse(BaseModel):
    machine_id: str
    company_id: UUID
    failure_count_30d: int
    avg_downtime: float
    maintenance_cost_30d: float
    avg_mtbf: float
    health_score: float

    model_config = ConfigDict(from_attributes=True)


class EquipmentHealthListResponse(BaseModel):
    total_machines: int
    machines: List[EquipmentHealthScoreResponse]


# ============================================================================
# MAINTENANCE SCHEDULE MODELS
# ============================================================================
class ScheduleMaintenanceRequest(BaseModel):
    machine_id: str = Field(..., min_length=1, max_length=100)
    maintenance_type: MaintenanceTypeEnum
    scheduled_date: datetime
    scheduled_duration_minutes: int = Field(120, ge=15, le=1440)
    priority_level: int = Field(3, ge=1, le=5)
    assigned_technician_id: Optional[str] = Field(None, max_length=100)


class MaintenanceScheduleResponse(BaseModel):
    schedule_id: int
    machine_id: str
    maintenance_type: str
    scheduled_date: datetime
    scheduled_duration_minutes: int
    priority_level: int
    assigned_technician_id: Optional[str]
    status: str
    actual_start: Optional[datetime]
    actual_end: Optional[datetime]
    work_order_id: Optional[int]
    notes: Optional[str]
    created_date: datetime

    model_config = ConfigDict(from_attributes=True)


class MaintenanceScheduleListResponse(BaseModel):
    total_schedules: int
    schedules: List[MaintenanceScheduleResponse]


# ============================================================================
# MAINTENANCE COST MODELS
# ============================================================================
class GetMaintenanceCostsResponse(BaseModel):
    total_cost: float
    cost_count: int
    avg_cost_per_event: float
    cost_trend: str


class CostAnalysisResponse(BaseModel):
    machine_id: str
    cost_30d: float
    cost_90d: float
    cost_1y: float
    preventive_cost_pct: float
    corrective_cost_pct: float
