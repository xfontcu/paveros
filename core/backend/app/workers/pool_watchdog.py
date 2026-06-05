"""
═══════════════════════════════════════════════════════════════════════
 POOL WATCHDOG — defensa estructural contra zombie connections
 PaverOS (ADR-011, 2026-05-20)
═══════════════════════════════════════════════════════════════════════

 Problema que resuelve:
   event_worker.py invoca queries SQL vía:
     asyncio.wait_for(asyncio.to_thread(_call_process_sp), timeout=45.0)

   Cuando la query ODBC se cuelga >45s (lock transitorio, GC pause SQL Server,
   deadlock interno del driver), asyncio abandona el await PERO el thread
   sigue vivo ejecutando cur.execute() con la conexion checked-out del pool.
   La conexion nunca vuelve al pool, y eventualmente el pool se agota:
     - Connection errors acumulados: 206 en sesion 2026-05-20
     - Resultado: todos los endpoints REST timeout

 Solucion (cero parches, defensa en profundidad):
   Tarea asyncio que cada WATCHDOG_INTERVAL_SECONDS llama a
   db.force_close_zombies(WATCHDOG_THRESHOLD_SECONDS). Si una conexion lleva
   mas de WATCHDOG_THRESHOLD_SECONDS checked-out, se libera el slot logico
   del pool (decrementa _size). El thread zombie eventualmente terminara
   (o no, no nos importa), y su checkin sera no-op porque su id ya no
   esta en _checkout_times.

 Norma constitucional:
   - [[feedback-cero-parches]] solucion de raiz, no parche
   - [[feedback-normas-oro-paveros]] automatizacion maxima
   - INV-POOL-NO-ZOMBIE (V394) detecta el problema desde BD si vuelve

 Logging: cada zombie cerrado emite log CRITICAL con thread/edad.
═══════════════════════════════════════════════════════════════════════
"""

import asyncio
import logging

from app.database import db

logger = logging.getLogger("app.workers.pool_watchdog")

# Configuracion
WATCHDOG_INTERVAL_SECONDS = 30        # cada cuanto revisamos
WATCHDOG_THRESHOLD_SECONDS = 60.0     # checkouts > este umbral son zombie


async def pool_watchdog_loop() -> None:
    """
    Loop asyncio que mata conexiones zombie del pool cada 30s.

    Sale limpiamente con CancelledError (shutdown FastAPI).
    Resilient a excepciones: cualquier error se loguea pero el loop continua.
    """
    logger.info(
        "Pool watchdog iniciado — interval=%ds, zombie_threshold=%.0fs",
        WATCHDOG_INTERVAL_SECONDS, WATCHDOG_THRESHOLD_SECONDS,
    )

    while True:
        try:
            killed = db.force_close_zombies(WATCHDOG_THRESHOLD_SECONDS)
            if killed > 0:
                metrics = db.get_pool_metrics()
                logger.warning(
                    "Pool watchdog: %d zombie(s) cerradas. Pool ahora: "
                    "available=%d size_total=%d active_checkouts=%d "
                    "oldest_checkout=%.1fs zombies_killed_total=%d",
                    killed,
                    metrics.get("pool_available", -1),
                    metrics.get("pool_size_total", -1),
                    metrics.get("active_checkouts", -1),
                    metrics.get("oldest_checkout_seconds", -1.0),
                    metrics.get("zombies_killed", -1),
                )
        except asyncio.CancelledError:
            logger.info("Pool watchdog detenido por CancelledError.")
            return
        except Exception as exc:
            # No bajamos por excepciones inesperadas: el watchdog tiene que
            # seguir vivo aunque pase algo raro. Solo logueamos.
            logger.error(
                "Pool watchdog — error en ciclo: %s. Continuando.", exc,
                exc_info=True,
            )

        try:
            await asyncio.sleep(WATCHDOG_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("Pool watchdog detenido por CancelledError (sleep).")
            return
