"""
Schemas de stock e inventario — PaverBD Phase 0.6 Consolidation

Centralized schemas for:
  - Spare parts inventory (creation, updates, movements)
  - Warehouse locations and minimum stock rules
  - Cost tracking and cycle counts
  - Interchangeability and quality certificates
  - Weibull wear prediction and lifecycle management
"""
from __future__ import annotations
from datetime import datetime
from decimal import Decimal
from enum import Enum
from typing import Optional, Literal
from uuid import UUID
from pydantic import BaseModel, Field, field_validator, ConfigDict
from .base_schemas import BaseMixin, CompanyMixin, AuditMixin


class MovementTypeEnum(str, Enum):
    RECEIPT = "receipt"
    ISSUE = "issue"
    TRANSFER = "transfer"
    ADJUSTMENT = "adjustment"
    RETURN = "return"


class AlertSeverityEnum(str, Enum):
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    CRITICAL = "critical"


# ══════════════════════════════════════════════════════════════════════════════
# DOMAIN ENUMS — Spare Parts & Inventory Management
# ══════════════════════════════════════════════════════════════════════════════

class SparePartTypeEnum(str, Enum):
    """Spare part sourcing type (manufactured vs purchased)."""
    FABRICATED = "fabricado"
    PURCHASED = "comprado"


class MovementTypeSpareEnum(str, Enum):
    """Spare part movement types (consumption, sharpening, scrap, etc)."""
    ENTRY_PURCHASE = "entrada_compra"
    ENTRY_FABRICATION = "entrada_fabricacion"
    EXIT_ASSEMBLY = "salida_montaje"
    EXIT_SHARPENING = "salida_afilado"
    EXIT_SUBCONTRACT = "salida_subcontratacion"
    RETURN_ASSEMBLY = "retorno_montaje"
    SCRAP = "chatarra"
    TRANSFER = "transferencia"
    QUALITY_RELEASE = "liberacion_calidad"


class SparePartStatusEnum(str, Enum):
    """Lifecycle status of spare part inventory — Single source of truth.

    AUTHORITATIVE ENUM (2026-06-27): Consolidates DB CHECKs + trigger validation.
    Maps: Pydantic ←→ SQL Server CHECK constraints (CK_spare_part_inventory_status + CK_spi_status_valid).
    Trigger TR_spm_validate_status_transition enforces transitions; this enum defines the universe.
    """
    PENDING_QUALITY = "pendiente_calidad"
    AVAILABLE = "disponible"
    MOUNTED = "montado"
    SHARPENING = "en_afilado"
    REPAIR = "en_reparacion"
    SUBCONTRACT = "en_subcontratacion"
    QUARANTINE = "cuarentena"
    SCRAP = "chatarra"
    IN_METROLOGY = "en_metrologia"  # Added 2026-06-27: was missing from Pydantic but in CH


class CostTypeEnum(str, Enum):
    """Cost entry type (material, machining, sharpening, etc)."""
    MATERIAL = "material"
    MACHINING = "mecanizado"
    SUBCONTRACTING = "subcontratacion"
    SHARPENING = "afilado"
    COATING = "recubrimiento"
    ADJUSTMENT = "ajuste"
    OTHER = "otro"


class CriticialityEnum(str, Enum):
    """Stock rule criticality level. Alineado con CK_spare_min_stock_criticality de la BD
    (maintenance.spare_part_minimum_stock.criticality): normal / alta / critica.
    (Antes 'high'/'critical' → INSERT 547 si no era el default 'normal'.)"""
    NORMAL = "normal"
    ALTA = "alta"
    CRITICA = "critica"


class CompatibilityTypeEnum(str, Enum):
    """Component interchangeability compatibility types."""
    IDENTICAL = "identical"
    COMPATIBLE = "compatible"
    WITH_MODIFICATION = "with_modification"


class CertificateTypeEnum(str, Enum):
    """Quality certificate types. Alineado con ck_cert_type de la BD (minúsculas) y con el
    frontend CertificatesList ('coc'/'coa'). (Antes 'CoC'/'CoA' → 422 al frontend / 547 en BD.)"""
    COC = "coc"  # Certificate of Conformance
    COA = "coa"  # Certificate of Analysis
    MATERIAL_CERT = "material_cert"
    HEAT_TREATMENT = "heat_treatment"
    COATING = "coating"
    DIMENSIONAL = "dimensional"
    TEST_REPORT = "test_report"
    OTHER = "other"


class ObsolescenceDecisionEnum(str, Enum):
    """Obsolescence review decision. Alineado con CK_obsol_decision de la BD.
    (Antes keep/write_off/donate/return_supplier → 547 para todo salvo 'keep'.)"""
    KEEP = "keep"
    PENDING = "pending"
    SCRAP = "scrap"
    SELL = "sell"
    TRANSFER = "transfer"
    PROVISION_50 = "provision_50"
    PROVISION_100 = "provision_100"


class SharpeningResultEnum(str, Enum):
    """Sharpening operation result. Valores alineados con el CHECK ck_sh_result de la BD
    (maintenance.sharpening_records.result): ok / worn / end_of_life / repair_needed.
    (Antes 'pass'/'fail'/'partial' → ningún valor era válido en BD → INSERT 547.)"""
    OK = "ok"
    WORN = "worn"
    END_OF_LIFE = "end_of_life"
    REPAIR_NEEDED = "repair_needed"


class StockLevelResponse(BaseModel):
    id: UUID
    company_id: int
    component_def_id: UUID
    component_name: Optional[str] = None
    smart_code: Optional[str] = None
    die_number: Optional[str] = None
    location_id: UUID
    location_name: Optional[str] = None
    current_quantity: int
    reserved_quantity: int
    available_quantity: int
    min_stock_level: int = 0
    reorder_quantity: int = 0
    is_below_minimum: bool = False
    last_movement_at: Optional[datetime] = None


class StockMovementCreate(BaseModel):
    company_id: int
    component_def_id: UUID
    component_instance_id: Optional[UUID] = None
    movement_type: MovementTypeEnum
    quantity: int = Field(..., ge=1)
    from_location_id: Optional[UUID] = None
    to_location_id: Optional[UUID] = None
    reference_document: Optional[str] = None
    unit_cost_eur: Optional[Decimal] = None


class StockMovementResponse(StockMovementCreate):
    id: UUID
    performed_by: Optional[UUID] = None
    performed_by_name: Optional[str] = None
    component_name: Optional[str] = None
    from_location_name: Optional[str] = None
    to_location_name: Optional[str] = None
    created_at: datetime


class StockAlertResponse(BaseModel):
    """Stock alert response for low/critical inventory levels.

    Fields:
        component_def_id: Component definition UUID
        component_name: Component name (optional)
        smart_code: Smart code identifier (optional)
        die_number: Associated die number (optional)
        current_quantity: Current stock quantity (non-negative)
        min_stock_level: Minimum required stock (non-negative)
        deficit: Stock deficit quantity (non-negative)
        severity: Alert severity level (NORMAL, WARNING, CRITICAL)
        location_name: Stock location name (optional)
    """
    component_def_id: UUID
    component_name: Optional[str] = Field(None, max_length=200)
    smart_code: Optional[str] = Field(None, max_length=100)
    die_number: Optional[str] = Field(None, max_length=50)
    current_quantity: int = Field(..., ge=0)
    min_stock_level: int = Field(..., ge=0)
    deficit: int = Field(..., ge=0)
    severity: AlertSeverityEnum
    location_name: Optional[str] = Field(None, max_length=100)

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# SPARE PARTS MANAGEMENT — Extracted from spare_parts.py (Phase 0.6)
# ══════════════════════════════════════════════════════════════════════════════

class SparePartCreateRequest(CompanyMixin, BaseModel):
    """Create new spare part with V6.4 smart-coding support."""
    component_def_id: str
    die_id: Optional[str] = None
    position_in_die: Optional[str] = None
    component_category: Optional[str] = None
    part_type: SparePartTypeEnum = SparePartTypeEnum.FABRICATED
    material_spec: Optional[str] = None
    hardness_spec: Optional[str] = None
    hardness_hrc: Optional[str] = None
    coating: Optional[str] = None
    units_per_die: int = Field(default=1, ge=1)
    weight_kg: Optional[float] = None
    max_strokes: Optional[int] = None
    max_strokes_before_sharpening: Optional[int] = None
    max_sharpenings: Optional[int] = None
    location_id: Optional[str] = None
    fabrication_cost_eur: Optional[float] = None
    purchase_cost_eur: Optional[float] = None
    replacement_value_eur: Optional[float] = None

    model_config = ConfigDict(from_attributes=True)


class SparePartUpdateRequest(BaseModel):
    """Update spare part specifications."""
    material_spec: Optional[str] = None
    hardness_spec: Optional[str] = None
    hardness_hrc: Optional[str] = None
    coating: Optional[str] = None
    units_per_die: Optional[int] = Field(None, ge=1)
    weight_kg: Optional[float] = None
    max_strokes: Optional[int] = None
    max_strokes_before_sharpening: Optional[int] = None
    max_sharpenings: Optional[int] = None
    fabrication_cost_eur: Optional[float] = None
    purchase_cost_eur: Optional[float] = None
    replacement_value_eur: Optional[float] = None
    max_calendar_days: Optional[int] = None
    max_sharpenings_before_scrap: Optional[int] = None
    grinding_offset_mm: Optional[float] = None
    current_length_mm: Optional[float] = None
    original_length_mm: Optional[float] = None
    dimensional_status: Optional[str] = None
    cost_downtime_eur: Optional[float] = None
    amortization_pct: Optional[float] = None
    replacement_value_current_eur: Optional[float] = None
    manufacturer_type: Optional[str] = None
    manufacturer_id: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class SparePartMoveRequest(BaseModel):
    """Register spare part movement (consumption, transfer, status change)."""
    movement_type: str = Field(..., description="Movement type (entrada_*, salida_*, transferencia)")
    to_location_id: Optional[str] = None
    to_status: str
    wo_id: Optional[str] = None
    of_id: Optional[str] = None
    die_id: Optional[str] = None
    reason: Optional[str] = None
    authorized_by: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class SparePartDeactivateRequest(BaseModel):
    """Soft delete (is_active=0) spare part with audit trail."""
    reason: Optional[str] = Field(None, max_length=500, description="Reason for deactivation (immutable audit)")

    model_config = ConfigDict(from_attributes=True)


class KioskSpareMove(BaseModel):
    """Quick spare change from kiosk interface."""
    spare_id: str
    quantity: int = Field(default=1, ge=1)
    reason: str = Field(default="Cambio en kiosco")

    model_config = ConfigDict(from_attributes=True)


# ── Warehouse Location Management ──────────────────────────────────────────────

class LocationCreateRequest(BaseModel):
    """Create warehouse location."""
    location_code: str = Field(..., min_length=1, max_length=50)
    zone: str = Field(..., min_length=1, max_length=50)
    shelf: Optional[str] = Field(None, max_length=50)
    level_code: Optional[str] = Field(None, max_length=50)
    position_code: Optional[str] = Field(None, max_length=50)
    description: Optional[str] = Field(None, max_length=500)
    max_capacity: Optional[int] = Field(None, ge=1)

    model_config = ConfigDict(from_attributes=True)


class LocationUpdateRequest(BaseModel):
    """Update warehouse location properties."""
    description: Optional[str] = Field(None, max_length=500)
    max_capacity: Optional[int] = Field(None, ge=1)
    is_active: Optional[bool] = None

    model_config = ConfigDict(from_attributes=True)


# ── Minimum Stock Rules ──────────────────────────────────────────────────────

class MinStockRuleCreateRequest(BaseModel):
    """Create minimum stock rule for component."""
    component_def_id: str
    die_id: Optional[str] = None
    minimum_qty: int = Field(default=1, ge=1)
    reorder_qty: int = Field(default=2, ge=1)
    criticality: CriticialityEnum = CriticialityEnum.NORMAL
    lead_time_days: Optional[int] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


class MinStockRuleUpdateRequest(BaseModel):
    """Update minimum stock rule."""
    minimum_qty: Optional[int] = Field(None, ge=1)
    reorder_qty: Optional[int] = Field(None, ge=1)
    criticality: Optional[CriticialityEnum] = None
    lead_time_days: Optional[int] = Field(None, ge=0)
    is_active: Optional[bool] = None

    model_config = ConfigDict(from_attributes=True)


# ── Cost Tracking ────────────────────────────────────────────────────────────

class CostEntryCreateRequest(BaseModel):
    """Record cost entry for spare part (material, machining, sharpening, etc)."""
    cost_type: CostTypeEnum
    description: str = Field(..., min_length=1, max_length=500)
    amount_eur: float = Field(..., ge=0)
    source_wo_id: Optional[str] = None
    source_subcontract_id: Optional[str] = None
    source_phase_id: Optional[str] = None
    source_movement_id: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ── Cycle Count Management ────────────────────────────────────────────────────

class CycleCountCreateRequest(BaseModel):
    """Schedule physical inventory cycle count for location."""
    location_id: str
    scheduled_date: str  # ISO date
    notes: Optional[str] = Field(None, max_length=1000)

    model_config = ConfigDict(from_attributes=True)


class CycleCountUpdateRequest(BaseModel):
    """Update cycle count with physical count results."""
    status: Optional[str] = None
    total_items_counted: Optional[int] = Field(None, ge=0)
    discrepancies: Optional[int] = Field(None, ge=0)
    notes: Optional[str] = Field(None, max_length=1000)

    model_config = ConfigDict(from_attributes=True)


# ── Interchangeability Management ──────────────────────────────────────────────

class InterchangeableCreateRequest(BaseModel):
    """Register two components as interchangeable."""
    component_a_id: str
    component_b_id: str
    compatibility_type: CompatibilityTypeEnum
    notes: Optional[str] = Field(None, max_length=1000)

    model_config = ConfigDict(from_attributes=True)


class ApproveInterchangeableRequest(BaseModel):
    """Approve interchangeability relationship."""
    verified_by: Optional[str] = Field(None, description="staff_id; if None, uses current user")

    model_config = ConfigDict(from_attributes=True)


class RejectInterchangeableRequest(BaseModel):
    """Reject interchangeability relationship."""
    rejection_reason: str = Field(..., min_length=1, max_length=500)

    model_config = ConfigDict(from_attributes=True)


# ── Quality Certificates ────────────────────────────────────────────────────

class CertificateCreateRequest(BaseModel):
    """Create quality certificate (CoC, CoA, test reports)."""
    certificate_type: CertificateTypeEnum
    certificate_number: str = Field(..., min_length=1, max_length=100)
    supplier_id: Optional[str] = None
    issue_date: Optional[str] = None  # ISO date
    expiry_date: Optional[str] = None  # ISO date
    file_path: Optional[str] = Field(None, max_length=500)
    notes: Optional[str] = Field(None, max_length=1000)

    model_config = ConfigDict(from_attributes=True)


# ── Wear Prediction & Lifecycle ──────────────────────────────────────────────

class WeibullValidationCreateRequest(BaseModel):
    """Log Weibull distribution fit validation for wear prediction."""
    spare_id: Optional[str] = None
    component_def_id: Optional[str] = None
    beta_shape: float = Field(..., gt=0, description="Weibull shape parameter")
    eta_scale: float = Field(..., gt=0, description="Weibull scale parameter")
    r_squared: Optional[float] = Field(None, ge=0, le=1)
    sample_size: Optional[int] = Field(None, ge=1)
    validation_notes: Optional[str] = Field(None, max_length=1000)

    @field_validator("spare_id", "component_def_id")
    @classmethod
    def at_least_one_id_required(cls, v, info):
        """Ensure at least one ID is provided."""
        if info.data.get("spare_id") is None and info.data.get("component_def_id") is None:
            raise ValueError("Must provide either spare_id or component_def_id")
        return v

    model_config = ConfigDict(from_attributes=True)


class RegisterSharpeningRequest(BaseModel):
    """Register sharpening event with quality metrics."""
    material_removed_mm: float = Field(..., ge=0)
    surface_roughness_ra: Optional[float] = Field(None, ge=0)
    result: SharpeningResultEnum = SharpeningResultEnum.OK
    notes: Optional[str] = Field(None, max_length=1000)

    model_config = ConfigDict(from_attributes=True)


# ── Fill Rate & Obsolescence Management ──────────────────────────────────────

class FillRateCalculationRequest(BaseModel):
    """Calculate fill rate metric for given period (monthly aggregation)."""
    year: Optional[int] = Field(None, ge=2020)  # Year; NULL = current year
    month: Optional[int] = Field(None, ge=1, le=12)  # Month 1-12; NULL = current month
    die_id: Optional[str] = None  # Optional die filter (UUID)

    model_config = ConfigDict(from_attributes=True)


class ObsolescenceDetectionRequest(BaseModel):
    """Detect obsolescence candidates with thresholds."""
    months_threshold: Optional[int] = Field(default=12, ge=1)
    min_value_eur: Optional[float] = Field(default=0.0, ge=0)

    model_config = ConfigDict(from_attributes=True)


class ObsolescenceDecisionRequest(BaseModel):
    """Record decision on obsolescence review."""
    decision: ObsolescenceDecisionEnum
    decision_reason: Optional[str] = Field(None, max_length=1000)

    model_config = ConfigDict(from_attributes=True)


# ── Stroke Count & Downtime ─────────────────────────────────────────────────

class StrokeCountUpdateRequest(BaseModel):
    """Manual stroke counter update for wear tracking."""
    current_strokes: int = Field(..., ge=0)
    strokes_since_sharpening: Optional[int] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


class DowntimeSparepartRequest(BaseModel):
    """Register production downtime caused by spare part shortage."""
    machine_id: str
    production_order_id: Optional[str] = None
    spare_part_id: Optional[str] = None
    component_def_id: Optional[str] = None
    die_id: Optional[str] = None
    start_time: str  # ISO datetime
    end_time: Optional[str] = None  # ISO datetime
    duration_minutes: Optional[int] = Field(None, ge=0)
    reason: str = Field(..., min_length=1, max_length=500)
    estimated_cost_eur: Optional[float] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


# ── Auto-Consumption ────────────────────────────────────────────────────────

class AutoConsumeWorkOrderRequest(BaseModel):
    """Auto-consume spare parts when closing work order."""
    wo_id: str

    model_config = ConfigDict(from_attributes=True)


# ── Reorder Draft Management ────────────────────────────────────────────────

class ReorderPriorityEnum(str, Enum):
    """Reorder draft priority level."""
    CRITICAL = "critical"
    NORMAL = "normal"
    LOW = "low"


class ReorderDraftCreateRequest(BaseModel):
    """Create a reorder draft with priority and SLA target delivery."""
    spare_id: Optional[UUID] = None
    suggested_qty: int = Field(..., ge=1, description="Cantidad sugerida (>= 1)")
    priority: ReorderPriorityEnum = Field(default=ReorderPriorityEnum.NORMAL, description="Prioridad: critical/normal/low")
    target_delivery_date: Optional[datetime] = Field(None, description="Fecha objetivo de entrega (SLA >= hoy)")

    @field_validator("target_delivery_date")
    @classmethod
    def validate_target_delivery(cls, v):
        """Ensure target_delivery_date is in the future."""
        if v is not None and v < datetime.now():
            raise ValueError("target_delivery_date debe ser >= a la fecha actual")
        return v

    model_config = ConfigDict(from_attributes=True)


class ReorderDraftStatusUpdateRequest(BaseModel):
    """Update reorder draft status (draft→sent→confirmed→received)."""
    status: Literal["draft", "sent", "confirmed", "received", "cancelled"]

    @field_validator("status")
    @classmethod
    def valid_status(cls, v):
        """Validate status is one of allowed values."""
        valid = {"draft", "sent", "confirmed", "received", "cancelled"}
        if v not in valid:
            raise ValueError(f"Status must be one of {valid}")
        return v

    model_config = ConfigDict(from_attributes=True)


class ReorderDraftUpdateRequest(BaseModel):
    """Update priority and target delivery of a reorder draft."""
    priority: Optional[ReorderPriorityEnum] = None
    target_delivery_date: Optional[datetime] = None

    @field_validator("target_delivery_date")
    @classmethod
    def validate_target_delivery(cls, v):
        """Ensure target_delivery_date is in the future."""
        if v is not None and v < datetime.now():
            raise ValueError("target_delivery_date debe ser >= a la fecha actual")
        return v

    model_config = ConfigDict(from_attributes=True)
