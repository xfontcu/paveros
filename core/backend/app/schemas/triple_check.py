"""
Schemas Pydantic v2 — Triple Check (V245/V251)
"""
from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime


class TripleCheckEvaluateRequest(BaseModel):
    entity_type: str = Field(..., description="Tipo de entidad: machine, die, work_order, staff")
    entity_id: str = Field(..., description="UUID de la entidad a evaluar")


class TripleCheckReason(BaseModel):
    check_name: str
    passed: bool
    detail: Optional[str] = None


class TripleCheckEvaluateResponse(BaseModel):
    entity_type: str
    entity_id: str
    passed: bool
    score: Optional[float] = None
    reasons: List[TripleCheckReason] = []
    evaluated_at: Optional[datetime] = None


class PlcArmRequest(BaseModel):
    machine_id: str = Field(..., description="UUID de la máquina")
    entity_type: str = Field(..., description="Tipo de entidad asociada")
    entity_id: str = Field(..., description="UUID de la entidad")


class PlcArmResponse(BaseModel):
    token: Optional[str] = None
    arm_authorized: bool
    reasons: List[TripleCheckReason] = []
    expires_at: Optional[datetime] = None
