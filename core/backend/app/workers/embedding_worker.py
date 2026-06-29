"""
═══════════════════════════════════════════════════════════════════════
 EMBEDDING WORKER — Procesamiento asíncrono de ai.embedding_queue
 PaverOS (2026-05-24)
═══════════════════════════════════════════════════════════════════════

 Problema que resuelve:
   V441 backfill pobló 268 rows en ai.embedding_queue (status='pending').
   Sin este worker, los embeddings nunca se generan y ai.embeddings queda
   vacío: el pilar IA-Observabilidad (4 capas) no puede operar.

 Solución estructural (cero parches):
   Worker asyncio de polling que cada EMBEDDING_INTERVAL_S segundos:
     1. Llama a ai.sp_dequeue_for_processing(@batch_size) — devuelve TOP N
        rows pending y las marca 'processing' atómicamente (sin race conditions).
     2. Por cada row: POST a Ollama /api/embeddings, serializa el vector
        float32 → VARBINARY y llama a ai.sp_mark_embedding_done.
     3. Si Ollama falla: retry hasta EMBEDDING_MAX_RETRIES veces con backoff
        exponencial; tras agotar reintentos: ai.sp_mark_embedding_failed.

 Invariantes:
   - Nunca abre conexión BD directa: usa app.database.db (pool compartido).
   - Graceful shutdown: CancelledError capturado limpiamente.
   - No bloquea el event loop: I/O pesado via asyncio.to_thread().
   - Configurable 100% por env vars (EMBEDDING_WORKER_ENABLED, etc.).
   - Compatible ADR-011 pool watchdog (no crea threads zombie).

 Integración en main.py:
   from app.workers.embedding_worker import embedding_worker_loop
   t = asyncio.create_task(embedding_worker_loop(), name="embedding_worker")

 Configuración env (con defaults):
   EMBEDDING_WORKER_ENABLED=true     (false para deshabilitar)
   EMBEDDING_BATCH_SIZE=20           (rows por ciclo)
   EMBEDDING_INTERVAL_S=30           (segundos entre ciclos si cola vacía)
   EMBEDDING_MAX_RETRIES=3           (intentos antes de marcar failed)
   OLLAMA_BASE_URL=http://127.0.0.1:11435   (canonico; fuente de verdad: NSSM AppEnvironmentExtra / OLLAMA_HOST)
   EMBEDDING_MODEL=nomic-embed-text:latest  (768-dim; configurado en NSSM)
   EMBEDDING_VECTOR_DIM=768          (dimensión esperada; 0 = no validar)
═══════════════════════════════════════════════════════════════════════
"""

from __future__ import annotations

import asyncio
import logging
import os
import struct
import time
from typing import Any, Optional

import httpx

from app.database import db

logger = logging.getLogger("app.workers.embedding_worker")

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


EMBEDDING_WORKER_ENABLED: bool = _env_bool("EMBEDDING_WORKER_ENABLED", True)
EMBEDDING_BATCH_SIZE: int       = _env_int("EMBEDDING_BATCH_SIZE", 20)
EMBEDDING_INTERVAL_S: int       = _env_int("EMBEDDING_INTERVAL_S", 30)
EMBEDDING_MAX_RETRIES: int      = _env_int("EMBEDDING_MAX_RETRIES", 3)
EMBEDDING_VECTOR_DIM: int       = _env_int("EMBEDDING_VECTOR_DIM", 768)
OLLAMA_BASE_URL: str            = os.environ.get("OLLAMA_BASE_URL", "http://127.0.0.1:11435").rstrip("/")
# V456 fallback: paverbd-embedding:latest NO existe en Ollama (sin instalar).
# Usar paverbd-experts:7b que devuelve vector 3584-dim vía /api/embeddings.
# Cuando Director instale modelo embedding real (nomic-embed-text 768d), override EMBEDDING_MODEL env.
EMBEDDING_MODEL: str            = os.environ.get("EMBEDDING_MODEL", "paverbd-experts:7b")

# Timeouts HTTP: Ollama puede tardar si carga pesos en frío
_OLLAMA_CONNECT_TIMEOUT: float  = 10.0
_OLLAMA_READ_TIMEOUT: float     = 30.0

# Backoff entre reintentos Ollama (segundos)
_RETRY_BACKOFF: tuple[float, ...] = (2.0, 5.0, 10.0)

# Backoff ante errores graves del worker (error de BD, etc.)
_MIN_BACKOFF_S: float = 30.0
_MAX_BACKOFF_S: float = 300.0
_BACKOFF_FACTOR: float = 2.0


# ── Serialización vector ─────────────────────────────────────────────────────

def _vector_to_varbinary(embedding: list[float]) -> bytes:
    """Convierte lista de floats Python a VARBINARY(MAX) SQL Server.

    Formato: little-endian float32 × N (misma convención que numpy tostring).
    768 dims → 768 × 4 bytes = 3 072 bytes.
    """
    return struct.pack(f"<{len(embedding)}f", *embedding)


# ── Llamada a Ollama (sync — se ejecuta en to_thread) ────────────────────────

def _call_ollama_embeddings(text_content: str, model: str) -> list[float]:
    """POST síncrono a Ollama /api/embeddings.

    Diseñado para ejecutarse en asyncio.to_thread() — no bloquea el loop.
    Raises:
        httpx.TimeoutException: si Ollama no responde en tiempo.
        httpx.HTTPStatusError: si responde con error HTTP.
        ValueError: si la respuesta no contiene el campo 'embedding'.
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
            f"{OLLAMA_BASE_URL}/api/embeddings",
            json={"model": model, "prompt": text_content},
        )
        resp.raise_for_status()
        data = resp.json()

    if "embedding" not in data:
        raise ValueError(
            f"Ollama no devolvió campo 'embedding'. Respuesta: {str(data)[:200]}"
        )

    embedding: list[float] = data["embedding"]
    if not embedding:
        raise ValueError("Ollama devolvió vector vacío.")

    if EMBEDDING_VECTOR_DIM > 0 and len(embedding) != EMBEDDING_VECTOR_DIM:
        logger.warning(
            "Embedding worker: vector dim=%d, esperado=%d. Continuando.",
            len(embedding), EMBEDDING_VECTOR_DIM,
        )

    return embedding


# ── Llamadas a stored procedures (sync — se ejecutan en to_thread) ───────────

def _dequeue_batch(batch_size: int) -> list[dict[str, Any]]:
    """Ejecuta ai.sp_dequeue_for_processing y devuelve rows."""
    rows = db.execute_query(
        "EXEC ai.sp_dequeue_for_processing @batch_size = ?",
        (batch_size,),
    )
    return rows or []


def _mark_done(queue_id: str, embedding_bytes: bytes, model_name: str) -> None:
    """Ejecuta ai.sp_mark_embedding_done.

    FIX V457: usa execute_non_query (no execute_query) porque el SP no devuelve
    un resultset SELECT — execute_query lanzaría ProgrammingError: No results.
    queue_id es UNIQUEIDENTIFIER (str UUID), no int.
    """
    db.execute_non_query(
        "EXEC ai.sp_mark_embedding_done @queue_id = ?, @embedding_vector = ?, @model_name = ?",
        (queue_id, embedding_bytes, model_name),
    )


def _mark_failed(queue_id: str, error_message: str) -> None:
    """Ejecuta ai.sp_mark_embedding_failed.

    FIX V457: usa execute_non_query (no execute_query) porque el SP no devuelve
    un resultset SELECT — execute_query lanzaría ProgrammingError: No results.
    queue_id es UNIQUEIDENTIFIER (str UUID), no int.
    """
    db.execute_non_query(
        "EXEC ai.sp_mark_embedding_failed @queue_id = ?, @error = ?",
        (queue_id, error_message[:2000]),
    )


# ── Procesamiento de un item con reintentos ───────────────────────────────────

async def _process_single_item(
    queue_id: str,
    text_content: str,
    http_client: httpx.AsyncClient,
) -> bool:
    """Genera embedding para un item con reintentos.

    Retorna True si se completó con éxito, False si se marcó failed.

    FIX V457: queue_id es str UUID (UNIQUEIDENTIFIER), no int.
    Todos los format strings usan %s para queue_id.
    _mark_done/_mark_failed usan execute_non_query.
    """
    last_error: str = ""

    logger.debug(
        "Embedding worker: procesando queue_id=%s text_content[:60]=%r",
        queue_id, text_content[:60],
    )

    for attempt in range(EMBEDDING_MAX_RETRIES):
        try:
            logger.debug(
                "Embedding worker: queue_id=%s intento %d/%d — llamando Ollama model=%s",
                queue_id, attempt + 1, EMBEDDING_MAX_RETRIES, EMBEDDING_MODEL,
            )

            # Llamar Ollama en thread pool (no bloquea event loop)
            embedding = await asyncio.wait_for(
                asyncio.to_thread(_call_ollama_embeddings, text_content, EMBEDDING_MODEL),
                timeout=_OLLAMA_READ_TIMEOUT + _OLLAMA_CONNECT_TIMEOUT + 5.0,
            )

            logger.info(
                "Embedding worker: queue_id=%s Ollama OK dim=%d intento %d/%d",
                queue_id, len(embedding), attempt + 1, EMBEDDING_MAX_RETRIES,
            )

            # Serializar vector
            embedding_bytes = _vector_to_varbinary(embedding)

            logger.debug(
                "Embedding worker: queue_id=%s _vector_to_varbinary bytes=%d — llamando sp_mark_embedding_done",
                queue_id, len(embedding_bytes),
            )

            # Marcar done en BD
            await asyncio.to_thread(_mark_done, queue_id, embedding_bytes, EMBEDDING_MODEL)

            logger.info(
                "Embedding worker: queue_id=%s DONE (dim=%d, bytes=%d, attempt=%d/%d).",
                queue_id, len(embedding), len(embedding_bytes),
                attempt + 1, EMBEDDING_MAX_RETRIES,
            )
            return True

        except asyncio.CancelledError:
            # Propagar — el worker está cerrando
            raise

        except asyncio.TimeoutError:
            last_error = f"Timeout ({_OLLAMA_READ_TIMEOUT + _OLLAMA_CONNECT_TIMEOUT + 5.0}s) llamando Ollama"
            logger.warning(
                "Embedding worker: queue_id=%s TIMEOUT intento %d/%d. %s",
                queue_id, attempt + 1, EMBEDDING_MAX_RETRIES, last_error,
            )

        except httpx.TimeoutException as exc:
            last_error = f"Ollama timeout HTTP: {exc}"
            logger.warning(
                "Embedding worker: queue_id=%s Ollama HTTP timeout intento %d/%d. %s",
                queue_id, attempt + 1, EMBEDDING_MAX_RETRIES, last_error,
            )

        except httpx.HTTPStatusError as exc:
            last_error = f"Ollama HTTP {exc.response.status_code}: {exc.response.text[:200]}"
            logger.warning(
                "Embedding worker: queue_id=%s HTTP error intento %d/%d. %s",
                queue_id, attempt + 1, EMBEDDING_MAX_RETRIES, last_error,
            )

        except ValueError as exc:
            # Error de formato de respuesta — probablemente no transitorio
            last_error = f"Respuesta Ollama inválida: {exc}"
            logger.exception(
                "Embedding worker: queue_id=%s respuesta inválida (no reintentable): %s",
                queue_id, last_error,
            )
            break  # No tiene sentido reintentar

        except Exception as exc:
            last_error = f"{type(exc).__name__}: {str(exc)[:300]}"
            logger.exception(
                "Embedding worker: queue_id=%s error inesperado intento %d/%d: %s",
                queue_id, attempt + 1, EMBEDDING_MAX_RETRIES, last_error,
            )

        # Backoff entre reintentos (si quedan)
        if attempt < EMBEDDING_MAX_RETRIES - 1:
            backoff = _RETRY_BACKOFF[min(attempt, len(_RETRY_BACKOFF) - 1)]
            logger.debug(
                "Embedding worker: queue_id=%s reintentando en %.1fs...",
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
            f"Agotados {EMBEDDING_MAX_RETRIES} reintentos. Último error: {last_error}",
        )
        logger.warning(
            "Embedding worker: queue_id=%s marcado FAILED tras %d reintentos. Error: %s",
            queue_id, EMBEDDING_MAX_RETRIES, last_error,
        )
    except Exception as mark_exc:
        logger.exception(
            "Embedding worker: no se pudo marcar queue_id=%s como failed: %s",
            queue_id, mark_exc,
        )

    return False


# ── Ciclo principal ───────────────────────────────────────────────────────────

async def embedding_worker_loop() -> None:
    """Loop asyncio infinito que procesa ai.embedding_queue.

    Cada EMBEDDING_INTERVAL_S segundos:
      1. Dequeue batch (ai.sp_dequeue_for_processing)
      2. Por cada row: genera embedding via Ollama, persiste en ai.embeddings
      3. Si batch lleno (>=EMBEDDING_BATCH_SIZE), relanza inmediatamente
         para drenar la cola sin esperar el intervalo.

    Sale limpiamente con CancelledError (shutdown FastAPI).
    Resiliente a errores: backoff exponencial ante fallos BD; errores Ollama
    por item se manejan con reintentos internos en _process_single_item.

    NOTA: Si EMBEDDING_WORKER_ENABLED=False, loguea y retorna sin hacer nada.
    """
    if not EMBEDDING_WORKER_ENABLED:
        logger.info(
            "Embedding worker DESACTIVADO (EMBEDDING_WORKER_ENABLED=False). "
            "ai.embedding_queue no se procesará."
        )
        return

    logger.info(
        "Embedding worker iniciado — model=%s ollama=%s batch=%d interval=%ds retries=%d",
        EMBEDDING_MODEL, OLLAMA_BASE_URL,
        EMBEDDING_BATCH_SIZE, EMBEDDING_INTERVAL_S, EMBEDDING_MAX_RETRIES,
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
                    asyncio.to_thread(_dequeue_batch, EMBEDDING_BATCH_SIZE),
                    timeout=30.0,
                )

                if not rows:
                    logger.debug(
                        "Embedding worker [ciclo #%d]: cola vacía. Durmiendo %ds.",
                        cycle, EMBEDDING_INTERVAL_S,
                    )
                    consecutive_errors = 0
                    backoff = _MIN_BACKOFF_S
                    await asyncio.sleep(EMBEDDING_INTERVAL_S)
                    continue

                logger.info(
                    "Embedding worker [ciclo #%d]: %d items dequeued para procesar.",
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
                    text_content: str = row.get("text_content") or row.get("content") or ""

                    if not queue_id:
                        logger.error(
                            "Embedding worker: row sin queue_id — saltando. Row keys: %s",
                            list(row.keys()),
                        )
                        continue

                    if not text_content or not text_content.strip():
                        logger.warning(
                            "Embedding worker: queue_id=%s text_content vacío — marcando failed.",
                            queue_id,
                        )
                        try:
                            await asyncio.to_thread(
                                _mark_failed, queue_id, "text_content vacío o nulo"
                            )
                        except Exception as e:
                            logger.exception("Embedding worker: no se pudo marcar failed queue_id=%s: %s", queue_id, e)
                        failed_count += 1
                        continue

                    ok = await _process_single_item(queue_id, text_content, client)
                    if ok:
                        done_count += 1
                    else:
                        failed_count += 1

                elapsed = time.monotonic() - t_batch_start
                logger.info(
                    "Embedding worker [ciclo #%d]: batch completado — done=%d failed=%d "
                    "total=%d tiempo=%.1fs avg=%.2fs/item",
                    cycle, done_count, failed_count, len(rows),
                    elapsed, elapsed / max(len(rows), 1),
                )

                # Resetear backoff tras ciclo exitoso (aunque haya failed individuales)
                consecutive_errors = 0
                backoff = _MIN_BACKOFF_S

                # ── 3. Si batch lleno → relanzar inmediatamente para drenar cola ──
                if len(rows) >= EMBEDDING_BATCH_SIZE:
                    logger.debug(
                        "Embedding worker: batch completo (%d). Relanzando sin esperar.",
                        EMBEDDING_BATCH_SIZE,
                    )
                    continue

                # Cola drenada — esperar intervalo normal
                await asyncio.sleep(EMBEDDING_INTERVAL_S)

            except asyncio.CancelledError:
                logger.info("Embedding worker detenido por CancelledError (ciclo normal).")
                raise

            except asyncio.TimeoutError:
                consecutive_errors += 1
                logger.error(
                    "Embedding worker [ciclo #%d]: TIMEOUT en dequeue BD (30s). "
                    "consecutive_errors=%d. Backoff=%.0fs.",
                    cycle, consecutive_errors, backoff,
                )
                try:
                    await asyncio.sleep(backoff)
                except asyncio.CancelledError:
                    logger.info("Embedding worker detenido durante backoff (timeout BD).")
                    raise
                backoff = min(backoff * _BACKOFF_FACTOR, _MAX_BACKOFF_S)

            except Exception as exc:
                consecutive_errors += 1
                error_snippet = str(exc)[:300]
                logger.error(
                    "Embedding worker [ciclo #%d]: error inesperado (consecutive=%d): %s. "
                    "Backoff=%.0fs.",
                    cycle, consecutive_errors, error_snippet, backoff,
                )
                # Recrear cliente HTTP ante errores de transporte
                await _close_client()
                try:
                    await asyncio.sleep(backoff)
                except asyncio.CancelledError:
                    logger.info("Embedding worker detenido durante backoff (error general).")
                    raise
                backoff = min(backoff * _BACKOFF_FACTOR, _MAX_BACKOFF_S)

    finally:
        # Cleanup del cliente HTTP al salir (shutdown o excepción no capturada)
        await _close_client()
        logger.info("Embedding worker terminado. Cliente HTTP cerrado.")
