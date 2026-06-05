"""
═══════════════════════════════════════════════════════════════════════
 SPEECH WORKER (Piper TTS) — Procesamiento asíncrono ai.spoken_responses
 PaverOS V501 fase F3 (2026-05-27)
═══════════════════════════════════════════════════════════════════════

 Problema que resuelve:
   V501 creó tabla ai.spoken_responses + sp_speak + sp_speech_dequeue +
   sp_speech_mark_ready, pero sin worker que llame Piper TTS las utterances
   quedan eternamente status='pending'. Director "quiero que la BD hable".

 Solución estructural (cero parches):
   Worker asyncio polling que cada SPEECH_INTERVAL_S segundos:
     1. EXEC ai.sp_speech_dequeue @batch_size — devuelve TOP N pending
        y las marca 'synthesizing' atómicamente.
     2. Por cada row: invoca piper.exe binario subprocess vía
        asyncio.to_thread, genera WAV en storage/audio/spoken/{uuid}.wav.
     3. EXEC ai.sp_speech_mark_ready con audio_path + duration_ms.
     4. Si Piper no instalado / falla: error_msg propagado, status='error'.

 Sin Piper instalado:
   Worker arranca y detecta ausencia en startup. Marca cada item como
   error con mensaje claro "Piper TTS no disponible. Configure
   SPEECH_PIPER_BIN env var apuntando a piper.exe". NO se reintenta.

 Configuración env (con defaults):
   SPEECH_WORKER_ENABLED=true        (false para deshabilitar)
   SPEECH_BATCH_SIZE=5               (rows por ciclo)
   SPEECH_INTERVAL_S=2               (segundos entre ciclos si cola vacía)
   SPEECH_PIPER_BIN=F:/PaverOS/GrupoPaver/ai/piper/piper/piper.exe
   SPEECH_PIPER_MODEL=F:/PaverOS/GrupoPaver/ai/piper/voices/es_ES-davefx-medium.onnx
   SPEECH_OUTPUT_DIR=F:/PaverOS/GrupoPaver/storage/audio/spoken
═══════════════════════════════════════════════════════════════════════
"""

from __future__ import annotations

import asyncio
import logging
import os
import shutil
import subprocess
import time
import wave
from pathlib import Path
from typing import Any, Optional

from app.database import db

logger = logging.getLogger("app.workers.speech_worker")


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


SPEECH_WORKER_ENABLED: bool = _env_bool("SPEECH_WORKER_ENABLED", True)
SPEECH_BATCH_SIZE: int      = _env_int("SPEECH_BATCH_SIZE", 5)
SPEECH_INTERVAL_S: int      = _env_int("SPEECH_INTERVAL_S", 2)
SPEECH_PIPER_BIN: str       = os.environ.get(
    "SPEECH_PIPER_BIN",
    r"F:/PaverOS/GrupoPaver/ai/piper/piper/piper.exe",
)
SPEECH_PIPER_MODEL: str     = os.environ.get(
    "SPEECH_PIPER_MODEL",
    r"F:/PaverOS/GrupoPaver/ai/piper/voices/es_ES-davefx-medium.onnx",
)
SPEECH_OUTPUT_DIR: Path     = Path(os.environ.get(
    "SPEECH_OUTPUT_DIR",
    r"F:/PaverOS/GrupoPaver/storage/audio/spoken",
))

_PIPER_TIMEOUT_S: float = 30.0
_MIN_BACKOFF_S: float = 30.0
_MAX_BACKOFF_S: float = 300.0


def _piper_available() -> tuple[bool, str]:
    """Comprueba que piper binario + modelo onnx existen.

    Retorna (ok, reason_si_no_ok).
    """
    bin_path = shutil.which(SPEECH_PIPER_BIN) or SPEECH_PIPER_BIN
    if not (Path(bin_path).is_file() or shutil.which(SPEECH_PIPER_BIN)):
        return False, f"Piper binary no encontrado: {SPEECH_PIPER_BIN}"
    if not Path(SPEECH_PIPER_MODEL).is_file():
        return False, f"Modelo Piper no encontrado: {SPEECH_PIPER_MODEL}"
    return True, ""


def _synthesize(text: str, output_path: Path) -> int:
    """Invoca piper.exe vía subprocess. Retorna duration_ms del WAV generado.

    Raises:
        FileNotFoundError: si piper no en PATH (capturado arriba).
        subprocess.TimeoutExpired: si supera _PIPER_TIMEOUT_S.
        subprocess.CalledProcessError: si exit_code != 0.
        RuntimeError: si WAV generado no se puede leer.
    """
    output_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        SPEECH_PIPER_BIN,
        "--model", SPEECH_PIPER_MODEL,
        "--output_file", str(output_path),
    ]
    proc = subprocess.run(
        cmd,
        input=text.encode("utf-8"),
        capture_output=True,
        timeout=_PIPER_TIMEOUT_S,
        check=True,
    )
    logger.debug("Speech worker: piper stderr=%s", proc.stderr.decode("utf-8", errors="replace")[:200])

    with wave.open(str(output_path), "rb") as wf:
        frames = wf.getnframes()
        rate = wf.getframerate()
        duration_ms = int(frames / rate * 1000) if rate else 0
    return duration_ms


def _dequeue_batch(batch_size: int) -> list[dict[str, Any]]:
    rows = db.execute_query(
        "EXEC ai.sp_speech_dequeue @batch_size=?",
        [batch_size],
    )
    return [dict(r) for r in rows]


def _mark_ready(utterance_id: str, audio_path: str, duration_ms: int) -> None:
    db.execute_non_query(
        "EXEC ai.sp_speech_mark_ready @id=?, @audio_path=?, @duration_ms=?",
        [utterance_id, audio_path, duration_ms],
    )


def _mark_error(utterance_id: str, error_msg: str) -> None:
    db.execute_non_query(
        "EXEC ai.sp_speech_mark_ready @id=?, @audio_path=?, @duration_ms=?, @error_msg=?",
        [utterance_id, "", 0, error_msg[:500]],
    )


async def _process_single_item(row: dict[str, Any]) -> bool:
    utterance_id: str = str(row.get("id"))
    text: str = row.get("response_text") or ""
    if not text.strip():
        await asyncio.to_thread(_mark_error, utterance_id, "response_text vacío")
        return False

    audio_format = (row.get("audio_format") or "wav").lower()
    out_path = SPEECH_OUTPUT_DIR / f"{utterance_id}.{audio_format}"

    try:
        t0 = time.monotonic()
        duration_ms = await asyncio.wait_for(
            asyncio.to_thread(_synthesize, text, out_path),
            timeout=_PIPER_TIMEOUT_S + 5.0,
        )
        t1 = time.monotonic()
        await asyncio.to_thread(_mark_ready, utterance_id, str(out_path), duration_ms)
        logger.info(
            "Speech worker: id=%s OK duration=%dms wall=%.2fs",
            utterance_id, duration_ms, t1 - t0,
        )
        return True

    except asyncio.CancelledError:
        raise

    except asyncio.TimeoutError:
        msg = f"Piper timeout (>{_PIPER_TIMEOUT_S}s)"
        await asyncio.to_thread(_mark_error, utterance_id, msg)
        logger.warning("Speech worker: id=%s TIMEOUT", utterance_id)
        return False

    except subprocess.CalledProcessError as exc:
        stderr = (exc.stderr or b"").decode("utf-8", errors="replace")[:300]
        msg = f"Piper exit {exc.returncode}: {stderr}"
        await asyncio.to_thread(_mark_error, utterance_id, msg)
        logger.warning("Speech worker: id=%s FAILED: %s", utterance_id, msg)
        return False

    except Exception as exc:
        msg = f"{type(exc).__name__}: {str(exc)[:300]}"
        try:
            await asyncio.to_thread(_mark_error, utterance_id, msg)
        except Exception:
            logger.exception("Speech worker: doble fallo marcando error id=%s", utterance_id)
        logger.exception("Speech worker: id=%s error inesperado: %s", utterance_id, msg)
        return False


async def speech_worker_loop() -> None:
    """Loop asyncio infinito que procesa ai.spoken_responses (pending → ready/error).

    Sale limpiamente con CancelledError (shutdown FastAPI).
    """
    if not SPEECH_WORKER_ENABLED:
        logger.info(
            "Speech worker DESACTIVADO (SPEECH_WORKER_ENABLED=false). "
            "ai.spoken_responses no se procesará."
        )
        return

    SPEECH_OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    ok, reason = _piper_available()
    if not ok:
        logger.warning(
            "Speech worker arrancando con Piper NO disponible (%s). "
            "Marcará cada utterance pending como error hasta que se configure.",
            reason,
        )
    else:
        logger.info(
            "Speech worker iniciado — piper=%s model=%s out=%s batch=%d interval=%ds",
            SPEECH_PIPER_BIN, SPEECH_PIPER_MODEL, SPEECH_OUTPUT_DIR,
            SPEECH_BATCH_SIZE, SPEECH_INTERVAL_S,
        )

    consecutive_errors: int = 0
    backoff: float = _MIN_BACKOFF_S
    cycle: int = 0

    try:
        while True:
            cycle += 1
            try:
                rows = await asyncio.wait_for(
                    asyncio.to_thread(_dequeue_batch, SPEECH_BATCH_SIZE),
                    timeout=35.0,  # FIX 2026-05-28: > pool_checkout 30s + buffer 5s (evita cancelar pool y desincronizar contador)
                )

                if not rows:
                    consecutive_errors = 0
                    backoff = _MIN_BACKOFF_S
                    await asyncio.sleep(SPEECH_INTERVAL_S)
                    continue

                logger.info(
                    "Speech worker [ciclo #%d]: %d items dequeued.",
                    cycle, len(rows),
                )

                if not ok:
                    for row in rows:
                        await asyncio.to_thread(
                            _mark_error, str(row.get("id")),
                            f"Piper TTS no disponible: {reason}. "
                            f"Configure SPEECH_PIPER_BIN y SPEECH_PIPER_MODEL en .env."
                        )
                    consecutive_errors = 0
                    await asyncio.sleep(SPEECH_INTERVAL_S)
                    continue

                done = failed = 0
                for row in rows:
                    if await _process_single_item(row):
                        done += 1
                    else:
                        failed += 1

                logger.info(
                    "Speech worker [ciclo #%d]: done=%d failed=%d",
                    cycle, done, failed,
                )
                consecutive_errors = 0
                backoff = _MIN_BACKOFF_S

                if len(rows) >= SPEECH_BATCH_SIZE:
                    # cola con backlog — no dormir
                    continue
                await asyncio.sleep(SPEECH_INTERVAL_S)

            except asyncio.CancelledError:
                raise
            except Exception as exc:
                consecutive_errors += 1
                logger.exception(
                    "Speech worker: error ciclo #%d (%d consecutivos): %s",
                    cycle, consecutive_errors, exc,
                )
                await asyncio.sleep(backoff)
                backoff = min(backoff * 2.0, _MAX_BACKOFF_S)

    except asyncio.CancelledError:
        logger.info("Speech worker: shutdown limpio (CancelledError).")
        raise
