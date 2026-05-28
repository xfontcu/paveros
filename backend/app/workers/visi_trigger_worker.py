"""
═══════════════════════════════════════════════════════════════════════
 VISI TRIGGER WORKER — Hotkey VBA → trigger file → pipeline VISI auto
 PaverOS V510 (2026-05-27)
═══════════════════════════════════════════════════════════════════════

 Problema que resuelve:
   Director quiere import VISI 100% automático sin tener que abrir frontend.
   Solución: macro VBA Hotkey (Ctrl+Shift+P) escribe trigger JSON en
   F:/PaverOS/storage/visi/trigger/*.json con metadatos del .wkf activo.
   Worker polling detecta + dispara pipeline via función interna (sin HTTP,
   sin auth — service account context).

 Solución estructural (cero parches):
   1. Macro VBA (instalado 1 vez en VISI User_Profiles/Macros): hotkey escribe
      JSON con `wkf_path` del archivo VISI activo + metadatos opcionales.
   2. Worker asyncio polling F:/PaverOS/storage/visi/trigger/*.json (1 segundo).
   3. Al detectar: lee JSON → resuelve company_id+started_by (defaults Pàver
      Director si no provided) → EXEC sp_visi_import_create_job → llama
      `_run_extract_and_adapt(job_id, wkf_path, die_override, company_id, strict)`.
   4. Mueve trigger procesado a `processed/` (success) o `failed/` (error).
   5. Frontend `/ingenieria/import-visi` polls jobs → muestra preview → Director
      confirma con 1 click → 39 piezas con smart-code MDCT 4.3.35 en BD.

 Por qué NO HTTP+auth:
   - VBA no genera JWT trivialmente.
   - API key endpoint legacy es single-component, no batch.
   - File-trigger evita refactor backend + audit log marca source="vba-hotkey".

 Configuración env (con defaults):
   VISI_TRIGGER_WORKER_ENABLED=true
   VISI_TRIGGER_DIR=F:/PaverOS/storage/visi/trigger
   VISI_TRIGGER_INTERVAL_S=1
   VISI_TRIGGER_DEFAULT_STAFF_ID=006835F4-C0B3-4E04-A417-35DF295F1F5C  (Director Pàver)
   VISI_TRIGGER_DEFAULT_COMPANY_ID=1960BF0D-541E-F111-BD92-3CE9F7C1ABEB  (Pàver)
═══════════════════════════════════════════════════════════════════════
"""

from __future__ import annotations

import asyncio
import json
import logging
import os
import shutil
import threading
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Optional

from app.database import db

# 2026-05-27 fix colisión COM VISI: lock global cross-thread garantiza UN solo
# extract COM activo a la vez (VISI COM no es thread-safe). Defensa capa 1.
_visi_extract_lock: threading.Lock = threading.Lock()

logger = logging.getLogger("app.workers.visi_trigger_worker")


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


VISI_TRIGGER_WORKER_ENABLED: bool = _env_bool("VISI_TRIGGER_WORKER_ENABLED", True)
VISI_TRIGGER_DIR: Path = Path(os.environ.get("VISI_TRIGGER_DIR", r"F:/PaverOS/storage/visi/trigger"))
VISI_TRIGGER_INTERVAL_S: int = _env_int("VISI_TRIGGER_INTERVAL_S", 1)
VISI_TRIGGER_DEFAULT_STAFF_ID: str = os.environ.get(
    "VISI_TRIGGER_DEFAULT_STAFF_ID", "006835F4-C0B3-4E04-A417-35DF295F1F5C"
)
VISI_TRIGGER_DEFAULT_COMPANY_ID: str = os.environ.get(
    "VISI_TRIGGER_DEFAULT_COMPANY_ID", "1960BF0D-541E-F111-BD92-3CE9F7C1ABEB"
)

_MIN_BACKOFF_S: float = 30.0
_MAX_BACKOFF_S: float = 300.0


def _sha256_file(filepath: str) -> str:
    import hashlib
    h = hashlib.sha256()
    with open(filepath, "rb") as f:
        while True:
            chunk = f.read(65536)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def _scan_triggers() -> list[Path]:
    """Devuelve lista de trigger .json en VISI_TRIGGER_DIR (raíz, no subdirs)."""
    if not VISI_TRIGGER_DIR.is_dir():
        return []
    return sorted(p for p in VISI_TRIGGER_DIR.glob("*.json") if p.is_file())


def _create_job(wkf_path: str, started_by: str, company_id: str) -> Optional[str]:
    """EXEC engineering.sp_visi_import_create_job y devuelve job_id."""
    wkf_filename = os.path.basename(wkf_path)
    try:
        wkf_sha256 = _sha256_file(wkf_path)
    except Exception as e:
        logger.error("trigger worker: hash sha256 falla %s: %s", wkf_path, e)
        return None

    try:
        rows = db.execute_query(
            """
            DECLARE @job_id UNIQUEIDENTIFIER;
            EXEC engineering.sp_visi_import_create_job
                @wkf_path=?, @wkf_filename=?, @wkf_sha256=?,
                @started_by=?, @company_id=?, @job_id=@job_id OUTPUT;
            SELECT @job_id AS job_id;
            """,
            [wkf_path, wkf_filename, wkf_sha256, started_by, company_id]
        )
        return str(rows[0]["job_id"]) if rows else None
    except Exception as e:
        logger.exception("trigger worker: sp_visi_import_create_job falla: %s", e)
        return None


def _process_trigger(trigger_path: Path) -> tuple[bool, str]:
    """Procesa un trigger .json. Retorna (success, message)."""
    try:
        with trigger_path.open("r", encoding="utf-8") as f:
            payload = json.load(f)
    except json.JSONDecodeError as e:
        return False, f"JSON inválido: {e}"
    except Exception as e:
        return False, f"Lectura falla: {e}"

    wkf_path = payload.get("wkf_path", "").strip()
    if not wkf_path:
        return False, "wkf_path requerido"
    if not os.path.isfile(wkf_path):
        return False, f"Archivo no existe: {wkf_path}"
    if not wkf_path.lower().endswith(".wkf"):
        return False, "Solo archivos .wkf admitidos"

    started_by = payload.get("started_by") or VISI_TRIGGER_DEFAULT_STAFF_ID
    company_id = payload.get("company_id") or VISI_TRIGGER_DEFAULT_COMPANY_ID
    die_override = payload.get("die_number_override")
    if isinstance(die_override, str):
        die_override = die_override.strip() or None
    strict_posicion = bool(payload.get("strict_posicion", True))

    # Defensa capa 2: check BD jobs activos extracting. Skip si ya hay uno (no
    # crea segundo job ni dispara segundo COM call). Race con capa 1 (lock).
    try:
        active = db.execute_query(
            "SELECT COUNT(*) AS n FROM engineering.visi_import_jobs WHERE status='extracting'"
        )
        n_active = int(active[0]["n"]) if active else 0
        if n_active > 0:
            return False, f"SKIP: ya hay {n_active} job(s) VISI extracting; reintentar después"
    except Exception as e:
        logger.warning("trigger worker: check BD jobs activos falla: %s", e)

    job_id = _create_job(wkf_path, started_by, company_id)
    if not job_id:
        return False, "create_job falló"

    # Importar función pipeline aquí (lazy) — evita circular imports + lazy load VISI COM
    try:
        from app.api.routes.visi_import_v479 import _run_extract_and_adapt
    except Exception as e:
        return False, f"Pipeline import falla: {e}"

    logger.info(
        "trigger worker: job %s iniciado para %s (started_by=%s strict=%s)",
        job_id, wkf_path, started_by, strict_posicion,
    )

    # Defensa capa 1: lock global serializa COM. VISI COM no es thread-safe;
    # extract M-2395 puede tardar 10+ min (3455 bodies).
    if not _visi_extract_lock.acquire(blocking=False):
        return False, "SKIP: lock VISI ocupado (extract ya activo)"
    try:
        _run_extract_and_adapt(job_id, wkf_path, die_override, company_id, strict_posicion)
    except Exception as e:
        logger.exception("trigger worker: pipeline falla job %s: %s", job_id, e)
        return False, f"Pipeline error job {job_id}: {e}"
    finally:
        _visi_extract_lock.release()

    return True, f"OK job_id={job_id}"


def _move_trigger(trigger_path: Path, success: bool, message: str) -> None:
    """Mueve trigger a processed/ o failed/ con log de resultado."""
    target_dir = VISI_TRIGGER_DIR / ("processed" if success else "failed")
    target_dir.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S")
    target = target_dir / f"{stamp}__{trigger_path.name}"
    try:
        shutil.move(str(trigger_path), str(target))
        # Escribir result.txt al lado del trigger movido
        try:
            (target.with_suffix(target.suffix + ".result.txt")).write_text(
                f"{datetime.now(timezone.utc).isoformat()}\n{'SUCCESS' if success else 'FAILED'}: {message}\n",
                encoding="utf-8",
            )
        except Exception:
            pass
    except Exception as e:
        logger.error("trigger worker: no se pudo mover %s a %s: %s", trigger_path, target, e)


async def visi_trigger_worker_loop() -> None:
    """Loop asyncio infinito que procesa triggers JSON de VISI VBA hotkey.

    Sale limpiamente con CancelledError (shutdown FastAPI).
    """
    if not VISI_TRIGGER_WORKER_ENABLED:
        logger.info("VISI trigger worker DESACTIVADO (VISI_TRIGGER_WORKER_ENABLED=false).")
        return

    VISI_TRIGGER_DIR.mkdir(parents=True, exist_ok=True)
    (VISI_TRIGGER_DIR / "processed").mkdir(parents=True, exist_ok=True)
    (VISI_TRIGGER_DIR / "failed").mkdir(parents=True, exist_ok=True)

    logger.info(
        "VISI trigger worker iniciado — dir=%s interval=%ds default_staff=%s",
        VISI_TRIGGER_DIR, VISI_TRIGGER_INTERVAL_S, VISI_TRIGGER_DEFAULT_STAFF_ID,
    )

    consecutive_errors: int = 0
    backoff: float = _MIN_BACKOFF_S
    cycle: int = 0

    try:
        while True:
            cycle += 1
            try:
                triggers = await asyncio.wait_for(
                    asyncio.to_thread(_scan_triggers),
                    timeout=35.0,  # FIX 2026-05-28: era 10.0, < pool_checkout 30s causaba desincronización contador
                )

                if not triggers:
                    consecutive_errors = 0
                    backoff = _MIN_BACKOFF_S
                    await asyncio.sleep(VISI_TRIGGER_INTERVAL_S)
                    continue

                logger.info("VISI trigger worker [ciclo #%d]: %d trigger(s) detectado(s).", cycle, len(triggers))

                for trigger in triggers:
                    t0 = time.monotonic()
                    # Timeout 1800s (30 min) — extracts grandes (3455+ bodies)
                    # tardan >500s; timeout 300s anterior abortaba mid-flight.
                    success, message = await asyncio.wait_for(
                        asyncio.to_thread(_process_trigger, trigger),
                        timeout=1800.0,
                    )
                    elapsed = time.monotonic() - t0
                    logger.info(
                        "VISI trigger worker: %s -> %s (%.2fs) — %s",
                        trigger.name, "OK" if success else "FAILED", elapsed, message,
                    )
                    await asyncio.to_thread(_move_trigger, trigger, success, message)

                consecutive_errors = 0
                backoff = _MIN_BACKOFF_S
                await asyncio.sleep(VISI_TRIGGER_INTERVAL_S)

            except asyncio.CancelledError:
                raise
            except Exception as exc:
                consecutive_errors += 1
                logger.exception(
                    "VISI trigger worker: error ciclo #%d (%d consecutivos): %s",
                    cycle, consecutive_errors, exc,
                )
                await asyncio.sleep(backoff)
                backoff = min(backoff * 2.0, _MAX_BACKOFF_S)

    except asyncio.CancelledError:
        logger.info("VISI trigger worker: shutdown limpio (CancelledError).")
        raise
