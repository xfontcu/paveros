"""
Esquemas Pydantic para el Modulo de Mantenimiento.
Programacion de mantenimiento BD y Kanban de OTs de mantenimiento.
"""

from typing import Optional
from uuid import UUID

from pydantic import BaseModel, Field


# ════════════════════════════════════════════════════════���═════════════════
# MAINTENANCE BD (maintenance_bd.py)
# ══════════════════════════════════════════════════════════════════════════

class ScheduleUpdate(BaseModel):
    enabled: Optional[bool] = None
    start_hour: Optional[int] = Field(None, ge=0, le=23)
    start_minute: Optional[int] = Field(None, ge=0, le=59)
    freq_type: Optional[int] = Field(None, description="4=diario, 8=semanal, 16=mensual")
    freq_interval: Optional[int] = Field(None, ge=1)


# ══════════════════════════════════════════════════════════════════════════
# MAINTENANCE KANBAN (maintenance_kanban.py)
# ═════════════════════════════════════════════════════════════════════��════

class MaintenanceReorderRequest(BaseModel):
    """Solicitud para mover una OT de mantenimiento a otro estado."""
    wo_id: UUID
    new_status: str = Field(..., description="Nuevo estado: draft, pending, assigned, in_progress, on_hold, completed")
    new_technician_id: Optional[UUID] = None
    new_priority: Optional[int] = Field(None, ge=1, le=5)
