"""
Schemas Pydantic — PaverOS Fase 1 Recambios (ADR-004).

Cubre las 15 tablas nuevas del schema master.* y extensiones engineering.*:
  - item_categories, manufacturers, code_translations, notification_routes
  - master_data_requests (Zero-Typing escalado)
  - component_instances (extensiones quality_status + manufacturer_id NOT NULL)
  - control_fixtures + fixture_lifecycle_log
  - minimum_stock_levels (role-enforced, append-only)
  - inter_company_loans (prestamos cross-empresa)
  - consumable_batches + consumable_movements
  - tools_inventory + tool_instances
  - Payloads admin jobs (SPs nocturnos)
  - Payloads Zero-Typing (request / resolve master data)
"""
from __future__ import annotations

from datetime import date, datetime
from decimal import Decimal
from enum import Enum
from typing import Optional
from uuid import UUID

from pydantic import BaseModel, Field, ConfigDict


# ══════════════════════════════════════════════════════════════════════════════
# ENUMS
# ══════════════════════════════════════════════════════════════════════════════

class ItemCategoryEnum(str, Enum):
    """4 categorias formales PaverOS (Decision 2, ADR-004)."""
    RECAMBIO = "recambio"
    CONSUMIBLE = "consumible"
    HERRAMIENTA = "herramienta"
    UTILLAJE_CONTROL = "utillaje_control"


class ManufacturerTypeEnum(str, Enum):
    """Distingue fabricante externo de taller interno (Decision 13, ADR-004)."""
    EXTERNAL = "external"
    INTERNAL_WORKSHOP = "internal_workshop"


class QualityStatusEnum(str, Enum):
    """Estado de calidad de una instancia de componente."""
    QUALITY_HOLD = "quality_hold"
    APPROVED = "approved"
    REJECTED = "rejected"


class LoanStatusEnum(str, Enum):
    """Estados del ciclo de vida de un prestamo inter-empresa."""
    PENDING = "pending"
    APPROVED = "approved"
    SHIPPED = "shipped"
    RECEIVED = "received"
    RETURNED = "returned"
    CONSUMED = "consumed"
    OVERDUE = "overdue"


class ConsumableTypeEnum(str, Enum):
    """Directo (lote fabricante) vs Indirecto (lote compra) — Decision 5, ADR-004."""
    DIRECT = "direct"
    INDIRECT = "indirect"


class ConsumableLifecycleEnum(str, Enum):
    """4 estados consumible — Decision 8, ADR-004."""
    RECIBIDO = "recibido"
    ABIERTO = "abierto"
    AGOTADO = "agotado"
    CADUCADO = "caducado"


class MasterDataRequestStatusEnum(str, Enum):
    """Estado solicitud de dato maestro (Zero-Typing)."""
    PENDING = "pending"
    IN_REVIEW = "in_review"
    RESOLVED = "resolved"
    REJECTED = "rejected"


class FixtureLifecycleStatusEnum(str, Enum):
    """Ciclo de vida utillaje de control."""
    ACTIVE = "active"
    CALIBRATION = "calibration"
    RETIRED = "retired"


# ══════════════════════════════════════════════════════════════════════════════
# ITEM CATEGORIES (master.item_categories)
# ══════════════════════════════════════════════════════════════════════════════

class ItemCategoryResponse(BaseModel):
    """Respuesta de categoria de item de inventario."""
    id: UUID
    code: ItemCategoryEnum
    label_es: str
    label_en: Optional[str] = None
    description_es: Optional[str] = None
    has_quality_hold: bool
    has_lifecycle_log: bool
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# MANUFACTURERS (master.manufacturers)
# ══════════════════════════════════════════════════════════════════════════════

class ManufacturerCreateRequest(BaseModel):
    """Creacion de fabricante/taller interno."""
    code: str = Field(..., min_length=2, max_length=20, description="Codigo unico del fabricante")
    name: str = Field(..., min_length=2, max_length=120, description="Nombre comercial")
    manufacturer_type: ManufacturerTypeEnum = Field(
        ..., description="Tipo: external (proveedor) o internal_workshop (taller propio)"
    )
    country_code: Optional[str] = Field(None, max_length=3, description="ISO 3166-1 alpha-2/3")
    tax_id: Optional[str] = Field(None, max_length=30)
    contact_email: Optional[str] = Field(None, max_length=120)
    contact_phone: Optional[str] = Field(None, max_length=30)
    # Solo para talleres internos
    company_id: Optional[int] = Field(None, description="company_id si es taller interno (Paver/Relem/Fontime)")


class ManufacturerResponse(BaseModel):
    """Respuesta completa de fabricante."""
    id: UUID
    code: str
    name: str
    manufacturer_type: ManufacturerTypeEnum
    country_code: Optional[str] = None
    tax_id: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    company_id: Optional[int] = None
    is_active: bool
    created_at: Optional[datetime] = None
    modified_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# CODE TRANSLATIONS (master.code_translations)
# ══════════════════════════════════════════════════════════════════════════════

class CodeTranslationResponse(BaseModel):
    """Reconciliacion Smart-Code interno <> MDCT contractual — Decision 15, ADR-004."""
    id: UUID
    smart_code: str = Field(..., description="Codigo interno V6.4 (POSICION-TROQUEL-REVISION-LOTE)")
    mdct_code: str = Field(..., description="Codigo MDCT segun manual v6.3 (formato contractual proveedor)")
    component_def_id: Optional[UUID] = None
    notes: Optional[str] = None
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# NOTIFICATION ROUTES (master.notification_routes)
# ══════════════════════════════════════════════════════════════════════════════

class NotificationRouteResponse(BaseModel):
    """Ruta de escalado para Zero-Typing (Decision 21, ADR-004)."""
    id: UUID
    event_type: str = Field(..., description="Tipo de evento que dispara la notificacion")
    responsible_role: str
    escalation_minutes: int = Field(..., description="SLA escalado (15 min objetivo)")
    channel: str = Field(..., description="email | teams | in-app")
    company_id: Optional[int] = None
    is_active: bool
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# MASTER DATA REQUESTS (master.master_data_requests)
# ══════════════════════════════════════════════════════════════════════════════

class MasterDataRequestCreateRequest(BaseModel):
    """Solicitud de nuevo dato maestro (operario bloqueado por Zero-Typing)."""
    table_name: str = Field(..., max_length=80, description="Tabla maestra donde falta el registro")
    requested_value: str = Field(..., max_length=200, description="Valor que el operario necesita crear")
    context_description: Optional[str] = Field(
        None, max_length=500, description="Contexto adicional de por que se necesita"
    )
    triggered_by_operation: Optional[str] = Field(
        None, max_length=100, description="Operacion que fue bloqueada"
    )


class MasterDataResolveRequest(BaseModel):
    """Payload para resolver (aprobar o rechazar) una solicitud de dato maestro."""
    resolution: str = Field(..., description="'approved' o 'rejected'")
    resolution_notes: Optional[str] = Field(None, max_length=500)
    created_master_id: Optional[UUID] = Field(
        None, description="UUID del registro creado si resolution=approved"
    )


class MasterDataRequestResponse(BaseModel):
    """Respuesta de solicitud de dato maestro."""
    id: UUID
    table_name: str
    requested_value: str
    context_description: Optional[str] = None
    triggered_by_operation: Optional[str] = None
    status: MasterDataRequestStatusEnum
    requested_by: Optional[UUID] = None
    responsible_notified: bool
    resolved_by: Optional[UUID] = None
    resolved_at: Optional[datetime] = None
    resolution_notes: Optional[str] = None
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# COMPONENT INSTANCES (engineering.component_instances — extensiones ADR-004)
# ══════════════════════════════════════════════════════════════════════════════

class ComponentInstanceQualityReleaseRequest(BaseModel):
    """Payload para liberar un component_instance desde quality_hold."""
    certificate_id: Optional[UUID] = Field(
        None, description="UUID del certificado de calidad (obligatorio si origen externo)"
    )
    release_notes: Optional[str] = Field(None, max_length=500)


class ComponentInstanceResponse(BaseModel):
    """Respuesta minima de instancia de componente con campos PaverOS."""
    id: UUID
    component_def_id: UUID
    barcode: str
    quality_status: QualityStatusEnum
    manufacturer_id: UUID
    current_length_mm: Optional[Decimal] = None
    minimum_safe_length_mm: Optional[Decimal] = None
    grinding_offset_mm: Optional[Decimal] = None
    lifecycle_status: Optional[str] = None
    company_id: int
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# CONTROL FIXTURES (engineering.control_fixtures)
# ══════════════════════════════════════════════════════════════════════════════

class ControlFixtureCreateRequest(BaseModel):
    """Alta de utillaje de control (calibre, plantilla dimensional, etc.)."""
    code: str = Field(..., min_length=2, max_length=40, description="Codigo unico del utillaje")
    description: str = Field(..., max_length=200)
    product_id: UUID = Field(
        ..., description="Pieza que controla. Al EOP de la pieza, el utillaje se retira automaticamente"
    )
    manufacturer_id: UUID
    calibration_interval_days: Optional[int] = Field(None, ge=1)
    last_calibration_date: Optional[date] = None
    next_calibration_date: Optional[date] = None
    company_id: int


class ControlFixtureResponse(BaseModel):
    """Respuesta de utillaje de control."""
    id: UUID
    code: str
    description: str
    product_id: UUID
    manufacturer_id: UUID
    lifecycle_status: FixtureLifecycleStatusEnum
    calibration_interval_days: Optional[int] = None
    last_calibration_date: Optional[date] = None
    next_calibration_date: Optional[date] = None
    company_id: int
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


class FixtureLifecycleLogResponse(BaseModel):
    """Entrada del log de ciclo de vida de un utillaje de control."""
    id: UUID
    fixture_id: UUID
    event_type: str
    event_date: datetime
    performed_by: Optional[UUID] = None
    notes: Optional[str] = None
    from_status: Optional[FixtureLifecycleStatusEnum] = None
    to_status: Optional[FixtureLifecycleStatusEnum] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# MINIMUM STOCK LEVELS (master.minimum_stock_levels)
# ══════════════════════════════════════════════════════════════════════════════

class MinimumStockLevelCreateRequest(BaseModel):
    """
    Alta o revision de nivel minimo de stock.

    Solo el Responsable Mantenimiento Troqueles puede crear/modificar
    (Decision 16, ADR-004). El trigger tr_minmax_requires_role lo enforza
    en BD; el endpoint realiza un pre-check de permiso.
    """
    component_def_id: UUID
    company_id: int
    minimum_qty: int = Field(..., ge=0)
    maximum_qty: Optional[int] = Field(None, ge=0)
    reorder_point: Optional[int] = Field(None, ge=0)
    notes: Optional[str] = Field(None, max_length=500)


class MinimumStockLevelResponse(BaseModel):
    """Respuesta nivel minimo de stock (unico registro vigente por componente+empresa)."""
    id: UUID
    component_def_id: UUID
    company_id: int
    minimum_qty: int
    maximum_qty: Optional[int] = None
    reorder_point: Optional[int] = None
    set_by: Optional[UUID] = None
    notes: Optional[str] = None
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# INTER-COMPANY LOANS (master.inter_company_loans)
# ══════════════════════════════════════════════════════════════════════════════

class InterCompanyLoanCreateRequest(BaseModel):
    """Solicitud de prestamo de recambio entre empresas (Decision 17+18, ADR-004)."""
    component_instance_id: UUID
    from_company_id: int
    to_company_id: int
    quantity: int = Field(..., ge=1)
    expected_return_date: date = Field(
        ..., description="Fecha limite devolucion (obligatoria — Decision 18, ADR-004)"
    )
    reason: str = Field(..., max_length=300)
    authorized_by: Optional[UUID] = None


class InterCompanyLoanActionRequest(BaseModel):
    """Payload de accion sobre un prestamo (approve/ship/receive/return/consume)."""
    notes: Optional[str] = Field(None, max_length=300)
    # Para 'return': cantidad devuelta
    returned_qty: Optional[int] = Field(None, ge=1)
    # Para 'consume': se genera factura interna automaticamente
    consumed_qty: Optional[int] = Field(None, ge=1)


class InterCompanyLoanResponse(BaseModel):
    """Respuesta de prestamo inter-empresa."""
    id: UUID
    component_instance_id: UUID
    from_company_id: int
    to_company_id: int
    quantity: int
    status: LoanStatusEnum
    expected_return_date: date
    actual_return_date: Optional[date] = None
    reason: str
    requested_by: Optional[UUID] = None
    authorized_by: Optional[UUID] = None
    created_at: Optional[datetime] = None
    modified_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# CONSUMABLE BATCHES (master.consumable_batches)
# ══════════════════════════════════════════════════════════════════════════════

class ConsumableBatchResponse(BaseModel):
    """Lote de consumible con sub-tipo directo/indirecto (Decision 5+8, ADR-004)."""
    id: UUID
    component_def_id: UUID
    consumable_type: ConsumableTypeEnum
    lifecycle_status: ConsumableLifecycleEnum
    batch_ref: str = Field(..., description="Referencia lote fabricante (direct) o lote compra (indirect)")
    quantity_received: Decimal
    quantity_remaining: Decimal
    expiry_date: Optional[date] = None
    received_date: date
    opened_date: Optional[date] = None
    company_id: int
    supplier_id: Optional[UUID] = None
    quality_status: Optional[QualityStatusEnum] = None
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# TOOLS INVENTORY (master.tools_inventory)
# ══════════════════════════════════════════════════════════════════════════════

class ToolsInventoryResponse(BaseModel):
    """
    Stock agregado de herramientas — 3 estados (Decision 6+7, ADR-004).

    El campo individual_barcode_ready=True indica que la herramienta
    esta preparada para identificacion individual futura (Decision 7).
    """
    id: UUID
    component_def_id: UUID
    tool_category: str
    company_id: int
    qty_comprado: int
    qty_afilado: int
    qty_desechado: int
    qty_total: int
    individual_barcode_ready: bool
    manufacturer_id: Optional[UUID] = None
    created_at: Optional[datetime] = None
    modified_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════════
# ZERO-TYPING — REQUEST + RESOLVE MASTER DATA
# ══════════════════════════════════════════════════════════════════════════════

class ZeroTypingRequestPayload(BaseModel):
    """
    Payload para POST /paveros/zero-typing/request-master-data.

    Llama a sp_request_master_data. La BD crea el registro en
    master.master_data_requests y notifica al responsable via
    master.notification_routes (SLA 15 min).
    """
    table_name: str = Field(..., max_length=80)
    requested_value: str = Field(..., max_length=200)
    context_description: Optional[str] = Field(None, max_length=500)
    triggered_by_operation: Optional[str] = Field(None, max_length=100)


class ZeroTypingResolvePayload(BaseModel):
    """
    Payload para POST /paveros/zero-typing/resolve/{request_id}.

    Llama a sp_resolve_master_data_request. Si resolution=approved,
    created_master_id debe contener el UUID del dato creado.
    """
    resolution: str = Field(..., description="'approved' o 'rejected'")
    resolution_notes: Optional[str] = Field(None, max_length=500)
    created_master_id: Optional[UUID] = None


class ZeroTypingRequestResponse(BaseModel):
    """Respuesta generica del SP de Zero-Typing."""
    request_id: Optional[UUID] = None
    status: str
    message: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════════
# ADMIN JOBS — SPs nocturnos expuestos como endpoints
# ══════════════════════════════════════════════════════════════════════════════

class AdminJobResponse(BaseModel):
    """Respuesta generica de un job administrativo (SP nocturno)."""
    job: str
    rows_affected: Optional[int] = None
    executed_at: Optional[datetime] = None
    status: str = "ok"
    detail: Optional[str] = None
