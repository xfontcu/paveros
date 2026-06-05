"""
STT (Speech-to-Text) - Pydantic Schemas
PaverOS V710 - speech.heard_audio API contracts

Espejo del DDL V710 (speech.heard_audio):
  - audio_id BIGINT IDENTITY PK
  - smart_code NVARCHAR(40)  formato STT-YYYYMMDD-NNNNNN
  - processing_status NVARCHAR(20) IN (PENDING|PROCESSING|DONE|FAILED|RETRY|DELETED)
  - recorded_at DATETIME2(3) UTC
  - transcript NVARCHAR(MAX)
  - confidence DECIMAL(5,4)
  - language NCHAR(2)
  - duration_ms INT
"""

from pydantic import BaseModel, Field, ConfigDict
from typing import Optional, List
from decimal import Decimal
from datetime import datetime


# ============================================
# RESPONSE MODELS
# ============================================


class STTUploadResponse(BaseModel):
    """Respuesta a POST /stt/upload — audio aceptado y encolado PENDING."""
    audio_id: int = Field(..., description="BIGINT IDENTITY PK speech.heard_audio")
    smart_code: str = Field(..., description="Codigo unico STT-YYYYMMDD-NNNNNN")
    processing_status: str = Field(..., description="Estado inicial (PENDING)")
    recorded_at: datetime = Field(..., description="Timestamp UTC captura audio")

    model_config = ConfigDict(from_attributes=True)


class STTAudioDetail(BaseModel):
    """Respuesta a GET /stt/{audio_id} — vista completa con transcript."""
    audio_id: int
    smart_code: str
    processing_status: str
    recorded_at: datetime
    audio_format: Optional[str] = None
    duration_ms: Optional[int] = None
    sample_rate: Optional[int] = None
    transcript: Optional[str] = None
    confidence: Optional[Decimal] = None
    language: Optional[str] = None
    error_message: Optional[str] = None
    retry_count: int = 0
    file_path: Optional[str] = None
    created_at: Optional[datetime] = None
    modified_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


class STTRecentItem(BaseModel):
    """Item de lista en GET /stt/recent — transcript truncado a 100c."""
    audio_id: int
    smart_code: str
    recorded_at: datetime
    transcript: Optional[str] = Field(None, description="Truncado a 100 caracteres")
    confidence: Optional[Decimal] = None
    processing_status: str

    model_config = ConfigDict(from_attributes=True)


class STTDeleteResponse(BaseModel):
    """Respuesta a DELETE /stt/{audio_id} — soft delete confirmado."""
    audio_id: int
    deleted_at: datetime
    deleted_by: str = Field(..., description="staff_id o email del actor")

    model_config = ConfigDict(from_attributes=True)


class STTErrorResponse(BaseModel):
    error_code: int
    error_message: str
    details: Optional[str] = None


__all__ = [
    "STTUploadResponse",
    "STTAudioDetail",
    "STTRecentItem",
    "STTDeleteResponse",
    "STTErrorResponse",
]
