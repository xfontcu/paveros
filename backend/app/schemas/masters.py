"""Schemas de datos maestros - PaverBD v27"""
from __future__ import annotations
from datetime import datetime
from decimal import Decimal
from typing import Optional
from uuid import UUID
from pydantic import BaseModel


class MaterialResponse(BaseModel):
    id: UUID
    code: str
    name: str
    material_group: str
    density_kg_m3: Optional[Decimal] = None
    hardness_hrc: Optional[Decimal] = None
    tensile_strength_mpa: Optional[int] = None


class CoatingResponse(BaseModel):
    id: UUID
    code: str
    name: str
    coating_type: str
    max_temperature_c: Optional[int] = None
    friction_coefficient: Optional[Decimal] = None


class SupplierResponse(BaseModel):
    id: UUID
    code: str
    name: str
    tax_id: Optional[str] = None
    country_code: Optional[str] = None
    is_homologated: bool = False
    supplier_type: str
    lead_time_days: Optional[int] = None


class LocationResponse(BaseModel):
    id: UUID
    company_id: int
    code: str
    name: str
    location_type: str
    parent_location_id: Optional[UUID] = None


class ProcessTypeCreate(BaseModel):
    """Payload de alta de un tipo de proceso.
    Requiere permiso masters.write (ROL47 L7 en el estado actual del proyecto).
    """
    code: str
    name: str
    description: Optional[str] = None


class ProcessTypeResponse(BaseModel):
    id: UUID
    code: str
    name: str
    description: Optional[str] = None


class PressLineResponse(BaseModel):
    id: UUID
    company_id: int
    code: str
    name: str
    tonnage_tons: Optional[int] = None
    table_length_mm: Optional[Decimal] = None
    table_width_mm: Optional[Decimal] = None
    strokes_per_minute: Optional[int] = None
    location_name: Optional[str] = None
