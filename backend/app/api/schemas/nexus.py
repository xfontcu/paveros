"""
Schemas Pydantic — Nexus 3 niveles (colas Fractal)
Sprint 3 ERS Fractal 4.0
"""
from pydantic import BaseModel, Field
from typing import Optional, Any


class NexusEnqueueRequest(BaseModel):
    department_id: str
    task_type: str
    priority: int = Field(default=50, ge=1, le=100)
    payload_json: Optional[dict] = None
    assigned_to: Optional[str] = None
    machine_id: Optional[str] = None


class NexusGetNextRequest(BaseModel):
    pass


class NexusDetectBottleneckParams(BaseModel):
    threshold: int = Field(default=20, ge=1, le=1000)


class NexusConsolidateRequest(BaseModel):
    company_id: Optional[str] = None


class NexusOrchestrateRequest(BaseModel):
    pass
