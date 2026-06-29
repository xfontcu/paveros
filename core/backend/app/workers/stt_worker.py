"""
═══════════════════════════════════════════════════════════════════════
 STT WORKER (faster-whisper) — Transcripción asíncrona speech.heard_audio
 PaverOS V710 fase STT (2026-06-03)
═══════════════════════════════════════════════════════════════════════

 Problema que resuelve:
   V710 crea tabla speech.heard_audio + sp_audio_dequeue (BLOB o file_path),
   pero sin worker que llame faster-whisper las grabaciones quedan
   eternamente processing_status='PENDING'. Director "la BD también escucha".

 Solución estructural (cero parches, mirror exacto patrón speech_worker.py):
   Worker asyncio polling que cada STT_INTERVAL_S segundos:
     1. SELECT TOP @batch ... WITH (UPDLOCK, READPAST) WHERE status='PENDING'
        y marca 'PROCESSING' atomicamente (UPDATE OUTPUT inserted.* en MISMA
        sentencia para evitar race condition con otros pollers).
     2. Por cada row: si audio_blob, escribir a $TEMP/stt_{id}.wav;
        si file_path, usar directamente. Invoca model.transcribe() vía
        asyncio.to_thread.
     3. UPDATE status='DONE', transcript, confidence, language, duration_ms.
     4. Si fallo: UPDATE status='FAILED', retry_count+=1, error_msg.

 Sin faster-whisper instalado:
   Worker arranca y detecta ausencia (try import). Loguea warning + idle
   loop (sleep + retry detect). NO marca rows como error: cuando se instale
   el modelo, el worker reanuda procesamiento sin perder pending.

 Patrones obligatorios (memorias):
   - pyodbc.connect DEDICATED (NO pool) — feedback_pool_connection_dedicated_waitfor
   - SET XACT_ABORT ON antes operaciones críticas
   - Backoff exponencial si modelo no carga (30s → 300s)
   - Logging coherente con resto workers (logger "app.workers.stt_worker")
   - Task name = "stt_worker" (dome_core.worker_leadership_lock — ADR-040)
   - Graceful shutdown via CancelledError (FastAPI lifespan)

 Configuración env (con defaults):
   STT_WORKER_ENABLED=true           (false para deshabilitar)
   STT_BATCH_SIZE=3                  (rows por ciclo — Whisper es CPU pesado)
   STT_INTERVAL_S=2                  (segundos entre ciclos si cola vacía)
   STT_MODEL_SIZE=small              (tiny|base|small|medium|large-v3)
   STT_MODEL_PATH=F:/PaverOS/GrupoPaver/ai/whisper/models
   STT_DEVICE=cpu                    (cpu|cuda)
   STT_COMPUTE_TYPE=int8             (int8|int8_float16|float16|float32)
   STT_LANGUAGE=es                   (es|en|ca|...)
═══════════════════════════════════════════════════════════════════════
"""

from __future__ import annotations

import asyncio
import logging
import os
import tempfile
import time
from pathlib import Path
from typing import Any, Optional, Tuple

import pyodbc

from app.config import settings

# V703 (2026-06-03): RLS fail-open eliminado en fn_rls_dept_company_demo.
# Workers internos sin middleware deben fijar admin context post-connect.
try:
    from app.database import set_admin_session_context
except ImportError:
    def set_admin_session_context(conn) -> None:  # type: ignore[misc]
        """Fallback no-op si app.database aún no exporta el helper."""
        return None

logger = logging.getLogger("app.workers.stt_worker")


# ── Env helpers ──────────────────────────────────────────────────────────────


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


# ── Config ───────────────────────────────────────────────────────────────────

STT_WORKER_ENABLED: bool = _env_bool("STT_WORKER_ENABLED", True)
STT_BATCH_SIZE: int = _env_int("STT_BATCH_SIZE", 3)
STT_INTERVAL_S: int = _env_int("STT_INTERVAL_S", 2)
STT_MODEL_SIZE: str = os.environ.get("STT_MODEL_SIZE", "small")
STT_MODEL_PATH: str = os.environ.get(
    "STT_MODEL_PATH",
    r"F:/PaverOS/GrupoPaver/ai/whisper/models",
)
STT_DEVICE: str = os.environ.get("STT_DEVICE", "cpu")
STT_COMPUTE_TYPE: str = os.environ.get("STT_COMPUTE_TYPE", "int8")
STT_LANGUAGE: str = os.environ.get("STT_LANGUAGE", "es")

_TRANSCRIBE_TIMEOUT_S: float = 120.0
_MIN_BACKOFF_S: float = 30.0
_MAX_BACKOFF_S: float = 300.0
_DEQUEUE_TIMEOUT_S: float = 35.0  # > pool_checkout 30s + buffer 5s


# ── Modelo (lazy, graceful) ──────────────────────────────────────────────────

_model: Any = None  # faster_whisper.WhisperModel | None
_model_load_attempted: bool = False
_faster_whisper_available: bool = False


def _check_model_available() -> Tuple[bool, str]:
    """Comprueba que faster-whisper es importable y el path de modelos existe.

    Retorna (ok, reason_si_no_ok). No carga el modelo (lazy en _load_model).
    """
    global _faster_whisper_available
    try:
        import faster_whisper  # noqa: F401
        _faster_whisper_available = True
    except ImportError as exc:
        return False, f"faster-whisper no instalado: {exc}"
    except Exception as exc:
        return False, f"faster-whisper import error: {type(exc).__name__}: {exc}"

    model_path = Path(STT_MODEL_PATH)
    if not model_path.exists():
        try:
            model_path.mkdir(parents=True, exist_ok=True)
        except Exception as exc:
            return False, f"STT_MODEL_PATH no creable: {model_path} ({exc})"
    return True, ""


def _load_model() -> Any:
    """Carga (o reutiliza) el WhisperModel. Try/except graceful.

    Retorna None si faster-whisper no instalable o modelo no descargable.
    El worker idle hasta que se resuelva el problema.
    """
    global _model, _model_load_attempted
    if _model is not None:
        return _model
    _model_load_attempted = True

    ok, reason = _check_model_available()
    if not ok:
        logger.warning("STT worker: modelo no disponible (%s).", reason)
        return None

    try:
        from faster_whisper import WhisperModel
        logger.info(
            "STT worker: cargando WhisperModel size=%s device=%s compute_type=%s path=%s",
            STT_MODEL_SIZE, STT_DEVICE, STT_COMPUTE_TYPE, STT_MODEL_PATH,
        )
        _model = WhisperModel(
            STT_MODEL_SIZE,
            device=STT_DEVICE,
            compute_type=STT_COMPUTE_TYPE,
            download_root=STT_MODEL_PATH,
        )
        logger.info("STT worker: modelo cargado OK.")
        return _model
    except Exception as exc:
        logger.warning(
            "STT worker: fallo cargando WhisperModel: %s: %s",
            type(exc).__name__, str(exc)[:300],
        )
        return None


# ── Transcripción ────────────────────────────────────────────────────────────


def transcribe(audio_path: str) -> dict:
    """Transcribe un fichero de audio. Retorna dict con campos requeridos.

    Returns:
        {
            "transcript": str,
            "confidence": float (0..1),
            "language": str (ISO 639-1),
            "duration_ms": int,
        }

    Raises:
        RuntimeError: si modelo no cargado.
        FileNotFoundError: si audio_path no existe.
        Exception: cualquier error de transcripción.
    """
    model = _load_model()
    if model is None:
        raise RuntimeError("STT model no disponible (faster-whisper no instalado o fallo de carga)")

    if not Path(audio_path).is_file():
        raise FileNotFoundError(f"Audio no encontrado: {audio_path}")

    t0 = time.monotonic()
    segments, info = model.transcribe(
        audio_path,
        language=STT_LANGUAGE,
        beam_size=5,
        vad_filter=True,
    )

    # faster-whisper devuelve generator; consumir para obtener texto completo.
    parts = []
    avg_logprobs = []
    for seg in segments:
        parts.append(seg.text)
        # avg_logprob ∈ (-inf, 0]; convertir a confidence ∈ [0,1] vía exp.
        try:
            avg_logprobs.append(getattr(seg, "avg_logprob", 0.0))
        except Exception:
            pass

    transcript = "".join(parts).strip()
    duration_ms = int((time.monotonic() - t0) * 1000)

    # Confidence: media de exp(avg_logprob) acotada a [0,1].
    if avg_logprobs:
        import math
        confs = [max(0.0, min(1.0, math.exp(lp))) for lp in avg_logprobs]
        confidence = float(sum(confs) / len(confs))
    else:
        confidence = 0.0

    language = getattr(info, "language", STT_LANGUAGE) or STT_LANGUAGE

    return {
        "transcript": transcript,
        "confidence": confidence,
        "language": language,
        "duration_ms": duration_ms,
    }


# ── Conexión dedicada (NO pool) ──────────────────────────────────────────────
# FIX P0 (feedback_pool_connection_dedicated_waitfor): operaciones de BD del
# worker corren sobre conexión propia para no acaparar pool. Persistente,
# autocommit, admin context fijado post-connect.

_dedicated_conn: Optional[pyodbc.Connection] = None


def _get_conn() -> pyodbc.Connection:
    """Devuelve la conexión dedicada del STT worker (crea si no existe o murió)."""
    global _dedicated_conn
    if _dedicated_conn is None:
        _dedicated_conn = pyodbc.connect(
            settings.get_connection_string(),
            autocommit=True,
        )
        try:
            _dedicated_conn.cursor().execute("SET QUOTED_IDENTIFIER ON").close()
        except Exception:
            pass
        # V703: admin bypass — sin middleware en conexión dedicada.
        set_admin_session_context(_dedicated_conn)
        logger.info("STT worker: conexión DEDICADA creada (fuera del pool).")
    return _dedicated_conn


def _reset_conn() -> None:
    global _dedicated_conn
    try:
        if _dedicated_conn is not None:
            _dedicated_conn.close()
    except Exception:
        pass
    _dedicated_conn = None


# ── BD ops ───────────────────────────────────────────────────────────────────


def _dequeue_batch(batch_size: int) -> list[dict[str, Any]]:
    """SELECT TOP @batch ... con UPDLOCK/READPAST marcando PROCESSING atómico.

    speech.heard_audio es una tabla temporal system-versioned: SQL Server NO permite
    UPDATE ... OUTPUT sobre CTE en tablas temporales (error 207 en columnas del SET).
    Alternativa correcta: tabla-variable @ids para capturar TOP(?) con locks, luego
    UPDATE directo por audio_id con OUTPUT — funciona en temporal tables.
    """
    sql_ids = """
        SET XACT_ABORT ON;
        SET NOCOUNT ON;
        SELECT TOP (?) audio_id
        FROM speech.heard_audio WITH (UPDLOCK, READPAST, ROWLOCK)
        WHERE processing_status = 'PENDING'
          AND (retry_count IS NULL OR retry_count < 5)
        ORDER BY recorded_at ASC;
    """
    sql_update = """
        SET XACT_ABORT ON;
        SET NOCOUNT ON;
        UPDATE speech.heard_audio
        SET processing_status = 'PROCESSING',
            processing_started_at = SYSUTCDATETIME()
        OUTPUT inserted.audio_id, inserted.audio_blob, inserted.file_path, inserted.retry_count
        WHERE audio_id IN ({placeholders});
    """
    conn = _get_conn()
    cur = conn.cursor()
    try:
        cur.execute(sql_ids, (batch_size,))
        id_rows = cur.fetchall()
        if not id_rows:
            return []
        ids = [r[0] for r in id_rows]
        placeholders = ",".join(["?"] * len(ids))
        cur.execute(sql_update.format(placeholders=placeholders), ids)
        cols = [c[0] for c in cur.description] if cur.description else []
        rows = [dict(zip(cols, r)) for r in cur.fetchall()]
        return rows
    finally:
        cur.close()


def _mark_done(audio_id: Any, transcript: str, confidence: float, language: str, duration_ms: int) -> None:
    sql = """
        SET XACT_ABORT ON;
        UPDATE speech.heard_audio
        SET processing_status = 'DONE',
            transcript = ?,
            confidence = ?,
            detected_language = ?,
            transcribe_duration_ms = ?,
            processing_completed_at = SYSUTCDATETIME(),
            error_msg = NULL
        WHERE audio_id = ?;
    """
    conn = _get_conn()
    cur = conn.cursor()
    try:
        cur.execute(sql, (transcript[:4000], confidence, language[:8], duration_ms, audio_id))
    finally:
        cur.close()


def _mark_failed(audio_id: Any, error_msg: str) -> None:
    sql = """
        SET XACT_ABORT ON;
        UPDATE speech.heard_audio
        SET processing_status = 'FAILED',
            retry_count = ISNULL(retry_count, 0) + 1,
            error_msg = ?,
            processing_completed_at = SYSUTCDATETIME()
        WHERE audio_id = ?;
    """
    conn = _get_conn()
    cur = conn.cursor()
    try:
        cur.execute(sql, (error_msg[:500], audio_id))
    finally:
        cur.close()


# ── Procesamiento por item ───────────────────────────────────────────────────


def _resolve_audio_path(row: dict[str, Any]) -> Tuple[str, bool]:
    """Devuelve (path, is_tempfile). Si row tiene blob, escribe a $TEMP/stt_{id}.wav.

    Si row tiene file_path, valida y usa directamente.
    """
    audio_id = row.get("audio_id")
    file_path = row.get("file_path")
    blob = row.get("audio_blob")

    if file_path:
        p = str(file_path)
        if not Path(p).is_file():
            raise FileNotFoundError(f"file_path no existe: {p}")
        return p, False

    if blob:
        # blob es bytes/bytearray/memoryview desde pyodbc varbinary.
        if isinstance(blob, memoryview):
            blob_bytes = blob.tobytes()
        elif isinstance(blob, (bytes, bytearray)):
            blob_bytes = bytes(blob)
        else:
            raise TypeError(f"audio_blob tipo inesperado: {type(blob).__name__}")
        tmp_dir = Path(tempfile.gettempdir())
        out = tmp_dir / f"stt_{audio_id}.wav"
        out.write_bytes(blob_bytes)
        return str(out), True

    raise ValueError(f"audio_id={audio_id} no tiene audio_blob ni file_path")


async def _process_single_item(row: dict[str, Any]) -> bool:
    audio_id = row.get("audio_id")
    tmp_path: Optional[str] = None
    is_temp = False

    try:
        tmp_path, is_temp = await asyncio.to_thread(_resolve_audio_path, row)
        result = await asyncio.wait_for(
            asyncio.to_thread(transcribe, tmp_path),
            timeout=_TRANSCRIBE_TIMEOUT_S,
        )
        await asyncio.to_thread(
            _mark_done,
            audio_id,
            result["transcript"],
            result["confidence"],
            result["language"],
            result["duration_ms"],
        )
        logger.info(
            "STT worker: audio_id=%s OK lang=%s conf=%.2f dur=%dms text=%r",
            audio_id, result["language"], result["confidence"], result["duration_ms"],
            (result["transcript"] or "")[:80],
        )
        return True

    except asyncio.CancelledError:
        raise

    except asyncio.TimeoutError:
        msg = f"Transcribe timeout (>{_TRANSCRIBE_TIMEOUT_S}s)"
        try:
            await asyncio.to_thread(_mark_failed, audio_id, msg)
        except Exception:
            logger.exception("STT worker: doble fallo marcando timeout audio_id=%s", audio_id)
        logger.warning("STT worker: audio_id=%s TIMEOUT", audio_id)
        return False

    except Exception as exc:
        msg = f"{type(exc).__name__}: {str(exc)[:300]}"
        try:
            await asyncio.to_thread(_mark_failed, audio_id, msg)
        except Exception:
            logger.exception("STT worker: doble fallo marcando error audio_id=%s", audio_id)
        logger.exception("STT worker: audio_id=%s FAILED: %s", audio_id, msg)
        return False

    finally:
        if is_temp and tmp_path:
            try:
                Path(tmp_path).unlink(missing_ok=True)
            except Exception:
                logger.debug("STT worker: no pude borrar temp %s", tmp_path, exc_info=True)


# ── Loop principal ───────────────────────────────────────────────────────────


async def stt_worker_loop() -> None:
    """Loop asyncio infinito que procesa speech.heard_audio (PENDING → DONE/FAILED).

    Sale limpiamente con CancelledError (shutdown FastAPI). El leadership lock
    ADR-040 lo gestiona el caller (main.py acquire_worker_leadership("stt_worker")).
    """
    if not STT_WORKER_ENABLED:
        logger.info(
            "STT worker DESACTIVADO (STT_WORKER_ENABLED=false). "
            "speech.heard_audio no se procesará."
        )
        return

    ok, reason = _check_model_available()
    if not ok:
        logger.warning(
            "STT worker arrancando con faster-whisper NO disponible (%s). "
            "Quedará idle hasta resolución; no se marcan rows como error.",
            reason,
        )
    else:
        logger.info(
            "STT worker iniciado — size=%s device=%s compute=%s lang=%s batch=%d interval=%ds",
            STT_MODEL_SIZE, STT_DEVICE, STT_COMPUTE_TYPE, STT_LANGUAGE,
            STT_BATCH_SIZE, STT_INTERVAL_S,
        )

    consecutive_errors: int = 0
    backoff: float = _MIN_BACKOFF_S
    cycle: int = 0

    # Loop de espera si modelo no disponible (idle hasta que se resuelva).
    while not ok:
        try:
            await asyncio.sleep(backoff)
            ok, reason = _check_model_available()
            if ok:
                logger.info("STT worker: faster-whisper detectado tras espera. Continuando.")
                backoff = _MIN_BACKOFF_S
                break
            backoff = min(backoff * 2.0, _MAX_BACKOFF_S)
            logger.debug("STT worker: aún sin modelo (%s). backoff=%.0fs", reason, backoff)
        except asyncio.CancelledError:
            logger.info("STT worker: shutdown limpio durante espera de modelo.")
            return

    try:
        while True:
            cycle += 1
            try:
                rows = await asyncio.wait_for(
                    asyncio.to_thread(_dequeue_batch, STT_BATCH_SIZE),
                    timeout=_DEQUEUE_TIMEOUT_S,
                )

                if not rows:
                    consecutive_errors = 0
                    backoff = _MIN_BACKOFF_S
                    await asyncio.sleep(STT_INTERVAL_S)
                    continue

                logger.info(
                    "STT worker [ciclo #%d]: %d items dequeued.",
                    cycle, len(rows),
                )

                done = failed = 0
                for row in rows:
                    if await _process_single_item(row):
                        done += 1
                    else:
                        failed += 1

                logger.info(
                    "STT worker [ciclo #%d]: done=%d failed=%d",
                    cycle, done, failed,
                )
                consecutive_errors = 0
                backoff = _MIN_BACKOFF_S

                if len(rows) >= STT_BATCH_SIZE:
                    # backlog — no dormir
                    continue
                await asyncio.sleep(STT_INTERVAL_S)

            except asyncio.CancelledError:
                raise

            except pyodbc.Error as exc:
                # Conexión muerta → reset y backoff.
                consecutive_errors += 1
                logger.warning(
                    "STT worker: pyodbc error ciclo #%d (%d consecutivos): %s. Reset conn.",
                    cycle, consecutive_errors, exc,
                )
                _reset_conn()
                await asyncio.sleep(backoff)
                backoff = min(backoff * 2.0, _MAX_BACKOFF_S)

            except Exception as exc:
                consecutive_errors += 1
                logger.exception(
                    "STT worker: error ciclo #%d (%d consecutivos): %s",
                    cycle, consecutive_errors, exc,
                )
                await asyncio.sleep(backoff)
                backoff = min(backoff * 2.0, _MAX_BACKOFF_S)

    except asyncio.CancelledError:
        logger.info("STT worker: shutdown limpio (CancelledError).")
        _reset_conn()
        raise
