"""
Schemas Pydantic — PLC & Edge AI
Sprint 2 — PaverBD v233
"""
from typing import Optional, Any
from pydantic import BaseModel, Field


class PLCArmRequestCreate(BaseModel):
    """Payload para solicitar autorización de arranque de prensa."""
    machine_id: str = Field(..., min_length=1, max_length=100)
    entity_type: str = Field(..., description="Tipo de entidad: manufacturing_order | production_order")
    entity_id: str = Field(..., min_length=1, max_length=100, description="ID de la OF/OP")


class PLCArmRequestResponse(BaseModel):
    """Respuesta de autorización de arranque."""
    arm_token: Optional[str] = None
    arm_authorized: bool
    machine_id: str
    entity_type: str
    entity_id: str
    reason: Optional[str] = None


class EdgeAIEventCreate(BaseModel):
    """Evento de parada generado por el módulo Edge AI del PLC."""
    machine_id: str = Field(..., min_length=1, max_length=100)
    anomaly_type: str = Field(..., min_length=1, max_length=100, description="Tipo de anomalía detectada")
    score: float = Field(..., ge=0.0, le=1.0, description="Score de confianza 0–1")
    decision: str = Field(..., description="Decisión tomada: stop | warn | ok")
    latency_ms: int = Field(..., ge=0, description="Latencia de inferencia en ms")
    payload: Optional[Any] = Field(default=None, description="Payload adicional JSON del evento")


class EdgeAIEventResponse(BaseModel):
    """Respuesta tras registrar un evento Edge AI."""
    event_id: Optional[str] = None
    machine_id: str
    anomaly_type: str
    decision: str
    registered: bool
