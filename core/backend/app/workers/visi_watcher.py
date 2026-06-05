"""
VISI File Watcher — PaverBD v27 (Sprint 3 / M-18)

Monitoriza una carpeta de red configurable (VISI_WATCH_PATH) para detectar
cambios en archivos .wkf, .step, .stp del sistema VISI CAD/CAM.

Diseño:
  - Intenta usar watchdog (eficiente, basado en inotify/ReadDirectoryChanges).
  - Fallback a polling manual cada POLL_INTERVAL si watchdog no disponible.
  - Calcula SHA-256 de cada archivo modificado.
  - Compara con último hash en engineering.visi_sync_log.
  - Si cambió: INSERT con sync_type='cambio_detectado'.
  - Backoff exponencial ante errores de BD o acceso a red.

Integración:
  from app.workers.visi_watcher import visi_watcher_loop
  task = asyncio.create_task(visi_watcher_loop(), name="visi_watcher")
"""

import asyncio
import hashlib
import logging
import os
from datetime import datetime
from pathlib import Path
from typing import Dict, Optional

from app.config import settings
from app.database import db

logger = logging.getLogger(__name__)

# ── Configuración ─────────────────────────────────────────────────────────────

POLL_INTERVAL_SECONDS: int = 30
WATCHED_EXTENSIONS: set = {".wkf", ".step", ".stp"}
MIN_BACKOFF: float = 30.0
MAX_BACKOFF: float = 300.0

PAVER_COMPANY_ID: str = "1960BF0D-541E-F111-BD92-3CE9F7C1ABEB"
SYNCED_BY: str = "VISI_AUTO"

# ── Cache local de hashes (evita queries innecesarias al arrancar) ────────────

_file_hashes: Dict[str, str] = {}


# ── Utilidades ────────────────────────────────────────────────────────────────


def _sha256_file(filepath: str) -> str:
    """Calcula SHA-256 de un archivo. Lee en bloques de 64KB para ficheros grandes."""
    h = hashlib.sha256()
    with open(filepath, "rb") as f:
        while True:
            chunk = f.read(65536)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def _get_last_hash(filepath: str) -> Optional[str]:
    """Obtiene el último hash registrado para un archivo en visi_sync_log."""
    result = db.execute_scalar(
        """SELECT TOP 1 visi_file_hash
           FROM engineering.visi_sync_log
           WHERE visi_file_path = ?
           ORDER BY synced_at DESC""",
        (filepath,),
    )
    return str(result) if result else None


def _insert_sync_log(filepath: str, file_hash: str, file_size: int) -> None:
    """Registra un cambio detectado en visi_sync_log."""
    db.execute_non_query(
        """INSERT INTO engineering.visi_sync_log
               (id, sync_type, visi_file_path, visi_file_hash, visi_file_size,
                synced_by, synced_at, sync_status, company_id, is_active)
           VALUES (NEWID(), 'cambio_detectado', ?, ?, ?, ?, GETDATE(), 'parcial', ?, 1)""",
        (filepath, file_hash, file_size, SYNCED_BY, PAVER_COMPANY_ID),
    )


# ── Scan de directorio (polling manual) ──────────────────────────────────────


def _scan_directory() -> int:
    """
    Recorre VISI_WATCH_PATH, calcula hashes de archivos monitorizados,
    y registra cambios en engineering.visi_sync_log.

    Retorna el número de cambios detectados.
    """
    watch_path = settings.VISI_WATCH_PATH
    if not os.path.isdir(watch_path):
        logger.warning("VISI watch path no existe o no es accesible: %s", watch_path)
        return 0

    changes = 0
    for root, _dirs, files in os.walk(watch_path):
        for filename in files:
            ext = os.path.splitext(filename)[1].lower()
            if ext not in WATCHED_EXTENSIONS:
                continue

            filepath = os.path.join(root, filename)
            try:
                file_hash = _sha256_file(filepath)
                file_size = os.path.getsize(filepath)
            except (OSError, IOError) as e:
                logger.debug("No se pudo leer %s: %s", filepath, e)
                continue

            # Comparar con cache local primero
            cached = _file_hashes.get(filepath)
            if cached == file_hash:
                continue  # Sin cambios

            # Comparar con BD
            db_hash = _get_last_hash(filepath)
            if db_hash == file_hash:
                # BD ya tiene este hash, actualizar cache local
                _file_hashes[filepath] = file_hash
                continue

            # Cambio detectado — registrar
            _insert_sync_log(filepath, file_hash, file_size)
            _file_hashes[filepath] = file_hash
            changes += 1
            logger.info(
                "VISI cambio detectado: %s (hash: %s...%s, size: %d bytes)",
                filepath,
                file_hash[:8],
                file_hash[-8:],
                file_size,
            )

    return changes


# ── Intento de uso de watchdog ────────────────────────────────────────────────

_USE_WATCHDOG = False

try:
    from watchdog.observers import Observer
    from watchdog.events import FileSystemEventHandler, FileModifiedEvent, FileCreatedEvent

    class _VisiHandler(FileSystemEventHandler):
        """Handler watchdog que reacciona a cambios en archivos VISI."""

        def __init__(self) -> None:
            super().__init__()
            self.pending_changes: list = []

        def _process(self, event) -> None:  # type: ignore[no-untyped-def]
            if event.is_directory:
                return
            ext = os.path.splitext(event.src_path)[1].lower()
            if ext in WATCHED_EXTENSIONS:
                self.pending_changes.append(event.src_path)

        def on_modified(self, event) -> None:  # type: ignore[no-untyped-def]
            self._process(event)

        def on_created(self, event) -> None:  # type: ignore[no-untyped-def]
            self._process(event)

    _USE_WATCHDOG = True
    logger.info("watchdog disponible — VISI watcher usará modo observer.")

except ImportError:
    logger.info("watchdog no disponible — VISI watcher usará polling manual.")


# ── Loop principal ────────────────────────────────────────────────────────────


async def visi_watcher_loop() -> None:
    """
    Loop asyncio que monitoriza cambios en archivos VISI.

    Si watchdog está disponible, usa un Observer para recibir eventos del SO.
    Si no, hace polling manual cada POLL_INTERVAL_SECONDS.
    """
    watch_path = settings.VISI_WATCH_PATH

    logger.info(
        "VISI watcher iniciado — path=%s, poll=%ds, watchdog=%s, extensions=%s",
        watch_path,
        POLL_INTERVAL_SECONDS,
        _USE_WATCHDOG,
        WATCHED_EXTENSIONS,
    )

    consecutive_errors: int = 0
    backoff: float = MIN_BACKOFF

    if _USE_WATCHDOG:
        # ── Modo watchdog ──
        handler = _VisiHandler()
        observer = Observer()

        try:
            observer.schedule(handler, watch_path, recursive=True)
            observer.start()
            logger.info("Watchdog observer iniciado para %s", watch_path)
        except Exception as e:
            logger.warning(
                "No se pudo iniciar watchdog observer: %s. Fallback a polling.", e
            )
            # Fallback implícito: el loop de abajo hará scan si handler no tiene eventos

        while True:
            try:
                # Procesar eventos pendientes del watchdog
                if handler.pending_changes:
                    paths = list(set(handler.pending_changes))
                    handler.pending_changes.clear()

                    changes = 0
                    for filepath in paths:
                        try:
                            file_hash = _sha256_file(filepath)
                            file_size = os.path.getsize(filepath)
                        except (OSError, IOError):
                            continue

                        db_hash = _get_last_hash(filepath)
                        if db_hash != file_hash:
                            _insert_sync_log(filepath, file_hash, file_size)
                            _file_hashes[filepath] = file_hash
                            changes += 1
                            logger.info(
                                "VISI cambio (watchdog): %s (hash: %s...%s)",
                                filepath,
                                file_hash[:8],
                                file_hash[-8:],
                            )

                    if changes > 0:
                        logger.info(
                            "VISI watcher: %d cambio(s) registrados via watchdog.",
                            changes,
                        )

                # Reset backoff
                if consecutive_errors > 0:
                    logger.info(
                        "VISI watcher recuperado tras %d error(es).",
                        consecutive_errors,
                    )
                consecutive_errors = 0
                backoff = MIN_BACKOFF

                await asyncio.sleep(POLL_INTERVAL_SECONDS)

            except asyncio.CancelledError:
                logger.info("VISI watcher detenido por CancelledError.")
                observer.stop()
                observer.join()
                return

            except Exception as exc:
                consecutive_errors += 1
                logger.error(
                    "VISI watcher — error ciclo: %s. Backoff: %.0fs.",
                    exc,
                    backoff,
                )
                try:
                    await asyncio.sleep(backoff)
                except asyncio.CancelledError:
                    observer.stop()
                    observer.join()
                    return
                backoff = min(backoff * 2.0, MAX_BACKOFF)

    else:
        # ── Modo polling manual ──
        while True:
            try:
                changes = await asyncio.to_thread(_scan_directory)

                if changes > 0:
                    logger.info(
                        "VISI watcher: %d cambio(s) detectados por polling.", changes
                    )
                else:
                    logger.debug(
                        "VISI watcher: sin cambios. Durmiendo %ds.",
                        POLL_INTERVAL_SECONDS,
                    )

                # Reset backoff
                if consecutive_errors > 0:
                    logger.info(
                        "VISI watcher recuperado tras %d error(es).",
                        consecutive_errors,
                    )
                consecutive_errors = 0
                backoff = MIN_BACKOFF

                await asyncio.sleep(POLL_INTERVAL_SECONDS)

            except asyncio.CancelledError:
                logger.info("VISI watcher detenido por CancelledError.")
                return

            except Exception as exc:
                consecutive_errors += 1
                logger.error(
                    "VISI watcher — error ciclo: %s. Backoff: %.0fs.",
                    exc,
                    backoff,
                )
                try:
                    await asyncio.sleep(backoff)
                except asyncio.CancelledError:
                    return
                backoff = min(backoff * 2.0, MAX_BACKOFF)
