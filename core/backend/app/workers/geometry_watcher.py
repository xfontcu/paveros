"""
Geometry File Watcher — PaverBD (M-081)

Monitoriza la carpeta de strip_designs y otros directorios VISI para detectar
archivos .step, .stp, .wkf nuevos. Cuando aparece un archivo:

  1. Calcula SHA-256
  2. Comprueba si ya fue analizado (por hash en engineering.geometry_analysis)
  3. Si nuevo → llama a GeometryAnalysisService.analyze_file()
  4. Guarda resultados en BD
  5. Intenta resolver die_id por patrón en filename (e.g., M-2503)

Integración en main.py:
    from app.workers.geometry_watcher import geometry_watcher_loop
    task = asyncio.create_task(geometry_watcher_loop(), name="geometry_watcher")
"""

import asyncio
import logging
import os
from pathlib import Path
from typing import Set

from app.config import settings
from app.database import db

logger = logging.getLogger(__name__)

# Configuración
POLL_INTERVAL_SECONDS: int = 60  # Cada 60s (menos agresivo que VISI watcher)
WATCHED_EXTENSIONS: set = {".step", ".stp", ".wkf"}

# Cache de hashes ya procesados para evitar re-scans innecesarios
_processed_hashes: Set[str] = set()


def _scan_and_analyze() -> int:
    """Escanea directorios configurados y analiza archivos nuevos.

    Retorna número de archivos analizados en este ciclo.
    """
    # Importar aquí para evitar circular imports al arrancar
    from app.services.geometry_service import geometry_service

    watch_paths = [
        settings.VISI_STRIP_DESIGNS_PATH,
        os.path.join(settings.VISI_STORAGE_ROOT, "projects"),
    ]

    analyzed = 0

    for watch_path in watch_paths:
        if not os.path.isdir(watch_path):
            continue

        for root, _dirs, files in os.walk(watch_path):
            for filename in files:
                ext = os.path.splitext(filename)[1].lower()
                if ext not in WATCHED_EXTENSIONS:
                    continue

                filepath = os.path.join(root, filename)

                try:
                    # Hash rápido
                    from app.services.geometry_service import _sha256_file
                    file_hash = _sha256_file(filepath)
                except (OSError, IOError) as e:
                    logger.debug("No se pudo leer %s: %s", filepath, e)
                    continue

                # Skip si ya procesado en este ciclo de vida del worker
                if file_hash in _processed_hashes:
                    continue

                # Skip si ya analizado en BD
                if geometry_service.is_already_analyzed(file_hash, db):
                    _processed_hashes.add(file_hash)
                    continue

                # Analizar
                logger.info(
                    "Geometry watcher: analizando %s (%s, hash: %s...)",
                    filename, ext, file_hash[:12],
                )
                try:
                    # For .wkf files, log VISI engine availability
                    if ext == ".wkf":
                        try:
                            from app.services.visi_engine_service import visi_engine
                            if visi_engine.is_available():
                                logger.info(
                                    "VISI engine available — attempting WKF→STEP "
                                    "conversion for %s",
                                    filename,
                                )
                            else:
                                logger.info(
                                    "VISI engine not available — WKF %s will get "
                                    "metadata-only analysis",
                                    filename,
                                )
                        except ImportError as e:
                            logger.debug("Optional import unavailable: %s", e)

                    result = geometry_service.analyze_file(filepath)
                    new_id = geometry_service.save_analysis(result, db)
                    if new_id:
                        _processed_hashes.add(file_hash)
                        analyzed += 1
                        engine = result.get("analysis_engine", "unknown")

                        # Auto-classify component type
                        try:
                            from app.services.component_classifier import classify_component
                            classification = classify_component(
                                filename=filename,
                                bbox_length_mm=result.get("bbox_length_mm"),
                                bbox_width_mm=result.get("bbox_width_mm"),
                                bbox_height_mm=result.get("bbox_height_mm"),
                                total_volume_mm3=result.get("total_volume_mm3"),
                                num_holes=result.get("num_holes"),
                                num_solids=result.get("num_solids"),
                            )
                            if classification.get("suggested_category"):
                                logger.info(
                                    "Component classified: %s → %s (%s, %s)",
                                    filename,
                                    classification["suggested_category"],
                                    classification["confidence"],
                                    classification["method"],
                                )
                        except Exception as clf_err:
                            logger.debug("Component classification skipped: %s", clf_err)

                        logger.info(
                            "Geometry analysis completado: %s → %s "
                            "(engine=%s, id=%s)",
                            filename,
                            result.get("analysis_status"),
                            engine,
                            new_id[:8] if new_id else "?",
                        )
                except Exception as e:
                    logger.error(
                        "Error en geometry analysis de %s: %s", filename, e
                    )

    return analyzed


async def geometry_watcher_loop() -> None:
    """Loop asyncio que monitoriza archivos CAD para análisis geométrico."""
    logger.info(
        "Geometry watcher iniciado — strip_designs=%s, poll=%ds, extensions=%s",
        settings.VISI_STRIP_DESIGNS_PATH,
        POLL_INTERVAL_SECONDS,
        WATCHED_EXTENSIONS,
    )

    consecutive_errors = 0
    backoff = 60.0

    while True:
        try:
            count = await asyncio.to_thread(_scan_and_analyze)

            if count > 0:
                logger.info(
                    "Geometry watcher: %d archivo(s) analizados.", count
                )

            if consecutive_errors > 0:
                logger.info(
                    "Geometry watcher recuperado tras %d error(es).",
                    consecutive_errors,
                )
            consecutive_errors = 0
            backoff = 60.0

            await asyncio.sleep(POLL_INTERVAL_SECONDS)

        except asyncio.CancelledError:
            logger.info("Geometry watcher detenido por CancelledError.")
            return

        except Exception as exc:
            consecutive_errors += 1
            logger.error(
                "Geometry watcher — error ciclo: %s. Backoff: %.0fs.",
                exc, backoff,
            )
            try:
                await asyncio.sleep(backoff)
            except asyncio.CancelledError:
                return
            backoff = min(backoff * 2.0, 300.0)
