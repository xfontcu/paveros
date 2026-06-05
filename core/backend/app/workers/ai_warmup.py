"""
═══════════════════════════════════════════════════════════════════════
 AI WARMUP — Precarga de modelos Ollama al startup
 PaverOS (ADR-012, 2026-05-20)
═══════════════════════════════════════════════════════════════════════

 Problema que resuelve:
   Ollama hace lazy-load: el primer request a un modelo carga GB de pesos
   desde disco a VRAM. Para qwen2.5-coder:7b son ~5GB / 8-9s en disco SSD.
   El AiPanel del frontend tiene timeout axios de 30s — la primera carga
   normalmente cabe, pero en disco lento o con varios modelos puede fallar.
   Peor: el usuario espera 8-9s sin feedback y cree que "la IA no responde".

 Solucion estructural (cero parches):
   Al arrancar el backend, lanzamos en background una tarea que precarga
   los modelos clave invocando /api/generate con num_predict=1. Ollama
   los deja en VRAM (5 min default OLLAMA_KEEP_ALIVE). Los siguientes
   requests del usuario responden en <1s (modelo caliente).

   La tarea NO bloquea el startup: usa asyncio.create_task. Si Ollama no
   esta disponible, simplemente loguea y termina (no rompe el backend).

 Cuando ejecutar:
   - UNA VEZ al startup, despues de que pool BD inicialice.
   - NO en loop. Cada modelo se recalienta automaticamente cuando algun
     request real lo invoca antes del unload.

 Modelos a precalentar (orden de prioridad):
   1. qwen2.5-coder:7b (OLLAMA_MODEL) — chat principal AiPanel
   2. paverbd-experts:7b (OLLAMA_MODEL_EXPERTS) — modelo PaverOS especializado

 Log: cada modelo emite un INFO con duracion. Errores son WARNING.
═══════════════════════════════════════════════════════════════════════
"""

from __future__ import annotations
import asyncio
import logging
import time
from typing import List

import httpx

from app.api.routes.ai.config import (
    OLLAMA_BASE,
    OLLAMA_MODEL,
    OLLAMA_MODEL_EXPERTS,
)

logger = logging.getLogger("app.workers.ai_warmup")

# Modelos a precalentar en orden de prioridad
_WARMUP_MODELS: List[str] = [
    OLLAMA_MODEL,           # chat AiPanel (qwen2.5-coder:7b)
    OLLAMA_MODEL_EXPERTS,   # paverbd-experts:7b
]

# Configuracion del warmup
_WARMUP_TIMEOUT_SECONDS = 120.0   # tolera modelo en HDD lento (hasta 2 min)
_WARMUP_NUM_PREDICT = 1            # solo 1 token, suficiente para cargar pesos
_WARMUP_DELAY_BETWEEN_MODELS = 2.0 # evitar saturar Ollama si tiene poca VRAM


async def _warmup_single_model(client: httpx.AsyncClient, model: str) -> None:
    """Precarga un modelo Ollama llamando /api/generate con num_predict=1.

    No raise: errores se loguean. El warmup es best-effort, no debe bloquear.
    """
    start = time.monotonic()
    try:
        resp = await client.post(
            f"{OLLAMA_BASE}/api/generate",
            json={
                "model": model,
                "prompt": "ok",
                "stream": False,
                "options": {"num_predict": _WARMUP_NUM_PREDICT},
            },
            timeout=_WARMUP_TIMEOUT_SECONDS,
        )
        dur = time.monotonic() - start
        if resp.status_code == 200:
            data = resp.json()
            load_s = (data.get("load_duration", 0) or 0) / 1_000_000_000
            logger.info(
                "AI warmup: modelo '%s' caliente. total=%.1fs (carga=%.1fs)",
                model, dur, load_s,
            )
        else:
            logger.warning(
                "AI warmup: '%s' devolvio HTTP %d tras %.1fs. Body: %s",
                model, resp.status_code, dur, resp.text[:200],
            )
    except httpx.TimeoutException:
        dur = time.monotonic() - start
        logger.warning(
            "AI warmup: '%s' TIMEOUT tras %.1fs (limite %.0fs). El modelo "
            "puede no haber terminado de cargar; el primer request usuario "
            "tendra que esperar lo que reste.",
            model, dur, _WARMUP_TIMEOUT_SECONDS,
        )
    except Exception as exc:
        dur = time.monotonic() - start
        logger.warning(
            "AI warmup: '%s' fallo tras %.1fs. Error: %s. Ollama puede estar "
            "abajo; el AiPanel funcionara cuando Ollama vuelva a estar disponible.",
            model, dur, exc,
        )


async def ai_warmup_once() -> None:
    """Lanza warmup secuencial de los modelos clave al startup.

    Tarea one-shot: ejecuta una vez y termina. Se invoca con
    `asyncio.create_task(ai_warmup_once())` desde el startup_handler de FastAPI
    para no bloquear el arranque.

    Si Ollama no responde a /api/tags en 5s, abortamos sin intentar cargar:
    significa que Ollama esta abajo (no es nuestro problema arreglarlo).
    """
    logger.info("AI warmup: iniciando precarga de %d modelo(s) Ollama...", len(_WARMUP_MODELS))
    start_all = time.monotonic()

    async with httpx.AsyncClient() as client:
        # Sanity check con retry — evita race con Ollama lento al arranque.
        # Backoff: 2s, 4s, 8s, 16s, 32s (max 5 intentos = 62s tolerados).
        retry_delays = [2, 4, 8, 16, 32]
        last_exc: Exception | None = None
        ollama_ready = False
        for attempt, delay in enumerate(retry_delays, start=1):
            try:
                resp = await client.get(f"{OLLAMA_BASE}/api/tags", timeout=5.0)
                if resp.status_code == 200:
                    if attempt > 1:
                        logger.info(
                            "AI warmup: Ollama listo tras %d intento(s).", attempt,
                        )
                    ollama_ready = True
                    break
                logger.info(
                    "AI warmup: intento %d/%d Ollama HTTP %d, reintento en %ds...",
                    attempt, len(retry_delays), resp.status_code, delay,
                )
            except Exception as exc:
                last_exc = exc
                logger.info(
                    "AI warmup: intento %d/%d Ollama no responde (%s), reintento en %ds...",
                    attempt, len(retry_delays), exc.__class__.__name__, delay,
                )
            await asyncio.sleep(delay)

        if not ollama_ready:
            logger.warning(
                "AI warmup: Ollama no responde tras %d intentos (~%ds). Aborto warmup. "
                "Ultimo error: %s. AiPanel funcionara cuando Ollama vuelva a estar disponible.",
                len(retry_delays), sum(retry_delays), last_exc,
            )
            return

        # Precarga cada modelo secuencial (evita saturacion VRAM)
        for model in _WARMUP_MODELS:
            await _warmup_single_model(client, model)
            await asyncio.sleep(_WARMUP_DELAY_BETWEEN_MODELS)

    total = time.monotonic() - start_all
    logger.info("AI warmup: completado tras %.1fs total.", total)
