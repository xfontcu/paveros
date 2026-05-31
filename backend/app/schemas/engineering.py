"""
Esquemas Pydantic para el Modulo de Ingenieria.
ECOs, relevos de turno, forecast, strip studies, drawings, budgets,
BOM->WO, VISI import, CAM programs.
"""

from typing import Optional, List, Literal, Dict, Any
from enum import Enum
from uuid import UUID
from datetime import datetime

from pydantic import BaseModel, Field, field_validator, ConfigDict
from app.schemas.base_schemas import CompanyMixin


# ══════════════════════════════════════════════════════════════════════════
# ECO, SHIFT HANDOVER, DEMAND FORECAST, MATERIAL SCAN (engineering.py)
# ══════════════════════════════════════════════════════════════════════════

class EcoCreate(BaseModel):
    eco_number: str
    title: str
    description: Optional[str] = None
    change_type: str = "design"
    priority: str = "normal"
    affected_die_id: Optional[str] = None
    affected_product_id: Optional[str] = None
    company_id: int = 1


class ShiftHandoverCreate(BaseModel):
    machine_id: Optional[str] = None
    shift_from: str
    shift_to: str
    outgoing_operator_id: Optional[str] = None
    pending_issues: Optional[str] = None
    notes: Optional[str] = None
    company_id: int = 1


class DemandForecastCreate(BaseModel):
    product_id: str
    forecast_month: str  # YYYY-MM-01
    forecast_qty: float
    confidence_pct: float = 80
    source: str = "manual"
    company_id: int = 1


class MaterialScanCreate(BaseModel):
    manufacturing_order_id: Optional[str] = None
    scanned_barcode: str
    expected_barcode: Optional[str] = None
    scanned_by: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# VISI IMPORT (engineering.py)
# ══════════════════════════════════════════════════════════════════════════

class VisiImportComponent(BaseModel):
    position_code: str = Field(..., pattern=r"^\d{4}$")  # Requerido - 4 dígitos (0001-9999)
    component_category: Literal[
        "punzón", "matriz", "guía", "muelle", "placa", "otro"
    ]  # Requerido - español
    quantity: int = Field(default=1, ge=1)  # Número de piezas iguales (entero, ≥1)
    bbox_x_mm: float  # Requerido - bbox dimensions
    bbox_y_mm: float  # Requerido
    bbox_z_mm: float  # Requerido
    description: str = Field(default="", max_length=500)  # Default vacío
    raw_volume_cm3: Optional[float] = None
    finished_volume_cm3: Optional[float] = None
    material_to_remove_cm3: Optional[float] = None
    total_surface_area_cm2: Optional[float] = None
    grinding_area_cm2: Optional[float] = None
    wire_cut_perimeter_mm: Optional[float] = None
    wire_cut_thickness_mm: Optional[float] = None
    material_grade: Optional[str] = Field(None, max_length=50)
    machining_estimate: Optional[dict] = None

    model_config = ConfigDict(validate_assignment=True)


class VisiImportRequest(BaseModel):
    die_number: str
    source: str = "visi_bridge"
    components: list[VisiImportComponent] = Field(default=[], max_length=500)
    strip_study: Optional[dict] = None

    @field_validator('die_number')
    @classmethod
    def validate_die_number(cls, v):
        if not v or len(v) > 50:
            raise ValueError('die_number debe tener 1-50 caracteres')
        return v


# ══════════════════════════════════════════════════════════════════════════
# ENGINEERING WORKFLOW (engineering_workflow.py)
# ══════════════════════════════════════════════════════════════════════════

class FeasibilityUpdate(BaseModel):
    customer_name: Optional[str] = None
    part_reference: Optional[str] = None
    part_description: Optional[str] = None
    material_grade: Optional[str] = None
    material_thickness: Optional[float] = None
    material_width: Optional[float] = None
    annual_volume: Optional[int] = None
    part_weight_kg: Optional[float] = None
    feasibility_result: Optional[str] = None
    die_type: Optional[str] = None
    die_stations: Optional[int] = None
    estimated_force_tons: Optional[int] = None
    required_press_type: Optional[str] = None
    estimated_die_cost_eur: Optional[float] = None
    estimated_piece_cost_eur: Optional[float] = None
    estimated_lead_weeks: Optional[int] = None
    risks: Optional[str] = None  # JSON string
    notes: Optional[str] = None
    status: Optional[str] = None


class FeasibilityCreate(FeasibilityUpdate):
    company_id: int = 1


class StripStudyCreate(BaseModel):
    company_id: int = 1
    product_id: Optional[str] = None
    die_id: Optional[str] = None
    feasibility_id: Optional[str] = None
    material_spec: Optional[str] = None
    material_thickness: Optional[float] = None
    strip_width_mm: Optional[float] = None
    strip_pitch_mm: Optional[float] = None
    pieces_per_stroke: int = 1
    material_yield_pct: Optional[float] = None
    development_area_mm2: Optional[float] = None
    weight_per_piece_kg: Optional[float] = None
    scrap_pct: Optional[float] = None
    notes: Optional[str] = None


class StripStudyUpdate(StripStudyCreate):
    pass


class DrawingCreate(BaseModel):
    company_id: int = 1
    die_id: str
    component_def_id: Optional[str] = None
    title: str
    file_type: str = "pdf"
    has_gdt: bool = False
    key_dimensions: Optional[str] = None  # JSON
    notes: Optional[str] = None


class DrawingUpdate(BaseModel):
    title: Optional[str] = None
    file_type: Optional[str] = None
    status: Optional[str] = None
    has_gdt: Optional[bool] = None
    key_dimensions: Optional[str] = None


class BudgetUpdate(BaseModel):
    material_cost_eur: Optional[float] = None
    machining_hours: Optional[float] = None
    machining_rate_eur_hour: Optional[float] = None
    machining_cost_eur: Optional[float] = None
    heat_treatment_cost_eur: Optional[float] = None
    coating_cost_eur: Optional[float] = None
    other_subcontract_eur: Optional[float] = None
    purchased_cost_eur: Optional[float] = None
    assembly_hours: Optional[float] = None
    assembly_cost_eur: Optional[float] = None
    testing_hours: Optional[float] = None
    testing_cost_eur: Optional[float] = None
    margin_pct: Optional[float] = None
    status: Optional[str] = None


class BomToWoRequest(BaseModel):
    die_id: str
    priority: int = 3
    scheduled_date: Optional[str] = None  # YYYY-MM-DD


# ══════════════════════════════════════════════════════════════════════════
# VISI STRIP STUDY & MATERIAL CALC (engineering_workflow.py)
# ══════════════════════════════════════════════════════════════════════════

class VisiImportManual(BaseModel):
    """Manual JSON input when WKF XML parsing is not available."""
    company_id: int = 1
    product_id: Optional[str] = None
    die_id: Optional[str] = None
    feasibility_id: Optional[str] = None
    material_spec: Optional[str] = None
    material_thickness: float = Field(..., gt=0, description="mm")
    strip_width_mm: float = Field(..., gt=0)
    strip_pitch_mm: float = Field(..., gt=0)
    pieces_per_stroke: int = Field(1, ge=1)
    development_area_mm2: Optional[float] = Field(None, ge=0)
    notes: Optional[str] = None


class MaterialCalcRequest(BaseModel):
    """Calculate material consumption and cost."""
    strip_width_mm: float = Field(..., gt=0)
    strip_pitch_mm: float = Field(..., gt=0)
    material_thickness_mm: float = Field(..., gt=0)
    quantity: int = Field(..., gt=0)
    pieces_per_stroke: int = Field(1, ge=1)
    material_price_per_kg: float = Field(0.0, ge=0)
    density_g_cm3: float = Field(7.85, gt=0)


# ══════════════════════════════════════════════════════════════════════════
# CAM PROGRAMS (engineering_workflow.py)
# ══════════════════════════════════════════════════════════════════════════

class CamProgramImport(BaseModel):
    """Import CAM program metadata from WorkNC or PEW."""
    die_id: str
    component_def_id: Optional[str] = None
    program_name: str = Field(..., min_length=1, max_length=200)
    machine_type: str = Field(..., description="edm_wire, cnc_mill, cnc_lathe, edm_sink, grinder, etc.")
    tool_list: Optional[List[str]] = None
    estimated_cycle_minutes: Optional[float] = Field(None, ge=0)
    cam_software: str = Field(..., description="worknc or pew")
    source_file_path: Optional[str] = None
    cutting_strategy: Optional[str] = None
    version_id: str = Field("v1.0", max_length=20)
    notes: Optional[str] = None


class ComponentExtractRequest(BaseModel):
    wkf_path: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# VISI INTEGRATION — Extracted from visi_integration.py (Phase 0.6)
# Synchronization, CAM templates, color analysis, bridge imports
# ══════════════════════════════════════════════════════════════════════════

# ── VISI Domain Enums ─────────────────────────────────────────────────────

class SyncTypeEnum(str, Enum):
    """VISI synchronization type."""
    IMPORT_INICIAL = "import_inicial"
    CAMBIO_DETECTADO = "cambio_detectado"
    EXPORT_A_VISI = "export_a_visi"
    CAM_GENERADO = "cam_generado"
    SINCRONIZACION_MANUAL = "sincronizacion_manual"


class SyncStatusEnum(str, Enum):
    """VISI synchronization status."""
    EXITOSO = "exitoso"
    ERROR = "error"
    PARCIAL = "parcial"


class MachiningTypeEnum(str, Enum):
    """VISI machining type classification."""
    ACABADO_PRECISO = "acabado_preciso"
    ACABADO_STANDARD = "acabado_standard"
    DESBASTE = "desbaste"
    WIRE_EDM = "wire_edm"
    RECTIFICADO = "rectificado"
    ROSCA = "rosca"
    ROSCA_FINA = "rosca_fina"
    ROSCA_PULGADA = "rosca_pulgada"
    ROSCA_ESPECIAL = "rosca_especial"
    REFERENCIA = "referencia"
    LIBRE = "libre"


class MachineLevelTypeEnum(str, Enum):
    """CNC machine type for CAM template."""
    CNC_FRESA = "cnc_fresa"
    CNC_HILO = "cnc_hilo"
    CNC_PENETRACION = "cnc_penetracion"
    RECTIFICADORA = "rectificadora"
    TORNO = "torno"
    CENTRO_MECANIZADO = "centro_mecanizado"
    OTRO = "otro"


class MaterialGroupEnum(str, Enum):
    """Material group classification."""
    ACERO_HERRAMIENTA = "acero_herramienta"
    ACERO_RAPIDO = "acero_rapido"
    CARBURO = "carburo"
    COBRE = "cobre"
    ALUMINIO = "aluminio"
    ACERO_INOXIDABLE = "acero_inoxidable"
    FUNDICION = "fundicion"
    OTRO = "otro"


class CamExecutionStatusEnum(str, Enum):
    """CAM execution status."""
    PENDIENTE = "pendiente"
    EJECUTANDO = "ejecutando"
    EXITOSO = "exitoso"
    ERROR = "error"
    PENDIENTE_VALIDACION = "pendiente_validacion"
    VALIDADO = "validado"


class ComponentTypeEnum(str, Enum):
    """Die component type for bridge imports."""
    PUNCH = "punch"
    MATRIX = "matrix"
    GUIDE = "guide"
    SPRING = "spring"
    PLATE = "plate"
    DIE = "die"
    BUSHING = "bushing"
    EJECTOR = "ejector"
    STRIPPER = "stripper"
    HOLDER = "holder"
    OTHER = "other"


class ToleranceTypeEnum(str, Enum):
    """Color standard tolerance type."""
    BILATERAL = "bilateral"
    UNILATERAL_LOWER = "unilateral_lower"
    UNILATERAL_UPPER = "unilateral_upper"


# ── VISI Synchronization Schemas ──────────────────────────────────────────

class SyncCreate(BaseModel):
    """Register manual VISI→BD synchronization."""
    die_id: Optional[UUID] = None
    component_def_id: Optional[UUID] = None
    sync_type: str = Field("sincronizacion_manual", description="Sync type")
    visi_file_path: str = Field(..., min_length=3, max_length=500)
    visi_file_hash: str = Field(..., min_length=64, max_length=64)
    visi_file_size: Optional[int] = None
    version_before: Optional[str] = None
    version_after: Optional[str] = None
    changes_detected: Optional[str] = None  # JSON string
    error_message: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ── CAM Template Management ───────────────────────────────────────────────

class CamTemplateCreate(BaseModel):
    """Create CAM template for machining operations."""
    template_code: str = Field(..., min_length=2, max_length=30)
    template_name: str = Field(..., min_length=3, max_length=200)
    description: Optional[str] = None
    machine_type: str = Field(..., description="Machine type from MachineLevelTypeEnum")
    material_group: str = Field(..., description="Material group from MaterialGroupEnum")
    visi_macro_path: Optional[str] = None
    parameters_json: Optional[str] = None  # JSON string

    model_config = ConfigDict(from_attributes=True)


class CamTemplateUpdate(BaseModel):
    """Update CAM template fields."""
    template_name: Optional[str] = Field(None, min_length=3, max_length=200)
    description: Optional[str] = None
    machine_type: Optional[str] = None
    material_group: Optional[str] = None
    visi_macro_path: Optional[str] = None
    parameters_json: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class CamExecuteRequest(BaseModel):
    """Execute CAM template for component."""
    template_id: UUID
    component_def_id: UUID
    machine_id: Optional[UUID] = None
    work_order_id: Optional[UUID] = None
    parameters_used: Optional[str] = None  # JSON (template override)
    output_file_path: Optional[str] = None
    execution_log: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ── VISI Part Analysis ────────────────────────────────────────────────────

class PartAnalysisComponent(BaseModel):
    """Component data analyzed from VISI import."""
    position_code: str = Field(..., min_length=1, max_length=20)
    description: Optional[str] = None
    revision: Optional[str] = None
    quantity: int = Field(default=1, ge=1)
    material_grade: Optional[str] = None
    hardness_spec: Optional[str] = None
    surface_treatment: Optional[str] = None
    bbox_x_mm: Optional[float] = None
    bbox_y_mm: Optional[float] = None
    bbox_z_mm: Optional[float] = None
    raw_volume_cm3: Optional[float] = None
    finished_volume_cm3: Optional[float] = None
    material_to_remove_cm3: Optional[float] = None
    total_surface_area_cm2: Optional[float] = None
    grinding_area_cm2: Optional[float] = None
    num_holes: int = Field(default=0, ge=0)
    num_pockets: int = Field(default=0, ge=0)
    num_slots: int = Field(default=0, ge=0)
    num_bosses: int = Field(default=0, ge=0)
    num_complex_features: int = Field(default=0, ge=0)
    wire_cut_perimeter_mm: Optional[float] = None
    wire_cut_thickness_mm: Optional[float] = None
    source_type: str = Field(default="csv", max_length=20)

    model_config = ConfigDict(from_attributes=True)


class ImportAnalysisRequest(BaseModel):
    """Request to import VISI analysis."""
    die_number: str = Field(..., min_length=1, max_length=50)
    components: List[PartAnalysisComponent]

    model_config = ConfigDict(from_attributes=True)


class VisiImportAsyncRequest(BaseModel):
    """Async VISI import request with image processing."""
    die_number: str = Field(..., min_length=1, max_length=50)
    components: List[Dict[str, Any]] = Field(default_factory=list)
    image_paths: Dict[str, str] = Field(default_factory=dict)

    model_config = ConfigDict(from_attributes=True)


# ── VISI Color Standards ──────────────────────────────────────────────────

class ColorStandardCreate(BaseModel):
    """Create VISI color standard."""
    color_id: int = Field(..., ge=0)
    r: int = Field(..., ge=0, le=255)
    g: int = Field(..., ge=0, le=255)
    b: int = Field(..., ge=0, le=255)
    tolerance_type: str = Field(..., min_length=1, max_length=30)
    tolerance_inner: Optional[str] = None
    tolerance_outer: Optional[str] = None
    surface_finish: Optional[str] = None
    machining_type: str = Field(..., min_length=1, max_length=30)
    vdwf_compatible: bool = Field(default=False)
    description_es: Optional[str] = None
    description_en: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class ColorStandardUpdate(BaseModel):
    """Update VISI color standard."""
    r: Optional[int] = Field(None, ge=0, le=255)
    g: Optional[int] = Field(None, ge=0, le=255)
    b: Optional[int] = Field(None, ge=0, le=255)
    tolerance_type: Optional[str] = None
    tolerance_inner: Optional[str] = None
    tolerance_outer: Optional[str] = None
    surface_finish: Optional[str] = None
    machining_type: Optional[str] = None
    vdwf_compatible: Optional[bool] = None
    description_es: Optional[str] = None
    description_en: Optional[str] = None
    is_active: Optional[bool] = None

    model_config = ConfigDict(from_attributes=True)


class ColorAnalysisRequest(BaseModel):
    """Color analysis data for component."""
    die_id: UUID
    component_def_id: UUID
    wire_edm_faces_count: int = Field(default=0, ge=0)
    precision_faces_count: int = Field(default=0, ge=0)
    standard_faces_count: int = Field(default=0, ge=0)
    thread_faces_count: int = Field(default=0, ge=0)
    color_analysis_json: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ── VISI Bridge Import ────────────────────────────────────────────────────

class BridgeImportComponent(BaseModel):
    """Component data for VISI bridge import."""
    index: int = Field(default=0, ge=0)
    body_name: str = Field(default="", max_length=200)
    position_code: str = Field(default="", max_length=20)
    component_type: str = Field(default="", max_length=50)
    material: str = Field(default="", max_length=50)
    hardness_hrc: Optional[int] = Field(None, ge=0, le=80)
    quantity: int = Field(default=0, ge=0)
    thermal_treatment: str = Field(default="", max_length=100)
    coating: str = Field(default="", max_length=100)
    revision: str = Field(default="", max_length=10)
    geometry: Dict[str, Any] = Field(default_factory=dict)
    machining_estimate: Dict[str, Any] = Field(default_factory=dict)
    guessed_category: str = Field(default="unknown", max_length=50)

    model_config = ConfigDict(from_attributes=True)


class BridgeImportRequest(BaseModel):
    """VISI bridge import request."""
    source: str = Field(..., pattern=r"^visi_bridge$")
    version: str = Field(default="", max_length=20)
    file_info: Dict[str, Any] = Field(default_factory=dict)
    die_number: Optional[str] = Field(None, max_length=50)
    components: List[BridgeImportComponent] = Field(..., min_length=1)

    model_config = ConfigDict(from_attributes=True)


# ── VISI Full Import ──────────────────────────────────────────────────────

class FullComponentData(BaseModel):
    """Component data for full VISI import (alineado plantilla Recanvis).

    position_code: char(4) numérico zero-padded en BD. Schema acepta hasta 20
    para compatibilidad con extractores legacy; endpoint normaliza.
    """
    position_code: str = Field(..., min_length=1, max_length=20)
    tipo_componente: str = Field(default="otro", max_length=30)
    material: Optional[str] = None
    dureza_hrc: Optional[float] = Field(None, ge=0, le=80)
    cantidad: int = Field(default=1, ge=1)
    tratamiento_termico: Optional[str] = None
    recubrimiento: Optional[str] = None
    proveedor: Optional[str] = Field(None, max_length=200, description="Recanvis Field9 'Proveedor' — texto libre, lookup a master.suppliers")
    medidas_brutas: Optional[str] = Field(None, max_length=100, description="Recanvis Field23 'Medidas Brutas' — texto libre, ej 'X15 x Y90 x Z85'")
    version: int = Field(default=1, ge=1)
    bbox_x_mm: Optional[float] = None
    bbox_y_mm: Optional[float] = None
    bbox_z_mm: Optional[float] = None
    volumen_cm3: Optional[float] = None
    area_total_cm2: Optional[float] = None
    cutting_perimeter_mm: Optional[float] = None
    exterior_perimeter_mm: Optional[float] = None
    color_visi_id: Optional[int] = None
    num_faces: Optional[int] = None
    visi_body_name: Optional[str] = None
    image_path: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class FullImportRequest(BaseModel):
    """Full VISI import request."""
    die_number: str = Field(..., min_length=1, max_length=50)
    source_file: Optional[str] = None
    total_bodies: Optional[int] = None
    exported_at: Optional[str] = None
    components: List[FullComponentData]

    model_config = ConfigDict(from_attributes=True)


# ── Legacy VISI Component Import (backward compatibility) ────────────────

class VisiComponentImport(BaseModel):
    """Data received from VISI VBA macro (paver_visi_bridge).
    8 mandatory fields extracted from active VISI model."""
    die_code: str = Field(..., min_length=1, max_length=50, description="Troquel reference (die_number)")
    component_name: str = Field(..., min_length=1, max_length=200, description="Component name/position")
    material: str = Field(..., max_length=50, description="Material grade e.g. 1.2379, 1.2344")
    hardness_hrc: Optional[float] = Field(None, ge=0, le=70, description="Hardness in HRC (nullable)")
    bbox_x_mm: float = Field(..., gt=0, description="Bounding box X dimension in mm")
    bbox_y_mm: float = Field(..., gt=0, description="Bounding box Y dimension in mm")
    bbox_z_mm: float = Field(..., gt=0, description="Bounding box Z dimension in mm")
    weight_kg: float = Field(..., ge=0, description="Weight in kg")

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# R+D+I — RESEARCH, DEVELOPMENT & INNOVATION — Extracted from rdi.py (Phase 0.6)
# Research projects, experiments, trials, IP, technology watch, lessons learned
# ══════════════════════════════════════════════════════════════════════════

# ── RDI Domain Enums ─────────────────────────────────────────────────────

class RDITypeEnum(str, Enum):
    """R+D+I project type."""
    RESEARCH = "research"
    DEVELOPMENT = "development"
    INNOVATION = "innovation"


class ConfidentialityEnum(str, Enum):
    """Confidentiality level."""
    PUBLIC = "public"
    INTERNAL = "internal"
    SECRET = "secret"


class UncertaintyLevelEnum(str, Enum):
    """Uncertainty level in research."""
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    VERY_HIGH = "very_high"


class CustomerInvolvementEnum(str, Enum):
    """Customer involvement level."""
    NONE = "none"
    INFORMED = "informed"
    COLLABORATIVE = "collaborative"
    FUNDED = "funded"


class ExperimentStatusEnum(str, Enum):
    """Experiment status."""
    PLANNED = "planned"
    IN_PROGRESS = "in_progress"
    COMPLETED = "completed"
    FAILED = "failed"
    ON_HOLD = "on_hold"


class InnovationTypeEnum(str, Enum):
    """Innovation type."""
    PRODUCT = "product"
    PROCESS = "process"
    SERVICE = "service"
    BUSINESS_MODEL = "business_model"


class InnovationSourceEnum(str, Enum):
    """Innovation source."""
    INTERNAL = "internal"
    EXTERNAL = "external"
    PARTNERSHIP = "partnership"


class IPTypeEnum(str, Enum):
    """Intellectual property type."""
    PATENT = "patent"
    TRADEMARK = "trademark"
    COPYRIGHT = "copyright"
    TRADE_SECRET = "trade_secret"
    DESIGN = "design"


class IPStatusEnum(str, Enum):
    """IP status."""
    IDEA = "idea"
    FILING_PLANNED = "filing_planned"
    FILED = "filed"
    GRANTED = "granted"
    REJECTED = "rejected"


class TechWatchDomainEnum(str, Enum):
    """Technology watch domain."""
    MATERIALS = "materials"
    PROCESS = "process"
    MACHINERY = "machinery"
    AUTOMATION = "automation"
    SUSTAINABILITY = "sustainability"


class TechWatchSourceEnum(str, Enum):
    """Technology watch source type."""
    PUBLICATION = "publication"
    PATENT = "patent"
    TRADE_SHOW = "trade_show"
    CONFERENCE = "conference"
    COMPETITOR = "competitor"


class TechWatchMaturityEnum(str, Enum):
    """Technology maturity level."""
    EMERGING = "emerging"
    DEVELOPING = "developing"
    MATURE = "mature"
    DECLINING = "declining"


class KnowledgeAssetTypeEnum(str, Enum):
    """Knowledge asset type."""
    REPORT = "report"
    PROCEDURE = "procedure"
    TEMPLATE = "template"
    TRAINING_MATERIAL = "training_material"
    BEST_PRACTICE = "best_practice"


class MaturityLevelEnum(str, Enum):
    """Knowledge/asset maturity level."""
    DRAFT = "draft"
    VALIDATED = "validated"
    APPROVED = "approved"
    ARCHIVED = "archived"


class LessonTypeEnum(str, Enum):
    """Lesson learned type."""
    TECHNICAL = "technical"
    PROCESS = "process"
    SAFETY = "safety"
    QUALITY = "quality"
    COST = "cost"


class ImpactLevelEnum(str, Enum):
    """Impact level of lesson/initiative."""
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    STRATEGIC = "strategic"


# ── Research Projects ────────────────────────────────────────────────────

class ResearchProjectCreate(CompanyMixin):
    """Create R+D+I research/development project with company isolation.

    Fields:
        project_code: Unique internal identifier (PJ-2024-001)
        title: Project title (max 200 chars)
        description: Detailed project scope and objectives
        rdi_type: Category (research, development, innovation)
        confidentiality: Level (public, internal, secret)
        uncertainty_level: Technical uncertainty (low, medium, high, very_high)
        customer_involvement: Client participation (none, informed, collaborative, funded)
        budget_total_eur: Total allocated budget (EUR, non-negative)
        target_end_date: Target completion date (YYYY-MM-DD)
        expected_co2_reduction_pct: Expected CO2 reduction (0-100%)
        expected_scrap_reduction_pct: Expected scrap reduction (0-100%)
        expected_energy_saving_pct: Expected energy saving (0-100%)
        human_impact_assessment: Assessment of human/organizational impact
        sdg_tags: Sustainable Development Goals alignment
        company_id: Company isolation (RLS enforced)
    """
    project_code: str = Field(..., min_length=1, max_length=30)
    title: str = Field(..., min_length=1, max_length=200)
    description: Optional[str] = None
    rdi_type: str = Field(default="development", max_length=30)
    confidentiality: str = Field(default="internal", max_length=30)
    uncertainty_level: str = Field(default="medium", max_length=30)
    customer_involvement: str = Field(default="none", max_length=30)
    budget_total_eur: Optional[float] = Field(None, ge=0)
    target_end_date: Optional[str] = None
    expected_co2_reduction_pct: Optional[float] = Field(None, ge=0, le=100)
    expected_scrap_reduction_pct: Optional[float] = Field(None, ge=0, le=100)
    expected_energy_saving_pct: Optional[float] = Field(None, ge=0, le=100)
    human_impact_assessment: Optional[str] = None
    sdg_tags: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class ResearchProjectUpdate(CompanyMixin):
    """Update research project with partial fields.

    Fields:
        title: Project title (optional update)
        description: Project description (optional update)
        trl_current: Technology Readiness Level 0-9 (optional)
        status: Project status (optional)
        confidentiality: Confidentiality level (optional)
        apqp_phase: APQP phase (optional)
        budget_total_eur: Total budget EUR (optional)
        target_end_date: Target completion date (optional)
        fmea_design_id: Design FMEA reference (optional)
        vda_audit_required: VDA audit requirement (optional)
        company_id: Company isolation (RLS enforced)
    """
    title: Optional[str] = Field(None, min_length=1, max_length=200)
    description: Optional[str] = None
    trl_current: Optional[int] = Field(None, ge=0, le=9)
    status: Optional[str] = Field(None, max_length=30)
    confidentiality: Optional[str] = Field(None, max_length=30)
    apqp_phase: Optional[str] = Field(None, max_length=30)
    budget_total_eur: Optional[float] = Field(None, ge=0)
    target_end_date: Optional[str] = None
    fmea_design_id: Optional[str] = None
    vda_audit_required: Optional[bool] = None

    model_config = ConfigDict(from_attributes=True)


class ExperimentCreate(CompanyMixin):
    """Create experiment within research project.

    Fields:
        experiment_code: Unique experiment identifier (EXP-2024-001)
        research_project_id: Parent project UUID
        title: Experiment title (max 200 chars)
        hypothesis: Testable hypothesis (max 1000 chars)
        methodology: Experimental methodology description
        variables_input: Input variables and ranges
        variables_output: Output variables to measure
        company_id: Company isolation (RLS enforced)
    """
    experiment_code: str = Field(..., min_length=1, max_length=30)
    research_project_id: str = Field(..., min_length=1, max_length=36)
    title: str = Field(..., min_length=1, max_length=200)
    hypothesis: str = Field(..., min_length=1, max_length=1000)
    methodology: Optional[str] = None
    variables_input: Optional[str] = None
    variables_output: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class ExperimentUpdate(CompanyMixin):
    """Update experiment with results and conclusion.

    Fields:
        status: Experiment status (planned, in_progress, completed, failed, on_hold)
        results_data: Raw results data/measurements
        results_summary: Summary of findings
        conclusion: Experiment conclusion
        hypothesis_confirmed: Hypothesis validation (true/false/null)
        repeatability_score: Repeatability score (0.0-1.0)
        repetitions_count: Number of repetitions (non-negative)
        duration_hours: Total experiment duration (non-negative hours)
        company_id: Company isolation (RLS enforced)
    """
    status: Optional[str] = Field(None, max_length=30)
    results_data: Optional[str] = None
    results_summary: Optional[str] = None
    conclusion: Optional[str] = None
    hypothesis_confirmed: Optional[bool] = None
    repeatability_score: Optional[float] = Field(None, ge=0, le=1)
    repetitions_count: Optional[int] = Field(None, ge=0)
    duration_hours: Optional[float] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


class StampingTrialCreate(CompanyMixin):
    """Register stamping/forming trial with material and process parameters.

    Fields:
        trial_code: Unique trial identifier (TR-2024-001)
        experiment_id: Parent experiment UUID
        material_grade: Material designation (DIN, ASTM, etc.)
        material_thickness_mm: Material thickness (mm, positive)
        material_width_mm: Coil width (mm, optional, positive)
        press_tonnage_tn: Press force (metric tons, optional, positive)
        press_speed_spm: Press speed (strokes per minute, optional, positive)
        cushion_pressure_bar: Cushion pressure (bar, optional, non-negative)
        lubricant_type: Lubricant designation
        lubricant_quantity_g_m2: Lubricant quantity (g/m², optional)
        die_concept: Die design variant tested
        observations: Qualitative observations/notes
        company_id: Company isolation (RLS enforced)
    """
    trial_code: str = Field(..., min_length=1, max_length=30)
    experiment_id: str = Field(..., min_length=1, max_length=36)
    material_grade: str = Field(..., min_length=1, max_length=50)
    material_thickness_mm: float = Field(..., gt=0)
    material_width_mm: Optional[float] = Field(None, gt=0)
    press_tonnage_tn: Optional[float] = Field(None, gt=0)
    press_speed_spm: Optional[float] = Field(None, gt=0)
    cushion_pressure_bar: Optional[float] = Field(None, ge=0)
    lubricant_type: Optional[str] = Field(None, max_length=100)
    lubricant_quantity_g_m2: Optional[float] = Field(None, ge=0)
    die_concept: Optional[str] = Field(None, max_length=200)
    observations: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class MaterialTrialCreate(CompanyMixin):
    """Register material mechanical properties test trial.

    Fields:
        trial_code: Unique trial identifier (TR-2024-001)
        experiment_id: Parent experiment UUID
        material_grade: Material designation (DIN, ASTM, etc.)
        specimen_type: Specimen geometry (tension, compression, impact)
        yield_strength_mpa: Yield strength (MPa, optional, positive)
        tensile_strength_mpa: Ultimate tensile strength (MPa, optional, positive)
        elongation_pct: Elongation at break (%, 0-100)
        hardness_hv: Hardness Vickers (HV, optional, positive)
        hardness_hrc: Hardness Rockwell C (HRC, optional, 0-70)
        heat_treatment: Heat treatment specification
        surface_treatment: Surface treatment applied
        company_id: Company isolation (RLS enforced)
    """
    trial_code: str = Field(..., min_length=1, max_length=30)
    experiment_id: str = Field(..., min_length=1, max_length=36)
    material_grade: str = Field(..., min_length=1, max_length=50)
    specimen_type: Optional[str] = Field(None, max_length=50)
    yield_strength_mpa: Optional[float] = Field(None, gt=0)
    tensile_strength_mpa: Optional[float] = Field(None, gt=0)
    elongation_pct: Optional[float] = Field(None, ge=0, le=100)
    hardness_hv: Optional[float] = Field(None, gt=0)
    hardness_hrc: Optional[float] = Field(None, ge=0, le=70)
    heat_treatment: Optional[str] = Field(None, max_length=200)
    surface_treatment: Optional[str] = Field(None, max_length=200)

    model_config = ConfigDict(from_attributes=True)


class InnovationInitiativeCreate(CompanyMixin):
    """Create innovation initiative for process/product/service improvement.

    Fields:
        initiative_code: Unique initiative identifier (INN-2024-001)
        title: Initiative title (max 200 chars)
        description: Initiative scope and objectives
        innovation_type: Type (product, process, service, business_model)
        source: Origin (internal, external, partnership)
        impact_area: Primary impact area (efficiency, quality, cost, sustainability)
        expected_roi_pct: Expected return on investment (%, non-negative)
        expected_payback_months: Payback period (months, optional)
        company_id: Company isolation (RLS enforced)
    """
    initiative_code: str = Field(..., min_length=1, max_length=30)
    title: str = Field(..., min_length=1, max_length=200)
    description: Optional[str] = None
    innovation_type: str = Field(default="process", max_length=30)
    source: str = Field(default="internal", max_length=30)
    impact_area: str = Field(default="efficiency", max_length=50)
    expected_roi_pct: Optional[float] = Field(None, ge=0)
    expected_payback_months: Optional[int] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


class IntellectualPropertyCreate(CompanyMixin):
    """Create intellectual property record (patent, trademark, copyright, etc.).

    Fields:
        ip_code: Unique IP identifier (IP-2024-001)
        title: IP title/name (max 200 chars)
        description: Description of IP (technical details, scope)
        ip_type: Type (patent, trademark, copyright, trade_secret, design)
        status: Filing status (idea, filing_planned, filed, granted, rejected)
        countries: Target countries for protection (comma-separated)
        confidentiality: Classification level (public, internal, secret)
        patent_agent: Patent agent name/contact
        law_firm: Legal firm handling IP
        company_id: Company isolation (RLS enforced)
    """
    ip_code: str = Field(..., min_length=1, max_length=30)
    title: str = Field(..., min_length=1, max_length=200)
    description: Optional[str] = None
    ip_type: str = Field(..., min_length=1, max_length=30)
    status: str = Field(default="idea", max_length=30)
    countries: Optional[str] = Field(None, max_length=500)
    confidentiality: str = Field(default="secret", max_length=30)
    patent_agent: Optional[str] = Field(None, max_length=200)
    law_firm: Optional[str] = Field(None, max_length=200)

    model_config = ConfigDict(from_attributes=True)


class TechnologyWatchCreate(CompanyMixin):
    """Create technology watch/surveillance entry for competitive advantage.

    Fields:
        watch_code: Unique entry identifier (TW-2024-001)
        title: Technology/trend title (max 200 chars)
        summary: Summary of findings and relevance
        domain: Technology domain (materials, process, machinery, automation, sustainability)
        source_type: Information source (publication, patent, trade_show, conference, competitor)
        relevance: Business relevance (low, medium, high)
        maturity: Technology maturity (emerging, developing, mature, declining)
        action_required: Recommended action (monitor, evaluate, implement, track)
        source_reference: URL or reference to source
        company_id: Company isolation (RLS enforced)
    """
    watch_code: str = Field(..., min_length=1, max_length=30)
    title: str = Field(..., min_length=1, max_length=200)
    summary: Optional[str] = None
    domain: str = Field(default="process", max_length=30)
    source_type: str = Field(default="publication", max_length=30)
    relevance: str = Field(default="medium", max_length=30)
    maturity: str = Field(default="emerging", max_length=30)
    action_required: str = Field(default="monitor", max_length=30)
    source_reference: Optional[str] = Field(None, max_length=500)

    model_config = ConfigDict(from_attributes=True)


class ProjectBudgetCreate(CompanyMixin):
    """Create project budget allocation and tracking entry.

    Fields:
        research_project_id: Parent project UUID
        budget_category: Expense category (materials, labor, equipment, etc.)
        rdi_type: R+D+I type (research, development, innovation)
        budget_eur: Allocated budget amount (EUR, non-negative)
        actual_eur: Actual spend (EUR, non-negative)
        fiscal_year: Fiscal year for budget allocation
        justification_notes: Business justification for budget
        company_id: Company isolation (RLS enforced)
    """
    research_project_id: str = Field(..., min_length=1, max_length=36)
    budget_category: str = Field(..., min_length=1, max_length=100)
    rdi_type: str = Field(default="development", max_length=30)
    budget_eur: float = Field(default=0, ge=0)
    actual_eur: float = Field(default=0, ge=0)
    fiscal_year: Optional[int] = Field(None, ge=2000, le=2100)
    justification_notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class ProjectTeamCreate(CompanyMixin):
    """Add staff member to research project team.

    Fields:
        research_project_id: Parent project UUID
        staff_id: Staff member identifier (staff_id or email)
        team_role: Role in project (researcher, lead, contributor, manager, sponsor)
        dedication_pct: Time dedication (0-100%)
        hours_planned: Planned effort hours (optional, non-negative)
        hourly_cost_eur: Hourly cost for budgeting (EUR, optional)
        company_id: Company isolation (RLS enforced)
    """
    research_project_id: str = Field(..., min_length=1, max_length=36)
    staff_id: str = Field(..., min_length=1, max_length=100)
    team_role: str = Field(default="researcher", min_length=1, max_length=50)
    dedication_pct: float = Field(default=100, ge=0, le=100)
    hours_planned: Optional[float] = Field(None, ge=0)
    hourly_cost_eur: Optional[float] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


class CollaborationCreate(CompanyMixin):
    """Create collaboration agreement with external entity.

    Fields:
        collaboration_code: Unique collaboration identifier (COL-2024-001)
        entity_name: Partner entity name (max 200 chars)
        entity_type: Partner type (university, research_center, supplier, customer, etc.)
        agreement_type: Type (collaboration, partnership, license, joint_venture)
        nda_signed: Non-disclosure agreement status
        start_date: Collaboration start date (YYYY-MM-DD)
        country: Partner country (ISO 2-letter code)
        funding_source: Funding origin (internal, customer, external_grant)
        total_funding_eur: Total funding amount (EUR, non-negative)
        company_id: Company isolation (RLS enforced)
    """
    collaboration_code: str = Field(..., min_length=1, max_length=30)
    entity_name: str = Field(..., min_length=1, max_length=200)
    entity_type: str = Field(..., min_length=1, max_length=50)
    agreement_type: str = Field(default="collaboration", min_length=1, max_length=50)
    nda_signed: bool = Field(default=False)
    start_date: str = Field(..., min_length=10, max_length=10)
    country: Optional[str] = Field(None, min_length=2, max_length=2)
    funding_source: Optional[str] = Field(None, max_length=50)
    total_funding_eur: Optional[float] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


class KnowledgeAssetCreate(CompanyMixin):
    """Create knowledge asset (report, procedure, template, training material).

    Fields:
        asset_code: Unique knowledge asset identifier (KA-2024-001)
        title: Asset title (max 200 chars)
        summary: Asset description and content summary
        knowledge_domain: Domain (process, technical, commercial, organizational)
        asset_type: Type (report, procedure, template, training_material, best_practice)
        research_project_id: Associated project UUID (optional)
        maturity_level: Maturity status (draft, validated, approved, archived)
        company_id: Company isolation (RLS enforced)
    """
    asset_code: str = Field(..., min_length=1, max_length=30)
    title: str = Field(..., min_length=1, max_length=200)
    summary: Optional[str] = None
    knowledge_domain: str = Field(default="process", min_length=1, max_length=50)
    asset_type: str = Field(default="report", min_length=1, max_length=50)
    research_project_id: Optional[str] = Field(None, min_length=1, max_length=36)
    maturity_level: str = Field(default="draft", min_length=1, max_length=50)

    model_config = ConfigDict(from_attributes=True)


class LessonLearnedCreate(CompanyMixin):
    """Record lesson learned from research/project execution.

    Fields:
        lesson_code: Unique lesson identifier (LL-2024-001)
        research_project_id: Source project UUID
        title: Lesson title/summary (max 200 chars)
        what_happened: Description of situation/event (max 2000 chars)
        what_went_well: Positive outcomes/successes (max 1000 chars)
        what_went_wrong: Problems/failures encountered (max 1000 chars)
        root_cause: Root cause analysis (max 1000 chars)
        recommendation: Recommended actions to prevent recurrence (required, max 1000)
        lesson_type: Lesson category (technical, process, safety, quality, cost)
        impact_level: Business impact (low, medium, high, strategic)
        company_id: Company isolation (RLS enforced)
    """
    lesson_code: str = Field(..., min_length=1, max_length=30)
    research_project_id: str = Field(..., min_length=1, max_length=36)
    title: str = Field(..., min_length=1, max_length=200)
    what_happened: str = Field(..., min_length=1, max_length=2000)
    what_went_well: Optional[str] = Field(None, max_length=1000)
    what_went_wrong: Optional[str] = Field(None, max_length=1000)
    root_cause: Optional[str] = Field(None, max_length=1000)
    recommendation: str = Field(..., min_length=1, max_length=1000)
    lesson_type: str = Field(default="technical", min_length=1, max_length=50)
    impact_level: str = Field(default="medium", min_length=1, max_length=50)

    model_config = ConfigDict(from_attributes=True)
