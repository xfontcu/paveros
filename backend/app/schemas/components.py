"""Schemas de componentes de troqueles - PaverBD v27"""
from __future__ import annotations
from datetime import datetime
from decimal import Decimal
from enum import Enum
from typing import Optional
from uuid import UUID
from pydantic import BaseModel, Field, field_validator
import re


class ComponentCategoryEnum(str, Enum):
    PUNCH = "punch"
    DIE = "die"
    SPRING = "spring"
    GUIDE = "guide"
    EJECTOR = "ejector"
    CUTTING_EDGE = "cutting_edge"
    LIFT_PIN = "lift_pin"
    RULER = "ruler"
    CENTERER = "centerer"
    HOLDER = "holder"
    INTERMEDIATE_PLATE = "intermediate_plate"
    STRIPPER = "stripper"
    OTHER = "other"


class ComponentStatusEnum(str, Enum):
    IN_STOCK = "in_stock"
    INSTALLED = "installed"
    IN_MAINTENANCE = "in_maintenance"
    IN_REWORK = "in_rework"
    QUALITY_HOLD = "quality_hold"
    DISCARDED = "discarded"


class ComponentDefBase(BaseModel):
    position_code: str = Field(..., min_length=4, max_length=4, description="Código posición [A-Z][0-9]{3}")
    revision_code: str = Field(default="//", min_length=2, max_length=2)  # MDCT 4.3.35
    component_category: ComponentCategoryEnum
    mdct_component_type_id: Optional[int] = Field(None, description="FK master.mdct_component_types (V606)")
    material_id: UUID
    coating_id: Optional[UUID] = None
    nominal_length_mm: Optional[Decimal] = None
    minimum_safe_length_mm: Optional[Decimal] = None
    max_regrind_cycles: Optional[int] = None
    supplier_id: Optional[UUID] = None
    supplier_ref: Optional[str] = None
    unit_cost_eur: Decimal = Decimal("0")
    min_stock_level: int = 0
    reorder_quantity: int = 0

    @field_validator("position_code")
    @classmethod
    def validate_position_code(cls, v: str) -> str:
        if not re.match(r"^[A-Z0-9][0-9]{3}$", v):
            raise ValueError("position_code debe ser [A-Z0-9][0-9]{3}, ej: A001 o 1100")
        return v

    @field_validator("revision_code")
    @classmethod
    def validate_revision_code(cls, v: str) -> str:
        if not re.match(r"^[0-9]{2}$", v):
            raise ValueError("revision_code debe ser [0-9]{2}, ej: 00")
        return v


class ComponentDefCreate(ComponentDefBase):
    die_id: UUID


class ComponentDefUpdate(BaseModel):
    component_category: Optional[ComponentCategoryEnum] = None
    mdct_component_type_id: Optional[int] = None  # V606 Director 2026-05-31
    material_id: Optional[UUID] = None
    coating_id: Optional[UUID] = None
    nominal_length_mm: Optional[Decimal] = None
    minimum_safe_length_mm: Optional[Decimal] = None
    max_regrind_cycles: Optional[int] = None
    supplier_id: Optional[UUID] = None
    supplier_ref: Optional[str] = None
    unit_cost_eur: Optional[Decimal] = None
    min_stock_level: Optional[int] = None
    reorder_quantity: Optional[int] = None


class ComponentDefResponse(ComponentDefBase):
    id: UUID
    die_id: UUID
    die_number: Optional[str] = None
    grinding_allowance_mm: Optional[Decimal] = None
    smart_code_base: Optional[str] = None
    material_name: Optional[str] = None
    coating_name: Optional[str] = None
    supplier_name: Optional[str] = None
    instances_count: int = 0
    stock_current: int = 0
    created_at: datetime
    modified_at: datetime


class ComponentInstanceCreate(BaseModel):
    component_def_id: UUID
    manufacturing_batch: str = "01"
    location_id: Optional[UUID] = None
    current_length_mm: Optional[Decimal] = None


class ComponentInstanceResponse(BaseModel):
    id: UUID
    component_def_id: UUID
    barcode_id: str
    manufacturing_batch: str
    smart_code_instance: Optional[str] = None
    status: ComponentStatusEnum
    current_die_id: Optional[UUID] = None
    current_die_number: Optional[str] = None
    installed_position: Optional[str] = None
    installed_at: Optional[datetime] = None
    installed_by: Optional[UUID] = None
    installed_by_name: Optional[str] = None
    current_length_mm: Optional[Decimal] = None
    regrind_count: int = 0
    total_strokes: int = 0
    location_id: Optional[UUID] = None
    location_name: Optional[str] = None
    created_at: datetime
    modified_at: datetime
