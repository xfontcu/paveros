"""
Esquemas Pydantic para el Modulo Comercial.
Ofertas, pedidos, oportunidades, albaranes, facturas, reclamaciones,
escandallo de oferta, contactos, actividad comercial y rentabilidad.
"""

from typing import Optional
from uuid import UUID

from pydantic import BaseModel, Field


# ══════════════════════════════════════════════════════════════════════════
# QUOTATIONS (commercial.py)
# ══════════════════════════════════════════════════════════════════════════

class QuotationCreate(BaseModel):
    company_id: int
    customer_id: UUID
    part_description: str = Field(..., min_length=3, max_length=500)
    quotation_type: str = Field("troquel_nuevo")
    material_spec: Optional[str] = None
    annual_volume: Optional[int] = None
    customer_contact_name: Optional[str] = None
    customer_reference: Optional[str] = None
    product_id: Optional[UUID] = None
    part_drawing_ref: Optional[str] = None
    sales_rep_id: Optional[UUID] = None
    validity_days: int = Field(30, ge=1, le=365)
    notes: Optional[str] = None


class QuotationUpdate(BaseModel):
    part_description: Optional[str] = Field(None, min_length=3, max_length=500)
    quotation_type: Optional[str] = None
    material_spec: Optional[str] = None
    annual_volume: Optional[int] = None
    customer_contact_name: Optional[str] = None
    customer_reference: Optional[str] = None
    product_id: Optional[UUID] = None
    part_drawing_ref: Optional[str] = None
    sales_rep_id: Optional[UUID] = None
    validity_days: Optional[int] = None
    estimated_hours_total: Optional[float] = None
    estimated_cost_eur: Optional[float] = None
    selling_price_eur: Optional[float] = None
    margin_pct: Optional[float] = None
    notes: Optional[str] = None
    internal_notes: Optional[str] = None


class QuotationLineCreate(BaseModel):
    concept: str
    description: str = Field(..., min_length=2, max_length=300)
    estimated_hours: Optional[float] = None
    cost_per_hour_eur: Optional[float] = None
    material_cost_eur: Optional[float] = None
    subcontract_cost_eur: Optional[float] = None
    total_cost_eur: Optional[float] = None
    selling_price_eur: Optional[float] = None
    phase_type_id: Optional[UUID] = None
    machine_type: Optional[str] = None
    notes: Optional[str] = None


class QuotationLineUpdate(BaseModel):
    description: Optional[str] = Field(None, min_length=2, max_length=300)
    estimated_hours: Optional[float] = None
    cost_per_hour_eur: Optional[float] = None
    material_cost_eur: Optional[float] = None
    subcontract_cost_eur: Optional[float] = None
    total_cost_eur: Optional[float] = None
    selling_price_eur: Optional[float] = None
    notes: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# ORDERS (commercial.py)
# ══════════════════════════════════════════════════════════════════════════

class OrderCreate(BaseModel):
    company_id: int
    customer_id: UUID
    order_value_eur: float
    quotation_id: Optional[UUID] = None
    customer_po_number: Optional[str] = None
    product_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    sales_rep_id: Optional[UUID] = None
    project_manager_id: Optional[UUID] = None
    payment_terms: Optional[str] = None
    requested_delivery: Optional[str] = None
    confirmed_delivery: Optional[str] = None
    notes: Optional[str] = None


class OrderUpdate(BaseModel):
    status: Optional[str] = None
    customer_po_number: Optional[str] = None
    die_id: Optional[UUID] = None
    project_manager_id: Optional[UUID] = None
    payment_terms: Optional[str] = None
    requested_delivery: Optional[str] = None
    confirmed_delivery: Optional[str] = None
    actual_delivery: Optional[str] = None
    notes: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# CONTACTS & ACTIVITY (commercial.py)
# ══════════════════════════════════════════════════════════════════════════

class ContactCreate(BaseModel):
    first_name: str = Field(..., min_length=1, max_length=100)
    last_name: str = Field(..., min_length=1, max_length=100)
    position: Optional[str] = None
    department: Optional[str] = None
    email: Optional[str] = None
    phone: Optional[str] = None
    mobile: Optional[str] = None
    contact_type: str = Field("general")
    is_primary: bool = False
    preferred_language: Optional[str] = "es"
    notes: Optional[str] = None


class ActivityCreate(BaseModel):
    company_id: int
    entity_type: str
    entity_id: UUID
    activity_type: str
    description: str = Field(..., min_length=3, max_length=500)
    customer_contact_id: Optional[UUID] = None
    next_action: Optional[str] = None
    next_action_date: Optional[str] = None


class LoseData(BaseModel):
    reason: str = Field(..., min_length=3, max_length=500)
    competitor_name: Optional[str] = None
    competitor_price_eur: Optional[float] = None


class DnaMatchRequest(BaseModel):
    process_type: Optional[str] = None
    material_spec: Optional[str] = None
    num_stages_min: Optional[int] = None
    num_stages_max: Optional[int] = None
    strip_width_min_mm: Optional[float] = None
    strip_width_max_mm: Optional[float] = None
    part_complexity: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# COST ESTIMATES / ESCANDALLO (commercial.py)
# ══════════════════════════════════════════════════════════════════════════

class CostEstimateCreate(BaseModel):
    manufacturing_order_id: Optional[UUID] = None
    quotation_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    material_cost_eur: float = Field(default=0, ge=0)
    labor_cost_eur: float = Field(default=0, ge=0)
    machining_cost_eur: float = Field(default=0, ge=0)
    subcontract_cost_eur: float = Field(default=0, ge=0)
    overhead_pct: float = Field(default=15.0, ge=0, le=100)
    margin_pct: float = Field(default=20.0, ge=0, le=100)
    notes: Optional[str] = None


class CostEstimateUpdate(BaseModel):
    material_cost_eur: Optional[float] = Field(default=None, ge=0)
    labor_cost_eur: Optional[float] = Field(default=None, ge=0)
    machining_cost_eur: Optional[float] = Field(default=None, ge=0)
    subcontract_cost_eur: Optional[float] = Field(default=None, ge=0)
    overhead_pct: Optional[float] = Field(default=None, ge=0, le=100)
    margin_pct: Optional[float] = Field(default=None, ge=0, le=100)
    notes: Optional[str] = None


class CostEstimateClose(BaseModel):
    total_real_eur: float = Field(ge=0)
    notes: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# COMMERCIAL V2: OPPORTUNITIES, CLIENT ORDERS, DELIVERY NOTES, INVOICES,
# CLAIMS, PROFITABILITY (commercial_v2.py)
# ══════════════════════════════════════════════════════════════════════════

class OpportunityCreate(BaseModel):
    company_id: int = 1
    customer_id: UUID
    title: str = Field(..., min_length=3, max_length=500)
    description: Optional[str] = None
    contact_name: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    source: str = Field("incoming")
    product_reference: Optional[str] = None
    attached_drawing_path: Optional[str] = None
    estimated_annual_volume: Optional[int] = None
    estimated_value_eur: Optional[float] = None
    assigned_to: Optional[UUID] = None


class OpportunityUpdate(BaseModel):
    title: Optional[str] = None
    description: Optional[str] = None
    contact_name: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    source: Optional[str] = None
    product_reference: Optional[str] = None
    estimated_annual_volume: Optional[int] = None
    estimated_value_eur: Optional[float] = None
    assigned_to: Optional[UUID] = None
    status: Optional[str] = None
    lost_reason: Optional[str] = None


class QuotationV2Create(BaseModel):
    company_id: int = 1
    customer_id: UUID
    opportunity_id: Optional[UUID] = None
    product_version_id: Optional[UUID] = None
    validity_days: int = 30
    die_type: Optional[str] = None
    die_stations: Optional[int] = None
    die_price_eur: Optional[float] = None
    die_lead_weeks: Optional[int] = None
    die_ownership: Optional[str] = None
    material_spec: Optional[str] = None
    material_cost_per_kg: Optional[float] = None
    material_yield_pct: Optional[float] = None
    material_cost_per_piece: Optional[float] = None
    stamping_cost_per_piece: Optional[float] = None
    unit_price_eur: Optional[float] = None
    minimum_lot: Optional[int] = None
    payment_terms: Optional[str] = None
    delivery_weeks: Optional[int] = None
    warranty_text: Optional[str] = None
    notes: Optional[str] = None
    engineering_data: Optional[str] = None


class QuotationV2Update(BaseModel):
    validity_days: Optional[int] = None
    product_version_id: Optional[UUID] = None
    die_type: Optional[str] = None
    die_stations: Optional[int] = None
    die_price_eur: Optional[float] = None
    die_lead_weeks: Optional[int] = None
    die_ownership: Optional[str] = None
    material_spec: Optional[str] = None
    material_cost_per_kg: Optional[float] = None
    material_yield_pct: Optional[float] = None
    material_cost_per_piece: Optional[float] = None
    stamping_cost_per_piece: Optional[float] = None
    unit_price_eur: Optional[float] = None
    minimum_lot: Optional[int] = None
    payment_terms: Optional[str] = None
    delivery_weeks: Optional[int] = None
    warranty_text: Optional[str] = None
    notes: Optional[str] = None
    engineering_data: Optional[str] = None


class ClientOrderCreate(BaseModel):
    company_id: int = 1
    customer_id: UUID
    quotation_id: Optional[UUID] = None
    product_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    quantity: int = Field(..., gt=0)
    unit_price_eur: float
    delivery_date: Optional[str] = None
    payment_terms: Optional[str] = None
    customer_po_number: Optional[str] = None
    notes: Optional[str] = None


class ClientOrderUpdate(BaseModel):
    status: Optional[str] = None
    delivery_date: Optional[str] = None
    payment_terms: Optional[str] = None
    of_id: Optional[UUID] = None
    customer_po_number: Optional[str] = None
    notes: Optional[str] = None


class DeliveryNoteCreate(BaseModel):
    company_id: int = 1
    order_id: UUID
    customer_id: UUID
    of_id: Optional[UUID] = None
    lot_code: Optional[str] = None
    quantity_delivered: int = Field(..., gt=0)
    total_boxes: Optional[int] = None
    total_weight_kg: Optional[float] = None
    packaging_spec: Optional[str] = None


class InvoiceCreate(BaseModel):
    company_id: int = 1
    order_id: UUID
    customer_id: UUID
    delivery_note_id: Optional[UUID] = None
    invoice_type: str = "pieza"
    quantity: int = Field(..., gt=0)
    unit_price_eur: float
    tax_rate: float = 21.00
    payment_terms: Optional[str] = None
    payment_due_date: Optional[str] = None
    notes: Optional[str] = None


class ClaimCreate(BaseModel):
    company_id: int = 1
    customer_id: UUID
    order_id: Optional[UUID] = None
    delivery_note_id: Optional[UUID] = None
    of_id: Optional[UUID] = None
    title: str = Field(..., min_length=3, max_length=500)
    description: Optional[str] = None
    defect_type: Optional[str] = None
    severity: str = "menor"
    quantity_affected: Optional[int] = None


class ClaimUpdate(BaseModel):
    status: Optional[str] = None
    defect_type: Optional[str] = None
    severity: Optional[str] = None
    quantity_affected: Optional[int] = None
    nc_id: Optional[UUID] = None
    eight_d_id: Optional[UUID] = None
    response_text: Optional[str] = None
    cost_credit_eur: Optional[float] = None
    cost_sorting_eur: Optional[float] = None
    root_cause: Optional[str] = None
    corrective_action: Optional[str] = None


class ProfitabilityUpdate(BaseModel):
    revenue_eur: float = 0
    cost_material_eur: float = 0
    cost_stamping_eur: float = 0
    cost_labor_eur: float = 0
    cost_tooling_eur: float = 0
    cost_subcontract_eur: float = 0
    cost_quality_eur: float = 0
