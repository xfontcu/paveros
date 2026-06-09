"""
AUTO-GENERATED Pydantic Schemas — Quality Module

Generado desde SSMS metadata mediante pydantic_generator.py
DO NOT EDIT MANUALLY — Regenerar desde metadatos SSMS

Incluye 18 schemas (Create/Update/Response) para 6 tablas del schema 'quality':
  1. fmea_headers (FMEA cabeceras)
  2. fmea_items (ítems de FMEA con RPN)
  3. control_plan_headers (cabeceras plan de control)
  4. control_plan_items (ítems plan de control)
  5. spc_readings (lecturas SPC y gráficas)
  6. problem_reports_8d (reportes 8D)
"""

from pydantic import BaseModel, Field, ConfigDict, field_validator
from typing import Optional, List, Literal
from datetime import datetime, date
from uuid import UUID
from enum import Enum


# ═══════════════════════════════════════════════════════════════════════════
# ENUMERATIONS
# ═══════════════════════════════════════════════════════════════════════════

class FmeaTypeEnum(str, Enum):
    """FMEA tipo."""
    DESIGN = "DESIGN"
    PROCESS = "PROCESS"
    SYSTEM = "SYSTEM"


class FmeaStatusEnum(str, Enum):
    """FMEA estado."""
    DRAFT = "DRAFT"
    IN_PROGRESS = "IN_PROGRESS"
    APPROVED = "APPROVED"
    ARCHIVED = "ARCHIVED"


class ControlPlanTypeEnum(str, Enum):
    """Tipo de plan de control."""
    PROTOTYPE = "PROTOTYPE"
    PRE_SERIES = "PRE_SERIES"
    PRODUCTION = "PRODUCTION"


class SpcTypeEnum(str, Enum):
    """Tipo de gráfica SPC."""
    XBAR_R = "XBAR_R"
    INDIVIDUALS = "INDIVIDUALS"
    ATTRIBUTE = "ATTRIBUTE"
    P_CHART = "P_CHART"
    NP_CHART = "NP_CHART"


class ProblemStatusEnum(str, Enum):
    """Estado del problema 8D."""
    OPEN = "OPEN"
    IN_PROGRESS = "IN_PROGRESS"
    CONTAINMENT = "CONTAINMENT"
    ROOT_CAUSE_ANALYSIS = "ROOT_CAUSE_ANALYSIS"
    CORRECTIVE_ACTION = "CORRECTIVE_ACTION"
    VERIFICATION = "VERIFICATION"
    CLOSURE = "CLOSURE"


# ═══════════════════════════════════════════════════════════════════════════
# FMEA HEADERS (Cabeceras FMEA)
# ═══════════════════════════════════════════════════════════════════════════

class FmeaHeaderCreate(BaseModel):
    """Crear cabecera FMEA (campos requeridos únicamente)."""

    fmea_code: str = Field(
        ...,
        min_length=1,
        max_length=50,
        description="Código FMEA único (ej. FMEA-2026-001)"
    )
    fmea_type: FmeaTypeEnum = Field(
        ...,
        description="Tipo FMEA: DESIGN, PROCESS, SYSTEM"
    )
    title: str = Field(
        ...,
        min_length=1,
        max_length=255,
        description="Título del análisis FMEA"
    )
    process_name: Optional[str] = Field(
        default=None,
        max_length=255,
        description="Nombre del proceso (opcional)"
    )
    product_id: Optional[UUID] = Field(
        default=None,
        description="ID del producto relacionado (opcional)"
    )
    die_id: Optional[UUID] = Field(
        default=None,
        description="ID del troquel relacionado (opcional)"
    )
    team_leader_id: Optional[UUID] = Field(
        default=None,
        description="ID del líder de equipo (opcional)"
    )
    revision: int = Field(
        default=1,
        ge=1,
        description="Número de revisión"
    )
    status: FmeaStatusEnum = Field(
        default=FmeaStatusEnum.DRAFT,
        description="Estado: DRAFT, IN_PROGRESS, APPROVED, ARCHIVED"
    )
    notes: Optional[str] = Field(
        default=None,
        max_length=2000,
        description="Notas adicionales"
    )
    company_id: int = Field(
        default=10,
        description="ID empresa (RLS)"
    )

    model_config = ConfigDict(from_attributes=True)

    class Config:
        schema_extra = {
            "example": {
                "fmea_code": "FMEA-2026-001",
                "fmea_type": "PROCESS",
                "title": "Montaje Troquel M-2110",
                "process_name": "Stamping Assembly",
                "status": "DRAFT",
                "company_id": 10
            }
        }


class FmeaHeaderUpdate(BaseModel):
    """Actualizar cabecera FMEA."""

    title: Optional[str] = Field(
        default=None,
        max_length=255
    )
    process_name: Optional[str] = Field(
        default=None,
        max_length=255
    )
    product_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    team_leader_id: Optional[UUID] = None
    status: Optional[FmeaStatusEnum] = None
    revision: Optional[int] = Field(default=None, ge=1)
    notes: Optional[str] = Field(default=None, max_length=2000)

    model_config = ConfigDict(from_attributes=True)


class FmeaHeaderResponse(BaseModel):
    """Respuesta cabecera FMEA."""

    fmea_id: int
    fmea_code: str
    fmea_type: str
    title: str
    process_name: Optional[str]
    product_id: Optional[UUID]
    die_id: Optional[UUID]
    team_leader_id: Optional[UUID]
    revision: int
    status: str
    notes: Optional[str]
    created_at: datetime
    updated_at: datetime
    created_by: str
    modified_by: str
    company_id: int
    is_demo_data: bool

    model_config = ConfigDict(from_attributes=True)


# ═══════════════════════════════════════════════════════════════════════════
# FMEA ITEMS (Ítems de FMEA)
# ═══════════════════════════════════════════════════════════════════════════

class FmeaItemCreate(BaseModel):
    """Crear ítem FMEA con RPN (Risk Priority Number)."""

    fmea_id: int = Field(
        ...,
        description="ID cabecera FMEA"
    )
    process_step: str = Field(
        ...,
        min_length=1,
        max_length=200,
        description="Paso del proceso"
    )
    potential_failure_mode: str = Field(
        ...,
        min_length=1,
        max_length=500,
        description="Modo de fallo potencial"
    )
    potential_effect: str = Field(
        ...,
        min_length=1,
        max_length=500,
        description="Efecto potencial"
    )
    potential_cause: str = Field(
        ...,
        min_length=1,
        max_length=500,
        description="Causa potencial"
    )
    severity: int = Field(
        ...,
        ge=1,
        le=10,
        description="Severidad (1-10)"
    )
    occurrence: int = Field(
        ...,
        ge=1,
        le=10,
        description="Ocurrencia (1-10)"
    )
    detection: int = Field(
        ...,
        ge=1,
        le=10,
        description="Detección (1-10)"
    )
    current_prevention: Optional[str] = Field(
        default=None,
        max_length=500,
        description="Prevención actual"
    )
    current_detection: Optional[str] = Field(
        default=None,
        max_length=500,
        description="Detección actual"
    )
    recommended_action: Optional[str] = Field(
        default=None,
        max_length=1000,
        description="Acción recomendada"
    )
    action_responsible_id: Optional[UUID] = Field(
        default=None,
        description="ID responsable acción"
    )
    action_deadline: Optional[date] = Field(
        default=None,
        description="Plazo acción"
    )
    company_id: int = Field(default=10, description="ID empresa (RLS)")

    model_config = ConfigDict(from_attributes=True)

    @property
    def rpn(self) -> int:
        """Calcula RPN (Risk Priority Number)."""
        return self.severity * self.occurrence * self.detection


class FmeaItemUpdate(BaseModel):
    """Actualizar ítem FMEA."""

    process_step: Optional[str] = Field(default=None, max_length=200)
    potential_failure_mode: Optional[str] = Field(default=None, max_length=500)
    potential_effect: Optional[str] = Field(default=None, max_length=500)
    potential_cause: Optional[str] = Field(default=None, max_length=500)
    severity: Optional[int] = Field(default=None, ge=1, le=10)
    occurrence: Optional[int] = Field(default=None, ge=1, le=10)
    detection: Optional[int] = Field(default=None, ge=1, le=10)
    current_prevention: Optional[str] = Field(default=None, max_length=500)
    current_detection: Optional[str] = Field(default=None, max_length=500)
    recommended_action: Optional[str] = Field(default=None, max_length=1000)
    action_responsible_id: Optional[UUID] = None
    action_deadline: Optional[date] = None
    action_taken: Optional[str] = Field(default=None, max_length=1000)
    new_severity: Optional[int] = Field(default=None, ge=1, le=10)
    new_occurrence: Optional[int] = Field(default=None, ge=1, le=10)
    new_detection: Optional[int] = Field(default=None, ge=1, le=10)

    model_config = ConfigDict(from_attributes=True)


class FmeaItemResponse(BaseModel):
    """Respuesta ítem FMEA."""

    item_id: int
    fmea_id: int
    process_step: str
    potential_failure_mode: str
    potential_effect: str
    potential_cause: str
    severity: int
    occurrence: int
    detection: int
    rpn: int  # calculated
    current_prevention: Optional[str]
    current_detection: Optional[str]
    recommended_action: Optional[str]
    action_responsible_id: Optional[UUID]
    action_deadline: Optional[date]
    action_taken: Optional[str]
    new_severity: Optional[int]
    new_occurrence: Optional[int]
    new_detection: Optional[int]
    new_rpn: Optional[int]
    created_at: datetime
    updated_at: datetime
    created_by: str
    modified_by: str
    company_id: int

    model_config = ConfigDict(from_attributes=True)


# ═══════════════════════════════════════════════════════════════════════════
# CONTROL PLAN HEADERS (Cabeceras Plan de Control)
# ═══════════════════════════════════════════════════════════════════════════

class ControlPlanHeaderCreate(BaseModel):
    """Crear cabecera plan de control."""

    title: str = Field(
        ...,
        min_length=1,
        max_length=255,
        description="Título del plan"
    )
    plan_type: ControlPlanTypeEnum = Field(
        default=ControlPlanTypeEnum.PRODUCTION,
        description="Tipo: PROTOTYPE, PRE_SERIES, PRODUCTION"
    )
    product_id: Optional[UUID] = Field(default=None, description="ID producto")
    die_id: Optional[UUID] = Field(default=None, description="ID troquel")
    fmea_id: Optional[int] = Field(default=None, description="ID FMEA relacionado")
    revision: int = Field(default=1, ge=1, description="Revisión")
    status: Literal["DRAFT", "IN_PROGRESS", "APPROVED", "ARCHIVED"] = Field(
        default="DRAFT",
        description="Estado"
    )
    notes: Optional[str] = Field(default=None, max_length=2000)
    company_id: int = Field(default=10, description="ID empresa (RLS)")

    model_config = ConfigDict(from_attributes=True)


class ControlPlanHeaderUpdate(BaseModel):
    """Actualizar cabecera plan de control."""

    title: Optional[str] = Field(default=None, max_length=255)
    plan_type: Optional[ControlPlanTypeEnum] = None
    product_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    fmea_id: Optional[int] = None
    status: Optional[str] = None
    revision: Optional[int] = Field(default=None, ge=1)
    notes: Optional[str] = Field(default=None, max_length=2000)

    model_config = ConfigDict(from_attributes=True)


class ControlPlanHeaderResponse(BaseModel):
    """Respuesta cabecera plan de control."""

    plan_id: int
    title: str
    plan_type: str
    product_id: Optional[UUID]
    die_id: Optional[UUID]
    fmea_id: Optional[int]
    revision: int
    status: str
    notes: Optional[str]
    created_at: datetime
    updated_at: datetime
    created_by: str
    modified_by: str
    company_id: int
    is_demo_data: bool

    model_config = ConfigDict(from_attributes=True)


# ═══════════════════════════════════════════════════════════════════════════
# CONTROL PLAN ITEMS (Ítems Plan de Control)
# ═══════════════════════════════════════════════════════════════════════════

class ControlPlanItemCreate(BaseModel):
    """Crear ítem plan de control."""

    plan_id: int = Field(..., description="ID plan")
    characteristic: str = Field(
        ...,
        min_length=1,
        max_length=200,
        description="Característica a controlar"
    )
    measurement_type: str = Field(
        ...,
        max_length=50,
        description="Tipo medida (variables/attributes)"
    )
    specification: str = Field(
        ...,
        min_length=1,
        max_length=100,
        description="Especificación (ej. 10±0.5mm)"
    )
    control_method: str = Field(
        ...,
        max_length=200,
        description="Método control (ej. Calibre, Micrómetro)"
    )
    frequency: str = Field(
        ...,
        max_length=50,
        description="Frecuencia (cada N piezas/horas)"
    )
    reaction_plan: Optional[str] = Field(
        default=None,
        max_length=1000,
        description="Plan de reacción NOK"
    )
    responsible_id: Optional[UUID] = Field(default=None, description="ID responsable")
    company_id: int = Field(default=10, description="ID empresa (RLS)")

    model_config = ConfigDict(from_attributes=True)


class ControlPlanItemUpdate(BaseModel):
    """Actualizar ítem plan de control."""

    characteristic: Optional[str] = Field(default=None, max_length=200)
    measurement_type: Optional[str] = Field(default=None, max_length=50)
    specification: Optional[str] = Field(default=None, max_length=100)
    control_method: Optional[str] = Field(default=None, max_length=200)
    frequency: Optional[str] = Field(default=None, max_length=50)
    reaction_plan: Optional[str] = Field(default=None, max_length=1000)
    responsible_id: Optional[UUID] = None

    model_config = ConfigDict(from_attributes=True)


class ControlPlanItemResponse(BaseModel):
    """Respuesta ítem plan de control."""

    item_id: int
    plan_id: int
    characteristic: str
    measurement_type: str
    specification: str
    control_method: str
    frequency: str
    reaction_plan: Optional[str]
    responsible_id: Optional[UUID]
    created_at: datetime
    updated_at: datetime
    created_by: str
    modified_by: str
    company_id: int

    model_config = ConfigDict(from_attributes=True)


# ═══════════════════════════════════════════════════════════════════════════
# SPC READINGS (Lecturas SPC)
# ═══════════════════════════════════════════════════════════════════════════

class SpcReadingCreate(BaseModel):
    """Crear lectura SPC."""

    plan_id: int = Field(..., description="ID plan de control")
    reading_date: datetime = Field(..., description="Fecha/hora lectura")
    measurement_value: float = Field(
        ...,
        description="Valor medido"
    )
    unit: Optional[str] = Field(
        default=None,
        max_length=20,
        description="Unidad (mm, g, %)"
    )
    sample_size: Optional[int] = Field(
        default=1,
        ge=1,
        description="Tamaño muestra"
    )
    status: Literal["OK", "NOK", "OUT_OF_CONTROL"] = Field(
        default="OK",
        description="Estado lectura"
    )
    notes: Optional[str] = Field(default=None, max_length=500)
    operator_id: Optional[UUID] = Field(default=None, description="ID operario")
    machine_id: Optional[UUID] = Field(default=None, description="ID máquina")
    company_id: int = Field(default=10, description="ID empresa (RLS)")

    model_config = ConfigDict(from_attributes=True)


class SpcReadingUpdate(BaseModel):
    """Actualizar lectura SPC."""

    measurement_value: Optional[float] = None
    unit: Optional[str] = Field(default=None, max_length=20)
    status: Optional[str] = None
    notes: Optional[str] = Field(default=None, max_length=500)

    model_config = ConfigDict(from_attributes=True)


class SpcReadingResponse(BaseModel):
    """Respuesta lectura SPC."""

    reading_id: int
    plan_id: int
    reading_date: datetime
    measurement_value: float
    unit: Optional[str]
    sample_size: int
    status: str
    notes: Optional[str]
    operator_id: Optional[UUID]
    machine_id: Optional[UUID]
    created_at: datetime
    updated_at: datetime
    created_by: str
    company_id: int

    model_config = ConfigDict(from_attributes=True)


# ═══════════════════════════════════════════════════════════════════════════
# PROBLEM REPORTS 8D (Reportes 8D)
# ═══════════════════════════════════════════════════════════════════════════

class ProblemReport8dCreate(BaseModel):
    """Crear reporte problema 8D."""

    report_code: str = Field(
        ...,
        min_length=1,
        max_length=50,
        description="Código reporte (ej. 8D-2026-001)"
    )
    problem_statement: str = Field(
        ...,
        min_length=1,
        max_length=1000,
        description="Descripción problema"
    )
    problem_date: date = Field(
        ...,
        description="Fecha descubrimiento"
    )
    source: str = Field(
        ...,
        max_length=100,
        description="Origen (cliente, interno, proveedor)"
    )
    affected_products: Optional[str] = Field(
        default=None,
        max_length=500,
        description="Productos afectados"
    )
    affected_quantity: Optional[int] = Field(default=None, ge=0)
    status: ProblemStatusEnum = Field(
        default=ProblemStatusEnum.OPEN,
        description="Estado 8D"
    )
    team_leader_id: Optional[UUID] = Field(default=None, description="ID líder equipo")
    company_id: int = Field(default=10, description="ID empresa (RLS)")

    model_config = ConfigDict(from_attributes=True)


class ProblemReport8dUpdate(BaseModel):
    """Actualizar reporte problema 8D."""

    problem_statement: Optional[str] = Field(default=None, max_length=1000)
    affected_products: Optional[str] = Field(default=None, max_length=500)
    affected_quantity: Optional[int] = Field(default=None, ge=0)
    status: Optional[ProblemStatusEnum] = None
    team_leader_id: Optional[UUID] = None
    root_cause: Optional[str] = Field(default=None, max_length=2000)
    containment_action: Optional[str] = Field(default=None, max_length=1000)
    corrective_action: Optional[str] = Field(default=None, max_length=1000)
    effectiveness_check: Optional[str] = Field(default=None, max_length=1000)
    prevention_measures: Optional[str] = Field(default=None, max_length=1000)

    model_config = ConfigDict(from_attributes=True)


class ProblemReport8dResponse(BaseModel):
    """Respuesta reporte problema 8D."""

    report_id: int
    report_code: str
    problem_statement: str
    problem_date: date
    source: str
    affected_products: Optional[str]
    affected_quantity: Optional[int]
    status: str
    team_leader_id: Optional[UUID]
    root_cause: Optional[str]
    containment_action: Optional[str]
    corrective_action: Optional[str]
    effectiveness_check: Optional[str]
    prevention_measures: Optional[str]
    created_at: datetime
    updated_at: datetime
    created_by: str
    modified_by: str
    company_id: int
    is_demo_data: bool

    model_config = ConfigDict(from_attributes=True)


# ═══════════════════════════════════════════════════════════════════════════
# RESPONSE COLLECTIONS
# ═══════════════════════════════════════════════════════════════════════════

class FmeaHeadersList(BaseModel):
    """Lista de cabeceras FMEA."""
    items: List[FmeaHeaderResponse]
    total: int
    page: int
    page_size: int


class ControlPlanHeadersList(BaseModel):
    """Lista de cabeceras planes de control."""
    items: List[ControlPlanHeaderResponse]
    total: int
    page: int
    page_size: int


class SpcReadingsList(BaseModel):
    """Lista de lecturas SPC."""
    items: List[SpcReadingResponse]
    total: int
    page: int
    page_size: int


class ProblemReportsList(BaseModel):
    """Lista de reportes 8D."""
    items: List[ProblemReport8dResponse]
    total: int
    page: int
    page_size: int
