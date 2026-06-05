"""
Esquemas Pydantic para el Modulo de Produccion.
Ordenes de fabricacion (OF), fases de mecanizado, ordenes de produccion,
workcenters, tiempos y paradas.
"""

from typing import Optional, List
from uuid import UUID

from pydantic import BaseModel, Field, ConfigDict
from app.schemas.base_schemas import CompanyMixin


# ══════════════════════════════════════════════════════════════════════════
# MANUFACTURING ORDERS (manufacturing_orders.py)
# ══════════════════════════════════════════════════════════════════════════

class ManufacturingOrderCreate(BaseModel):
    """Create manufacturing order (stamping/forming operation).

    Fields:
        die_id: Die/tool UUID for manufacturing
        notes: Order notes/instructions (3-500 chars)
        batch_size: Batch quantity (optional, positive)
        priority: Priority level (1=urgent, 5=low)
        planned_start: Start date (YYYY-MM-DD, optional)
        planned_end: End date (YYYY-MM-DD, optional)
        estimated_cost: Estimated cost EUR (non-negative)
        estimated_hours: Estimated labor hours (non-negative)
        press_line_id: Press/machine UUID (optional)
    """
    die_id: UUID
    notes: str = Field(..., min_length=3, max_length=500)
    batch_size: Optional[int] = Field(None, gt=0)
    priority: Optional[int] = Field(3, ge=1, le=5, description="1=urgent, 5=low")
    planned_start: Optional[str] = None
    planned_end: Optional[str] = None
    estimated_cost: Optional[float] = Field(None, ge=0)
    estimated_hours: Optional[float] = Field(None, ge=0)
    press_line_id: Optional[UUID] = None

    model_config = ConfigDict(from_attributes=True)


class ManufacturingOrderUpdate(BaseModel):
    """Update manufacturing order (draft/active status only).

    All fields are optional for partial updates.
    """
    notes: Optional[str] = Field(None, min_length=3, max_length=500)
    batch_size: Optional[int] = Field(None, gt=0)
    priority: Optional[int] = Field(None, ge=1, le=5)
    planned_start: Optional[str] = None
    planned_end: Optional[str] = None
    estimated_cost: Optional[float] = Field(None, ge=0)
    estimated_hours: Optional[float] = Field(None, ge=0)
    press_line_id: Optional[UUID] = None
    die_id: Optional[UUID] = None

    model_config = ConfigDict(from_attributes=True)


class CancelRequest(BaseModel):
    """Request to cancel manufacturing order with reason."""
    reason: str = Field(..., min_length=5, max_length=500, description="Cancellation reason (required)")

    model_config = ConfigDict(from_attributes=True)


class CompleteRequest(BaseModel):
    """Request to complete manufacturing order."""
    quality_score: float = Field(..., ge=0, le=100, description="Quality score 0-100")
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class TimeSessionCreate(BaseModel):
    """Create time tracking session for manufacturing order phase.

    Fields:
        session_type: Activity type (setup, production, idle, breakdown, quality_check, changeover)
        press_line_id: Press/machine UUID (optional)
        notes: Session notes (optional)
    """
    session_type: str = Field(
        ...,
        min_length=1,
        max_length=30,
        description="Type: setup, production, idle, breakdown, quality_check, changeover"
    )
    press_line_id: Optional[UUID] = None
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# OF COMPONENTS (manufacturing_orders.py)
# ══════════════════════════════════════════════════════════════════════════

class OFComponentCreate(BaseModel):
    """Add component to manufacturing order."""
    component_def_id: UUID
    quantity_planned: int = Field(1, gt=0)
    manufacturing_method: str = Field("internal", min_length=1, max_length=30, description="internal or subcontract")
    supplier_id: Optional[UUID] = None
    external_cost: Optional[float] = Field(None, ge=0)
    external_po_number: Optional[str] = Field(None, max_length=50)
    delivery_date: Optional[str] = None
    estimated_unit_cost: Optional[float] = Field(None, ge=0)
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class OFComponentUpdate(BaseModel):
    """Update component allocation in manufacturing order."""
    quantity_planned: Optional[int] = Field(None, gt=0)
    manufacturing_method: Optional[str] = Field(None, min_length=1, max_length=30)
    supplier_id: Optional[UUID] = None
    external_cost: Optional[float] = Field(None, ge=0)
    external_po_number: Optional[str] = Field(None, max_length=50)
    delivery_date: Optional[str] = None
    actual_delivery_date: Optional[str] = None
    estimated_unit_cost: Optional[float] = Field(None, ge=0)
    line_status: Optional[str] = Field(None, max_length=30)
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class OFComponentCompleteRequest(BaseModel):
    """Request to complete component manufacturing and create instances."""
    quantity_completed: int = Field(..., gt=0)
    actual_unit_cost: Optional[float] = Field(None, ge=0)
    internal_hours: Optional[float] = Field(None, ge=0)
    create_instances: bool = Field(True, description="Auto-create physical instances")

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# PHASES (phases.py)
# ══════════════════════════════════════════════════════════════════════════

class PhaseTypeCreate(BaseModel):
    """Create manufacturing phase type (setup, machining, inspection, etc.)."""
    code: str = Field(..., min_length=1, max_length=30)
    name: str = Field(..., min_length=1, max_length=100)
    description: Optional[str] = None
    default_sequence: int = Field(0, ge=0)
    is_subcontractable: bool = Field(True)
    machine_rate_eur_hour: float = Field(0.0, ge=0)
    can_overlap: bool = Field(False)
    machine_time_pct: float = Field(100.0, ge=0, le=100)

    model_config = ConfigDict(from_attributes=True)


class PhaseTypeUpdate(BaseModel):
    """Update manufacturing phase type (partial fields)."""
    code: Optional[str] = Field(None, min_length=1, max_length=30)
    name: Optional[str] = Field(None, min_length=1, max_length=100)
    description: Optional[str] = None
    default_sequence: Optional[int] = Field(None, ge=0)
    is_subcontractable: Optional[bool] = None
    machine_rate_eur_hour: Optional[float] = Field(None, ge=0)
    can_overlap: Optional[bool] = None
    machine_time_pct: Optional[float] = Field(None, ge=0, le=100)

    model_config = ConfigDict(from_attributes=True)


class PhaseTemplateCreate(BaseModel):
    """Create phase template for manufacturing process."""
    phase_type_id: UUID
    sequence_order: int = Field(..., ge=0)
    estimated_minutes: Optional[int] = Field(None, ge=1)
    notes: Optional[str] = None
    is_subcontracted: bool = Field(False)
    default_supplier_id: Optional[UUID] = None
    material_provided_by_paver: bool = Field(False)

    model_config = ConfigDict(from_attributes=True)


class PhaseTemplateUpdate(BaseModel):
    """Update phase template (partial fields)."""
    sequence_order: Optional[int] = Field(None, ge=0)
    estimated_minutes: Optional[int] = Field(None, ge=1)
    notes: Optional[str] = None
    is_subcontracted: Optional[bool] = None
    default_supplier_id: Optional[UUID] = None
    material_provided_by_paver: Optional[bool] = None

    model_config = ConfigDict(from_attributes=True)


class PhaseReorderItem(BaseModel):
    """Item for reordering phases in manufacturing order."""
    id: UUID
    sequence_order: int = Field(..., ge=0)

    model_config = ConfigDict(from_attributes=True)


class OFPhaseUpdate(BaseModel):
    """Update manufacturing order phase execution details."""
    estimated_minutes: Optional[int] = Field(None, ge=1)
    notes: Optional[str] = None
    operator_id: Optional[UUID] = None
    press_line_id: Optional[UUID] = None
    is_subcontracted: Optional[bool] = None
    supplier_id: Optional[UUID] = None
    subcontract_cost: Optional[float] = Field(None, ge=0)
    subcontract_po_number: Optional[str] = Field(None, max_length=50)
    material_provided_by_paver: Optional[bool] = None
    supplier_delivery_date: Optional[str] = None
    supplier_actual_delivery: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class OFPhaseCreate(BaseModel):
    """Create phase in manufacturing order."""
    phase_type_id: UUID
    sequence_order: int = Field(10, ge=0)
    estimated_minutes: Optional[int] = Field(None, ge=1)
    is_subcontracted: bool = Field(False)
    default_supplier_id: Optional[UUID] = None

    model_config = ConfigDict(from_attributes=True)


class OFPhaseComplete(BaseModel):
    """Request to complete manufacturing phase with actual time."""
    actual_minutes: int = Field(..., gt=0)
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class CheckinRequest(BaseModel):
    """Request to check in to manufacturing phase (optional body, defaults applied if not provided).
    Campos V356-V362 (cierre GAP-C5/H1/H3 del Concilio 45 expertos):
      work_instruction_version_id: si None, el backend hace lookup automatico de la version current
      del instruction_id de la fase.
      phase_segment_type: 'setup'|'first_piece'|'production'|'idle'|'changeover'|'inspection'|'cleanup'.
                         Default 'production'.
    """
    is_training_session: bool = Field(False)
    work_instruction_version_id: Optional[UUID] = Field(None, description="VDA 6.3 P6.1 - version de instruccion de trabajo")
    phase_segment_type: Optional[str] = Field('production', max_length=20)

    model_config = ConfigDict(from_attributes=True)


class CheckoutRequest(BaseModel):
    """Request to check out from manufacturing phase.
    Campos V357-V362 (cierre GAP-H4/H5/H6 del Concilio 45 expertos):
      parts_produced_count: piezas producidas durante esta sesion.
      parts_scrap_count: piezas scrap.
      interruption_type: si checkout_reason es 'machine_issue'/'maintenance_pause' debe poblarse.
    """
    phase_completed: bool = Field(False)
    notes: Optional[str] = None
    checkout_reason: str = Field('normal', min_length=1, max_length=50, description="Checkout reason")
    is_training_session: bool = Field(False)
    parts_produced_count: Optional[int] = Field(None, ge=0)
    parts_scrap_count: Optional[int] = Field(None, ge=0)
    interruption_type: Optional[str] = Field(None, max_length=40)

    model_config = ConfigDict(from_attributes=True)


class PhaseDisputeRequest(BaseModel):
    """Request to dispute a phase_time_logs entry (operario disputa los datos registrados).
    V362 cierra GAP-H6 (Exp.32 - empoderamiento del operario)."""
    log_id: UUID = Field(..., description="ID del phase_time_logs a disputar")
    dispute_reason: str = Field(..., min_length=5, max_length=500)

    model_config = ConfigDict(from_attributes=True)


class ConsumableCreate(BaseModel):
    """Register consumable material usage in manufacturing phase."""
    description: str = Field(..., min_length=1, max_length=200)
    quantity: float = Field(..., gt=0)
    unit_cost_eur: float = Field(..., ge=0)

    model_config = ConfigDict(from_attributes=True)


class ConsumableUpdate(BaseModel):
    """Update consumable usage record."""
    description: Optional[str] = Field(None, min_length=1, max_length=200)
    quantity: Optional[float] = Field(None, gt=0)
    unit_cost_eur: Optional[float] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# PRODUCTION MODULE (production_module.py)
# ══════════════════════════════════════════════════════════════════════════

class ProductionOrderCreate(CompanyMixin):
    """Create production order (company-specific) with RLS enforcement.

    Fields:
        company_id: Company isolation (RLS enforced)
        die_id: Die/tool UUID
        product_id: Product UUID (optional)
        customer_id: Customer UUID (optional)
        workcenter_id: Work center UUID (optional)
        shift_id: Shift UUID (optional)
        quantity_ordered: Ordered quantity (positive)
        material_spec: Material specification (optional)
        planned_start: Start date (YYYY-MM-DD, optional)
        planned_end: End date (YYYY-MM-DD, optional)
        estimated_cost_eur: Estimated cost EUR (optional)
        notes: Notes (optional)
    """
    die_id: UUID
    product_id: Optional[UUID] = None
    customer_id: Optional[UUID] = None
    workcenter_id: Optional[UUID] = None
    shift_id: Optional[UUID] = None
    quantity_ordered: int = Field(..., ge=1)
    material_spec: Optional[str] = Field(None, max_length=200)
    planned_start: Optional[str] = None
    planned_end: Optional[str] = None
    estimated_cost_eur: Optional[float] = Field(None, ge=0)
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class ProductionOrderUpdate(BaseModel):
    """Update production order (partial fields)."""
    workcenter_id: Optional[UUID] = None
    shift_id: Optional[UUID] = None
    quantity_ordered: Optional[int] = Field(None, ge=1)
    material_spec: Optional[str] = Field(None, max_length=200)
    planned_start: Optional[str] = None
    planned_end: Optional[str] = None
    estimated_cost_eur: Optional[float] = Field(None, ge=0)
    notes: Optional[str] = None
    status: Optional[str] = Field(None, max_length=30)

    model_config = ConfigDict(from_attributes=True)


class WorkcenterCreate(CompanyMixin):
    """Create work center with company isolation (RLS enforced)."""
    workcenter_code: str = Field(..., min_length=2, max_length=20)
    workcenter_name: str = Field(..., min_length=3, max_length=200)
    workcenter_type: str = Field(..., min_length=1, max_length=50)
    department_id: Optional[UUID] = None
    machine_id: Optional[UUID] = None
    target_oee_pct: Optional[float] = Field(85.00, ge=0, le=100)
    target_strokes_per_hour: Optional[int] = Field(None, ge=1)
    cost_per_hour_eur: Optional[float] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


class TimeEntryCreate(CompanyMixin):
    """Create time entry for manufacturing activity (auto-closes previous session, RLS enforced)."""
    activity_type: str = Field(..., min_length=1, max_length=50)
    activity_description: Optional[str] = None
    production_order_id: Optional[UUID] = None
    work_order_id: Optional[UUID] = None
    workcenter_id: Optional[UUID] = None
    machine_id: Optional[UUID] = None
    shift_id: Optional[UUID] = None

    model_config = ConfigDict(from_attributes=True)


class DowntimeCreate(BaseModel):
    """Register machine/workcenter downtime incident."""
    production_order_id: Optional[UUID] = None
    workcenter_id: Optional[UUID] = None
    machine_id: Optional[UUID] = None
    downtime_type: str = Field(..., min_length=1, max_length=50)
    downtime_category: str = Field(..., min_length=1, max_length=50)
    description: Optional[str] = None
    start_at: str = Field(...)
    end_at: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# BULK OPERATIONS — Extracted from bulk.py (Phase 0.6)
# ══════════════════════════════════════════════════════════════════════════

# ── Bulk Grinding Operations ────────────────────────────────────────────────

class GrindItem(BaseModel):
    """Single grinding operation item."""
    instance_id: str
    amount_mm: float = Field(..., gt=0, description="Material a retirar en mm")

    model_config = ConfigDict(from_attributes=True)


class BulkGrindRequest(BaseModel):
    """Request to grind multiple component instances."""
    instances: List[GrindItem] = Field(..., min_length=1)

    model_config = ConfigDict(from_attributes=True)


class GrindResultItem(BaseModel):
    """Result of a single grinding operation."""
    instance_id: str
    new_length: float
    remaining_life_pct: float

    model_config = ConfigDict(from_attributes=True)


class GrindErrorItem(BaseModel):
    """Error for a failed grinding operation."""
    instance_id: str
    error: str

    model_config = ConfigDict(from_attributes=True)


class BulkGrindResponse(BaseModel):
    """Response from bulk grinding operation."""
    processed: int
    errors: List[GrindErrorItem]
    results: List[GrindResultItem]

    model_config = ConfigDict(from_attributes=True)


# ── Bulk Stock Movements ────────────────────────────────────────────────────

class StockMovementItem(BaseModel):
    """Single stock movement item."""
    component_def_id: str
    quantity: int = Field(..., gt=0)
    location_id: Optional[str] = None
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class BulkStockMovementsRequest(BaseModel):
    """Request for bulk stock movements (receipt, issue, transfer)."""
    movement_type: str = Field(..., pattern="^(receipt|issue|transfer)$")
    movements: List[StockMovementItem] = Field(..., min_length=1)

    model_config = ConfigDict(from_attributes=True)


class StockMovementErrorItem(BaseModel):
    """Error for a failed stock movement."""
    component_def_id: str
    error: str

    model_config = ConfigDict(from_attributes=True)


class BulkStockMovementsResponse(BaseModel):
    """Response from bulk stock movements operation."""
    processed: int
    errors: List[StockMovementErrorItem]

    model_config = ConfigDict(from_attributes=True)


# ── Bulk Work Order Operations ──────────────────────────────────────────────

class BulkCloseWorkOrdersRequest(BaseModel):
    """Request to close multiple work orders."""
    work_order_ids: List[str] = Field(..., min_length=1)
    labor_hours: Optional[float] = None

    model_config = ConfigDict(from_attributes=True)


class CloseWOErrorItem(BaseModel):
    """Error for a failed work order closure."""
    wo_id: str
    error: str

    model_config = ConfigDict(from_attributes=True)


class BulkCloseWorkOrdersResponse(BaseModel):
    """Response from bulk work order closure operation."""
    completed: int
    errors: List[CloseWOErrorItem]

    model_config = ConfigDict(from_attributes=True)


# ── Bulk Instance Discard Operations ────────────────────────────────────────

class BulkDiscardInstancesRequest(BaseModel):
    """Request to discard multiple component instances."""
    instance_ids: List[str] = Field(..., min_length=1)
    reason: Optional[str] = Field(default="Descarte masivo")

    model_config = ConfigDict(from_attributes=True)


class DiscardErrorItem(BaseModel):
    """Error for a failed instance discard."""
    instance_id: str
    error: str

    model_config = ConfigDict(from_attributes=True)


class BulkDiscardInstancesResponse(BaseModel):
    """Response from bulk instance discard operation."""
    discarded: int
    errors: List[DiscardErrorItem]

    model_config = ConfigDict(from_attributes=True)
