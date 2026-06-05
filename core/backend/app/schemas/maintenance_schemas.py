"""
Maintenance Scheduler - Pydantic Schemas
PaverOS V712 - ops.maintenance_history API contracts (task #73)

NOTA: NO usar `from __future__ import annotations` (memoria feedback_pydantic_future_annotations
PydanticUndefinedAnnotation rompe backend startup).

Mirror DDL V712 (ops.maintenance_history):
  - maint_id BIGINT IDENTITY PK
  - frequency NVARCHAR(20)  IN (daily|weekly|monthly|quarterly|annual)
  - task_code NVARCHAR(20)  D1..D10, W1..W10, M1..M10, Q1..Q7, A1..A10
  - started_at, finished_at DATETIME2(3)
  - duration_ms INT
  - success BIT
  - rows_affected BIGINT
  - output_summary, error_message NVARCHAR(MAX)
  - executed_by NVARCHAR(200)
"""

from datetime import datetime
from typing import List, Optional

from pydantic import BaseModel, ConfigDict, Field


VALID_FREQUENCIES = ("daily", "weekly", "monthly", "quarterly", "annual")


# ============================================
# RESPONSE MODELS
# ============================================


class MaintenanceHistoryItem(BaseModel):
    """Item de lista en GET /maintenance/history — ultima ejecucion."""

    maint_id: int = Field(..., description="BIGINT IDENTITY PK ops.maintenance_history")
    frequency: str = Field(..., description="daily|weekly|monthly|quarterly|annual")
    task_code: Optional[str] = Field(None, description="Codigo tarea (D1..D10, W1..W10, ...) o NULL si stub")
    started_at: datetime = Field(..., description="Timestamp UTC inicio ejecucion")
    finished_at: Optional[datetime] = Field(None, description="Timestamp UTC fin ejecucion (NULL si en curso)")
    duration_ms: Optional[int] = Field(None, description="Duracion ms (finished - started)")
    success: bool = Field(..., description="True si ejecucion completa OK")
    rows_affected: Optional[int] = Field(None, description="Filas afectadas (si aplica)")
    output_summary: Optional[str] = Field(None, description="Resumen output")
    error_message: Optional[str] = Field(None, description="Mensaje error si success=0")
    executed_by: str = Field(..., description="SUSER_SNAME del executor")

    model_config = ConfigDict(from_attributes=True)


class MaintenanceUpcomingItem(BaseModel):
    """Item de lista en GET /maintenance/upcoming — proxima ventana programada."""

    frequency: str = Field(..., description="daily|weekly|monthly|quarterly|annual")
    next_run_at: datetime = Field(..., description="Datetime local proxima ventana")
    overdue: bool = Field(..., description="True si la ventana esperada ya paso y no se ejecuto")
    last_success_at: Optional[datetime] = Field(None, description="Ultimo success=1")

    model_config = ConfigDict(from_attributes=True)


class MaintenanceStatusSummary(BaseModel):
    """Resumen GET /maintenance/status — ultimo por frecuencia."""

    frequency: str
    last_run_at: Optional[datetime] = Field(None, description="started_at ultimo intento")
    last_success_at: Optional[datetime] = Field(None, description="started_at ultimo success=1")
    last_success: Optional[bool] = Field(None, description="Bool del ultimo intento")
    last_duration_ms: Optional[int] = None
    last_error_message: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class MaintenanceRunResponse(BaseModel):
    """Respuesta a POST /maintenance/run/{frequency} — trigger manual aceptado."""

    frequency: str
    triggered_at: datetime
    triggered_by: str
    sp_name: str = Field(..., description="dbo.sp_maint_<frequency>")
    detail: str = Field(..., description="Mensaje informativo (sync OK o async dispatched)")

    model_config = ConfigDict(from_attributes=True)


class MaintenanceErrorResponse(BaseModel):
    error_code: int
    error_message: str
    details: Optional[str] = None


__all__ = [
    "VALID_FREQUENCIES",
    "MaintenanceHistoryItem",
    "MaintenanceUpcomingItem",
    "MaintenanceStatusSummary",
    "MaintenanceRunResponse",
    "MaintenanceErrorResponse",
]
