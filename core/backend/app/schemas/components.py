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
    revision_code: str = Field(
        default="00",
        min_length=2,
        max_length=2,
        description="Código revisión MDCT 4.3.35: '00' = pieza original; '01'..'99' = revisión sucesiva. Formato [0-9]{2}.",
    )  # MDCT 4.3.35 — default '00' (pieza original); '//' era inválido (no cumple regex ^[0-9]{2}$)
    component_category: ComponentCategoryEnum
    mdct_component_type_id: Optional[int] = Field(None, description="FK master.mdct_component_types (V606)")
    material_id: UUID
    coating_id: Optional[UUID] = None
    nominal_length_mm: Optional[Decimal] = Field(None, ge=0, description="Longitud nominal en mm")
    minimum_safe_length_mm: Optional[Decimal] = Field(None, ge=0, description="Longitud mínima segura en mm")
    max_regrind_cycles: Optional[int] = Field(None, ge=0, description="Máximo número de ciclos de afilado")
    supplier_id: Optional[UUID] = None
    supplier_ref: Optional[str] = None
    unit_cost_eur: Decimal = Field(default=Decimal("0"), ge=0, description="Coste unitario en EUR")
    min_stock_level: int = Field(default=0, ge=0, description="Nivel mínimo de stock")
    reorder_quantity: int = Field(default=0, ge=0, description="Cantidad de reorden")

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
    nominal_length_mm: Optional[Decimal] = Field(None, ge=0, description="Longitud nominal en mm")
    minimum_safe_length_mm: Optional[Decimal] = Field(None, ge=0, description="Longitud mínima segura en mm")
    max_regrind_cycles: Optional[int] = Field(None, ge=0, description="Máximo número de ciclos de afilado")
    supplier_id: Optional[UUID] = None
    supplier_ref: Optional[str] = None
    unit_cost_eur: Optional[Decimal] = Field(None, ge=0, description="Coste unitario en EUR")
    min_stock_level: Optional[int] = Field(None, ge=0, description="Nivel mínimo de stock")
    reorder_quantity: Optional[int] = Field(None, ge=0, description="Cantidad de reorden")
    estimated_fab_minutes: Optional[Decimal] = Field(None, ge=0, description="Estimación manual de tiempo de fabricación (minutos); planificación. El cálculo real, si hay programa CAM, vive en cam_programs.")
    # ── V613-V631 Audit fields ─────────────────────────────────────────────
    # IATF 16949 / AIAG-VDA — tolerancias y clasificación KPC/KCC
    characteristic_class: Optional[str] = Field(None, pattern=r"^(KPC|KCC|STD)$")
    nominal_value: Optional[Decimal] = None
    tolerance_plus_um: Optional[int] = None
    tolerance_minus_um: Optional[int] = None
    tolerance_method: Optional[str] = Field(None, pattern=r"^(bilateral|unilateral|limit)$")
    gd_t_callout: Optional[str] = Field(None, max_length=100)
    surface_finish_ra_um: Optional[Decimal] = None
    safe_launch_status: Optional[str] = Field(None, pattern=r"^(pending|in_safe_launch|released|quarantine)$")
    # Kraljic — gestión estratégica de suministros
    kraljic_position: Optional[str] = Field(None, pattern=r"^(apalancamiento|estrategico|cuello_botella|rutinario)$")
    is_dual_sourced: Optional[bool] = None
    supply_risk_score: Optional[int] = Field(None, ge=0, le=100)
    profit_impact_score: Optional[int] = Field(None, ge=0, le=100)
    # Compliance — REACH / Conflict Minerals / CBAM
    reach_svhc_declared: Optional[bool] = None
    conflict_minerals_status: Optional[str] = Field(
        None,
        pattern=r"^(smelter_verified|pending|exempt|not_applicable)$",
        description="Estado due-diligence minerales de conflicto (EU 2017/821 / Dodd-Frank 3TG). "
                    "Valores: smelter_verified | pending | exempt | not_applicable. "
                    "CHECK constraint CK_dc_cm_status (V623).",
    )
    cbam_applicable: Optional[bool] = None
    # Fiabilidad — FMECA / MTBF / MTTR (ISO 14224)
    mtbf_strokes_nominal: Optional[int] = None
    mttr_minutes_nominal: Optional[int] = None
    fmeca_severity: Optional[int] = Field(None, ge=1, le=10)
    fmeca_occurrence: Optional[int] = Field(None, ge=1, le=10)
    fmeca_detection: Optional[int] = Field(None, ge=1, le=10)
    action_priority: Optional[str] = Field(None, pattern=r"^[HML]$")
    # Sostenibilidad — PCF / reciclado (ISO 14067)
    pcf_carbon_kg_cradle_to_gate: Optional[Decimal] = None
    recycled_content_pct: Optional[Decimal] = Field(None, ge=0, le=100)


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
