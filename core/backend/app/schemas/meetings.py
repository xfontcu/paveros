"""
Esquemas Pydantic para Reuniones, Actas, Acciones y Decisiones
Gestión completa: convocatoria → grabación → acta IA → aprobación → acciones
"""

from typing import Optional
from uuid import UUID
from pydantic import BaseModel, Field, ConfigDict


class MeetingCreate(BaseModel):
    """Create new meeting."""
    company_id: Optional[int] = None
    title: str = Field(..., min_length=3, max_length=300)
    meeting_type: str = Field(default="general", max_length=30)
    meeting_date: Optional[str] = Field(None, description="Meeting date/time in ISO format")
    location: Optional[str] = Field(None, max_length=200)
    duration_minutes: Optional[int] = Field(None, gt=0)

    model_config = ConfigDict(from_attributes=True)


class MeetingUpdate(BaseModel):
    """Update meeting details."""
    title: Optional[str] = Field(None, min_length=3, max_length=300)
    meeting_type: Optional[str] = Field(None, max_length=30)
    meeting_date: Optional[str] = None
    location: Optional[str] = Field(None, max_length=200)
    duration_minutes: Optional[int] = Field(None, gt=0)
    acta_text: Optional[str] = None
    transcript_text: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class AttendeeCreate(BaseModel):
    """Add attendee to meeting."""
    staff_id: Optional[UUID] = None
    external_name: Optional[str] = Field(None, max_length=200)
    external_company: Optional[str] = Field(None, max_length=200)
    role: str = Field(default="asistente", max_length=30)
    attended: bool = Field(default=False)

    model_config = ConfigDict(from_attributes=True)


class ActionCreate(BaseModel):
    """Create meeting action item."""
    description: str = Field(..., min_length=5, max_length=500)
    detailed_notes: Optional[str] = None
    assigned_to: UUID
    deadline: str = Field(..., description="Due date YYYY-MM-DD")
    escalate_to: Optional[UUID] = None
    priority: int = Field(default=3, ge=1, le=5)
    requires_staff_time: bool = Field(default=False)
    estimated_hours: Optional[float] = Field(None, ge=0)
    work_location: Optional[str] = Field(None, max_length=100)
    milestone_date: Optional[str] = None
    milestone_description: Optional[str] = Field(None, max_length=300)

    model_config = ConfigDict(from_attributes=True)


class ActionUpdate(BaseModel):
    """Update meeting action."""
    description: Optional[str] = Field(None, min_length=5, max_length=500)
    detailed_notes: Optional[str] = None
    assigned_to: Optional[UUID] = None
    deadline: Optional[str] = None
    escalate_to: Optional[UUID] = None
    priority: Optional[int] = Field(None, ge=1, le=5)
    estimated_hours: Optional[float] = Field(None, ge=0)
    work_location: Optional[str] = Field(None, max_length=100)
    milestone_date: Optional[str] = None
    milestone_description: Optional[str] = Field(None, max_length=300)
    milestone_completed: Optional[bool] = None

    model_config = ConfigDict(from_attributes=True)


class ActionCompleteRequest(BaseModel):
    """Request to complete action (with optional know-how generation)."""
    completion_notes: Optional[str] = Field(None, max_length=500)
    generate_knowhow: bool = Field(default=False, description="Generate know-how entry on completion")
    knowhow_title: Optional[str] = Field(None, max_length=300)
    knowhow_domain: Optional[str] = Field(None, max_length=50)

    model_config = ConfigDict(from_attributes=True)


class DecisionCreate(BaseModel):
    """Create decision/conclusion from meeting."""
    decision_text: str = Field(..., min_length=5, max_length=500)
    decision_domain: str = Field(..., min_length=1, max_length=50)
    generate_knowhow: bool = Field(default=True, description="Auto-generate know-how")

    model_config = ConfigDict(from_attributes=True)


class MeetingLinkCreate(BaseModel):
    """Link meeting to business object (die, product, order, etc)."""
    entity_type: str = Field(..., min_length=1, max_length=50)
    entity_id: UUID

    model_config = ConfigDict(from_attributes=True)
