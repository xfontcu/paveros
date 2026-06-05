"""
Schemas Pydantic para endpoints LLM locales:
  - /api/v1/security-ai/*    (paverbd-security:8b)
  - /api/v1/ingenieria-chat/* (paverbd-experts:7b-v3.1)

Director Xavier Fontcuberta 2026-06-02 - PaverOS GrupoPaver.

NO usar `from __future__ import annotations` en este modulo: rompe Pydantic v2
forward refs en routes FastAPI (lecciones V479 - feedback_pydantic_future_annotations).
"""
from typing import List, Optional
from pydantic import BaseModel, ConfigDict, Field


# ──────────────────────────────────────────────────────────────────────────────
# Security AI (Director-only, security_level >= 7)
# ──────────────────────────────────────────────────────────────────────────────

class SecurityAIChatRequest(BaseModel):
    """POST /security-ai/chat request."""
    model_config = ConfigDict(extra="forbid")

    prompt: str = Field(
        ...,
        min_length=1,
        max_length=10_000,
        description="Pregunta de seguridad / IoC / incidente",
    )
    context: Optional[str] = Field(
        None,
        max_length=8_000,
        description="Contexto opcional: logs, IoCs, snippets",
    )
    conversation_id: Optional[str] = Field(
        None,
        max_length=64,
        description=(
            "ID de conversacion ai.conversations.id existente. "
            "Si None se crea una nueva. UUID o entero string."
        ),
    )
    temperature: float = Field(
        0.2,
        ge=0.0,
        le=1.0,
        description="Sampling temperature (0.0 deterministico, 1.0 creativo)",
    )


class SecurityAIChatResponse(BaseModel):
    """POST /security-ai/chat response."""
    model_config = ConfigDict(extra="forbid")

    response: str = Field(..., description="Texto generado por paverbd-security:8b")
    model: str = Field(..., description="Nombre del modelo que respondio")
    conversation_id: str = Field(
        ...,
        description="ID de conversacion en ai.conversations (nueva o reutilizada)",
    )
    user_message_id: Optional[int] = Field(
        None,
        description="ID del mensaje del usuario en ai.messages",
    )
    assistant_message_id: Optional[int] = Field(
        None,
        description="ID del mensaje del asistente en ai.messages",
    )
    safety_verdict: str = Field(
        ...,
        description="'safe' | 'unsafe' | 'error' | 'skipped'",
    )
    ms_total: int = Field(..., ge=0, description="Latencia total ms")
    tokens_used: int = Field(0, ge=0, description="eval_count + prompt_eval_count")
    cosign_signature: str = Field(..., description="sha256 placeholder (GDPR audit)")


# ──────────────────────────────────────────────────────────────────────────────
# Ingenieria Chat (dept Ingenieria o L5+)
# ──────────────────────────────────────────────────────────────────────────────

class IngenieriaChatChatRequest(BaseModel):
    """POST /ingenieria-chat/chat request.

    Nombre intencional 'ChatChatRequest' = router 'ingenieria-chat' + accion 'chat'.
    """
    model_config = ConfigDict(extra="forbid")

    prompt: str = Field(
        ...,
        min_length=1,
        max_length=10_000,
        description="Pregunta ingenieria/troqueles/produccion/mecanizados",
    )
    conversation_id: Optional[str] = Field(
        None,
        max_length=64,
        description="ID conversacion ai.conversations. None = nueva.",
    )
    top_k: int = Field(
        4,
        ge=1,
        le=20,
        description="Numero de chunks RAG a recuperar (top-k)",
    )
    temperature: float = Field(
        0.2,
        ge=0.0,
        le=1.0,
        description="Sampling temperature",
    )


class ChatSourceInfo(BaseModel):
    """Fuente RAG recuperada (un chunk citado)."""
    model_config = ConfigDict(extra="forbid")

    source_path: str = Field(..., description="Nombre archivo o ruta")
    chunk_idx: int = Field(..., ge=0, description="Indice del chunk dentro del archivo")
    similarity: float = Field(..., ge=-1.0, le=1.0, description="Cosine similarity")


class IngenieriaChatChatResponse(BaseModel):
    """POST /ingenieria-chat/chat response."""
    model_config = ConfigDict(extra="forbid")

    response: str = Field(..., description="Texto generado por paverbd-experts:7b-v3.1")
    model: str = Field(..., description="Nombre del modelo experto")
    conversation_id: str
    user_message_id: Optional[int] = None
    assistant_message_id: Optional[int] = None
    safety_verdict: str = Field(..., description="'safe' | 'unsafe' | 'error' | 'skipped'")
    sources: List[ChatSourceInfo] = Field(default_factory=list)
    num_chunks: int = Field(0, ge=0)
    ms_total: int = Field(..., ge=0)
    tokens_used: int = Field(0, ge=0)
    cosign_signature: str
