"""GET /status y POST /model-recheck — Salud de IA local + control modelo activo."""
import logging
import time

import httpx
from fastapi import APIRouter, Depends

from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

from .config import (
    OLLAMA_BASE, OLLAMA_MODEL_EXPERTS, OLLAMA_MODEL_72B, _model_cache,
)
from .helpers import _detect_best_model

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/status")
@catch_api_errors
async def ai_status(current_user: dict = Depends(get_current_user)):
    """Verifica el estado de la IA local (Ollama) con auto-detección de modelo.
    Incluye info de RAM, tier activo (72b/7b), y estado de readiness del 72B."""
    try:
        detection = await _detect_best_model()

        async with httpx.AsyncClient(timeout=5.0) as client:
            resp = await client.get(f"{OLLAMA_BASE}/api/tags")
            resp.raise_for_status()
            models = resp.json().get("models", [])
            model_names = [m.get("name", "") for m in models]

        active_model = detection["model"]
        has_72b_installed = any(
            c in model_names for c in [OLLAMA_MODEL_72B, "paverbd-unified:72b", "qwen2.5:72b"]
        )

        return {
            "ollama_running": True,
            "model_available": True,
            "active_model": active_model,
            "active_tier": detection["tier"],
            "model": active_model,
            "available_models": model_names,
            "status": "ready",
            "auto_detection": {
                "ram_total_gb": detection["ram_gb"],
                "ram_required_72b_gb": 48.0,
                "has_72b_installed": has_72b_installed,
                "is_72b_active": detection["tier"] == "72b",
                "72b_ready": _model_cache.get("72b_ready", False),
                "reason": detection.get("reason", ""),
                "next_check_in_seconds": max(
                    0, int(_model_cache["check_interval"] -
                           (time.time() - _model_cache["last_check"]))
                ),
            },
        }
    except httpx.ConnectError:
        return {
            "ollama_running": False,
            "model_available": False,
            "active_model": OLLAMA_MODEL_EXPERTS,
            "active_tier": "offline",
            "model": OLLAMA_MODEL_EXPERTS,
            "available_models": [],
            "status": "offline",
            "auto_detection": {
                "ram_total_gb": _model_cache.get("ram_gb", 0),
                "reason": "Ollama no esta corriendo",
            },
        }
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("AI status: data error")
        return {
            "ollama_running": False,
            "model_available": False,
            "active_model": OLLAMA_MODEL_EXPERTS,
            "active_tier": "error",
            "model": OLLAMA_MODEL_EXPERTS,
            "available_models": [],
            "status": "Data error",
            "auto_detection": {"reason": "Invalid data format"},
        }
    except Exception as e:
        logger.exception("AI status: unexpected error")
        return {
            "ollama_running": False,
            "model_available": False,
            "active_model": OLLAMA_MODEL_EXPERTS,
            "active_tier": "error",
            "model": OLLAMA_MODEL_EXPERTS,
            "available_models": [],
            "status": f"Error: {e}",
            "auto_detection": {"reason": str(e)},
        }


@router.post("/model-recheck")
@catch_api_errors
async def force_model_recheck(current_user: dict = Depends(require_security_level(4))):
    """Fuerza re-detección del modelo disponible (tras upgrade hardware/instalación modelo).
    Solo L4+ (admin/IT). Invalida cache y re-detecta inmediatamente."""
    _model_cache["last_check"] = 0.0
    _model_cache["check_interval"] = 300
    _model_cache["consecutive_failures"] = 0

    detection = await _detect_best_model()

    return {
        "message": "Re-deteccion completada",
        "active_model": detection["model"],
        "tier": detection["tier"],
        "ram_gb": detection["ram_gb"],
        "72b_ready": _model_cache["72b_ready"],
        "reason": detection.get("reason", ""),
    }
