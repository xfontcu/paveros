"""Pydantic schemas para V684 run-at-rate cards (IATF Recambios R14).

Workflow: DRAFT -> RUNNING -> PASSED | FAILED | ABORTED.
Gate para auto-fabricación masiva spare parts.
NO usar `from __future__ import annotations`.
"""
from decimal import Decimal
from typing import Optional
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, model_validator


class RunAtRateCardCreate(BaseModel):
    """Crea Run-at-Rate Card en estado DRAFT (auto pasará a RUNNING).

    Defaults IATF / AIAG PPAP §2.2.10.7:
      target_yield_pct = 95.00%
      target_cpk = 1.330
      target_ftr_pct = 90.00%
    """

    model_config = ConfigDict(str_strip_whitespace=True)

    rar_code: str = Field(..., min_length=3, max_length=30, description="Código único RaR (ej: RAR-2026-001)")
    spare_part_id: UUID = Field(..., description="FK maintenance.spare_part_inventory.id")
    die_id: Optional[UUID] = Field(None, description="FK engineering.dies (opcional)")
    machine_id: Optional[UUID] = Field(None, description="FK maintenance.machines (opcional)")
    cavities: int = Field(..., gt=0, description="Número cavidades troquel")
    cycle_time_seconds: Decimal = Field(..., gt=Decimal("0"), description="Tiempo ciclo en segundos")
    parts_per_run: int = Field(..., gt=0, description="Total piezas previstas en la corrida")
    target_yield_pct: Decimal = Field(
        default=Decimal("95.00"), ge=Decimal("0"), le=Decimal("100"),
        description="Target yield % (default 95)",
    )
    target_cpk: Decimal = Field(
        default=Decimal("1.330"), ge=Decimal("0"),
        description="Target Cpk (default 1.33 AIAG)",
    )
    target_ftr_pct: Decimal = Field(
        default=Decimal("90.00"), ge=Decimal("0"), le=Decimal("100"),
        description="Target First-Time-Right % (default 90)",
    )
    ppap_submission_id: Optional[UUID] = Field(None, description="Cross-link PPAP")


class RunAtRateCardApprove(BaseModel):
    """Aprueba/cierra RaR. yield_pct + ftr_pct se calculan server-side."""

    model_config = ConfigDict(str_strip_whitespace=True)

    good_parts: int = Field(..., ge=0, description="Piezas conformes")
    scrap_parts: int = Field(..., ge=0, description="Piezas chatarra (no conformes finales)")
    rework_parts: int = Field(default=0, ge=0, description="Piezas reparadas (no FTR)")
    cpk: Decimal = Field(..., ge=Decimal("0"), description="Cpk medido en la corrida")
    notes: Optional[str] = Field(None, max_length=2000)

    @model_validator(mode="after")
    def _validate_at_least_one_part(self) -> "RunAtRateCardApprove":
        if (self.good_parts + self.scrap_parts) <= 0:
            raise ValueError("good_parts + scrap_parts debe ser > 0 para calcular yield")
        if self.rework_parts > self.good_parts:
            raise ValueError("rework_parts no puede ser mayor que good_parts")
        return self


class RunAtRateCardResponse(BaseModel):
    """Respuesta canónica RaR."""

    rar_id: UUID
    rar_code: str
    spare_part_id: UUID
    die_id: Optional[UUID] = None
    machine_id: Optional[UUID] = None
    status: str
    cavities: int
    cycle_time_seconds: Optional[float] = None
    parts_per_run: int
    target_yield_pct: Optional[float] = None
    target_cpk: Optional[float] = None
    target_ftr_pct: Optional[float] = None
    yield_pct: Optional[float] = None
    cpk: Optional[float] = None
    ftr_pct: Optional[float] = None
    good_parts: Optional[int] = None
    scrap_parts: Optional[int] = None
    rework_parts: Optional[int] = None
    run_started_at: Optional[str] = None
    run_ended_at: Optional[str] = None
    approved_by: Optional[UUID] = None
    approved_at: Optional[str] = None
    rejected_reason: Optional[str] = None
    ppap_submission_id: Optional[UUID] = None
    company_id: Optional[str] = None
    created_at: Optional[str] = None
