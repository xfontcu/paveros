"""Pydantic schemas para V682 spare_part approvals (IATF Recambios R9).

Workflow 3 firmas: Engineering Lead -> Quality Lead -> Compliance.
Estados: DRAFT -> PENDING_ENG -> PENDING_QC -> PENDING_COMP -> APPROVED | REJECTED.
NO usar `from __future__ import annotations`.
"""
from typing import Literal, Optional
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field


class SparePartApprovalCreate(BaseModel):
    """Crea aprobación nueva — sale como DRAFT y pasa a PENDING_ENG automáticamente."""

    model_config = ConfigDict(str_strip_whitespace=True)

    spare_part_id: UUID = Field(..., description="FK maintenance.spare_part_inventory.id")
    approval_type: Literal["NEW", "REVISION", "DEACTIVATION"] = Field(
        ..., description="NEW=spare nuevo; REVISION=cambio diseño; DEACTIVATION=baja"
    )
    revision: str = Field(..., min_length=1, max_length=20, description="Revisión spare ej: A, B, R01")
    previous_approval_id: Optional[UUID] = Field(
        None, description="Self-FK para hash-chain entre revisiones (obligatorio si REVISION)"
    )
    ppap_submission_id: Optional[UUID] = Field(None, description="Cross-link PPAP")
    die_id: Optional[UUID] = Field(None, description="FK engineering.dies (opcional)")
    die_component_id: Optional[UUID] = Field(None, description="FK engineering.die_components (opcional)")
    notes: Optional[str] = Field(None, max_length=2000)


class SparePartApprovalSign(BaseModel):
    """Firma de un paso (engineering/quality/compliance).

    signed_by NUNCA viene del request — se inyecta desde JWT claims server-side.
    """

    model_config = ConfigDict(str_strip_whitespace=True)

    notes: Optional[str] = Field(None, max_length=2000, description="Notas opcionales de la firma")


class SparePartApprovalReject(BaseModel):
    """Rechazo desde cualquier estado (solo security_level >= 7)."""

    model_config = ConfigDict(str_strip_whitespace=True)

    rejection_reason: str = Field(
        ...,
        min_length=20,
        max_length=2000,
        description="Razón rechazo detallada (mínimo 20 chars para auditoría IATF)",
    )


class SparePartApprovalResponse(BaseModel):
    """Respuesta canónica aprobación (oculta hash binarios)."""

    approval_id: UUID
    spare_part_id: UUID
    approval_type: str
    revision: str
    status: str
    current_step: Optional[str] = None
    engineering_lead_id: Optional[UUID] = None
    engineering_signed_at: Optional[str] = None
    quality_lead_id: Optional[UUID] = None
    quality_signed_at: Optional[str] = None
    compliance_id: Optional[UUID] = None
    compliance_signed_at: Optional[str] = None
    approval_date: Optional[str] = None
    rejection_reason: Optional[str] = None
    previous_approval_id: Optional[UUID] = None
    ppap_submission_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    die_component_id: Optional[UUID] = None
    notes: Optional[str] = None
    company_id: Optional[str] = None
    created_at: Optional[str] = None
