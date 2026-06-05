"""
GAP 1 Schemas - Advanced Reporting + BI System
Business Intelligence metrics and analytics models
"""

from pydantic import BaseModel, Field, model_validator, ConfigDict
from typing import Optional, List
from datetime import datetime, date
from enum import Enum


# ============================================================================
# ENUMS
# ============================================================================
class MetricTypeEnum(str, Enum):
    QUALITY = "QUALITY"
    PRODUCTION = "PRODUCTION"
    SUPPLIER = "SUPPLIER"
    TRACEABILITY = "TRACEABILITY"
    EXECUTIVE = "EXECUTIVE"


class PerformanceTierEnum(str, Enum):
    GOLD = "GOLD"
    SILVER = "SILVER"
    BRONZE = "BRONZE"
    AT_RISK = "AT_RISK"


class AlertTypeEnum(str, Enum):
    CRITICAL = "CRITICAL"
    WARNING = "WARNING"
    INFO = "INFO"


# ============================================================================
# QUALITY METRICS MODELS
# ============================================================================
class QualityDailyMetric(BaseModel):
    metric_date: date
    total_ncr_count: int
    critical_ncr_count: int
    warning_ncr_count: int
    critical_percentage: float
    affected_users: int
    avg_response_minutes: int
    actions_taken: int
    action_rate_percentage: float

    model_config = ConfigDict(from_attributes=True)


class QualityReportRequest(BaseModel):
    start_date: date
    end_date: date
    include_trends: bool = True
    include_details: bool = False

    @model_validator(mode="after")
    def validate_date_range(self):
        if self.start_date and self.end_date and self.end_date < self.start_date:
            raise ValueError("end_date must be after start_date")
        return self

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "start_date": "2026-04-09",
                "end_date": "2026-05-09",
                "include_trends": True,
                "include_details": False
            }
        }
    )

class QualityReportResponse(BaseModel):
    report_date: datetime
    company_id: str
    metric_type: MetricTypeEnum
    daily_metrics: List[QualityDailyMetric]
    summary: dict = Field(default_factory=dict)
    trend_analysis: Optional[dict] = None

    model_config = ConfigDict(from_attributes=True)


# ============================================================================
# PRODUCTION ANALYTICS MODELS
# ============================================================================
class ProductionDaily(BaseModel):
    production_date: date
    status: str
    order_count: int
    total_planned_qty: int
    completion_metric: Optional[datetime] = None
    active_operators: int

    model_config = ConfigDict(from_attributes=True)


class ProductionAnalyticsRequest(BaseModel):
    days_back: int = Field(default=30, ge=1, le=365)
    include_forecast: bool = False
    granularity: str = Field(default="daily", pattern="^(hourly|daily|weekly)$")

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "days_back": 30,
                "include_forecast": False,
                "granularity": "daily"
            }
        }
    )

class ProductionAnalyticsResponse(BaseModel):
    report_date: datetime
    company_id: str
    analytics_period_days: int
    production_data: List[ProductionDaily]
    kpi_summary: dict = Field(default_factory=dict)
    forecast: Optional[dict] = None

    model_config = ConfigDict(from_attributes=True)


# ============================================================================
# SUPPLIER PERFORMANCE MODELS
# ============================================================================
class SupplierPerformanceRecord(BaseModel):
    supplier_id: str
    supplier_name: str
    avg_score: float = Field(..., ge=0, le=100)
    performance_tier: PerformanceTierEnum
    score_records: int
    last_evaluation: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


class SupplierPerformanceRequest(BaseModel):
    limit: int = Field(default=100, ge=1, le=500)
    min_tier: Optional[PerformanceTierEnum] = None
    sort_by: str = Field(default="score", pattern="^(score|name|recent)$")

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "limit": 100,
                "min_tier": "SILVER",
                "sort_by": "score"
            }
        }
    )

class SupplierPerformanceResponse(BaseModel):
    report_date: datetime
    company_id: str
    total_suppliers: int
    suppliers: List[SupplierPerformanceRecord]
    tier_distribution: dict = Field(default_factory=dict)

    model_config = ConfigDict(from_attributes=True)


# ============================================================================
# TRACEABILITY ANALYTICS MODELS
# ============================================================================
class TraceabilityDaily(BaseModel):
    trace_date: date
    event_type: str
    event_count: int
    unique_batches: int
    machines_involved: int
    operators_involved: int
    avg_processed_qty: float
    avg_defect_qty: float
    defect_rate_pct: float

    model_config = ConfigDict(from_attributes=True)


class TraceabilityAnalyticsRequest(BaseModel):
    days_back: int = Field(default=30, ge=1, le=365)
    event_types: Optional[List[str]] = None
    include_impact_analysis: bool = False

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "days_back": 30,
                "event_types": ["PROCESSED", "INSPECTED", "SHIPPED"],
                "include_impact_analysis": False
            }
        }
    )

class TraceabilityAnalyticsResponse(BaseModel):
    report_date: datetime
    company_id: str
    analytics_period_days: int
    traceability_data: List[TraceabilityDaily]
    defect_analysis: dict = Field(default_factory=dict)
    impact_analysis: Optional[dict] = None

    model_config = ConfigDict(from_attributes=True)


# ============================================================================
# EXECUTIVE SUMMARY MODELS
# ============================================================================
class ExecutiveSummaryMetrics(BaseModel):
    company_name: str
    days_in_period: int
    # Production
    completed_orders: int
    completion_rate_pct: float
    # Quality
    critical_issues: int
    resolved_issues: int
    # Supplier
    gold_suppliers: int
    at_risk_suppliers: int

    model_config = ConfigDict(from_attributes=True)


class ExecutiveSummaryRequest(BaseModel):
    include_forecast: bool = False
    include_recommendations: bool = True
    theme: str = Field(default="light", pattern="^(light|dark)$")

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "include_forecast": False,
                "include_recommendations": True,
                "theme": "light"
            }
        }
    )

class ExecutiveSummaryResponse(BaseModel):
    report_date: datetime
    company_id: str
    summary: ExecutiveSummaryMetrics
    alerts: List[dict] = Field(default_factory=list)
    recommendations: Optional[List[str]] = None
    kpi_status: dict = Field(default_factory=dict)

    model_config = ConfigDict(from_attributes=True)


# ============================================================================
# DASHBOARD EXPORT MODELS
# ============================================================================
class DashboardExportRequest(BaseModel):
    report_type: MetricTypeEnum
    format: str = Field(default="json", pattern="^(json|csv|pdf|excel)$")
    include_charts: bool = False
    include_raw_data: bool = True

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "report_type": "QUALITY",
                "format": "excel",
                "include_charts": True,
                "include_raw_data": True
            }
        }
    )

class DashboardExportResponse(BaseModel):
    export_id: str
    report_type: MetricTypeEnum
    format: str
    file_size_bytes: int
    created_at: datetime
    expires_at: datetime
    download_url: str

    model_config = ConfigDict(from_attributes=True)


# ============================================================================
# BATCH METRICS REQUEST
# ============================================================================
class BatchMetricsRequest(BaseModel):
    metric_types: List[MetricTypeEnum]
    date_from: date
    date_to: date
    group_by: str = Field(default="daily", pattern="^(hourly|daily|weekly|monthly)$")

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "metric_types": ["QUALITY", "PRODUCTION"],
                "date_from": "2026-04-09",
                "date_to": "2026-05-09",
                "group_by": "daily"
            }
        }
    )

class BatchMetricsResponse(BaseModel):
    batch_id: str
    created_at: datetime
    metric_types: List[MetricTypeEnum]
    total_records: int
    data: dict = Field(default_factory=dict)
    processing_time_ms: int

    model_config = ConfigDict(from_attributes=True)
