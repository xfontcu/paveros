"""
GAP 4 Schemas - Supplier Qualification + Dynamic Scoring
Weighted scoring: quality 40%, on-time 30%, price 20%, compliance 10%
"""

from pydantic import BaseModel, Field, field_validator, model_validator, ConfigDict
from typing import Optional, List
from datetime import datetime
from enum import Enum
from uuid import UUID


# ============================================================================
# ENUMS
# ============================================================================
class AlertTypeEnum(str, Enum):
    QUALITY_DROP = "QUALITY_DROP"
    ON_TIME_MISS = "ON_TIME_MISS"
    PRICE_INCREASE = "PRICE_INCREASE"
    COMPLIANCE_AUDIT = "COMPLIANCE_AUDIT"
    OVERALL_SCORE = "OVERALL_SCORE"


class SeverityLevelEnum(str, Enum):
    CRITICAL = "CRITICAL"
    WARNING = "WARNING"
    INFO = "INFO"


class PerformanceTierEnum(str, Enum):
    GOLD = "GOLD"
    SILVER = "SILVER"
    BRONZE = "BRONZE"
    AT_RISK = "AT_RISK"


class ChangeReasonEnum(str, Enum):
    MANUAL_ADJUSTMENT = "manual_adjustment"
    AUDIT_RESULT = "audit_result"
    DELIVERY_METRIC = "delivery_metric"
    AUTO_CALC = "auto_calc"


# ============================================================================
# REQUEST MODELS
# ============================================================================
class CreateScoringRuleRequest(BaseModel):
    rule_name: str = Field(..., min_length=3, max_length=255, description="Name of scoring rule")
    description: Optional[str] = Field(None, max_length=1000)
    weight_quality: float = Field(default=40.0, ge=0, le=100, description="Quality weight %")
    weight_on_time: float = Field(default=30.0, ge=0, le=100, description="On-time weight %")
    weight_price: float = Field(default=20.0, ge=0, le=100, description="Price weight %")
    weight_compliance: float = Field(default=10.0, ge=0, le=100, description="Compliance weight %")
    quality_threshold_min: float = Field(default=70.0, ge=0, le=100)
    quality_threshold_max: float = Field(default=100.0, ge=0, le=100)
    on_time_threshold_min: float = Field(default=85.0, ge=0, le=100)
    on_time_threshold_max: float = Field(default=100.0, ge=0, le=100)
    price_baseline: Optional[float] = Field(None, gt=0, description="Reference price for normalization")
    compliance_threshold_min: float = Field(default=90.0, ge=0, le=100)

    @field_validator('weight_quality', 'weight_on_time', 'weight_price', 'weight_compliance')
    @classmethod
    def validate_individual_weight(cls, v):
        if not (0 <= v <= 100):
            raise ValueError('Weight must be between 0 and 100')
        return v

    @model_validator(mode="after")
    def validate_weights_sum(self):
        weights_sum = (
            self.weight_quality +
            self.weight_on_time +
            self.weight_price +
            self.weight_compliance
        )
        if not abs(weights_sum - 100.0) < 0.01:
            raise ValueError(f'Weights must sum to 100% (got {weights_sum}%)')
        return self

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "rule_name": "Standard Q1-2026",
                "weight_quality": 40,
                "weight_on_time": 30,
                "weight_price": 20,
                "weight_compliance": 10,
                "quality_threshold_min": 70,
                "quality_threshold_max": 100
            }
        }
    )

class UpdateQualityIndicatorRequest(BaseModel):
    quality_score: float = Field(..., ge=0, le=100, description="Quality score [0,100]")
    on_time_delivery_pct: float = Field(..., ge=0, le=100, description="On-time delivery %")
    cost_index: float = Field(..., gt=0, description="Cost index (100=baseline)")
    compliance_rating: float = Field(..., ge=0, le=100, description="Compliance rating")

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "quality_score": 92.5,
                "on_time_delivery_pct": 96.0,
                "cost_index": 98.5,
                "compliance_rating": 94.0
            }
        }
    )

class CreateAlertThresholdRequest(BaseModel):
    supplier_id: UUID
    alert_type: AlertTypeEnum
    threshold_value: float = Field(..., ge=0, le=100)
    severity_level: SeverityLevelEnum
    escalation_emails: List[str] = Field(default=[], description="Email list for escalation")

    @field_validator('escalation_emails')
    @classmethod
    def validate_emails(cls, v):
        if not v:
            return v
        import re
        email_regex = r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'
        for email in v:
            if not re.match(email_regex, email):
                raise ValueError(f'Invalid email: {email}')
        return v

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "supplier_id": "550e8400-e29b-41d4-a716-446655440000",
                "alert_type": "QUALITY_DROP",
                "threshold_value": 80.0,
                "severity_level": "WARNING",
                "escalation_emails": ["qa@paver.es"]
            }
        }
    )

class CalculateScoresRequest(BaseModel):
    supplier_id: UUID
    trigger_reason: Optional[str] = Field(default="auto_calc")

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "supplier_id": "550e8400-e29b-41d4-a716-446655440000",
                "trigger_reason": "audit_result"
            }
        }
    )
# ============================================================================
# RESPONSE MODELS
# ============================================================================
class ScoringRuleResponse(BaseModel):
    scoring_rule_id: UUID
    company_id: UUID
    rule_name: str
    description: Optional[str]
    weight_quality: float
    weight_on_time: float
    weight_price: float
    weight_compliance: float
    quality_threshold_min: float
    quality_threshold_max: float
    on_time_threshold_min: float
    on_time_threshold_max: float
    price_baseline: Optional[float]
    compliance_threshold_min: float
    is_active: bool
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class QualityIndicatorResponse(BaseModel):
    indicator_id: UUID
    supplier_id: UUID
    supplier_name: Optional[str] = None
    quality_score: float
    on_time_delivery_pct: float
    cost_index: float
    compliance_rating: float
    weighted_score: float
    performance_tier: PerformanceTierEnum
    days_since_last_audit: Optional[int]
    certifications_count: int
    audit_findings_open: int
    last_calculated_at: datetime
    updated_at: datetime

    model_config = ConfigDict(
        from_attributes=True,
        json_schema_extra = {
            "example": {
                "indicator_id": "550e8400-e29b-41d4-a716-446655440001",
                "supplier_id": "550e8400-e29b-41d4-a716-446655440000",
                "supplier_name": "Supplier A",
                "quality_score": 92.5,
                "on_time_delivery_pct": 96.0,
                "cost_index": 98.5,
                "compliance_rating": 94.0,
                "weighted_score": 93.8,
                "performance_tier": "GOLD"
            }
        }
    )

class SupplierRankingItem(BaseModel):
    supplier_id: UUID
    supplier_name: str
    supplier_code: str
    weighted_score: float
    performance_tier: PerformanceTierEnum
    quality_score: float
    on_time_delivery_pct: float
    cost_index: float
    compliance_rating: float
    audit_findings_open: int
    last_calculated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class SupplierRankingResponse(BaseModel):
    total_suppliers: int
    suppliers: List[SupplierRankingItem]
    filters: dict = Field(default_factory=dict)

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "total_suppliers": 45,
                "suppliers": [
                    {
                        "supplier_id": "550e8400-e29b-41d4-a716-446655440000",
                        "supplier_name": "Supplier A",
                        "supplier_code": "SUP001",
                        "weighted_score": 96.2,
                        "performance_tier": "GOLD",
                        "quality_score": 97.0,
                        "on_time_delivery_pct": 98.5,
                        "cost_index": 102.0,
                        "compliance_rating": 95.0,
                        "audit_findings_open": 0,
                        "last_calculated_at": "2026-05-09T18:00:00"
                    }
                ]
            }
        }
    )

class AlertThresholdResponse(BaseModel):
    threshold_id: UUID
    supplier_id: UUID
    alert_type: AlertTypeEnum
    threshold_value: float
    severity_level: SeverityLevelEnum
    escalation_emails: List[str]
    is_active: bool
    triggered_count: int
    last_triggered_at: Optional[datetime]
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class ScoreHistoryItem(BaseModel):
    history_id: int
    weighted_score_before: Optional[float]
    weighted_score_after: float
    performance_tier_before: Optional[str]
    performance_tier_after: str
    change_reason: str
    triggered_at: datetime

    model_config = ConfigDict(from_attributes=True)


class SupplierTrendResponse(BaseModel):
    supplier_id: UUID
    supplier_name: str
    history: List[ScoreHistoryItem]
    current_score: float
    current_tier: PerformanceTierEnum
    trend_direction: str  # "UP", "DOWN", "STABLE"

    model_config = ConfigDict(
        json_schema_extra = {
            "example": {
                "supplier_id": "550e8400-e29b-41d4-a716-446655440000",
                "supplier_name": "Supplier A",
                "current_score": 93.8,
                "current_tier": "GOLD",
                "trend_direction": "UP",
                "history": []
            }
        }
    )

class CalculateScoresResponse(BaseModel):
    supplier_id: UUID
    weighted_score: float
    performance_tier: PerformanceTierEnum
    quality_score: float
    on_time_delivery_pct: float
    cost_index: float
    compliance_rating: float
    calculated_at: datetime
    message: str = "Scores calculated successfully"

    model_config = ConfigDict(
        from_attributes=True,
        json_schema_extra = {
            "example": {
                "supplier_id": "550e8400-e29b-41d4-a716-446655440000",
                "weighted_score": 93.8,
                "performance_tier": "GOLD",
                "quality_score": 92.5,
                "on_time_delivery_pct": 96.0,
                "cost_index": 98.5,
                "compliance_rating": 94.0,
                "calculated_at": "2026-05-09T18:30:00",
                "message": "Scores calculated successfully"
            }
        }
    )