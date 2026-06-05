"""ai/ package — sustituye al monolítico ai.py (1714 líneas).

Sub-routers:
  - chat.py        POST /chat
  - rag.py         POST /chat-rag
  - nlrag.py       POST /chat-nlrag   ← V468: pipeline NL→RAG completo
  - copilot.py     POST /contextual-query
  - experts.py     POST /expert/{id}, GET /experts
  - status.py      GET /status, POST /model-recheck

Helpers comunes en helpers.py. Configuración en config.py. Modelos en models.py.
SYSTEM_PROMPT en prompts.py.

`router` re-exportado aquí es el agregador que main.py / cualquier import legacy ya
consume vía `from app.api.routes.ai import router`.
"""
from fastapi import APIRouter

from . import chat, copilot, experts, nlrag, rag, status
# Re-exportar utilidades públicas usadas por otros módulos (ai_analysis, ai_chat, etc.)
from .config import (
    EXPERTOS_MAP,
    MODEL_ALIAS_MAP,
    OLLAMA_BASE,
    OLLAMA_MODEL,
    OLLAMA_MODEL_32B,
    OLLAMA_MODEL_72B,
    OLLAMA_MODEL_EXPERTS,
    OLLAMA_MODEL_VISION,
    _AI_UPLOADS_DIR,
    _ALL_SUPPORTED_EXTENSIONS,
    _CAD_EXTENSIONS,
    _EXCEL_EXTENSIONS,
    _IMAGE_EXTENSIONS,
    _LARGE_FILE_THRESHOLD,
    _MAX_FILE_SIZE,
    _MAX_TEXT_CONTENT,
    _PDF_EXTENSIONS,
    _TEXT_EXTENSIONS,
    _WORD_EXTENSIONS,
    _file_analysis_store,
    _model_cache,
)
from .helpers import (
    _call_ollama,
    _call_ollama_32b,
    _detect_best_model,
    _generate_fallback_response,
    _get_module_context,
    _try_ollama_models,
    _validate_sql_identifier,
)
from .models import (
    ChatMessage,
    ChatRAGMessage,
    ChatRAGRequest,
    ChatRequest,
    ContextualQuery,
    ExpertQuery,
)
from .prompts import SYSTEM_PROMPT

router = APIRouter()
router.include_router(chat.router)
router.include_router(rag.router)
router.include_router(nlrag.router)
router.include_router(copilot.router)
router.include_router(experts.router)
router.include_router(status.router)

__all__ = [
    "router",
    # config: constantes Ollama
    "OLLAMA_BASE", "OLLAMA_MODEL", "OLLAMA_MODEL_EXPERTS",
    "OLLAMA_MODEL_VISION", "OLLAMA_MODEL_72B", "OLLAMA_MODEL_32B",
    "MODEL_ALIAS_MAP", "EXPERTOS_MAP",
    # config: file uploads
    "_TEXT_EXTENSIONS", "_EXCEL_EXTENSIONS", "_WORD_EXTENSIONS", "_PDF_EXTENSIONS",
    "_IMAGE_EXTENSIONS", "_CAD_EXTENSIONS", "_ALL_SUPPORTED_EXTENSIONS",
    "_AI_UPLOADS_DIR", "_MAX_FILE_SIZE", "_MAX_TEXT_CONTENT", "_LARGE_FILE_THRESHOLD",
    "_file_analysis_store", "_model_cache",
    # helpers
    "_validate_sql_identifier", "_detect_best_model", "_try_ollama_models",
    "_call_ollama", "_call_ollama_32b", "_get_module_context",
    "_generate_fallback_response",
    # models
    "ChatMessage", "ChatRequest", "ChatRAGMessage", "ChatRAGRequest",
    "ContextualQuery", "ExpertQuery",
    # prompts
    "SYSTEM_PROMPT",
]
