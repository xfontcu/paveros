"""
Esquemas Pydantic para Módulo Producto/Pieza — PaverBD v27 (Migración 31)
Customers (Odette/EDI), Products, Versions (genoma técnico), Raw Materials,
Packaging Specs (multi-cliente), Die Production Maps (troquel→producto)
"""

from typing import Optional
from datetime import date
from uuid import UUID
from pydantic import BaseModel, Field, ConfigDict


# ══════════════════════════════════════════════════════════════════════════
# CUSTOMERS — Odette/EDI + Datos Comerciales
# ══════════════════════════════════════════════════════════════════════════

class CustomerCreate(BaseModel):
    """Create customer (OEM, Tier1, Tier2, Distributor, Internal)."""
    customer_code: str = Field(..., min_length=1, max_length=20)
    customer_name: str = Field(..., min_length=1, max_length=200)
    trade_name: Optional[str] = Field(None, max_length=200)
    tax_id: Optional[str] = Field(None, max_length=50)
    country: Optional[str] = Field(None, max_length=3)
    city: Optional[str] = Field(None, max_length=100)
    address: Optional[str] = Field(None, max_length=500)
    postal_code: Optional[str] = Field(None, max_length=20)
    contact_name: Optional[str] = Field(None, max_length=200)
    contact_email: Optional[str] = Field(None, max_length=100)
    contact_phone: Optional[str] = Field(None, max_length=30)
    delivery_terms: Optional[str] = Field(None, max_length=200)
    default_currency: str = Field(default="EUR", max_length=3)
    payment_terms_days: Optional[int] = Field(None, ge=0)
    odette_code: Optional[str] = Field(None, max_length=50)
    duns_number: Optional[str] = Field(None, max_length=20)
    edi_enabled: bool = Field(default=False)
    customer_type: str = Field(..., pattern=r"^(oem|tier1|tier2|distributor|internal)$", max_length=20)
    customer_tier: Optional[str] = Field(None, max_length=30)
    is_active_supplier: bool = Field(default=False)
    company_id: int = Field(..., ge=1)

    model_config = ConfigDict(from_attributes=True)


class CustomerUpdate(BaseModel):
    """Update customer details."""
    customer_name: Optional[str] = Field(None, min_length=1, max_length=200)
    trade_name: Optional[str] = Field(None, max_length=200)
    tax_id: Optional[str] = Field(None, max_length=50)
    country: Optional[str] = Field(None, max_length=3)
    city: Optional[str] = Field(None, max_length=100)
    address: Optional[str] = Field(None, max_length=500)
    postal_code: Optional[str] = Field(None, max_length=20)
    contact_name: Optional[str] = Field(None, max_length=200)
    contact_email: Optional[str] = Field(None, max_length=100)
    contact_phone: Optional[str] = Field(None, max_length=30)
    delivery_terms: Optional[str] = Field(None, max_length=200)
    default_currency: Optional[str] = Field(None, max_length=3)
    payment_terms_days: Optional[int] = Field(None, ge=0)
    odette_code: Optional[str] = Field(None, max_length=50)
    duns_number: Optional[str] = Field(None, max_length=20)
    edi_enabled: Optional[bool] = None
    customer_type: Optional[str] = Field(None, pattern=r"^(oem|tier1|tier2|distributor|internal)$", max_length=20)
    customer_tier: Optional[str] = Field(None, max_length=30)
    is_active_supplier: Optional[bool] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# PRODUCTS — Pieza con Internal Code + Customer Part Number
# ══════════════════════════════════════════════════════════════════════════

class ProductCreate(BaseModel):
    """Create product (piece/component for customer)."""
    internal_code: str = Field(..., min_length=1, max_length=30)
    customer_part_number: str = Field(..., min_length=1, max_length=50)
    drawing_number: Optional[str] = Field(None, max_length=50)
    name: str = Field(..., min_length=1, max_length=200)
    description: Optional[str] = None
    project_code: Optional[str] = Field(None, max_length=50)
    customer_id: UUID
    product_family: Optional[str] = Field(None, max_length=100)
    product_type: str = Field(..., pattern=r"^(stamped|formed|progressive|transfer|compound|assembly)$", max_length=30)
    image_url: Optional[str] = Field(None, max_length=500)
    company_id: int = Field(..., ge=1)

    model_config = ConfigDict(from_attributes=True)


class ProductUpdate(BaseModel):
    """Update product details."""
    name: Optional[str] = Field(None, min_length=1, max_length=200)
    description: Optional[str] = None
    project_code: Optional[str] = Field(None, max_length=50)
    customer_id: Optional[UUID] = None
    product_family: Optional[str] = Field(None, max_length=100)
    product_type: Optional[str] = Field(None, pattern=r"^(stamped|formed|progressive|transfer|compound|assembly)$", max_length=30)
    status: Optional[str] = Field(None, max_length=30)
    image_url: Optional[str] = Field(None, max_length=500)

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# PRODUCT VERSIONS — Genoma Técnico (Temporal Table)
# ══════════════════════════════════════════════════════════════════════════

class VersionCreate(BaseModel):
    """Create product version (change_level, ECN, drawings, weights)."""
    change_level: str = Field(..., min_length=1, max_length=20)
    valid_from: date
    valid_to: Optional[date] = None
    drawing_url: Optional[str] = Field(None, max_length=500)
    cad_file_url: Optional[str] = Field(None, max_length=500)
    spec_sheet_url: Optional[str] = Field(None, max_length=500)
    weight_net_gr: Optional[float] = Field(None, ge=0)
    weight_gross_gr: Optional[float] = Field(None, ge=0)
    tolerances_json: Optional[str] = None
    approval_status: str = Field(default="draft", pattern=r"^(draft|pending|approved|rejected|obsolete)$", max_length=20)
    change_reason: Optional[str] = Field(None, max_length=500)
    ecn_number: Optional[str] = Field(None, max_length=50)
    change_origin: str = Field(default="paver", pattern=r"^(paver|customer|regulatory|cost_optimization)$", max_length=30)
    die_impact_notes: Optional[str] = None
    price_impact_notes: Optional[str] = None
    die_cost_delta_eur: Optional[float] = Field(None, ge=0)
    piece_price_delta_eur: Optional[float] = None

    model_config = ConfigDict(from_attributes=True)


class VersionUpdate(BaseModel):
    """Update product version (validity dates, status, notes)."""
    valid_to: Optional[date] = None
    drawing_url: Optional[str] = Field(None, max_length=500)
    cad_file_url: Optional[str] = Field(None, max_length=500)
    spec_sheet_url: Optional[str] = Field(None, max_length=500)
    weight_net_gr: Optional[float] = Field(None, ge=0)
    weight_gross_gr: Optional[float] = Field(None, ge=0)
    tolerances_json: Optional[str] = None
    approval_status: Optional[str] = Field(None, pattern=r"^(draft|pending|approved|rejected|obsolete)$", max_length=20)
    change_reason: Optional[str] = Field(None, max_length=500)
    ecn_number: Optional[str] = Field(None, max_length=50)
    is_current: Optional[bool] = None
    change_origin: Optional[str] = Field(None, pattern=r"^(paver|customer|regulatory|cost_optimization)$", max_length=30)
    die_impact_notes: Optional[str] = None
    price_impact_notes: Optional[str] = None
    die_cost_delta_eur: Optional[float] = Field(None, ge=0)
    piece_price_delta_eur: Optional[float] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# RAW MATERIALS — 1:1 con Versión de Producto
# ══════════════════════════════════════════════════════════════════════════

class RawMaterialCreate(BaseModel):
    """Create raw material specification (1:1 with product version)."""
    material_norm: str = Field(..., min_length=1, max_length=50)
    material_grade: Optional[str] = Field(None, max_length=50)
    material_type: str = Field(..., pattern=r"^(steel|stainless|aluminum|copper|brass|other)$", max_length=30)
    thickness_mm: Optional[float] = Field(None, gt=0)
    width_mm: Optional[float] = Field(None, gt=0)
    coil_inner_diameter_mm: Optional[float] = Field(None, gt=0)
    coating: Optional[str] = Field(None, max_length=100)
    surface_finish: Optional[str] = Field(None, max_length=100)
    hardness_spec: Optional[str] = Field(None, max_length=100)
    tensile_strength_mpa_min: Optional[float] = Field(None, ge=0)
    tensile_strength_mpa_max: Optional[float] = Field(None, ge=0)
    yield_strength_mpa_min: Optional[float] = Field(None, ge=0)
    elongation_pct_min: Optional[float] = Field(None, ge=0, le=100)
    density_g_cm3: Optional[float] = Field(None, gt=0)
    cost_eur_per_kg: Optional[float] = Field(None, ge=0)
    supplier_id: Optional[UUID] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# PACKAGING SPECS — Multi-Cliente (Contenedor, Apilamiento, Etiquetas)
# ══════════════════════════════════════════════════════════════════════════

class PackagingCreate(BaseModel):
    """Create packaging specification (container, stacking, labels)."""
    customer_id: Optional[UUID] = None
    container_type: str = Field(..., min_length=1, max_length=30)
    container_code: Optional[str] = Field(None, max_length=50)
    container_dimensions: Optional[str] = Field(None, max_length=200)
    parts_per_layer: int = Field(..., ge=1)
    layers_per_container: int = Field(..., ge=1)
    stackability: bool = Field(default=True)
    max_stack_height: Optional[int] = Field(None, ge=1)
    tare_weight_kg: Optional[float] = Field(None, ge=0)
    gross_weight_kg: Optional[float] = Field(None, ge=0)
    label_type: Optional[str] = Field(None, max_length=50)
    odette_label_code: Optional[str] = Field(None, max_length=50)
    galia_label_code: Optional[str] = Field(None, max_length=50)
    packing_diagram_url: Optional[str] = Field(None, max_length=500)
    instructions: Optional[str] = None
    is_default: bool = Field(default=False)

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# DIE PRODUCTION MAP — Troquel→Producto (Cavidades, Pitch, SPM)
# ══════════════════════════════════════════════════════════════════════════

class DieMapCreate(BaseModel):
    """Create die production map (cavities, pitch, strokes/min)."""
    die_id: UUID
    cavities: int = Field(..., ge=1)
    cavities_description: Optional[str] = Field(None, max_length=500)
    strokes_per_minute_target: Optional[int] = Field(None, ge=1)
    pitch_mm: Optional[float] = Field(None, gt=0)
    parts_per_stroke: int = Field(default=1, ge=1)
    is_primary: bool = Field(default=False)
    valid_from: Optional[date] = None
    valid_to: Optional[date] = None

    model_config = ConfigDict(from_attributes=True)
