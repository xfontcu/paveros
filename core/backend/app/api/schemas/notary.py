"""
Schemas Pydantic — Notario RFC 3161 inmutable
Sprint 3 ERS Fractal 4.0
"""
from pydantic import BaseModel, Field
from typing import Optional, Any


class NotaryValidateRequest(BaseModel):
    level_scope: str  # department | company | holding
    scope_id: str
    entity_type: str
    entity_id: str
    validation_type: str
    validation_result: str  # PASS | FAIL | WARNING
    validation_method: str
    evidence_payload: Optional[dict] = None


class NotaryTimestampSealRequest(BaseModel):
    entity_type: str
    entity_id: str
    content_hash: Optional[str] = None
    tsa_url: Optional[str] = None


class NotaryVerifyChainRequest(BaseModel):
    limit: Optional[int] = Field(default=100, ge=1, le=10000)
