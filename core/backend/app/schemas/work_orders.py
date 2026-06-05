"""Schemas de órdenes de trabajo - PaverBD v27"""
from __future__ import annotations
from datetime import datetime
from decimal import Decimal
from enum import Enum
from typing import Any, Optional, List
from uuid import UUID
from pydantic import BaseModel, Field


class MaintenanceTypeEnum(str, Enum):
    PREVENTIVE = "preventive"
    CORRECTIVE = "corrective"
    PREDICTIVE = "predictive"
    INSPECTION = "inspection"


class WOStatusEnum(str, Enum):
    DRAFT = "draft"
    PENDING = "pending"
    ASSIGNED = "assigned"
    IN_PROGRESS = "in_progress"
    ON_HOLD = "on_hold"
    COMPLETED = "completed"
    CANCELLED = "cancelled"


class WOActionTypeEnum(str, Enum):
    INSTALLED = "installed"
    REMOVED = "removed"
    REPLACED = "replaced"
    INSPECTED = "inspected"
    GROUND = "ground"
    RECONDITIONED = "reconditioned"
    ADJUSTED = "adjusted"


class WorkOrderBase(BaseModel):
    die_id: UUID
    maintenance_type: MaintenanceTypeEnum
    priority: int = Field(default=3, ge=1, le=5)
    description: str = Field(..., min_length=5)
    scheduled_date: Optional[datetime] = None
    assigned_to: Optional[UUID] = None


class WOComponentAutoLoad(BaseModel):
    """Componente para auto-carga de fases al crear la OT."""
    component_def_id: Optional[UUID] = None
    quantity: int = Field(1, ge=1)


class WorkOrderCreate(WorkOrderBase):
    company_id: Optional[Any] = None
    components: Optional[List[WOComponentAutoLoad]] = None


class WorkOrderUpdate(BaseModel):
    maintenance_type: Optional[MaintenanceTypeEnum] = None
    priority: Optional[int] = Field(default=None, ge=1, le=5)
    status: Optional[WOStatusEnum] = None
    description: Optional[str] = None
    assigned_to: Optional[UUID] = None
    scheduled_date: Optional[datetime] = None
    root_cause: Optional[str] = None
    resolution: Optional[str] = None
    total_labor_hours: Optional[Decimal] = None
    total_parts_cost: Optional[Decimal] = None


class WorkOrderResponse(WorkOrderBase):
    id: UUID
    company_id: int
    wo_number: str
    status: WOStatusEnum
    die_number: Optional[str] = None
    assigned_to_name: Optional[str] = None
    started_at: Optional[datetime] = None
    completed_at: Optional[datetime] = None
    root_cause: Optional[str] = None
    resolution: Optional[str] = None
    total_labor_hours: Decimal = Decimal("0")
    total_parts_cost: Decimal = Decimal("0")
    total_cost: Decimal = Decimal("0")
    components_count: int = 0
    created_at: datetime
    modified_at: datetime


class InstanceDestinationEnum(str, Enum):
    SHARPENING = "sharpening"
    SCRAPPED = "scrapped"
    REWORK = "rework"
    QUALITY_HOLD = "quality_hold"


class WOComponentAction(BaseModel):
    component_instance_id: Optional[UUID] = None
    component_def_id: UUID
    action_type: WOActionTypeEnum
    quantity: int = 1
    old_instance_id: Optional[UUID] = None
    old_instance_destination: Optional[InstanceDestinationEnum] = None
    notes: Optional[str] = None


class WOComponentResponse(WOComponentAction):
    id: UUID
    work_order_id: UUID
    component_name: Optional[str] = None
    barcode_id: Optional[str] = None
    stock_processed: bool = False
    created_at: datetime


class MaintenanceSheetComponent(BaseModel):
    """Componente del troquel con instancia instalada y stock disponible."""
    component_def_id: UUID
    position_code: str
    component_category: str
    nominal_length_mm: Optional[Decimal] = None
    min_safe_length_mm: Optional[Decimal] = None
    max_regrind_cycles: Optional[int] = None
    unit_cost_eur: Decimal = Decimal("0")
    # Instancia instalada (si hay)
    instance_id: Optional[UUID] = None
    barcode_id: Optional[str] = None
    instance_status: Optional[str] = None
    current_length_mm: Optional[Decimal] = None
    regrind_count: Optional[int] = None
    total_strokes: Optional[int] = None
    # Stock disponible
    stock_available: int = 0
    # Acciones ya registradas en esta OT
    actions: List[dict] = []


class MaintenanceSheetResponse(BaseModel):
    wo_id: UUID
    wo_number: str
    die_id: UUID
    die_number: str
    status: str
    components: List[MaintenanceSheetComponent] = []


class AvailableReplacement(BaseModel):
    instance_id: UUID
    barcode_id: str
    status: str
    current_length_mm: Optional[Decimal] = None
    regrind_count: int = 0
    total_strokes: int = 0
    location_name: Optional[str] = None
