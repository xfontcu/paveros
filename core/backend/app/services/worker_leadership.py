"""
worker_leadership.py — ADR-040 singleton workers via BD lock.

Proporciona dos interfaces:

1. ``acquire_worker_leadership(worker_name)``
   Funcion async para usar en startup_handler de main.py.
   Devuelve True si este proceso gano el liderazgo.
   Si gano, lanza un heartbeat task en background registrado en
   ``_heartbeat_tasks`` (dict global). shutdown_handler debe llamar
   ``release_all_worker_leadership()`` para cancelar heartbeats y
   liberar locks en BD.

2. ``worker_leadership(worker_name)`` (asynccontextmanager)
   Para tests y uso puntual. Mantiene el lock durante la vida del bloque.

Tablas/SPs de BD:
   dome_core.worker_leadership_lock (V657)
   dome_core.sp_TryAcquireWorkerLock
   dome_core.sp_HeartbeatWorkerLock
   dome_core.sp_ReleaseWorkerLock
"""

import asyncio
import logging
import os
from contextlib import asynccontextmanager
from typing import AsyncGenerator, Dict, Optional

from app.database import db

logger = logging.getLogger(__name__)

# process_id identifica este proceso uvicorn dentro del host
_PROCESS_ID: int = os.getpid()

# Registro de heartbeat tasks activos: worker_name -> asyncio.Task
_heartbeat_tasks: Dict[str, asyncio.Task] = {}


# =============================================================================
# Helpers BD (internos)
# =============================================================================

async def _try_acquire(worker_name: str, ttl_seconds: int) -> bool:
    """
    Llama a dome_core.sp_TryAcquireWorkerLock.
    Devuelve True si adquirio el lock, False en cualquier otro caso.
    No propaga excepciones — ante error de BD asume no-leader.
    """
    try:
        result = await asyncio.to_thread(
            db.execute_scalar,
            "SET NOCOUNT ON; EXEC dome_core.sp_TryAcquireWorkerLock ?, ?, ?;",
            (worker_name, _PROCESS_ID, ttl_seconds),
        )
        return bool(result)
    except Exception:
        logger.exception(
            "worker_leadership: error al adquirir lock para '%s' — "
            "asumiendo standby para este proceso",
            worker_name,
        )
        return False


async def _heartbeat(worker_name: str, ttl_seconds: int) -> int:
    """
    Llama a dome_core.sp_HeartbeatWorkerLock.
    Devuelve rows_updated (0 = lock perdido).
    No propaga excepciones.
    """
    try:
        rows = await asyncio.to_thread(
            db.execute_scalar,
            "SET NOCOUNT ON; EXEC dome_core.sp_HeartbeatWorkerLock ?, ?, ?;",
            (worker_name, _PROCESS_ID, ttl_seconds),
        )
        return int(rows) if rows is not None else 0
    except Exception:
        logger.exception(
            "worker_leadership: error en heartbeat para '%s'",
            worker_name,
        )
        return 0


async def _release(worker_name: str) -> None:
    """
    Llama a dome_core.sp_ReleaseWorkerLock.
    Silencia errores — el TTL garantiza liberacion eventual.
    """
    try:
        await asyncio.to_thread(
            db.execute_scalar,
            "SET NOCOUNT ON; EXEC dome_core.sp_ReleaseWorkerLock ?, ?;",
            (worker_name, _PROCESS_ID),
        )
    except Exception:
        logger.exception(
            "worker_leadership: error al liberar lock para '%s' — "
            "TTL expirara automaticamente en BD",
            worker_name,
        )


async def _heartbeat_loop(worker_name: str, ttl_seconds: int) -> None:
    """
    Tarea background que renueva el lock cada ttl_seconds // 2.
    Se cancela externamente en shutdown o cuando el lock es robado.
    """
    interval = max(ttl_seconds // 2, 5)
    while True:
        await asyncio.sleep(interval)
        rows_updated = await _heartbeat(worker_name, ttl_seconds)
        if rows_updated == 0:
            logger.warning(
                "worker_leadership: lock '%s' perdido durante heartbeat "
                "(proceso %d) — puede que otro proceso haya reclamado el liderazgo",
                worker_name,
                _PROCESS_ID,
            )
            # El worker ya esta corriendo; no se puede detener desde aqui.
            # El nuevo lider intentara arrancar en el siguiente ciclo de
            # sp_TryAcquireWorkerLock. Logueamos y terminamos este heartbeat.
            return


# =============================================================================
# API para main.py: acquire + release_all
# =============================================================================

async def acquire_worker_leadership(
    worker_name: str,
    ttl_seconds: int = 90,
) -> bool:
    """
    Intenta adquirir el liderazgo singleton para worker_name.

    Si tiene exito:
        - Registra el lock en BD.
        - Lanza un heartbeat task en background (registrado en _heartbeat_tasks).
        - Devuelve True.

    Si falla (otro proceso ya es lider, o error BD):
        - Devuelve False.
        - No lanza excepciones.

    El caller (startup_handler) debe llamar release_all_worker_leadership()
    en shutdown para cancelar heartbeats y liberar todos los locks.
    """
    acquired = await _try_acquire(worker_name, ttl_seconds)
    if not acquired:
        logger.debug(
            "worker_leadership: '%s' — standby (pid=%d)",
            worker_name,
            _PROCESS_ID,
        )
        return False

    logger.info(
        "worker_leadership: '%s' adquirido por pid=%d (TTL=%ds)",
        worker_name,
        _PROCESS_ID,
        ttl_seconds,
    )

    hb = asyncio.create_task(
        _heartbeat_loop(worker_name, ttl_seconds),
        name=f"wl_heartbeat_{worker_name}",
    )
    _heartbeat_tasks[worker_name] = hb
    return True


async def release_all_worker_leadership() -> None:
    """
    Cancela todos los heartbeat tasks activos y llama sp_ReleaseWorkerLock
    para cada lock adquirido por este proceso.
    Llamar en shutdown_handler antes de cerrar el pool BD.
    """
    names = list(_heartbeat_tasks.keys())
    for worker_name in names:
        task: Optional[asyncio.Task] = _heartbeat_tasks.pop(worker_name, None)
        if task and not task.done():
            task.cancel()
            try:
                await task
            except asyncio.CancelledError:
                pass
        await _release(worker_name)
        logger.info(
            "worker_leadership: lock '%s' liberado en shutdown (pid=%d)",
            worker_name,
            _PROCESS_ID,
        )


# =============================================================================
# API para tests/uso puntual: context manager
# =============================================================================

@asynccontextmanager
async def worker_leadership(
    worker_name: str,
    ttl_seconds: int = 90,
) -> AsyncGenerator[bool, None]:
    """
    Context manager de liderazgo singleton para tests y uso puntual.

    Yields:
        True  — este proceso es el lider; ejecutar logica exclusiva.
        False — otro proceso ya es lider; omitir logica.

    El heartbeat corre mientras el bloque esta activo.
    Al salir del bloque (normal o por excepcion) se cancela el heartbeat
    y se libera el lock.

    Para uso en produccion con workers de larga duracion, usar
    acquire_worker_leadership() + release_all_worker_leadership()
    desde main.py para que el lock sobreviva al startup_handler.
    """
    acquired = await _try_acquire(worker_name, ttl_seconds)

    if not acquired:
        logger.debug(
            "worker_leadership CM: '%s' ya tiene lider (pid=%d standby)",
            worker_name,
            _PROCESS_ID,
        )
        yield False
        return

    logger.info(
        "worker_leadership CM: '%s' adquirido por pid=%d (TTL=%ds)",
        worker_name,
        _PROCESS_ID,
        ttl_seconds,
    )

    hb_task: Optional[asyncio.Task] = None
    try:
        hb_task = asyncio.create_task(
            _heartbeat_loop(worker_name, ttl_seconds),
            name=f"wl_hb_cm_{worker_name}",
        )
        yield True
    except Exception:
        logger.exception(
            "worker_leadership CM: excepcion dentro del bloque lider para '%s'",
            worker_name,
        )
        raise
    finally:
        if hb_task and not hb_task.done():
            hb_task.cancel()
            try:
                await hb_task
            except asyncio.CancelledError:
                pass
        await _release(worker_name)
        logger.info(
            "worker_leadership CM: lock '%s' liberado por pid=%d",
            worker_name,
            _PROCESS_ID,
        )
