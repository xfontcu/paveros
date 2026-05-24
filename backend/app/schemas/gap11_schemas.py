"""
GAP 11 Schemas - OEE Analytics: Overall Equipment Effectiveness + Downtime Tracking
Pydantic models for OEE metrics, downtime events, quality/performance issues
"""

from pydantic import BaseModel, Field, validator
from typing import Optional, List
from datetime import datetime, date
from enum import Enum
from uuid import UUID


# ============================================================================
# ENUMS
# ============================================================================
class PeriodTypeEnum(str, Enum):
    HOURLY = "HOURLY"
    DAILY = "DAILY"
    SHIFT = "SHIFT"


class DowntimeCategoryEnum(str, Enum):
    MECHANICAL = "MECHANICAL"
    ELECTRICAL = "ELECTRICAL"
    SOFTWARE = "SOFTWARE"
    HUMAN = "HUMAN"
    MATERIAL = "MATERIAL"
    OTHER = "OTHER"


class SeverityLevelEnum(str, Enum):
    MINOR = "1"
    LOW = "2"
    MEDIUM = "3"
    HIGH = "4"
    CRITICAL = "5"


# ============================================================================
# OEE METRICS MODELS
# ============================================================================
class OEEMetricsResponse(BaseModel):
    metric_id: int
    machine_id: str
    product_id: Optional[str]
    metric_date: date
    metric_hour: Optional[int]
    shift_name: Optional[str]
    period_type: str

    # Planning vs Actual
    planned_operating_minutes: int
    actual_operating_minutes: int
    planned_output_units: int
    actual_output_units: int
    good_output_units: int
    scrap_units: int

    # OEE Components
    availability_percent: float
    performance_percent: float
    quality_percent: float
    oee_percent: float

    is_complete: bool
    needs_review: bool
    created_date: datetime

    class Config:
        from_attributes = True


class CalculateOEERequest(BaseModel):
    machine_id: str = Field(..., min_length=1, max_length=100)
    metric_date: date
    period_type: PeriodTypeEnum = PeriodTypeEnum.DAILY
    metric_hour: Optional[int] = Field(None, ge=0, le=23)
    shift_name: Optional[str] = Field(None, max_length=50)

    planned_operating_minutes: int = Field(..., ge=0)
    actual_operating_minutes: int = Field(..., ge=0)
    planned_output_units: int = Field(..., ge=0)
    actual_output_units: int = Field(..., ge=0)
    good_output_units: int = Field(..., ge=0)

    @validator('actual_output_units')
    def validate_actual_vs_planned(cls, v, values):
        if 'planned_output_units' in values and v > values['planned_output_units'] * 1.5:
            raise ValueError('actual_output_units cannot exceed planned by more than 50%')
        return v

    @validator('good_output_units')
    def validate_good_vs_actual(cls, v, values):
        if 'actual_output_units' in values and v > values['actual_output_units']:
            raise ValueError('good_output_units cannot exceed actual_output_units')
        return v


class OEESummaryResponse(BaseModel):
    machine_id: str
    metric_date: date
    avg_oee: float
    min_oee: float
    max_oee: float
    avg_availability: float
    avg_performance: float
    avg_quality: float
    period_count: int

    class Config:
        from_attributes = True


class OEETrendResponse(BaseModel):
    machine_id: str
    daily_metrics: List[OEESummaryResponse]
    trend_direction: str  # IMPROVING, STABLE, DECLINING
    days_below_target: int
    target_oee_percent: float = 70.0


# ============================================================================
# DOWNTIME EVENT MODELS
# ============================================================================
class RecordDowntimeEventRequest(BaseModel):
    machine_id: str = Field(..., min_length=1, max_length=100)
    event_start: datetime
    event_end: Optional[datetime] = None
    downtime_category: DowntimeCategoryEnum
    downtime_reason: Optional[str] = Field(None, max_length=255)
    root_cause_description: Optional[str] = Field(None, max_length=2000)
    severity_level: int = Field(1, ge=1, le=5)
    is_scheduled: bool = False
    estimated_loss_units: int = Field(0, ge=0)


class DowntimeEventResponse(BaseModel):
    event_id: int
    machine_id: str
    area_name: Optional[str]
    shift_name: Optional[str]
    event_start: datetime
    event_end: Optional[datetime]
    duration_minutes: int
    downtime_category: str
    downtime_reason: Optional[str]
    severity_level: int
    is_scheduled: bool
    estimated_loss_units: int
    resolved: bool
    created_date: datetime

    class Config:
        from_attributes = True


class DowntimeAnalysisResponse(BaseModel):
    downtime_category: str
    event_count: int
    total_downtime_minutes: int
    avg_downtime_minutes: float
    total_loss_units: int
    avg_severity: float


class DowntimeListResponse(BaseModel):
    total_events: int
    unresolved_count: int
    events: List[DowntimeEventResponse]


# ============================================================================
# PERFORMANCE ISSUE MODELS
# ============================================================================
class RecordPerformanceIssueRequest(BaseModel):
    machine_id: str = Field(..., min_length=1, max_length=100)
    product_id: Optional[str] = Field(None, max_length=100)
    issue_date: date
    issue_time: Optional[datetime] = None
    expected_cycle_time_sec: float = Field(..., gt=0)
    actual_cycle_time_sec: float = Field(..., gt=0)
    issue_type: str = Field(..., min_length=1, max_length=100)
    issue_severity: int = Field(1, ge=1, le=5)
    suspected_cause: Optional[str] = Field(None, max_length=255)
    corrective_action: Optional[str] = Field(None, max_length=2000)


class PerformanceIssueResponse(BaseModel):
    issue_id: int
    machine_id: str
    product_id: Optional[str]
    issue_date: date
    expected_cycle_time_sec: float
    actual_cycle_time_sec: float
    speed_loss_percent: float
    issue_type: str
    issue_severity: int
    suspected_cause: Optional[str]
    resolved: bool
    created_date: datetime

    class Config:
        from_attributes = True


# ============================================================================
# QUALITY ISSUE MODELS
# ============================================================================
class RecordQualityIssueRequest(BaseModel):
    machine_id: str = Field(..., min_length=1, max_length=100)
    product_id: str = Field(..., min_length=1, max_length=100)
    batch_id: Optional[int] = None
    issue_date: date
    detected_time: Optional[datetime] = None
    defect_type: str = Field(..., min_length=1, max_length=100)
    defect_description: Optional[str] = Field(None, max_length=2000)
    units_affected: int = Field(1, ge=1)
    units_reworked: int = Field(0, ge=0)
    units_scrapped: int = Field(0, ge=0)
    severity_level: int = Field(1, ge=1, le=5)
    customer_impact: bool = False
    root_cause: Optional[str] = Field(None, max_length=255)
    corrective_action: Optional[str] = Field(None, max_length=2000)


class QualityIssueResponse(BaseModel):
    quality_issue_id: int
    machine_id: str
    product_id: str
    issue_date: date
    defect_type: str
    units_affected: int
    units_reworked: int
    units_scrapped: int
    severity_level: int
    customer_impact: bool
    root_cause: Optional[str]
    resolved: bool
    created_date: datetime

    class Config:
        from_attributes = True


class QualityIssueListResponse(BaseModel):
    total_issues: int
    unresolved_count: int
    critical_issues: int
    issues: List[QualityIssueResponse]


# ============================================================================
# EQUIPMENT HEALTH MODEL
# ============================================================================
class EquipmentHealthResponse(BaseModel):
    machine_id: str
    health_score: float  # 0-100
    days_monitored: int
    days_since_last_metric: int
    active_issues: int
    below_target_days: int
    status: str  # HEALTHY, WARNING, CRITICAL

    class Config:
        from_attributes = True


class EquipmentHealthListResponse(BaseModel):
    total_machines: int
    healthy_count: int
    warning_count: int
    critical_count: int
    machines: List[EquipmentHealthResponse]
