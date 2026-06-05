"""POST /expert/{expert_id} y GET /experts — Consulta al Consejo de los 45 Expertos."""
import logging
from fastapi import APIRouter, Depends, HTTPException, Request

from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors
from app.middleware.rate_limit import limiter

from .config import EXPERTOS_MAP, OLLAMA_MODEL_EXPERTS
from .helpers import _call_ollama, _get_module_context
from .models import ExpertQuery

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post("/expert/{expert_id}")
@limiter.limit("30/minute")
@catch_api_errors
async def ai_expert_query(
    request: Request,
    expert_id: int,
    req: ExpertQuery,
    current_user: dict = Depends(get_current_user),
):
    """Consulta a un experto específico del Consejo de los 45.
    El modelo paverbd-experts:7b ya conoce a fondo la BD y cada experto.
    expert_id: 1-45. Usa GET /ai/experts para ver la lista completa."""
    if expert_id < 1 or expert_id > 45:
        raise HTTPException(422, "expert_id debe estar entre 1 y 45")

    expert = EXPERTOS_MAP.get(expert_id)
    if not expert:
        raise HTTPException(404, f"Experto {expert_id} no encontrado en el mapa")

    nombre, tribunal, obsesion = expert

    ctx = ""
    if req.context_module:
        ctx = _get_module_context(req.context_module)

    expert_prefix = (
        f"Actua como el EXPERTO {expert_id} — {nombre} (Tribunal {tribunal}).\n"
        f"Tu obsesion PGO es: {obsesion}.\n"
        f"Piensa con la logica, el vocabulario y las prioridades de este experto.\n"
    )

    if req.destructive_mode:
        expert_prefix = (
            "MODO DESTRUCTIVO: Actua como TODOS LOS 45 EXPERTOS simultáneamente.\n"
            "Cada experto identifica debilidades desde su obsesion.\n"
            "Priorizan por impacto en el Grupo Paver.\n"
            "Proponen solucion concreta citando schema.tabla.campo o endpoint especifico.\n"
        )

    messages = [
        {
            "role": "system",
            "content": (
                f"{expert_prefix}"
                + (f"\nContexto del modulo {req.context_module}:\n{ctx}" if ctx else "")
                + f"\nUsuario: {current_user['full_name']} (Nivel {current_user['security_level']})"
            ),
        },
        {"role": "user", "content": req.question},
    ]

    response_text = await _call_ollama(messages, prefer_experts=True)

    return {
        "role": "assistant",
        "content": response_text,
        "expert_id": expert_id,
        "expert_name": nombre,
        "expert_tribunal": f"Tribunal {tribunal}",
        "expert_obsession": obsesion,
        "destructive_mode": req.destructive_mode,
        "model_used": OLLAMA_MODEL_EXPERTS,
    }


@router.get("/experts")
@catch_api_errors
async def list_experts(current_user: dict = Depends(get_current_user)):
    """Lista los 45 expertos del Consejo con su nombre, tribunal y obsesión."""
    return [
        {"id": eid, "nombre": e[0], "tribunal": e[1], "obsesion": e[2]}
        for eid, e in EXPERTOS_MAP.items()
    ]
