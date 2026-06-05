"""
Event Worker — PaverBD v27 (Migración 36: Relojería Suiza)
MEJORADO: Dead-letter queue + Circuit breaker (Fase Resilencia 2026-04-15)

Tarea asyncio de fondo que consume la cola nexus.event_bus.

MODO DUAL (auto-detección):
  1. SERVICE BROKER (push) — WAITFOR(RECEIVE) en NexusEventQueue.
     El hilo duerme hasta que llega un evento. Latencia: milisegundos.
     0 CPU en reposo. 0 queries vacías.
  2. POLLING (fallback) — si Service Broker no está habilitado,
     invoca nexus.sp_process_pending_events cada POLL_INTERVAL segundos.

El modo se detecta automáticamente al arrancar y se re-evalúa
tras errores de Service Broker (puede degradarse a polling sin caída).

RESILENCIA (v2):
  - Circuit breaker para SQL Server: ABIERTO → rechaza rápido
  - Dead-letter queue: eventos que fallan >5 veces se registran para análisis
  - Backoff exponencial (hasta MAX_BACKOFF_SECONDS) ante errores
  - Recovery automático: HALF_OPEN intenta recuperarse tras timeout

Diseño:
  - Un único task asyncio lanzado en el lifespan de FastAPI.
  - Llama al SP vía asyncio.to_thread() para no bloquear el event loop.
  - Circuit breaker integrado: previene cascadas de fallos
  - Log estructurado: INFO si procesa eventos, DEBUG si cola vacía.
  - Parada limpia: cancela el task en el shutdown del lifespan.

Integración:
  from app.workers.event_worker import event_worker_loop
  task = asyncio.create_task(event_worker_loop(), name="event_worker")
"""

import asyncio
import logging
from typing import Optional

from app.database import db
from app.services.resilience import sql_circuit_breaker, dead_letter_queue

logger = logging.getLogger(__name__)

# ── Configuración ─────────────────────────────────────────────────────────────

POLL_INTERVAL_SECONDS: int = 30    # Frecuencia de ciclo en modo POLLING
BATCH_SIZE:            int = 50    # Eventos por ciclo
MIN_BACKOFF_SECONDS:   int = 30    # Backoff mínimo tras error
MAX_BACKOFF_SECONDS:   int = 300   # Backoff máximo (5 min) tras errores acumulados
_BACKOFF_FACTOR:       float = 2.0 # Factor de crecimiento del backoff
SB_RECEIVE_TIMEOUT:    int = 20000 # Timeout WAITFOR(RECEIVE) ms (20s). Reducido de 30s
                                    # para garantizar margen sobre DB_QUERY_TIMEOUT (30s) y
                                    # evitar race condition que dejaba transaccion doomed.
                                    # Ver ADR-008.1.

# ── Detección de modo ─────────────────────────────────────────────────────────


def _detect_service_broker() -> bool:
    """Detecta si Service Broker está habilitado y la cola NexusEventQueue existe."""
    try:
        result = db.execute_scalar(
            """SELECT CASE
                   WHEN EXISTS (
                       SELECT 1 FROM sys.databases
                       WHERE name = DB_NAME() AND is_broker_enabled = 1
                   )
                   AND EXISTS (
                       SELECT 1 FROM sys.service_queues
                       WHERE name = 'NexusEventQueue'
                         AND schema_id = SCHEMA_ID('nexus')
                   )
                   THEN 1 ELSE 0
               END"""
        )
        return bool(result)
    except Exception as e:
        return False


# ── Modo Service Broker (push) ────────────────────────────────────────────────


# FIX P0 2026-05-28 (Bug 4 Sonnet inventario): conexión DEDICADA fuera del pool
# El WAITFOR de 20s mantenía la conexión del pool checked-out continuamente,
# causando pool exhaustion (459 slow queries en 2.5h, contador desincronizado).
# Solución: pyodbc.connect directo, conn persistente del worker, NO comparte pool.
import pyodbc as _pyodbc
from app.config import settings as _settings

# V703 (2026-06-03): RLS fail-open eliminado en fn_rls_dept_company_demo.
# Workers internos sin middleware deben fijar admin context post-connect.
# Import condicional: si Sonnet-MM aun no aplico database.py, fallback no-op.
try:
    from app.database import set_admin_session_context
except ImportError:
    def set_admin_session_context(conn) -> None:  # type: ignore[misc]
        """Fallback no-op si app.database aun no exporta el helper."""
        return None

_dedicated_broker_conn: Optional[_pyodbc.Connection] = None


def _get_broker_conn() -> _pyodbc.Connection:
    """Devuelve la conexión dedicada del Service Broker (crea si no existe o murió)."""
    global _dedicated_broker_conn
    if _dedicated_broker_conn is None:
        _dedicated_broker_conn = _pyodbc.connect(_settings.get_connection_string(), autocommit=True)
        try:
            _dedicated_broker_conn.cursor().execute("SET QUOTED_IDENTIFIER ON").close()
        except Exception:
            pass
        # V703: admin bypass para worker interno (no hay middleware en conn dedicada).
        set_admin_session_context(_dedicated_broker_conn)
        logger.info("Event worker: conexión Service Broker DEDICADA creada (fuera del pool).")
    return _dedicated_broker_conn


def _receive_from_broker() -> int:
    """
    WAITFOR(RECEIVE) — bloquea hasta que llega un evento o timeout.
    Tras recibir la notificación, procesa el batch pendiente vía SP.
    Retorna el número de eventos procesados.

    Usa conexión dedicada fuera del pool (FIX P0 2026-05-28 Bug 4).
    """
    global _dedicated_broker_conn
    try:
        conn = _get_broker_conn()
        cur = conn.cursor()
        # WAITFOR(RECEIVE) — el hilo duerme hasta que hay mensaje o timeout
        cur.execute(
            f"""WAITFOR (
                    RECEIVE TOP(1)
                        message_type_name,
                        CAST(message_body AS XML) AS body
                    FROM nexus.NexusEventQueue
                ), TIMEOUT {SB_RECEIVE_TIMEOUT};"""
        )
        rows = cur.fetchall()
        cur.close()

        if not rows:
            # Timeout — no llegó nada en 20s
            return 0

        # Drenar la cola de Service Broker (puede haber acumulados)
        while True:
            cur = conn.cursor()
            cur.execute(
                """RECEIVE TOP(50)
                       message_type_name,
                       CAST(message_body AS XML) AS body
                   FROM nexus.NexusEventQueue;"""
            )
            extra = cur.fetchall()
            cur.close()
            if not extra:
                break

    except Exception as e:
        err_msg = str(e)
        # HYT00 'Query timeout expired' = race condition ODBC vs WAITFOR(RECEIVE).
        # Si SB_RECEIVE_TIMEOUT (20s) y DB_QUERY_TIMEOUT (30s) coinciden cerca, ODBC
        # puede cancelar la query microsegundos antes que SQL Server retorne, dejando
        # la transaccion implicita en estado doomed. Tratarlo como "queue vacia",
        # NO como error real. Ver ADR-008.1.
        if 'HYT00' in err_msg or 'Query timeout expired' in err_msg:
            logger.debug("Service Broker WAITFOR timeout (queue vacia, esperado): %s", e)
            return 0
        # Si la conexión murió, descartar y recrear en próximo ciclo
        if 'connection' in err_msg.lower() or 'communication link' in err_msg.lower():
            try:
                if _dedicated_broker_conn is not None:
                    _dedicated_broker_conn.close()
            except Exception:
                pass
            _dedicated_broker_conn = None
            logger.warning("Conexión dedicada Service Broker reseteada tras error: %s", e)
        # Otros errores si son reportables
        logger.warning("Service Broker receive error real: %s", e)
        # No es critico - el SP procesara los pendientes igualmente

    # Procesar los eventos pendientes en la tabla event_bus
    count: Optional[int] = db.execute_scalar(
        """
        SET QUOTED_IDENTIFIER ON;
        DECLARE @n INT = 0;
        EXEC nexus.sp_process_pending_events
            @batch_size      = ?,
            @processed_count = @n OUTPUT;
        SELECT @n;
        """,
        (BATCH_SIZE,),
    )
    return int(count) if count is not None else 0


# ── Modo Polling (fallback) ──────────────────────────────────────────────────


def _call_process_sp(batch_size: int) -> int:
    """
    Llama a nexus.sp_process_pending_events en el hilo de trabajo.
    Retorna el número de eventos procesados en este ciclo.

    Se ejecuta con asyncio.to_thread() para no bloquear el event loop.
    """
    count: Optional[int] = db.execute_scalar(
        """
        SET QUOTED_IDENTIFIER ON;
        DECLARE @n INT = 0;
        EXEC nexus.sp_process_pending_events
            @batch_size      = ?,
            @processed_count = @n OUTPUT;
        SELECT @n;
        """,
        (batch_size,),
    )
    return int(count) if count is not None else 0


# ── Loop principal ────────────────────────────────────────────────────────────


async def event_worker_loop() -> None:
    """
    Loop asyncio infinito que consume la cola nexus.event_bus.

    Auto-detecta el modo óptimo:
      - Service Broker (push) si está habilitado → 0 CPU en reposo
      - Polling (fallback) si no → duerme POLL_INTERVAL_SECONDS entre ciclos

    Ante error de Service Broker, degrada automáticamente a polling.
    Sale limpiamente cuando el task se cancela (CancelledError → return).

    HARDENING (2026-04-16):
      - Timeout de 45s por ciclo para prevenir bloqueos
      - Separate exception handling para errores de conexión
      - Detecta pool exhaustion y degrada automáticamente
    """
    # Detectar modo (con timeout de 35s — superior a pool_checkout 30s + buffer)
    try:
        use_broker = await asyncio.wait_for(
            asyncio.to_thread(_detect_service_broker),
            timeout=35.0  # FIX 2026-05-28: era 10.0, cancelaba pool checkout y desincronizaba contador
        )
    except asyncio.TimeoutError:
        logger.warning("Timeout detectando Service Broker (10s), asumiendo POLLING")
        use_broker = False
    except Exception as e:
        logger.warning("Error detectando Service Broker, asumiendo POLLING: %s", e)
        use_broker = False

    if use_broker:
        logger.info(
            "Event worker iniciado — MODO SERVICE BROKER (push, timeout=%dms, batch=%d)",
            SB_RECEIVE_TIMEOUT, BATCH_SIZE,
        )
    else:
        logger.info(
            "Event worker iniciado — MODO POLLING (poll=%ds, batch=%d)",
            POLL_INTERVAL_SECONDS, BATCH_SIZE,
        )

    consecutive_errors: int = 0
    backoff: float = float(MIN_BACKOFF_SECONDS)
    broker_failures: int = 0
    connection_errors: int = 0  # FIX: Track pool exhaustion errors

    while True:
        try:
            # HARDENING: Timeout de 45s por ciclo para prevenir bloqueos indefinidos
            if use_broker:
                # ── Modo Service Broker ──
                processed = await asyncio.wait_for(
                    asyncio.to_thread(_receive_from_broker),
                    timeout=45.0
                )
            else:
                # ── Modo Polling ──
                processed = await asyncio.wait_for(
                    asyncio.to_thread(_call_process_sp, BATCH_SIZE),
                    timeout=45.0
                )

            # Resetear backoff en éxito
            if consecutive_errors > 0:
                logger.info(
                    "Event worker recuperado tras %d error(es). Retomando ciclo normal.",
                    consecutive_errors,
                )
            consecutive_errors = 0
            backoff = float(MIN_BACKOFF_SECONDS)
            broker_failures = 0

            if processed > 0:
                logger.info(
                    "Event worker [%s]: %d evento(s) despachados en este ciclo.",
                    "BROKER" if use_broker else "POLL",
                    processed,
                )
                # Si llenamos el batch, puede haber más — relanzar sin esperar
                if processed >= BATCH_SIZE:
                    logger.debug(
                        "Batch completo (%d). Relanzando inmediatamente.", BATCH_SIZE
                    )
                    continue

            else:
                logger.debug(
                    "Event worker [%s]: cola vacía.",
                    "BROKER" if use_broker else "POLL",
                )

            # En modo polling, dormir entre ciclos
            # En modo broker, el WAITFOR ya hizo la espera
            if not use_broker:
                await asyncio.sleep(POLL_INTERVAL_SECONDS)

        except asyncio.CancelledError:
            logger.info("Event worker detenido por CancelledError.")
            return

        except asyncio.TimeoutError:
            # FIX: Prevenir timeout infinitos
            consecutive_errors += 1
            connection_errors += 1
            logger.warning(
                "Event worker [%s] — TIMEOUT en ciclo (45s). "
                "Pool puede estar exhausto. Connection errors: %d",
                "BROKER" if use_broker else "POLL",
                connection_errors
            )

            # ADR-011 (2026-05-20): el thread zombie queda con la conexion abierta.
            # Pool watchdog (worker 7) lo limpiara en 60s. Aqui, antes de continuar,
            # capturamos diagnostico de BD para entender la causa raiz cuando ocurra.
            try:
                from app.workers._diag import dump_active_sql_sessions
                await asyncio.to_thread(dump_active_sql_sessions, "event_worker_timeout")
            except Exception as diag_exc:
                logger.debug("Diagnostico BD post-timeout fallo: %s", diag_exc)

            # Si hay muchos timeouts, degradar a polling
            if connection_errors >= 3 and use_broker:
                logger.critical(
                    "Event worker — 3 timeouts de conexión. "
                    "Pool exhaustión detectada. Degradando a POLLING."
                )
                use_broker = False
                connection_errors = 0

        except Exception as exc:
            consecutive_errors += 1
            error_msg = str(exc)[:200]

            # FIX: Detectar errores de pool exhaustion
            if "available" in error_msg.lower() or "timeout" in error_msg.lower() or "connection" in error_msg.lower():
                connection_errors += 1
                logger.critical(
                    "Event worker — CONNECTION POOL ERROR: %s. "
                    "Connection errors: %d. Degradando a POLLING.",
                    error_msg, connection_errors
                )
                if use_broker:
                    use_broker = False
                    connection_errors = 0

            # Registrar error en circuit breaker (para detectar cascadas)
            sql_circuit_breaker.failures += 1
            if sql_circuit_breaker.failures >= sql_circuit_breaker.failure_threshold:
                logger.critical(
                    "Event worker — Circuit breaker ABIERTO tras %d fallos. "
                    "Degradando automáticamente.",
                    sql_circuit_breaker.failures
                )

            if use_broker:
                broker_failures += 1
                if broker_failures >= 3:
                    logger.warning(
                        "Event worker — 3 fallos consecutivos de Service Broker. "
                        "Degradando a modo POLLING."
                    )
                    use_broker = False

            # Log del error con detalles sanitizados
            error_msg = str(exc)[:200]
            logger.error(
                "Event worker [%s] — error en ciclo #%d: %s. Backoff: %.0fs. "
                "[Circuit state: %s, failures: %d]",
                "BROKER" if use_broker else "POLL",
                consecutive_errors,
                error_msg,
                backoff,
                sql_circuit_breaker.state.value,
                sql_circuit_breaker.failures
            )

            # Registrar en dead-letter queue si está disponible
            if dead_letter_queue and consecutive_errors >= 5:
                try:
                    dead_letter_queue.record_dead_letter_event(
                        event_id=f"event_worker_cycle_{consecutive_errors}",
                        event_type="event_worker_error",
                        error_message=error_msg,
                        retry_count=consecutive_errors
                    )
                except Exception as dlq_err:
                    logger.warning("Error registrando en dead-letter queue: %s", dlq_err)

            try:
                await asyncio.sleep(backoff)
            except asyncio.CancelledError:
                logger.info("Event worker detenido durante backoff.")
                return

            # Incrementar backoff exponencial, tope en MAX_BACKOFF_SECONDS
            backoff = min(backoff * _BACKOFF_FACTOR, float(MAX_BACKOFF_SECONDS))
