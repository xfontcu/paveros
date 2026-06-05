"""POST /chat — Chat conversacional con IA local (Ollama 7B)."""
import logging
from fastapi import APIRouter, Depends, HTTPException, Request

from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors
from app.exceptions import DependencyFailureError
from app.middleware.rate_limit import limiter
from app.services.retry_patterns import NetworkRecoveryStrategy

from .config import OLLAMA_MODEL
from .helpers import _call_ollama, _get_module_context
from .models import ChatRequest
from .prompts import SYSTEM_PROMPT

logger = logging.getLogger(__name__)
router = APIRouter()

network_retry_strategy = NetworkRecoveryStrategy()


@router.post("/chat")
@limiter.limit("30/minute")
@catch_api_errors
async def ai_chat(request: Request, req: ChatRequest, current_user: dict = Depends(get_current_user)):
    """Chat conversacional con IA local.
    Recibe historial de mensajes y retorna respuesta del modelo."""
    ollama_messages = [{"role": "system", "content": SYSTEM_PROMPT}]

    if req.context_module:
        ctx = _get_module_context(req.context_module)
        if ctx:
            ollama_messages.append({
                "role": "system",
                "content": f"Contexto actual del modulo {req.context_module}:\n{ctx}",
            })

    if req.context_data:
        ollama_messages.append({
            "role": "system",
            "content": f"Datos adicionales:\n{req.context_data}",
        })

    ollama_messages.append({
        "role": "system",
        "content": (
            f"Usuario actual: {current_user['full_name']} "
            f"({current_user['role_name']}, Nivel {current_user['security_level']})"
        ),
    })

    for msg in req.messages:
        ollama_messages.append({"role": msg.role, "content": msg.content})

    async def call_ollama_chat():
        return await _call_ollama(ollama_messages)

    try:
        response_text = await network_retry_strategy.execute_with_retry(
            call_ollama_chat,
            operation_name="ollama_chat_endpoint",
        )
    except DependencyFailureError as e:
        logger.error("Ollama chat failed after retries: %s", e.detail)
        raise HTTPException(status_code=503, detail="AI service temporarily unavailable")

    return {
        "role": "assistant",
        "content": response_text,
        "model": OLLAMA_MODEL,
        "module_context": req.context_module,
    }
