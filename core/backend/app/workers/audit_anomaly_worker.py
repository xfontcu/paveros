"""
═══════════════════════════════════════════════════════════════════════
 AUDIT ANOMALY WORKER — Refinamiento LLM de anomalías rule-based
 PaverOS (2026-05-24) — V443 post-processor
═══════════════════════════════════════════════════════════════════════

 Problema que resuelve:
   V443 detectó 165 anomalías rule-based en ai.audit_anomalies
   (161 high_velocity + 4 login_off_hours). Los scores son heurísticos
   (reglas fijas). Un LLM puede discriminar false positives de amenazas
   reales, ajustar severity y sugerir acciones.

 Solución estructural (cero parches):
   Worker asyncio de polling que cada AUDIT_ANOMALY_INTERVAL_S segundos:
     1. SELECT ai.audit_anomalies WHERE status='pending' AND score IS NULL
        → anomalías rule-based aún no refinadas por LLM.
     2. Por cada anomalía: POST a Ollama /api/generate con prompt de
        analista de seguridad. Parsea JSON con: score (0-100),
        severity (low/medium/high/critical), verdict (false_positive /
        threat_real / uncertain), suggested_action, reasoning.
     3. UPDATE ai.audit_anomalies SET score=N, severity=X,
        reason=reason + '| LLM: ' + reasoning, reviewed_at=NOW.
     4. Si Ollama falla: reintento con backoff exponencial.
        Tras agotar reintentos: marca score=-1 (error LLM) para no
        reintentar indefinidamente.

 Invariantes:
   - Nunca abre conexión BD directa: usa app.database.db (pool compartido).
   - Graceful shutdown: CancelledError capturado limpiamente.
   - No bloquea el event loop: I/O pesado via asyncio.to_thread().
   - Configurable 100% por env vars.
   - Compatible ADR-011 pool watchdog (no crea threads zombie).
   - Si LLM devuelve JSON malformado: registra warning, usa score=50
     y severity='medium' como fallback seguro (no deja score=NULL).

 Integración en main.py:
   from app.workers.audit_anomaly_worker import audit_anomaly_worker_loop
   t = asyncio.create_task(audit_anomaly_worker_loop(), name="audit_anomaly_worker")

 Configuración env (con defaults):
   AUDIT_ANOMALY_WORKER_ENABLED=true     (false para deshabilitar)
   AUDIT_ANOMALY_INTERVAL_S=300          (segundos entre ciclos, 5 min)
   AUDIT_ANOMALY_BATCH_SIZE=10           (anomalías por ciclo)
   AUDIT_ANOMALY_MAX_RETRIES=3           (intentos Ollama por anomalía)
   AUDIT_ANOMALY_MODEL=paverbd-experts:7b
   OLLAMA_BASE_URL=http://127.0.0.1:11435   (canonico; fuente de verdad: NSSM AppEnvironmentExtra / OLLAMA_HOST)
═══════════════════════════════════════════════════════════════════════
"""

from __future__ import annotations

import asyncio
import json
import logging
import os
import re
import time
from typing import Any, Optional

import httpx

from app.database import db

logger = logging.getLogger("app.workers.audit_anomaly_worker")

# ── Configuración via env ────────────────────────────────────────────────────

def _env_bool(key: str, default: bool) -> bool:
    val = os.environ.get(key, "").strip().lower()
    if val in ("true", "1", "yes"):
        return True
    if val in ("false", "0", "no"):
        return False
    return default


def _env_int(key: str, default: int) -> int:
    try:
        return int(os.environ.get(key, str(default)))
    except (ValueError, TypeError):
        return default


AUDIT_ANOMALY_WORKER_ENABLED: bool = _env_bool("AUDIT_ANOMALY_WORKER_ENABLED", True)
AUDIT_ANOMALY_INTERVAL_S: int      = _env_int("AUDIT_ANOMALY_INTERVAL_S", 300)
AUDIT_ANOMALY_BATCH_SIZE: int      = _env_int("AUDIT_ANOMALY_BATCH_SIZE", 10)
AUDIT_ANOMALY_MAX_RETRIES: int     = _env_int("AUDIT_ANOMALY_MAX_RETRIES", 3)
AUDIT_ANOMALY_MODEL: str           = os.environ.get("AUDIT_ANOMALY_MODEL", "paverbd-experts:7b")
OLLAMA_BASE_URL: str               = os.environ.get("OLLAMA_BASE_URL", "http://127.0.0.1:11435").rstrip("/")

# Timeouts HTTP
_OLLAMA_CONNECT_TIMEOUT: float = 10.0
_OLLAMA_READ_TIMEOUT: float    = 60.0  # LLM puede tardar más que embeddings

# Backoff entre reintentos Ollama (segundos)
_RETRY_BACKOFF: tuple[float, ...] = (3.0, 8.0, 15.0)

# Backoff ante errores graves del worker
_MIN_BACKOFF_S: float  = 30.0
_MAX_BACKOFF_S: float  = 300.0
_BACKOFF_FACTOR: float = 2.0

# Score especial para indicar "error LLM — no reintentar"
_SCORE_LLM_ERROR: int = -1

# Severities válidas
_VALID_SEVERITIES = {"low", "medium", "high", "critical"}
# Verdicts válidos
_VALID_VERDICTS = {"false_positive", "threat_real", "uncertain"}


# ── Prompt de analista de seguridad ──────────────────────────────────────────

_SYSTEM_PROMPT = (
    "Eres un analista de seguridad experto en sistemas ERP industriales. "
    "Analizas anomalías detectadas por reglas de detección de intrusiones. "
    "Tu respuesta SIEMPRE debe ser JSON válido, sin texto adicional."
)

_USER_PROMPT_TEMPLATE = """Anomalía detectada por reglas automáticas:
- Tipo: {anomaly_type}
- Severidad inicial (rule-based): {severity}
- Score inicial (rule-based): {rule_score}
- Contexto: {context_json}

Razona si es una amenaza real o un falso positivo en un entorno industrial ERP.
Considera: patrones normales de uso industrial (turnos de fábrica, carga masiva de datos, mantenimientos nocturnos).

Responde ÚNICAMENTE con este JSON (sin texto extra):
{{
  "score": <entero 0-100, donde 0=falso positivo seguro, 100=amenaza crítica confirmada>,
  "severity": "<low|medium|high|critical>",
  "verdict": "<false_positive|threat_real|uncertain>",
  "suggested_action": "<acción recomendada en 1 frase>",
  "reasoning": "<razonamiento breve en 2-3 frases>"
}}"""


def _build_prompt(anomaly: dict[str, Any]) -> str:
    """Construye el prompt para el LLM a partir de una anomalía."""
    context_raw = anomaly.get("context_json") or "{}"
    # Truncar context_json si es muy largo (evitar context overflow)
    if len(str(context_raw)) > 2000:
        context_str = str(context_raw)[:2000] + "...[truncado]"
    else:
        context_str = str(context_raw)

    return _USER_PROMPT_TEMPLATE.format(
        anomaly_type=anomaly.get("anomaly_type", "unknown"),
        severity=anomaly.get("severity", "medium"),
        rule_score=anomaly.get("score") if anomaly.get("score") is not None else "no calculado",
        context_json=context_str,
    )


# ── Llamada a Ollama (sync — se ejecuta en to_thread) ────────────────────────

def _call_ollama_generate(prompt: str, model: str) -> str:
    """POST síncrono a Ollama /api/generate (modo no-streaming).

    Diseñado para ejecutarse en asyncio.to_thread() — no bloquea el loop.

    Returns:
        Texto completo de respuesta del LLM.

    Raises:
        httpx.TimeoutException: si Ollama no responde en tiempo.
        httpx.HTTPStatusError: si responde con error HTTP.
        ValueError: si la respuesta no contiene el campo 'response'.
    """
    with httpx.Client(
        timeout=httpx.Timeout(
            connect=_OLLAMA_CONNECT_TIMEOUT,
            read=_OLLAMA_READ_TIMEOUT,
            write=10.0,
            pool=5.0,
        )
    ) as client:
        resp = client.post(
            f"{OLLAMA_BASE_URL}/api/generate",
            json={
                "model": model,
                "prompt": f"{_SYSTEM_PROMPT}\n\n{prompt}",
                "stream": False,
                "format": "json",  # Ollama JSON mode — fuerza output JSON
            },
        )
        resp.raise_for_status()
        data = resp.json()

    if "response" not in data:
        raise ValueError(
            f"Ollama no devolvió campo 'response'. Keys: {list(data.keys())}"
        )

    response_text: str = data["response"]
    if not response_text or not response_text.strip():
        raise ValueError("Ollama devolvió 'response' vacío.")

    return response_text


# ── Parseo de respuesta LLM ───────────────────────────────────────────────────

def _parse_llm_response(raw_text: str, anomaly_id: Any) -> dict[str, Any]:
    """Parsea la respuesta JSON del LLM.

    Intenta:
      1. JSON directo del texto completo.
      2. Extracción regex del primer bloque JSON {...}.
      3. Fallback seguro: score=50, severity='medium', verdict='uncertain'.

    Returns:
        Dict con keys: score, severity, verdict, suggested_action, reasoning.
    """
    _FALLBACK = {
        "score": 50,
        "severity": "medium",
        "verdict": "uncertain",
        "suggested_action": "Revisar manualmente",
        "reasoning": "LLM no pudo parsear respuesta correctamente.",
    }

    # Intento 1: JSON directo
    try:
        parsed = json.loads(raw_text.strip())
    except json.JSONDecodeError:
        # Intento 2: extraer bloque JSON con regex
        match = re.search(r"\{[^{}]*\}", raw_text, re.DOTALL)
        if match:
            try:
                parsed = json.loads(match.group())
            except json.JSONDecodeError:
                logger.warning(
                    "Audit anomaly worker: anomaly_id=%s — JSON malformado en respuesta LLM. "
                    "Usando fallback. raw_text[:200]=%r",
                    anomaly_id, raw_text[:200],
                )
                return _FALLBACK
        else:
            logger.warning(
                "Audit anomaly worker: anomaly_id=%s — sin JSON en respuesta LLM. "
                "Usando fallback. raw_text[:200]=%r",
                anomaly_id, raw_text[:200],
            )
            return _FALLBACK

    # Validar y normalizar campos
    result: dict[str, Any] = {}

    # score: entero 0-100
    raw_score = parsed.get("score")
    try:
        score = int(float(raw_score))
        result["score"] = max(0, min(100, score))
    except (TypeError, ValueError):
        logger.warning(
            "Audit anomaly worker: anomaly_id=%s — score inválido '%s'. Usando 50.",
            anomaly_id, raw_score,
        )
        result["score"] = 50

    # severity
    raw_sev = str(parsed.get("severity", "medium")).lower().strip()
    result["severity"] = raw_sev if raw_sev in _VALID_SEVERITIES else "medium"

    # verdict
    raw_verdict = str(parsed.get("verdict", "uncertain")).lower().strip()
    result["verdict"] = raw_verdict if raw_verdict in _VALID_VERDICTS else "uncertain"

    # suggested_action y reasoning: strings truncados
    result["suggested_action"] = str(parsed.get("suggested_action", "Revisar manualmente"))[:500]
    result["reasoning"] = str(parsed.get("reasoning", "Sin razonamiento."))[:1000]

    return result


# ── Llamadas BD (sync — se ejecutan en to_thread) ─────────────────────────────

def _fetch_pending_anomalies(batch_size: int) -> list[dict[str, Any]]:
    """SELECT anomalías pending sin score LLM (rule-based sin refinar)."""
    rows = db.execute_query(
        """
        SELECT TOP (?)
            id,
            audit_event_id,
            anomaly_type,
            severity,
            score,
            reason,
            detected_at,
            context_json
        FROM ai.audit_anomalies
        WHERE verdict = 'pending'
          AND score IS NULL
        ORDER BY detected_at ASC
        """,
        (batch_size,),
    )
    return rows or []


def _update_anomaly_llm(
    anomaly_id: Any,
    score: int,
    severity: str,
    verdict: str,
    suggested_action: str,
    reasoning: str,
    original_reason: Optional[str],
) -> None:
    """UPDATE ai.audit_anomalies con resultado LLM."""
    # Componer reason: original + separador + razonamiento LLM
    original = original_reason or ""
    llm_suffix = f"| LLM [{verdict}]: {reasoning} Acción: {suggested_action}"
    new_reason = (original + " " + llm_suffix).strip()
    # Truncar a 4000 chars (razonable para NVARCHAR columna)
    new_reason = new_reason[:4000]

    db.execute_non_query(
        """
        UPDATE ai.audit_anomalies
        SET
            score        = ?,
            severity     = ?,
            reason       = ?,
            reviewed_at  = SYSDATETIMEOFFSET()
        WHERE id = ?
        """,
        (score, severity, new_reason, anomaly_id),
    )


def _mark_anomaly_llm_error(anomaly_id: Any, error_msg: str) -> None:
    """Marca score=-1 para indicar error LLM irrecuperable (no reintentar)."""
    db.execute_non_query(
        """
        UPDATE ai.audit_anomalies
        SET
            score       = ?,
            reason      = ISNULL(reason, '') + ' | LLM_ERROR: ' + LEFT(?, 500),
            reviewed_at = SYSDATETIMEOFFSET()
        WHERE id = ?
        """,
        (_SCORE_LLM_ERROR, error_msg, anomaly_id),
    )


# ── Procesamiento de una anomalía con reintentos ──────────────────────────────

async def _process_single_anomaly(anomaly: dict[str, Any]) -> bool:
    """Refina una anomalía con LLM, con reintentos.

    Returns:
        True si se completó con éxito, False si se marcó con error.
    """
    anomaly_id = anomaly.get("id")
    anomaly_type = anomaly.get("anomaly_type", "unknown")
    last_error: str = ""

    logger.debug(
        "Audit anomaly worker: procesando id=%s type=%s",
        anomaly_id, anomaly_type,
    )

    prompt = _build_prompt(anomaly)

    for attempt in range(AUDIT_ANOMALY_MAX_RETRIES):
        try:
            logger.debug(
                "Audit anomaly worker: id=%s intento %d/%d — llamando Ollama model=%s",
                anomaly_id, attempt + 1, AUDIT_ANOMALY_MAX_RETRIES, AUDIT_ANOMALY_MODEL,
            )

            # Llamar Ollama en thread pool
            raw_response = await asyncio.wait_for(
                asyncio.to_thread(_call_ollama_generate, prompt, AUDIT_ANOMALY_MODEL),
                timeout=_OLLAMA_READ_TIMEOUT + _OLLAMA_CONNECT_TIMEOUT + 10.0,
            )

            logger.debug(
                "Audit anomaly worker: id=%s Ollama OK — parseando respuesta",
                anomaly_id,
            )

            # Parsear respuesta LLM
            llm_result = _parse_llm_response(raw_response, anomaly_id)

            # Persistir en BD
            await asyncio.to_thread(
                _update_anomaly_llm,
                anomaly_id,
                llm_result["score"],
                llm_result["severity"],
                llm_result["verdict"],
                llm_result["suggested_action"],
                llm_result["reasoning"],
                anomaly.get("reason"),
            )

            logger.info(
                "Audit anomaly worker: id=%s REFINADO — type=%s score=%d severity=%s verdict=%s",
                anomaly_id, anomaly_type,
                llm_result["score"], llm_result["severity"], llm_result["verdict"],
            )
            return True

        except asyncio.CancelledError:
            raise

        except asyncio.TimeoutError:
            last_error = (
                f"Timeout ({_OLLAMA_READ_TIMEOUT + _OLLAMA_CONNECT_TIMEOUT + 10.0}s) "
                f"llamando Ollama"
            )
            logger.warning(
                "Audit anomaly worker: id=%s TIMEOUT intento %d/%d. %s",
                anomaly_id, attempt + 1, AUDIT_ANOMALY_MAX_RETRIES, last_error,
            )

        except httpx.TimeoutException as exc:
            last_error = f"Ollama timeout HTTP: {exc}"
            logger.warning(
                "Audit anomaly worker: id=%s HTTP timeout intento %d/%d. %s",
                anomaly_id, attempt + 1, AUDIT_ANOMALY_MAX_RETRIES, last_error,
            )

        except httpx.HTTPStatusError as exc:
            last_error = f"Ollama HTTP {exc.response.status_code}: {exc.response.text[:200]}"
            logger.warning(
                "Audit anomaly worker: id=%s HTTP error intento %d/%d. %s",
                anomaly_id, attempt + 1, AUDIT_ANOMALY_MAX_RETRIES, last_error,
            )

        except ValueError as exc:
            # Error de formato — probablemente no transitorio
            last_error = f"Respuesta Ollama inválida: {exc}"
            logger.exception(
                "Audit anomaly worker: id=%s respuesta inválida (no reintentable): %s",
                anomaly_id, last_error,
            )
            break  # No reintentar

        except Exception as exc:
            last_error = f"{type(exc).__name__}: {str(exc)[:300]}"
            logger.exception(
                "Audit anomaly worker: id=%s error inesperado intento %d/%d: %s",
                anomaly_id, attempt + 1, AUDIT_ANOMALY_MAX_RETRIES, last_error,
            )

        # Backoff entre reintentos
        if attempt < AUDIT_ANOMALY_MAX_RETRIES - 1:
            backoff = _RETRY_BACKOFF[min(attempt, len(_RETRY_BACKOFF) - 1)]
            logger.debug(
                "Audit anomaly worker: id=%s reintentando en %.1fs...",
                anomaly_id, backoff,
            )
            try:
                await asyncio.sleep(backoff)
            except asyncio.CancelledError:
                raise

    # Agotados los reintentos — marcar error para no reintentar
    try:
        await asyncio.to_thread(
            _mark_anomaly_llm_error, anomaly_id,
            f"Agotados {AUDIT_ANOMALY_MAX_RETRIES} reintentos. Último error: {last_error}",
        )
        logger.warning(
            "Audit anomaly worker: id=%s marcado LLM_ERROR tras %d reintentos. Error: %s",
            anomaly_id, AUDIT_ANOMALY_MAX_RETRIES, last_error,
        )
    except Exception as mark_exc:
        logger.exception(
            "Audit anomaly worker: no se pudo marcar error para id=%s: %s",
            anomaly_id, mark_exc,
        )

    return False


# ── Ciclo principal ───────────────────────────────────────────────────────────

async def audit_anomaly_worker_loop() -> None:
    """Loop asyncio infinito que refina ai.audit_anomalies con LLM.

    Cada AUDIT_ANOMALY_INTERVAL_S segundos:
      1. Fetch batch de anomalías pending sin score (rule-based sin refinar).
      2. Por cada anomalía: llama paverbd-experts:7b via Ollama /api/generate.
      3. Parsea JSON: score, severity, verdict, reasoning.
      4. UPDATE ai.audit_anomalies con resultado LLM.

    Si batch lleno (>= AUDIT_ANOMALY_BATCH_SIZE): relanza inmediatamente
    para procesar cola sin esperar el intervalo.

    Sale limpiamente con CancelledError (shutdown FastAPI).
    Resiliente: backoff exponencial ante fallos BD; errores Ollama
    por anomalía se manejan con reintentos internos.

    Si AUDIT_ANOMALY_WORKER_ENABLED=False: loguea y retorna sin hacer nada.
    """
    if not AUDIT_ANOMALY_WORKER_ENABLED:
        logger.info(
            "Audit anomaly worker DESACTIVADO (AUDIT_ANOMALY_WORKER_ENABLED=False). "
            "ai.audit_anomalies no se refinará con LLM."
        )
        return

    logger.info(
        "Audit anomaly worker iniciado — model=%s ollama=%s batch=%d interval=%ds retries=%d",
        AUDIT_ANOMALY_MODEL, OLLAMA_BASE_URL,
        AUDIT_ANOMALY_BATCH_SIZE, AUDIT_ANOMALY_INTERVAL_S, AUDIT_ANOMALY_MAX_RETRIES,
    )

    consecutive_errors: int = 0
    backoff: float = _MIN_BACKOFF_S
    cycle: int = 0

    try:
        while True:
            cycle += 1
            try:
                # ── 1. Fetch batch de anomalías pending ──────────────────────
                anomalies: list[dict[str, Any]] = await asyncio.wait_for(
                    asyncio.to_thread(_fetch_pending_anomalies, AUDIT_ANOMALY_BATCH_SIZE),
                    timeout=30.0,
                )

                if not anomalies:
                    logger.debug(
                        "Audit anomaly worker [ciclo #%d]: sin anomalías pending. "
                        "Durmiendo %ds.",
                        cycle, AUDIT_ANOMALY_INTERVAL_S,
                    )
                    consecutive_errors = 0
                    backoff = _MIN_BACKOFF_S
                    await asyncio.sleep(AUDIT_ANOMALY_INTERVAL_S)
                    continue

                logger.info(
                    "Audit anomaly worker [ciclo #%d]: %d anomalías para refinar con LLM.",
                    cycle, len(anomalies),
                )

                # ── 2. Procesar cada anomalía ────────────────────────────────
                done_count = 0
                failed_count = 0
                t_batch_start = time.monotonic()

                for anomaly in anomalies:
                    anomaly_id = anomaly.get("id")
                    if not anomaly_id:
                        logger.error(
                            "Audit anomaly worker: anomalía sin id — saltando. Keys: %s",
                            list(anomaly.keys()),
                        )
                        continue

                    ok = await _process_single_anomaly(anomaly)
                    if ok:
                        done_count += 1
                    else:
                        failed_count += 1

                elapsed = time.monotonic() - t_batch_start
                logger.info(
                    "Audit anomaly worker [ciclo #%d]: batch completado — "
                    "refinadas=%d error=%d total=%d tiempo=%.1fs avg=%.2fs/anomalía",
                    cycle, done_count, failed_count, len(anomalies),
                    elapsed, elapsed / max(len(anomalies), 1),
                )

                consecutive_errors = 0
                backoff = _MIN_BACKOFF_S

                # ── 3. Si batch lleno → relanzar para drenar cola ────────────
                if len(anomalies) >= AUDIT_ANOMALY_BATCH_SIZE:
                    logger.debug(
                        "Audit anomaly worker: batch completo (%d). "
                        "Relanzando sin esperar.",
                        AUDIT_ANOMALY_BATCH_SIZE,
                    )
                    continue

                # Cola drenada — esperar intervalo normal
                await asyncio.sleep(AUDIT_ANOMALY_INTERVAL_S)

            except asyncio.CancelledError:
                logger.info(
                    "Audit anomaly worker detenido por CancelledError (ciclo normal)."
                )
                raise

            except asyncio.TimeoutError:
                consecutive_errors += 1
                logger.error(
                    "Audit anomaly worker [ciclo #%d]: TIMEOUT en fetch BD (30s). "
                    "consecutive_errors=%d. Backoff=%.0fs.",
                    cycle, consecutive_errors, backoff,
                )
                try:
                    await asyncio.sleep(backoff)
                except asyncio.CancelledError:
                    logger.info(
                        "Audit anomaly worker detenido durante backoff (timeout BD)."
                    )
                    raise
                backoff = min(backoff * _BACKOFF_FACTOR, _MAX_BACKOFF_S)

            except Exception as exc:
                consecutive_errors += 1
                error_snippet = str(exc)[:300]
                logger.error(
                    "Audit anomaly worker [ciclo #%d]: error inesperado "
                    "(consecutive=%d): %s. Backoff=%.0fs.",
                    cycle, consecutive_errors, error_snippet, backoff,
                )
                try:
                    await asyncio.sleep(backoff)
                except asyncio.CancelledError:
                    logger.info(
                        "Audit anomaly worker detenido durante backoff (error general)."
                    )
                    raise
                backoff = min(backoff * _BACKOFF_FACTOR, _MAX_BACKOFF_S)

    finally:
        logger.info("Audit anomaly worker terminado.")
