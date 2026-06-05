"""Modelos Pydantic compartidos por los sub-routers de IA."""
from typing import List, Optional
from pydantic import BaseModel


class ChatMessage(BaseModel):
    role: str  # "user" | "assistant"
    content: str


class ChatRequest(BaseModel):
    messages: List[ChatMessage]
    context_module: Optional[str] = None  # módulo desde donde se hace la consulta
    context_data: Optional[str] = None    # datos contextuales del módulo


class ChatRAGMessage(BaseModel):
    """Single message in RAG conversation history."""
    role: str
    content: str


class ChatRAGRequest(BaseModel):
    """Request para el endpoint RAG: pregunta en lenguaje natural."""
    question: str
    conversation_history: Optional[List[ChatRAGMessage]] = None
    session_id: Optional[str] = None


class ContextualQuery(BaseModel):
    module: str       # ej: "dies", "work-orders", "stock"
    action: str       # ej: "analyze", "predict", "recommend"
    entity_id: Optional[str] = None
    question: Optional[str] = None


class ExpertQuery(BaseModel):
    question: str
    context_module: Optional[str] = None
    destructive_mode: bool = False  # True = analisis critico entre todos los expertos
