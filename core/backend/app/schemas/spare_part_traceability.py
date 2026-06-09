"""Pydantic schemas para V681 spare_part lot traceability (IATF Recambios R3).

Cradle-to-grave FIFO traceability de lotes spare_part entregados a cliente.
NO usar `from __future__ import annotations` (rompe pydantic forward refs).
"""
import re
from typing import Optional
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator


# Patrón production_lot V681: 1-3 letras + dash + 4-8 dígitos + dash + 2-6 alfanum
_PRODUCTION_LOT_RE = re.compile(r"^[A-Z]{1,3}-\d{4,8}-[A-Z0-9]{2,6}$")


class SparePartLotTraceCreate(BaseModel):
    """Crea entrada lot trace para envío spare a cliente (V681 INSERT path)."""

    model_config = ConfigDict(str_strip_whitespace=True)

    spare_part_id: UUID = Field(..., description="FK maintenance.spare_part_inventory.id")
    customer_id: Optional[UUID] = Field(None, description="FK commercial.customers.id (opcional)")
    material_lot_id: Optional[UUID] = Field(
        None,
        description="FK opcional engineering.raw_material_lots.id (V759, trazabilidad §8.5.2 IATF)",
    )
    production_lot: str = Field(
        ...,
        min_length=1,
        max_length=80,
        description="Lote producción formato AAA-NNNNNNNN-XXXXXX (1-3 letras + 4-8 dígitos + 2-6 alfanum)",
    )
    customer_po_number: Optional[str] = Field(None, max_length=80)
    quantity_shipped: int = Field(..., gt=0, description="Cantidad enviada (>0)")
    ship_address_country: Optional[str] = Field(
        None, max_length=2, description="ISO-3166-1 alpha-2 (ES, PT, FR...)"
    )
    ship_carrier: Optional[str] = Field(None, max_length=80)
    ship_tracking_ref: Optional[str] = Field(None, max_length=120)

    @field_validator("production_lot")
    @classmethod
    def _validate_lot_format(cls, v: str) -> str:
        if not _PRODUCTION_LOT_RE.match(v):
            raise ValueError(
                "production_lot debe seguir formato A[AA]-NNNN[NNNN]-XX[XXXX] "
                "(letras mayúsculas, dígitos, alfanum)"
            )
        return v

    @field_validator("ship_address_country")
    @classmethod
    def _validate_country(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return v
        v = v.upper().strip()
        if len(v) != 2 or not v.isalpha():
            raise ValueError("ship_address_country debe ser ISO-3166-1 alpha-2 (2 letras)")
        return v


class SparePartLotTraceReturn(BaseModel):
    """Marca un lot trace como returned (V681 UPDATE path)."""

    model_config = ConfigDict(str_strip_whitespace=True)

    returned_reason: str = Field(
        ...,
        min_length=10,
        max_length=400,
        description="Razón devolución (mínimo 10 chars para auditoría)",
    )
    rma_id: Optional[UUID] = Field(None, description="FK opcional a sistema RMA externo")


class SparePartLotTraceResponse(BaseModel):
    """Respuesta canónica de un lot trace (sin exponer hash_chain bruto)."""

    lot_trace_id: UUID
    spare_part_id: UUID
    customer_id: Optional[UUID] = None
    material_lot_id: Optional[UUID] = None
    production_lot: str
    customer_po_number: Optional[str] = None
    quantity_shipped: int
    fifo_position: int
    shipped_at: Optional[str] = None
    returned_at: Optional[str] = None
    returned_reason: Optional[str] = None
    ship_address_country: Optional[str] = None
    ship_carrier: Optional[str] = None
    ship_tracking_ref: Optional[str] = None
    company_id: Optional[str] = None
    created_at: Optional[str] = None
