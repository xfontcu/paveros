"""
═══════════════════════════════════════════════════════════════════════
 PREDICTIONS WORKER — Procesamiento asíncrono de ai.prediction_queue
 PaverOS (2026-05-24)
═══════════════════════════════════════════════════════════════════════

 Problema que resuelve:
   V453 pobló 557 rows en ai.prediction_queue (status='pending').
   Sin este worker, las predicciones nunca se generan y el pilar
   IA-Observabilidad (4 capas) no puede operar para los 5 modelos:
   die_wear, quality_defect, oee_anomaly, component_failure,
   maintenance_time.

 Solución estructural (cero parches):
   Worker asyncio de polling que cada PREDICTION_INTERVAL_S segundos:
     1. Llama a ai.sp_predictions_dequeue(@batch_size) — devuelve TOP N
        rows pending y las marca 'processing' atómicamente (sin race
        conditions).
     2. Por cada row: POST a Ollama /api/generate con prompt estructurado
        según model_type, parsea JSON de respuesta, extrae
        prediction_value (str) + confidence (decimal 0..1).
     3. Persiste via ai.sp_predictions_record.
     4. Si Ollama falla: retry hasta PREDICTION_MAX_RETRIES veces con
        backoff exponencial; tras agotar reintentos:
        ai.sp_predictions_failed.

 5 modelos soportados:
   die_wear          — Desgaste de troquel (estimación vida útil)
   quality_defect    — Probabilidad defecto calidad
   oee_anomaly       — Anomalía OEE en célula/máquina
   component_failure — Fallo inminente componente
   maintenance_time  — Tiempo estimado mantenimiento (horas)

 Invariantes:
   - Nunca abre conexión BD directa: usa app.database.db (pool compartido).
   - Graceful shutdown: CancelledError capturado limpiamente.
   - No bloquea el event loop: I/O pesado via asyncio.to_thread().
   - Configurable 100% por env vars (PREDICTION_WORKER_ENABLED, etc.).
   - Compatible ADR-011 pool watchdog (no crea threads zombie).
   - FIX V457 aplicado: execute_non_query para SPs sin SELECT,
     queue_id como str UUID, %s format strings.

 Integración en main.py:
   from app.workers.predictions_worker import predictions_worker_loop
   t = asyncio.create_task(predictions_worker_loop(), name="predictions_worker")

 Configuración env (con defaults):
   PREDICTION_WORKER_ENABLED=true     (false para deshabilitar)
   PREDICTION_BATCH_SIZE=10           (rows por ciclo)
   PREDICTION_INTERVAL_S=60           (segundos entre ciclos si cola vacía)
   PREDICTION_MAX_RETRIES=2           (intentos antes de marcar failed)
   OLLAMA_BASE_URL=http://127.0.0.1:11435   (canonico; fuente de verdad: NSSM AppEnvironmentExtra / OLLAMA_HOST)
   PREDICTION_MODEL=paverbd-experts:7b
═══════════════════════════════════════════════════════════════════════
"""

from __future__ import annotations

import asyncio
import json
import logging
import os
import re
import time
from decimal import Decimal, InvalidOperation
from typing import Any, Optional

import httpx

from app.database import db

logger = logging.getLogger("app.workers.predictions_worker")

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


PREDICTION_WORKER_ENABLED: bool = _env_bool("PREDICTION_WORKER_ENABLED", True)
PREDICTION_BATCH_SIZE: int       = _env_int("PREDICTION_BATCH_SIZE", 10)
PREDICTION_INTERVAL_S: int       = _env_int("PREDICTION_INTERVAL_S", 60)
PREDICTION_MAX_RETRIES: int      = _env_int("PREDICTION_MAX_RETRIES", 2)
OLLAMA_BASE_URL: str             = os.environ.get("OLLAMA_BASE_URL", "http://127.0.0.1:11435").rstrip("/")
# paverbd-experts:7b genera razonamiento estructurado para los 5 modelos.
# Override con PREDICTION_MODEL env si se instala modelo más especializado.
PREDICTION_MODEL: str            = os.environ.get("PREDICTION_MODEL", "paverbd-experts:7b")

# Timeouts HTTP: Ollama /api/generate puede tardar más que /api/embeddings
# porque genera texto de razonamiento completo.
_OLLAMA_CONNECT_TIMEOUT: float  = 10.0
_OLLAMA_READ_TIMEOUT: float     = 90.0   # generate es más lento que embeddings

# Backoff entre reintentos Ollama (segundos)
_RETRY_BACKOFF: tuple[float, ...] = (3.0, 8.0)

# Backoff ante errores graves del worker (error de BD, etc.)
_MIN_BACKOFF_S: float = 30.0
_MAX_BACKOFF_S: float = 300.0
_BACKOFF_FACTOR: float = 2.0

# Descripciones legibles de cada modelo para el prompt
_MODEL_DESCRIPTIONS: dict[str, str] = {
    "die_wear":          "desgaste de troquel (predicción de vida útil restante en % o golpes)",
    "quality_defect":    "probabilidad de defecto de calidad en la pieza o lote",
    "oee_anomaly":       "anomalía OEE en la célula o máquina (desviación respecto a línea base)",
    "component_failure": "fallo inminente de componente (probabilidad en las próximas 24h)",
    "maintenance_time":  "tiempo estimado de mantenimiento correctivo en horas",
}


# ── Construcción del prompt ──────────────────────────────────────────────────

def _build_prompt(
    model_type: str,
    input_entity_type: str,
    input_entity_id: str,
    input_features_json: str,
    target: str,
) -> str:
    """Construye el prompt estructurado para Ollama /api/generate.

    Formato definido en especificación:
      "Modelo: {model_type}. Entity: {input_entity_type}/{input_entity_id}.
       Features: {input_features_json}.
       Predice {target} con formato JSON:
       {prediction_value, confidence_0_to_1, reasoning}"
    """
    description = _MODEL_DESCRIPTIONS.get(model_type, model_type)
    return (
        f"Modelo: {model_type}. "
        f"Entity: {input_entity_type}/{input_entity_id}. "
        f"Features: {input_features_json}. "
        f"Predice {target} ({description}) con formato JSON estricto: "
        f'{{\"prediction_value\": \"<valor>\", \"confidence_0_to_1\": <0.0..1.0>, '
        f'\"reasoning\": \"<explicación breve>\"}}'
    )


# ── Parseo de respuesta Ollama ───────────────────────────────────────────────

def _parse_prediction_response(raw_response: str) -> tuple[str, Decimal]:
    """Extrae prediction_value y confidence del texto generado por Ollama.

    Ollama /api/generate devuelve en el campo 'response' el texto generado.
    Intentamos parsear el JSON embebido en ese texto.

    Raises:
        ValueError: si no se puede extraer prediction_value o confidence válidos.
    """
    # Estrategia 1: el texto ES directamente JSON válido
    try:
        data = json.loads(raw_response.strip())
        return _extract_from_dict(data)
    except (json.JSONDecodeError, ValueError):
        pass

    # Estrategia 2: buscar el primer bloque JSON {...} en el texto
    # (Ollama a veces añade texto antes/después del JSON)
    json_match = re.search(r'\{[^{}]*"prediction_value"[^{}]*\}', raw_response, re.DOTALL)
    if json_match:
        try:
            data = json.loads(json_match.group(0))
            return _extract_from_dict(data)
        except (json.JSONDecodeError, ValueError):
            pass

    # Estrategia 3: búsqueda de bloques JSON más permisivos con nesting
    json_match_broad = re.search(r'\{.*?\}', raw_response, re.DOTALL)
    if json_match_broad:
        try:
            data = json.loads(json_match_broad.group(0))
            return _extract_from_dict(data)
        except (json.JSONDecodeError, ValueError):
            pass

    raise ValueError(
        f"No se pudo extraer JSON de la respuesta Ollama. "
        f"Fragmento: {raw_response[:300]!r}"
    )


def _extract_from_dict(data: dict) -> tuple[str, Decimal]:
    """Extrae y valida prediction_value y confidence de un dict parseado.

    Raises:
        ValueError: si faltan campos o confidence está fuera de rango.
    """
    if "prediction_value" not in data:
        raise ValueError(f"Campo 'prediction_value' ausente en JSON: {data}")

    prediction_value = str(data["prediction_value"]).strip()
    if not prediction_value:
        raise ValueError("'prediction_value' es cadena vacía.")

    # confidence_0_to_1 puede llamarse también 'confidence'
    raw_conf = data.get("confidence_0_to_1") or data.get("confidence")
    if raw_conf is None:
        raise ValueError(f"Campo 'confidence_0_to_1' ausente en JSON: {data}")

    try:
        confidence = Decimal(str(raw_conf))
    except InvalidOperation:
        raise ValueError(f"'confidence_0_to_1' no es numérico: {raw_conf!r}")

    # Clamp silencioso a [0, 1] — el modelo puede devolver 0.99999... o 1.001
    if confidence < Decimal("0"):
        logger.warning(
            "Predictions worker: confidence=%s < 0 — clampando a 0.", confidence
        )
        confidence = Decimal("0")
    elif confidence > Decimal("1"):
        logger.warning(
            "Predictions worker: confidence=%s > 1 — clampando a 1.", confidence
        )
        confidence = Decimal("1")

    return prediction_value, confidence


# ── Llamada a Ollama (sync — se ejecuta en to_thread) ────────────────────────

def _call_ollama_generate(prompt: str, model: str) -> tuple[str, Decimal]:
    """POST síncrono a Ollama /api/generate.

    Diseñado para ejecutarse en asyncio.to_thread() — no bloquea el loop.

    Raises:
        httpx.TimeoutException: si Ollama no responde en tiempo.
        httpx.HTTPStatusError: si responde con error HTTP.
        ValueError: si la respuesta no contiene JSON parseable con
                    prediction_value + confidence.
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
                "prompt": prompt,
                "stream": False,   # respuesta completa en una sola respuesta JSON
                "format": "json",  # pedir JSON estructurado (Ollama >=0.1.14)
            },
        )
        resp.raise_for_status()
        data = resp.json()

    if "response" not in data:
        raise ValueError(
            f"Ollama no devolvió campo 'response'. Respuesta: {str(data)[:200]}"
        )

    raw_text: str = data["response"]
    if not raw_text or not raw_text.strip():
        raise ValueError("Ollama devolvió 'response' vacío.")

    return _parse_prediction_response(raw_text)


# ── Llamadas a stored procedures (sync — se ejecutan en to_thread) ───────────

def _dequeue_batch(batch_size: int) -> list[dict[str, Any]]:
    """Ejecuta ai.sp_predictions_dequeue y devuelve rows.

    FIX V457: usa execute_query porque el SP devuelve un resultset SELECT.
    """
    rows = db.execute_query(
        "EXEC ai.sp_predictions_dequeue @batch_size = ?",
        (batch_size,),
    )
    return rows or []


def _record_prediction(
    queue_id: str,
    prediction_value: str,
    confidence: Decimal,
    model_used: str,
) -> None:
    """Ejecuta ai.sp_predictions_record.

    FIX V457:
      - usa execute_non_query (no execute_query) porque el SP no devuelve
        resultset SELECT — execute_query lanzaría ProgrammingError: No results.
      - queue_id es UNIQUEIDENTIFIER (str UUID), no int.
      - confidence se pasa como str para compatibilidad ODBC con DECIMAL(5,4).
    """
    db.execute_non_query(
        "EXEC ai.sp_predictions_record "
        "@queue_id = ?, @prediction_value = ?, @confidence = ?, @model_used = ?",
        (queue_id, prediction_value[:500], str(confidence), model_used),
    )


def _mark_failed(queue_id: str, error_message: str) -> None:
    """Ejecuta ai.sp_predictions_failed.

    FIX V457:
      - usa execute_non_query (no execute_query) porque el SP no devuelve
        resultset SELECT.
      - queue_id es UNIQUEIDENTIFIER (str UUID), no int.
    """
    db.execute_non_query(
        "EXEC ai.sp_predictions_failed @queue_id = ?, @error = ?",
        (queue_id, error_message[:2000]),
    )


# ── Procesamiento de un item con reintentos ───────────────────────────────────

async def _process_single_item(
    queue_id: str,
    model_type: str,
    input_entity_type: str,
    input_entity_id: str,
    input_features_json: str,
    target: str,
    http_client: httpx.AsyncClient,
) -> bool:
    """Genera predicción para un item con reintentos.

    Retorna True si se completó con éxito, False si se marcó failed.

    FIX V457: queue_id es str UUID (UNIQUEIDENTIFIER), no int.
    Todos los format strings usan %s para queue_id.
    _record_prediction/_mark_failed usan execute_non_query.
    """
    last_error: str = ""

    logger.debug(
        "Predictions worker: procesando queue_id=%s model_type=%s entity=%s/%s",
        queue_id, model_type, input_entity_type, input_entity_id,
    )

    prompt = _build_prompt(
        model_type=model_type,
        input_entity_type=input_entity_type,
        input_entity_id=input_entity_id,
        input_features_json=input_features_json,
        target=target,
    )

    for attempt in range(PREDICTION_MAX_RETRIES):
        try:
            logger.debug(
                "Predictions worker: queue_id=%s intento %d/%d — llamando Ollama model=%s",
                queue_id, attempt + 1, PREDICTION_MAX_RETRIES, PREDICTION_MODEL,
            )

            # Llamar Ollama en thread pool (no bloquea event loop)
            prediction_value, confidence = await asyncio.wait_for(
                asyncio.to_thread(_call_ollama_generate, prompt, PREDICTION_MODEL),
                timeout=_OLLAMA_READ_TIMEOUT + _OLLAMA_CONNECT_TIMEOUT + 10.0,
            )

            logger.info(
                "Predictions worker: queue_id=%s Ollama OK "
                "prediction_value=%r confidence=%s intento %d/%d",
                queue_id, prediction_value, confidence,
                attempt + 1, PREDICTION_MAX_RETRIES,
            )

            # Persistir predicción en BD
            await asyncio.to_thread(
                _record_prediction,
                queue_id, prediction_value, confidence, PREDICTION_MODEL,
            )

            logger.info(
                "Predictions worker: queue_id=%s DONE "
                "(model=%s prediction=%r confidence=%s attempt=%d/%d).",
                queue_id, model_type, prediction_value, confidence,
                attempt + 1, PREDICTION_MAX_RETRIES,
            )
            return True

        except asyncio.CancelledError:
            # Propagar — el worker está cerrando
            raise

        except asyncio.TimeoutError:
            last_error = (
                f"Timeout ({_OLLAMA_READ_TIMEOUT + _OLLAMA_CONNECT_TIMEOUT + 10.0}s) "
                f"llamando Ollama"
            )
            logger.warning(
                "Predictions worker: queue_id=%s TIMEOUT intento %d/%d. %s",
                queue_id, attempt + 1, PREDICTION_MAX_RETRIES, last_error,
            )

        except httpx.TimeoutException as exc:
            last_error = f"Ollama timeout HTTP: {exc}"
            logger.warning(
                "Predictions worker: queue_id=%s Ollama HTTP timeout intento %d/%d. %s",
                queue_id, attempt + 1, PREDICTION_MAX_RETRIES, last_error,
            )

        except httpx.HTTPStatusError as exc:
            last_error = f"Ollama HTTP {exc.response.status_code}: {exc.response.text[:200]}"
            logger.warning(
                "Predictions worker: queue_id=%s HTTP error intento %d/%d. %s",
                queue_id, attempt + 1, PREDICTION_MAX_RETRIES, last_error,
            )

        except ValueError as exc:
            # Error de parseo JSON — probablemente no transitorio
            last_error = f"Respuesta Ollama inválida: {exc}"
            logger.exception(
                "Predictions worker: queue_id=%s respuesta inválida (no reintentable): %s",
                queue_id, last_error,
            )
            break  # No tiene sentido reintentar si el modelo no devuelve JSON correcto

        except Exception as exc:
            last_error = f"{type(exc).__name__}: {str(exc)[:300]}"
            logger.exception(
                "Predictions worker: queue_id=%s error inesperado intento %d/%d: %s",
                queue_id, attempt + 1, PREDICTION_MAX_RETRIES, last_error,
            )

        # Backoff entre reintentos (si quedan)
        if attempt < PREDICTION_MAX_RETRIES - 1:
            backoff = _RETRY_BACKOFF[min(attempt, len(_RETRY_BACKOFF) - 1)]
            logger.debug(
                "Predictions worker: queue_id=%s reintentando en %.1fs...",
                queue_id, backoff,
            )
            try:
                await asyncio.sleep(backoff)
            except asyncio.CancelledError:
                raise

    # Agotados los reintentos — marcar failed
    try:
        await asyncio.to_thread(
            _mark_failed, queue_id,
            f"Agotados {PREDICTION_MAX_RETRIES} reintentos. Último error: {last_error}",
        )
        logger.warning(
            "Predictions worker: queue_id=%s marcado FAILED tras %d reintentos. Error: %s",
            queue_id, PREDICTION_MAX_RETRIES, last_error,
        )
    except Exception as mark_exc:
        logger.exception(
            "Predictions worker: no se pudo marcar queue_id=%s como failed: %s",
            queue_id, mark_exc,
        )

    return False


# ── Ciclo principal ───────────────────────────────────────────────────────────

async def predictions_worker_loop() -> None:
    """Loop asyncio infinito que procesa ai.prediction_queue.

    Cada PREDICTION_INTERVAL_S segundos:
      1. Dequeue batch (ai.sp_predictions_dequeue)
      2. Por cada row: genera predicción via Ollama /api/generate,
         persiste en BD via ai.sp_predictions_record
      3. Si batch lleno (>=PREDICTION_BATCH_SIZE), relanza inmediatamente
         para drenar la cola sin esperar el intervalo.

    Sale limpiamente con CancelledError (shutdown FastAPI).
    Resiliente a errores: backoff exponencial ante fallos BD; errores Ollama
    por item se manejan con reintentos internos en _process_single_item.

    NOTA: Si PREDICTION_WORKER_ENABLED=False, loguea y retorna sin hacer nada.
    """
    if not PREDICTION_WORKER_ENABLED:
        logger.info(
            "Predictions worker DESACTIVADO (PREDICTION_WORKER_ENABLED=False). "
            "ai.prediction_queue no se procesará."
        )
        return

    logger.info(
        "Predictions worker iniciado — model=%s ollama=%s batch=%d interval=%ds retries=%d",
        PREDICTION_MODEL, OLLAMA_BASE_URL,
        PREDICTION_BATCH_SIZE, PREDICTION_INTERVAL_S, PREDICTION_MAX_RETRIES,
    )

    consecutive_errors: int = 0
    backoff: float = _MIN_BACKOFF_S
    cycle: int = 0

    # Reutilizamos un AsyncClient Ollama para keep-alive entre items del batch.
    # Lo recreamos si hay errores de transporte.
    http_client: Optional[httpx.AsyncClient] = None

    def _get_or_create_client() -> httpx.AsyncClient:
        nonlocal http_client
        if http_client is None or http_client.is_closed:
            http_client = httpx.AsyncClient(
                timeout=httpx.Timeout(
                    connect=_OLLAMA_CONNECT_TIMEOUT,
                    read=_OLLAMA_READ_TIMEOUT,
                    write=10.0,
                    pool=5.0,
                )
            )
        return http_client

    async def _close_client() -> None:
        nonlocal http_client
        if http_client and not http_client.is_closed:
            try:
                await http_client.aclose()
            except Exception:
                pass
            http_client = None

    try:
        while True:
            cycle += 1
            try:
                # ── 1. Dequeue batch ──────────────────────────────────────────
                rows: list[dict[str, Any]] = await asyncio.wait_for(
                    asyncio.to_thread(_dequeue_batch, PREDICTION_BATCH_SIZE),
                    timeout=30.0,
                )

                if not rows:
                    logger.debug(
                        "Predictions worker [ciclo #%d]: cola vacía. Durmiendo %ds.",
                        cycle, PREDICTION_INTERVAL_S,
                    )
                    consecutive_errors = 0
                    backoff = _MIN_BACKOFF_S
                    await asyncio.sleep(PREDICTION_INTERVAL_S)
                    continue

                logger.info(
                    "Predictions worker [ciclo #%d]: %d items dequeued para procesar.",
                    cycle, len(rows),
                )

                # ── 2. Procesar cada item ────────────────────────────────────
                client = _get_or_create_client()
                done_count = 0
                failed_count = 0
                t_batch_start = time.monotonic()

                for row in rows:
                    # FIX V457: id es UNIQUEIDENTIFIER → str UUID, no int
                    queue_id: str = row.get("queue_id") or row.get("id")
                    model_type: str = row.get("model_type") or ""
                    input_entity_type: str = row.get("input_entity_type") or ""
                    input_entity_id: str = str(row.get("input_entity_id") or "")
                    input_features_json: str = row.get("input_features_json") or "{}"
                    target: str = row.get("target") or model_type

                    if not queue_id:
                        logger.error(
                            "Predictions worker: row sin queue_id — saltando. Row keys: %s",
                            list(row.keys()),
                        )
                        continue

                    if not model_type:
                        logger.warning(
                            "Predictions worker: queue_id=%s model_type vacío — marcando failed.",
                            queue_id,
                        )
                        try:
                            await asyncio.to_thread(
                                _mark_failed, queue_id, "model_type vacío o nulo"
                            )
                        except Exception as e:
                            logger.exception(
                                "Predictions worker: no se pudo marcar failed queue_id=%s: %s",
                                queue_id, e,
                            )
                        failed_count += 1
                        continue

                    ok = await _process_single_item(
                        queue_id=queue_id,
                        model_type=model_type,
                        input_entity_type=input_entity_type,
                        input_entity_id=input_entity_id,
                        input_features_json=input_features_json,
                        target=target,
                        http_client=client,
                    )
                    if ok:
                        done_count += 1
                    else:
                        failed_count += 1

                elapsed = time.monotonic() - t_batch_start
                logger.info(
                    "Predictions worker [ciclo #%d]: batch completado — done=%d failed=%d "
                    "total=%d tiempo=%.1fs avg=%.2fs/item",
                    cycle, done_count, failed_count, len(rows),
                    elapsed, elapsed / max(len(rows), 1),
                )

                # Resetear backoff tras ciclo exitoso (aunque haya failed individuales)
                consecutive_errors = 0
                backoff = _MIN_BACKOFF_S

                # ── 3. Si batch lleno → relanzar inmediatamente para drenar cola ──
                if len(rows) >= PREDICTION_BATCH_SIZE:
                    logger.debug(
                        "Predictions worker: batch completo (%d). Relanzando sin esperar.",
                        PREDICTION_BATCH_SIZE,
                    )
                    continue

                # Cola drenada — esperar intervalo normal
                await asyncio.sleep(PREDICTION_INTERVAL_S)

            except asyncio.CancelledError:
                logger.info("Predictions worker detenido por CancelledError (ciclo normal).")
                raise

            except asyncio.TimeoutError:
                consecutive_errors += 1
                logger.error(
                    "Predictions worker [ciclo #%d]: TIMEOUT en dequeue BD (30s). "
                    "consecutive_errors=%d. Backoff=%.0fs.",
                    cycle, consecutive_errors, backoff,
                )
                try:
                    await asyncio.sleep(backoff)
                except asyncio.CancelledError:
                    logger.info("Predictions worker detenido durante backoff (timeout BD).")
                    raise
                backoff = min(backoff * _BACKOFF_FACTOR, _MAX_BACKOFF_S)

            except Exception as exc:
                consecutive_errors += 1
                error_snippet = str(exc)[:300]
                logger.error(
                    "Predictions worker [ciclo #%d]: error inesperado (consecutive=%d): %s. "
                    "Backoff=%.0fs.",
                    cycle, consecutive_errors, error_snippet, backoff,
                )
                # Recrear cliente HTTP ante errores de transporte
                await _close_client()
                try:
                    await asyncio.sleep(backoff)
                except asyncio.CancelledError:
                    logger.info("Predictions worker detenido durante backoff (error general).")
                    raise
                backoff = min(backoff * _BACKOFF_FACTOR, _MAX_BACKOFF_S)

    finally:
        # Cleanup del cliente HTTP al salir (shutdown o excepción no capturada)
        await _close_client()
        logger.info("Predictions worker terminado. Cliente HTTP cerrado.")
