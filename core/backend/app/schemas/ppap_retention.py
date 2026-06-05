"""Pydantic schemas para V683 PPAP retention overrides (IATF Recambios R13).

Solo security_level >= 7 puede crear override (Director).
Cada POST inserta también fila en dome_audit.audit_log.
NO usar `from __future__ import annotations`.
"""
from datetime import datetime
from typing import Literal, Optional
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field


class PpapRetentionOverrideCreate(BaseModel):
    """Crea override que autoriza eliminar evidencia PPAP < 60 meses."""

    model_config = ConfigDict(str_strip_whitespace=True)

    target_table: Literal["ppap_submissions", "ppap_elements", "ppap_spc_evidence"] = Field(
        ..., description="Tabla PPAP sobre la que se autoriza el delete excepcional"
    )
    target_row_id: UUID = Field(..., description="ID de la fila a borrar")
    reason: str = Field(
        ...,
        min_length=50,
        max_length=2000,
        description="Razón detallada (mínimo 50 chars) — auditor externo preguntará",
    )
    expires_at: Optional[datetime] = Field(
        None, description="Cuándo expira el override (recomendado para auditoría)"
    )


class PpapRetentionOverrideResponse(BaseModel):
    """Respuesta override creada."""

    override_id: UUID
    target_table: str
    target_row_id: UUID
    authorized_by: UUID
    reason: str
    expires_at: Optional[datetime] = None
    company_id: Optional[str] = None
    created_at: Optional[str] = None
    audit_log_id: Optional[int] = None
