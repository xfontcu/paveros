"""
GAP 10 Schemas - Digital Thread: Supply Chain & Production Traceability
Pydantic models for thread links, shift handovers, capabilities, parameters
"""

from pydantic import BaseModel, Field, validator, ConfigDict
from typing import Optional, List
from datetime import datetime, date
from enum import Enum
from uuid import UUID


# ============================================================================
# ENUMS
# ============================================================================
class LinkTypeEnum(str, Enum):
    PRODUCES = "PRODUCES"
    REQUIRES = "REQUIRES"
    FEEDS = "FEEDS"
    DEPENDS_ON = "DEPENDS_ON"
    MONITORS = "MONITORS"
    CONTAINS = "CONTAINS"


class EntityTypeEnum(str, Enum):
    MACHINE = "MACHINE"
    DIE = "DIE"
    PRODUCT = "PRODUCT"
    SUPPLIER = "SUPPLIER"
    WORKORDER = "WORKORDER"
    MATERIAL = "MATERIAL"


class CapabilityTypeEnum(str, Enum):
    CAN_PRODUCE = "CAN_PRODUCE"
    PREFERRED = "PREFERRED"
    CERTIFIED = "CERTIFIED"
    RESTRICTED = "RESTRICTED"
    PROHIBITED = "PROHIBITED"


class SkillLevelEnum(str, Enum):
    ENTRY = "ENTRY"
    INTERMEDIATE = "INTERMEDIATE"
    ADVANCED = "ADVANCED"
    EXPERT = "EXPERT"


# ============================================================================
# THREAD LINK MODELS
# ============================================================================
class CreateThreadLinkRequest(BaseModel):
    source_entity_type: EntityTypeEnum
    source_entity_id: str = Field(..., min_length=1, max_length=100)
    source_entity_name: Optional[str] = Field(None, max_length=255)
    target_entity_type: EntityTypeEnum
    target_entity_id: str = Field(..., min_length=1, max_length=100)
    target_entity_name: Optional[str] = Field(None, max_length=255)
    link_type: LinkTypeEnum
    link_strength: float = Field(1.0, ge=0.0, le=1.0)
    is_critical: bool = False


class ThreadLinkResponse(BaseModel):
    link_id: int
    source_entity_type: str
    source_entity_id: str
    source_entity_name: Optional[str]
    target_entity_type: str
    target_entity_id: str
    target_entity_name: Optional[str]
    link_type: str
    link_strength: float
    is_critical: bool
    execution_count: int
    last_executed: Optional[datetime]
    created_date: datetime

    model_config = ConfigDict(from_attributes=True)


class ThreadGraphResponse(BaseModel):
    total_links: int
    critical_paths: int
    links: List[ThreadLinkResponse]


# ============================================================================
# SHIFT HANDOVER MODELS
# ============================================================================
class CreateShiftHandoverRequest(BaseModel):
    handover_date: date
    from_shift: str = Field(..., min_length=1, max_length=50)
    to_shift: str = Field(..., min_length=1, max_length=50)
    area_name: Optional[str] = Field(None, max_length=100)
    machines_running: int = Field(0, ge=0)
    machines_down: int = Field(0, ge=0)
    open_incidents: int = Field(0, ge=0)
    production_summary: Optional[str] = Field(None, max_length=2000)
    issues_notes: Optional[str] = Field(None, max_length=2000)


class ShiftHandoverResponse(BaseModel):
    handover_id: int
    handover_date: date
    from_shift: str
    to_shift: str
    area_name: Optional[str]
    machines_running: int
    machines_down: int
    open_incidents: int
    production_summary: Optional[str]
    issues_notes: Optional[str]
    acknowledged: bool
    acknowledged_by: Optional[str]
    acknowledged_date: Optional[datetime]
    created_by: Optional[str]
    created_date: datetime

    model_config = ConfigDict(from_attributes=True)


class ShiftHandoverListResponse(BaseModel):
    total: int
    unacknowledged_count: int
    handovers: List[ShiftHandoverResponse]


# ============================================================================
# MACHINE CAPABILITY MODELS
# ============================================================================
class CreateMachineCapabilityRequest(BaseModel):
    machine_id: str = Field(..., min_length=1, max_length=100)
    product_id: str = Field(..., min_length=1, max_length=100)
    die_id: Optional[str] = Field(None, max_length=100)
    capability_type: CapabilityTypeEnum
    max_strokes_per_hour: Optional[int] = Field(None, ge=0)
    cycle_time_seconds: Optional[float] = Field(None, ge=0.0)
    scrap_rate_percent: Optional[float] = Field(None, ge=0.0, le=100.0)
    oee_baseline: Optional[float] = Field(None, ge=0.0, le=100.0)
    operator_skill_required: Optional[SkillLevelEnum] = None
    certified_date: Optional[date] = None


class MachineCapabilityResponse(BaseModel):
    capability_id: int
    machine_id: str
    product_id: str
    die_id: Optional[str]
    capability_type: str
    max_strokes_per_hour: Optional[int]
    oee_baseline: Optional[float]
    operator_skill_required: Optional[str]
    certified_date: Optional[date]
    is_active: bool
    created_date: datetime

    model_config = ConfigDict(from_attributes=True)


class MachineCapabilityListResponse(BaseModel):
    machine_id: str
    total_capabilities: int
    capabilities: List[MachineCapabilityResponse]


# ============================================================================
# PROCESS PARAMETER MODELS
# ============================================================================
class CreateProcessParameterRequest(BaseModel):
    machine_id: str = Field(..., min_length=1, max_length=100)
    param_name: str = Field(..., min_length=1, max_length=100)
    param_unit: Optional[str] = Field(None, max_length=20)
    category: Optional[str] = Field(None, max_length=100)
    nominal_value: float
    tolerance_plus: float = Field(..., gt=0)
    tolerance_minus: float = Field(..., gt=0)
    min_value: Optional[float] = None
    max_value: Optional[float] = None
    is_critical: bool = False
    is_monitored: bool = True
    monitoring_frequency_sec: Optional[int] = Field(None, ge=1)


class ProcessParameterResponse(BaseModel):
    param_id: int
    machine_id: str
    param_name: str
    param_unit: Optional[str]
    category: Optional[str]
    nominal_value: float
    tolerance_plus: float
    tolerance_minus: float
    min_value: Optional[float]
    max_value: Optional[float]
    is_critical: bool
    is_monitored: bool
    is_active: bool
    created_date: datetime

    model_config = ConfigDict(from_attributes=True)


class ProcessParameterListResponse(BaseModel):
    machine_id: str
    total_parameters: int
    critical_parameters: int
    parameters: List[ProcessParameterResponse]


# ============================================================================
# SYSTEM CENSUS MODEL
# ============================================================================
class SystemCensusResponse(BaseModel):
    total_tables: int
    total_schemas: int
    total_indexes: int
    total_triggers: int
    total_views: int
    total_procedures: int
    total_sequences: int
    total_identities: int
    db_size_mb: Optional[int]

    model_config = ConfigDict(from_attributes=True)
