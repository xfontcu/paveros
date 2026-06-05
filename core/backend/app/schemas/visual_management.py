"""
Schemas Pydantic — Visual Management (LED Balizas)
Sprint 2 — PaverBD v233
"""
from typing import Optional
from pydantic import BaseModel, Field


class LEDCommandCreate(BaseModel):
    """Payload para publicar un comando LED a una baliza."""
    device_id: str = Field(..., min_length=1, max_length=100, description="ID del dispositivo LED")
    color: str = Field(..., min_length=1, max_length=50, description="Color: red | green | yellow | blue | white | off")
    pattern: str = Field(default="solid", description="Patrón: solid | blink | pulse | rotate")
    duration_ms: Optional[int] = Field(default=None, ge=100, le=3_600_000, description="Duración en ms (None = indefinido)")


class LEDCommandResponse(BaseModel):
    """Respuesta tras publicar un comando LED."""
    command_id: Optional[str] = None
    device_id: str
    color: str
    pattern: str
    duration_ms: Optional[int] = None
    mqtt_published: bool
    message: str
