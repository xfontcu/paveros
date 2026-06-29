"""
Esquemas Pydantic para la gestión de troqueles (dies).
Define los modelos de entrada/salida para las operaciones CRUD de troqueles.
"""

from datetime import datetime, date
from enum import Enum
from typing import Any, Optional
from uuid import UUID

from pydantic import BaseModel, Field, ConfigDict

from app.schemas.common import AuditMixin
from app.schemas.base_schemas import CompanyMixin


# --- Enumeraciones ---

class DieStatusEnum(str, Enum):
    # Alineado EXACTO con CHECK ck_dies_status (forense 2026-06-25): solo estos 6 valores.
    ACTIVE = "active"
    DESIGN = "design"
    MANUFACTURING = "manufacturing"
    MAINTENANCE = "maintenance"
    RETIRED = "retired"
    SCRAPPED = "scrapped"


# --- Esquemas Base ---

class DieBase(BaseModel):
    process_type_id: UUID = Field(description="ID del tipo de proceso")
    press_line_id: Optional[UUID] = Field(default=None, description="ID de la línea de prensa")
    shut_height_mm: Optional[float] = Field(default=None, ge=0)
    strip_width_mm: Optional[float] = Field(default=None, ge=0)
    progression_mm: Optional[float] = Field(default=None, ge=0)
    num_stages: Optional[int] = Field(default=None, ge=1)
    status: Optional[DieStatusEnum] = Field(default=DieStatusEnum.ACTIVE)
    notes: Optional[str] = Field(default=None, max_length=2000)


class DieCreate(CompanyMixin):
    """Create new die/tool with company isolation (RLS enforced).

    Fields:
        process_type_id: Process type UUID
        press_line_id: Press/line UUID (optional)
        shut_height_mm: Shut height (mm, optional, non-negative)
        strip_width_mm: Strip width (mm, optional, non-negative)
        progression_mm: Progression (mm, optional, non-negative)
        num_stages: Number of stages (optional, positive)
        status: Die status (active, design, manufacturing, maintenance, retired, scrapped)
        notes: Notes (optional, max 2000 chars)
        die_number: Die number (auto-generated if empty, optional)
        company_id: Company isolation (RLS enforced)
    """
    process_type_id: UUID = Field(..., description="Process type UUID")
    press_line_id: Optional[UUID] = Field(default=None, description="Press line UUID")
    shut_height_mm: Optional[float] = Field(default=None, ge=0)
    strip_width_mm: Optional[float] = Field(default=None, ge=0)
    progression_mm: Optional[float] = Field(default=None, ge=0)
    num_stages: Optional[int] = Field(default=None, ge=1)
    status: Optional[DieStatusEnum] = Field(default=DieStatusEnum.ACTIVE)
    notes: Optional[str] = Field(default=None, max_length=2000)
    die_number: Optional[str] = Field(default=None, max_length=30, description="Die number (auto-generated if empty)")

    model_config = ConfigDict(from_attributes=True)


class DieUpdate(BaseModel):
    process_type_id: Optional[UUID] = None
    press_line_id: Optional[UUID] = None
    shut_height_mm: Optional[float] = Field(default=None, ge=0)
    strip_width_mm: Optional[float] = Field(default=None, ge=0)
    progression_mm: Optional[float] = Field(default=None, ge=0)
    num_stages: Optional[int] = Field(default=None, ge=1)
    status: Optional[DieStatusEnum] = None
    notes: Optional[str] = Field(default=None, max_length=2000)


# --- Esquemas de Respuesta ---

class DieResponse(BaseModel):
    id: Any
    company_id: int
    die_number: str
    process_type_id: Optional[Any] = None
    press_line_id: Optional[Any] = None
    status: str
    num_stages: Optional[int] = None
    shut_height_mm: Optional[float] = None
    strip_width_mm: Optional[float] = None
    progression_mm: Optional[float] = None
    current_strokes: int = 0
    total_strokes_lifetime: int = 0
    last_maintenance_date: Optional[Any] = None
    next_maintenance_due: Optional[Any] = None
    notes: Optional[str] = None
    created_at: Optional[Any] = None
    modified_at: Optional[Any] = None
    model_config = {"from_attributes": True}


# --- Esquemas BOM ---

class DieBomCreate(BaseModel):
    component_def_id: UUID = Field(description="ID del componente (die_components)")
    stage_number: int = Field(default=1, ge=1, description="Número de etapa")
    position_in_stage: Optional[str] = Field(default=None, max_length=20)
    quantity_required: int = Field(default=1, ge=1)
    is_critical: bool = Field(default=False)
    notes: Optional[str] = Field(default=None, max_length=500)


class DieBomUpdate(BaseModel):
    component_def_id: Optional[UUID] = None
    stage_number: Optional[int] = Field(default=None, ge=1)
    position_in_stage: Optional[str] = Field(default=None, max_length=20)
    quantity_required: Optional[int] = Field(default=None, ge=1)
    is_critical: Optional[bool] = None
    notes: Optional[str] = Field(default=None, max_length=500)


class DieListItem(BaseModel):
    id: Any
    company_id: Any
    die_number: str
    process_type_name: Optional[str] = None
    press_line_name: Optional[str] = None
    status: str
    current_strokes: int = 0
    total_strokes_lifetime: int = 0
    num_stages: Optional[int] = None
    last_maintenance_date: Optional[Any] = None
    next_maintenance_due: Optional[Any] = None
    created_at: Optional[Any] = None
    modified_at: Optional[Any] = None
    model_config = {"from_attributes": True}


# --- Esquemas de Attachments ---

class DieAttachmentFileTypeEnum(str, Enum):
    PDF = "pdf"
    DWG = "dwg"
    DXF = "dxf"
    JPG = "jpg"
    JPEG = "jpeg"
    PNG = "png"
    STEP = "step"
    STP = "stp"


class DieAttachmentCreate(BaseModel):
    file_type: DieAttachmentFileTypeEnum = Field(description="Tipo de archivo (pdf, dwg, dxf, jpg, png, step, stp)")


class DieAttachmentResponse(BaseModel):
    id: UUID
    die_id: UUID
    file_path: str = Field(description="Ruta relativa del archivo")
    file_type: str
    original_filename: str
    uploaded_by: str = Field(description="staff_id del usuario que subió")
    uploaded_at: datetime
    is_active: bool = True

    model_config = {"from_attributes": True}
