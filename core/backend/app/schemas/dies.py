"""
Esquemas Pydantic para la gestión de troqueles (dies).
Define los modelos de entrada/salida para las operaciones CRUD de troqueles.
"""

from datetime import datetime, date
from enum import Enum
from typing import Any, Optional, List, Dict
from uuid import UUID

from pydantic import BaseModel, Field, ConfigDict, field_validator

from app.schemas.common import AuditMixin
from app.schemas.base_schemas import CompanyMixin


# --- Enumeraciones ---

class DieStatusEnum(str, Enum):
    # Alineado EXACTO con CHECK ck_dies_status (forense 2026-06-25): solo estos 6 valores.
    ACTIVE = "active"
    DESIGN = "design"
    MANUFACTURING = "manufacturing"
    MAINTENANCE = "maintenance"
    RETIRED = "retired"
    SCRAPPED = "scrapped"


class MaintenanceTypeEnum(str, Enum):
    """Tipos de mantenimiento preventivo (FASE 2)."""
    SHARPEN = "sharpen"
    INSPECTION = "inspection"
    REPAIR = "repair"
    REWORK = "rework"
    COMPREHENSIVE = "comprehensive"


class AlertLevelEnum(str, Enum):
    """Niveles de alerta de desgaste (FASE 2)."""
    LOW = "LOW"
    MEDIUM = "MEDIUM"
    HIGH = "HIGH"
    CRITICAL = "CRITICAL"


# Máquina de estados para transiciones válidas (FASE 2)
VALID_DIE_TRANSITIONS: Dict[str, set] = {
    "design": {"manufacturing", "abandoned"},
    "manufacturing": {"design", "active", "failed"},
    "active": {"maintenance", "retired", "scrapped"},
    "maintenance": {"active", "retired", "scrapped"},
    "retired": {"scrapped"},
    "scrapped": set(),  # Terminal state
}


# --- Esquemas Base ---

class DieBase(BaseModel):
    process_type_id: UUID = Field(description="ID del tipo de proceso")
    press_line_id: Optional[UUID] = Field(default=None, description="ID de la línea de prensa")
    shut_height_mm: Optional[float] = Field(default=None, ge=0)
    strip_width_mm: Optional[float] = Field(default=None, ge=0)
    progression_mm: Optional[float] = Field(default=None, ge=0)
    num_stages: Optional[int] = Field(default=None, ge=1)
    status: Optional[DieStatusEnum] = Field(default=DieStatusEnum.ACTIVE)
    notes: Optional[str] = Field(default=None, max_length=2000)


class DieCreate(CompanyMixin):
    """Create new die/tool with company isolation (RLS enforced).

    Fields:
        process_type_id: Process type UUID
        press_line_id: Press/line UUID (optional)
        shut_height_mm: Shut height (mm, optional, non-negative)
        strip_width_mm: Strip width (mm, optional, non-negative)
        progression_mm: Progression (mm, optional, non-negative)
        num_stages: Number of stages (optional, positive)
        status: Die status (active, design, manufacturing, maintenance, retired, scrapped)
        notes: Notes (optional, max 2000 chars)
        die_number: Die number (auto-generated if empty, optional)
        company_id: Company isolation (RLS enforced)
    """
    process_type_id: UUID = Field(..., description="Process type UUID")
    press_line_id: Optional[UUID] = Field(default=None, description="Press line UUID")
    shut_height_mm: Optional[float] = Field(default=None, ge=0)
    strip_width_mm: Optional[float] = Field(default=None, ge=0)
    progression_mm: Optional[float] = Field(default=None, ge=0)
    num_stages: Optional[int] = Field(default=None, ge=1)
    status: Optional[DieStatusEnum] = Field(default=DieStatusEnum.ACTIVE)
    notes: Optional[str] = Field(default=None, max_length=2000)
    die_number: Optional[str] = Field(default=None, max_length=30, description="Die number (auto-generated if empty)")

    model_config = ConfigDict(from_attributes=True)


class DieUpdate(BaseModel):
    process_type_id: Optional[UUID] = None
    press_line_id: Optional[UUID] = None
    shut_height_mm: Optional[float] = Field(default=None, ge=0)
    strip_width_mm: Optional[float] = Field(default=None, ge=0)
    progression_mm: Optional[float] = Field(default=None, ge=0)
    num_stages: Optional[int] = Field(default=None, ge=1)
    status: Optional[DieStatusEnum] = None
    notes: Optional[str] = Field(default=None, max_length=2000)


# --- Esquemas de Respuesta ---

class DieResponse(BaseModel):
    id: Any
    company_id: int
    die_number: str
    process_type_id: Optional[Any] = None
    press_line_id: Optional[Any] = None
    status: str
    num_stages: Optional[int] = None
    shut_height_mm: Optional[float] = None
    strip_width_mm: Optional[float] = None
    progression_mm: Optional[float] = None
    current_strokes: int = 0
    total_strokes_lifetime: int = 0
    last_maintenance_date: Optional[Any] = None
    next_maintenance_due: Optional[Any] = None
    notes: Optional[str] = None
    created_at: Optional[Any] = None
    modified_at: Optional[Any] = None
    model_config = {"from_attributes": True}


# --- Esquemas BOM ---

class DieBomCreate(BaseModel):
    component_def_id: UUID = Field(description="ID del componente (die_components)")
    stage_number: int = Field(default=1, ge=1, description="Número de etapa")
    position_in_stage: Optional[str] = Field(default=None, max_length=20)
    quantity_required: int = Field(default=1, ge=1)
    is_critical: bool = Field(default=False)
    notes: Optional[str] = Field(default=None, max_length=500)


class DieBomUpdate(BaseModel):
    component_def_id: Optional[UUID] = None
    stage_number: Optional[int] = Field(default=None, ge=1)
    position_in_stage: Optional[str] = Field(default=None, max_length=20)
    quantity_required: Optional[int] = Field(default=None, ge=1)
    is_critical: Optional[bool] = None
    notes: Optional[str] = Field(default=None, max_length=500)


class DieListItem(BaseModel):
    id: Any
    company_id: Any
    die_number: str
    process_type_name: Optional[str] = None
    press_line_name: Optional[str] = None
    status: str
    current_strokes: int = 0
    total_strokes_lifetime: int = 0
    num_stages: Optional[int] = None
    last_maintenance_date: Optional[Any] = None
    next_maintenance_due: Optional[Any] = None
    created_at: Optional[Any] = None
    modified_at: Optional[Any] = None
    model_config = {"from_attributes": True}


# --- Esquemas de Attachments ---

class DieAttachmentFileTypeEnum(str, Enum):
    PDF = "pdf"
    DWG = "dwg"
    DXF = "dxf"
    JPG = "jpg"
    JPEG = "jpeg"
    PNG = "png"
    STEP = "step"
    STP = "stp"


class DieAttachmentCreate(BaseModel):
    file_type: DieAttachmentFileTypeEnum = Field(description="Tipo de archivo (pdf, dwg, dxf, jpg, png, step, stp)")


class DieAttachmentResponse(BaseModel):
    id: UUID
    die_id: UUID
    file_path: str = Field(description="Ruta relativa del archivo")
    file_type: str
    original_filename: str
    uploaded_by: str = Field(description="staff_id del usuario que subió")
    uploaded_at: datetime
    is_active: bool = True

    model_config = {"from_attributes": True}


# ============================================================================
# FASE 2 — NUEVOS SCHEMAS (Stats, Wear, Cost, Clone, Transition, Maintenance)
# ============================================================================

# --- ENDPOINT 1: GET /api/v1/dies/stats ---

class DieStatsResponse(BaseModel):
    """Agregados de troqueles (KPIs) - RLS fail-closed."""
    company_id: UUID
    active_count: int = Field(ge=0, description="Troqueles activos")
    maintenance_count: int = Field(ge=0, description="En mantenimiento")
    retired_count: int = Field(ge=0, description="Retirados")
    scrapped_count: int = Field(ge=0, description="Chatarra")
    total_cost_usd: float = Field(ge=0, description="Costo total USD")
    avg_lifespan_days: float = Field(ge=0, description="Vida media días")
    total_strokes_lifetime: int = Field(ge=0, description="Total golpes históricos")
    avg_strokes_per_die: float = Field(ge=0, description="Promedio golpes/troquel")
    last_updated: datetime = Field(description="Timestamp cálculo")
    period: Dict[str, str] = Field(description="Rango fechas {from, to}")

    model_config = ConfigDict(json_encoders={datetime: lambda v: v.isoformat()})


# --- ENDPOINT 2: GET /api/v1/dies/{id}/wear-status ---

class DieWearStatusResponse(BaseModel):
    """Estado de desgaste del troquel + ETA mantenimiento."""
    die_id: UUID
    die_number: str
    wear_percent: float = Field(ge=0, le=100, description="Desgaste (%)")
    cops_remaining: int = Field(ge=0, description="Vidas útiles restantes")
    days_remaining: int = Field(ge=0, description="Días hasta mantenimiento")
    next_maintenance_date: datetime
    strokes_since_last_maintenance: int = Field(ge=0)
    total_strokes_limit: int = Field(ge=1)
    status: str
    alert_level: AlertLevelEnum
    recommendations: List[str] = Field(default_factory=list)

    model_config = ConfigDict(json_encoders={datetime: lambda v: v.isoformat()})


# --- ENDPOINT 3: GET /api/v1/dies/{id}/cost-summary ---

class DieCostBreakdown(BaseModel):
    """Desglose descriptivo de costo."""
    material: str = Field(description="Material y cantidad")
    manufacturing: str = Field(description="Proceso de fabricación")
    maintenance: str = Field(description="Historial de mantenimiento")


class DieCostSummaryResponse(BaseModel):
    """Resumen de costo del troquel."""
    die_id: UUID
    die_number: str
    material_cost_usd: float = Field(ge=0)
    manufacturing_cost_usd: float = Field(ge=0)
    maintenance_cost_usd: float = Field(ge=0)
    total_cost_usd: float = Field(ge=0)
    cost_per_stroke_usd: float = Field(ge=0)
    cost_per_cop_usd: float = Field(ge=0)
    breakdown: DieCostBreakdown


# --- ENDPOINT 4: POST /api/v1/dies/{id}/clone ---

class DieCloneRequest(BaseModel):
    """Request para clonar troquel."""
    new_smart_code: str = Field(
        ...,
        pattern=r'^[MC]-\d{4,5}$',
        description="Formato M-NNNN o M-NNNNN"
    )
    clone_components: bool = Field(default=True)
    notes_suffix: Optional[str] = Field(default=None, max_length=500)

    @field_validator("new_smart_code")
    @classmethod
    def validate_smart_code_format(cls, v: str) -> str:
        """Valida formato [MC]-NNNN."""
        if not v or len(v) < 6:
            raise ValueError("smart_code too short")
        if v[0] not in ["M", "C"]:
            raise ValueError("smart_code must start with M or C")
        if v[1] != "-":
            raise ValueError("smart_code format must be [MC]-NNNN")
        return v


class DieClonedComponent(BaseModel):
    """Componente clonado."""
    component_def_id: UUID
    component_name: str
    quantity_required: int = Field(ge=1)


class DieCloneResponse(BaseModel):
    """Response: troquel clonado."""
    new_die_id: UUID
    new_smart_code: str
    source_die_id: UUID
    source_smart_code: str
    cloned_components_count: int = Field(ge=0)
    cloned_components: List[DieClonedComponent] = Field(default_factory=list)


# --- ENDPOINT 5: POST /api/v1/dies/{id}/status-transition ---

class DieStatusTransitionRequest(BaseModel):
    """Request: cambiar estado del troquel (máquina de estados)."""
    new_status: str = Field(
        ...,
        pattern=r'^(design|manufacturing|active|maintenance|retired|scrapped)$'
    )
    justification: str = Field(min_length=10, max_length=1000)

    @field_validator("new_status")
    @classmethod
    def validate_status(cls, v: str) -> str:
        """Valida que sea un status válido."""
        valid_statuses = {"design", "manufacturing", "active", "maintenance", "retired", "scrapped"}
        if v not in valid_statuses:
            raise ValueError(f"Invalid status: {v}")
        return v

    @field_validator("justification")
    @classmethod
    def validate_justification(cls, v: str) -> str:
        """Valida que no contenga patrones SQL injection."""
        forbidden = ["'", '"', ";", "--", "/*", "*/", "xp_", "sp_"]
        v_lower = v.lower()
        for pattern in forbidden:
            if pattern in v_lower:
                raise ValueError(f"Invalid character in justification: {pattern}")
        return v


class DieStatusTransitionResponse(BaseModel):
    """Response: transición realizada."""
    die_id: UUID
    die_number: str
    previous_status: str
    new_status: str
    transition_timestamp: datetime
    justification: str
    transitioned_by: str

    model_config = ConfigDict(json_encoders={datetime: lambda v: v.isoformat()})


# --- ENDPOINT 6: PUT /api/v1/dies/{id}/maintenance-plan ---

class DieMaintenancePlanRequest(BaseModel):
    """Request: actualizar plan de mantenimiento preventivo."""
    next_maintenance_date: datetime = Field(description="ISO 8601 UTC")
    maintenance_interval_days: int = Field(ge=1, le=365)
    maintenance_type: MaintenanceTypeEnum

    @field_validator("next_maintenance_date")
    @classmethod
    def validate_future_date(cls, v: datetime) -> datetime:
        """Valida que la fecha sea futura."""
        from datetime import timezone
        now_utc = datetime.now(timezone.utc)
        if v <= now_utc:
            raise ValueError("next_maintenance_date must be in the future")
        return v


class DieMaintenancePlanPrevious(BaseModel):
    """Plan anterior."""
    next_maintenance_date: Optional[datetime] = None
    maintenance_interval_days: Optional[int] = None

    model_config = ConfigDict(json_encoders={datetime: lambda v: v.isoformat() if v else None})


class DieMaintenancePlanUpdated(BaseModel):
    """Plan nuevo."""
    next_maintenance_date: datetime
    maintenance_interval_days: int
    maintenance_type: MaintenanceTypeEnum

    model_config = ConfigDict(json_encoders={datetime: lambda v: v.isoformat()})


class DieMaintenancePlanResponse(BaseModel):
    """Response: plan actualizado."""
    die_id: UUID
    die_number: str
    previous_maintenance_plan: DieMaintenancePlanPrevious
    updated_plan: DieMaintenancePlanUpdated
    updated_at: datetime
    updated_by: str

    model_config = ConfigDict(json_encoders={datetime: lambda v: v.isoformat()})


# ============================================================================
# VALIDACIONES COMPARTIDAS (HELPERS)
# ============================================================================

def validate_rls_company_id(company_id: UUID, current_user: dict) -> None:
    """Helper para validar RLS company_id."""
    from app.exceptions import RLSViolation

    user_company_id = current_user.get("company_id")
    user_security_level = current_user.get("security_level", 0)

    # L6 (DEITY) bypassa RLS
    if user_security_level >= 6:
        return

    if str(company_id) != str(user_company_id):
        raise RLSViolation(
            resource_id=str(company_id),
            user_company_id=str(user_company_id)
        )


def validate_state_transition(current_status: str, new_status: str) -> None:
    """Helper para validar transiciones de estado."""
    from app.exceptions import WorkflowStateError

    if new_status not in VALID_DIE_TRANSITIONS.get(current_status, set()):
        valid_transitions = list(VALID_DIE_TRANSITIONS.get(current_status, set()))
        raise WorkflowStateError(
            current_state=current_status,
            requested_state=new_status,
            valid_transitions=valid_transitions
        )
