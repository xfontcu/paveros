"""
Esquemas Pydantic para Ciclo de Vida — Proyectos, Factibilidad, Tryouts, Claims
Incidentes, Mejoras, Cola de Tareas, Modificaciones Troqueles (Migration 050)
"""

from typing import Optional
from datetime import date, datetime
from uuid import UUID
from pydantic import BaseModel, Field, ConfigDict


class ProjectCreate(BaseModel):
    """Create new project (new tool, die, or modification)."""
    company_id: UUID
    project_name: str = Field(..., min_length=1, max_length=200)
    customer_id: UUID
    project_type: str = Field(default="new_tool", max_length=30)
    priority: str = Field(default="normal", max_length=30)
    annual_volume_estimated: Optional[int] = Field(None, ge=0)
    sop_date: Optional[date] = None
    sales_rep_id: Optional[UUID] = None
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class ProjectUpdate(BaseModel):
    """Update project details."""
    project_name: Optional[str] = Field(None, min_length=1, max_length=200)
    status: Optional[str] = Field(None, max_length=30)
    priority: Optional[str] = Field(None, max_length=30)
    quotation_id: Optional[UUID] = None
    order_id: Optional[UUID] = None
    product_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    annual_volume_confirmed: Optional[int] = Field(None, ge=0)
    sop_date: Optional[date] = None
    eop_date: Optional[date] = None
    risk_level: Optional[str] = Field(None, max_length=30)
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class FeasibilityCreate(BaseModel):
    """Create feasibility study for project."""
    company_id: UUID
    project_id: UUID
    material_grade: Optional[str] = Field(None, max_length=50)
    part_thickness_min_mm: Optional[float] = Field(None, gt=0)
    part_thickness_max_mm: Optional[float] = Field(None, gt=0)
    press_tonnage_required: Optional[int] = Field(None, ge=0)
    num_stations_estimated: Optional[int] = Field(None, ge=1)
    overall_risk: str = Field(default="medium", max_length=30)
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class TryoutCreate(BaseModel):
    """Register a project tryout/sampling session."""
    company_id: UUID
    project_id: UUID
    die_id: UUID
    machine_id: Optional[UUID] = None
    tryout_number: int = Field(..., ge=1)
    tryout_type: str = Field(default="initial", max_length=30)
    planned_date: Optional[date] = None
    observations: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class ClaimCreate(BaseModel):
    """Create customer claim/complaint."""
    company_id: UUID
    customer_id: UUID
    project_id: Optional[UUID] = None
    claim_type: str = Field(..., min_length=1, max_length=50)
    severity: str = Field(default="minor", max_length=30)
    description: str = Field(..., min_length=1, max_length=2000)
    parts_affected: Optional[int] = Field(None, ge=0)
    customer_line_stop: bool = Field(default=False)

    model_config = ConfigDict(from_attributes=True)


class IncidentQuickCreate(BaseModel):
    """Quick incident/issue registration (3 buttons, PGO integration)."""
    company_id: UUID
    operator_id: UUID
    incident_category: str = Field(..., min_length=1, max_length=50)
    severity: str = Field(default="minor", max_length=30)
    description: str = Field(..., min_length=1, max_length=2000)
    machine_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    manufacturing_order_id: Optional[UUID] = None
    machine_stopped: bool = Field(default=False)

    model_config = ConfigDict(from_attributes=True)


class ThreeButtonStart(BaseModel):
    """Start session via 3-button panel (machine, die, order binding)."""
    company_id: UUID
    operator_id: UUID
    machine_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    manufacturing_order_id: Optional[UUID] = None
    session_type: str = Field(default="production", max_length=30)
    override_reason: Optional[str] = Field(default=None, max_length=500,
        description="Motivo de la desviacion L5 si el triple-check C7 falla (IATF 8.7)")

    model_config = ConfigDict(from_attributes=True)


class DieModificationCreate(BaseModel):
    """Request die modification/rework."""
    company_id: UUID
    die_id: UUID
    project_id: Optional[UUID] = None
    modification_type: str = Field(..., min_length=1, max_length=50)
    reason: str = Field(..., min_length=1, max_length=500)
    title: str = Field(..., min_length=1, max_length=200)
    description: str = Field(..., min_length=1, max_length=2000)
    origin_type: str = Field(default="internal", max_length=30)
    origin_ref: Optional[str] = Field(None, max_length=100)
    impact_on_dimensions: bool = Field(default=False)
    requires_customer_approval: bool = Field(default=False)
    requires_new_ppap: bool = Field(default=False)
    priority: str = Field(default="normal", max_length=30)
    estimated_hours: Optional[float] = Field(None, ge=0)
    estimated_cost_eur: Optional[float] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


class DieQualityIncidentCreate(BaseModel):
    """Register quality incident on die (wear, crack, etc)."""
    company_id: UUID
    die_id: UUID
    project_id: Optional[UUID] = None
    detection_point: str = Field(..., min_length=1, max_length=100)
    incident_type: str = Field(..., min_length=1, max_length=50)
    severity: str = Field(default="minor", max_length=30)
    description: str = Field(..., min_length=1, max_length=2000)
    parts_affected: Optional[int] = Field(None, ge=0)
    production_stopped: bool = Field(default=False)
    immediate_action: Optional[str] = Field(None, max_length=1000)

    model_config = ConfigDict(from_attributes=True)


class DieImprovementCreate(BaseModel):
    """Suggest die improvement (cost reduction, quality, cycle time)."""
    company_id: UUID
    die_id: UUID
    source_type: str = Field(..., min_length=1, max_length=50)
    source_description: str = Field(..., min_length=1, max_length=500)
    improvement_area: str = Field(..., min_length=1, max_length=100)
    title: str = Field(..., min_length=1, max_length=200)
    description: str = Field(..., min_length=1, max_length=2000)
    expected_benefit: str = Field(..., min_length=1, max_length=1000)
    expected_cost_saving_eur: Optional[float] = Field(None, ge=0)
    priority: str = Field(default="normal", max_length=30)
    pgo_pillar: Optional[str] = Field(None, max_length=50)

    model_config = ConfigDict(from_attributes=True)


class TaskQueueCreate(BaseModel):
    """Create task for assignment queue."""
    company_id: UUID
    assigned_to: UUID
    department_id: UUID
    source_type: str = Field(..., min_length=1, max_length=50)
    task_code: str = Field(..., min_length=1, max_length=30)
    task_title: str = Field(..., min_length=1, max_length=200)
    task_description: Optional[str] = None
    priority: int = Field(default=50, ge=1, le=100)
    due_date: Optional[datetime] = None
    estimated_minutes: Optional[int] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)
