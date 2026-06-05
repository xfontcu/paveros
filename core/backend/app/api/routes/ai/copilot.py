"""POST /contextual-query — Análisis contextual por módulo (analyze/predict/recommend/explain/summary)."""
import logging
from fastapi import APIRouter, Depends, Request

from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors
from app.middleware.rate_limit import limiter

from .config import OLLAMA_MODEL
from .helpers import _call_ollama, _get_module_context
from .models import ContextualQuery
from .prompts import SYSTEM_PROMPT

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post("/contextual-query")
@limiter.limit("30/minute")
@catch_api_errors
async def ai_contextual_query(
    request: Request, req: ContextualQuery,
    current_user: dict = Depends(get_current_user),
):
    """Consulta contextual de IA para un módulo específico.
    Obtiene datos reales de la BD y genera análisis/recomendaciones."""
    context = _get_module_context(req.module, req.entity_id)

    action_prompts = {
        "analyze": "Analiza los siguientes datos y proporciona un resumen ejecutivo con observaciones clave:",
        "predict": "Basandote en los datos, haz predicciones sobre tendencias futuras y posibles problemas:",
        "recommend": "Basandote en los datos, da recomendaciones concretas de acciones a tomar:",
        "explain": "Explica de forma clara y concisa que significan estos datos y metricas:",
        "summary": "Resume la situacion actual de forma breve y clara:",
    }

    prompt = action_prompts.get(req.action, f"Responde sobre: {req.action}")
    user_question = req.question or prompt

    messages = [
        {"role": "system", "content": SYSTEM_PROMPT},
        {"role": "system", "content": f"Contexto del modulo {req.module}:\n{context}"},
        {"role": "system", "content": f"Usuario: {current_user['full_name']} (Nivel {current_user['security_level']})"},
        {"role": "user", "content": f"{prompt}\n\n{user_question}"},
    ]

    response_text = await _call_ollama(messages)

    return {
        "role": "assistant",
        "content": response_text,
        "model": OLLAMA_MODEL,
        "module": req.module,
        "action": req.action,
        "context_used": context,
    }
