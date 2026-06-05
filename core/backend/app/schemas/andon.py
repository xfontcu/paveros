"""
Schemas Pydantic v2 — Andon IoT (V246/V241)
"""
from pydantic import BaseModel, Field
from typing import Optional, Any
from datetime import datetime

_VALID_CATEGORIES = {
    "machine_breakdown", "quality_issue", "material_shortage",
    "tooling_issue", "safety_concern", "help_required",
}
_VALID_URGENCIES = {"info", "low", "medium", "high", "critical"}
_VALID_STATUSES = {"open", "acknowledged", "in_progress", "resolved", "closed"}


class AndonCallRequest(BaseModel):
    event_category: str = Field(..., description=f"Categoría: {', '.join(sorted(_VALID_CATEGORIES))}")
    urgency: str = Field(..., description=f"Urgencia: {', '.join(sorted(_VALID_URGENCIES))}")
    machine_id: Optional[str] = None
    message: Optional[str] = Field(None, max_length=500)


class AndonAcknowledgeRequest(BaseModel):
    acknowledged_by: str = Field(..., description="staff_id del supervisor que acusa recibo")


class AndonResolveRequest(BaseModel):
    resolution_notes: Optional[str] = Field(None, max_length=1000)


class IotFilterRequest(BaseModel):
    department_id: str
    machine_id: Optional[str] = None
    event_type: str
    severity: str
    payload_json: Optional[Any] = None
