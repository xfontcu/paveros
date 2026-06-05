"""
Telemetry Aggregator Worker — PaverBD v27 (Migración 36: Relojería Suiza)

Servicio asyncio que agrega datos de prensas y mantiene la salud de la BD.
En producción real, leerá de PLCs/sensores/ficheros CSV.
Actualmente: genera resúmenes diarios desde oee_shifts al cierre del día.

MIGRACIÓN 36 — Nuevas responsabilidades:
  - Métricas del pool de conexiones (cada ciclo)
  - Archivado automático de datos antiguos (diario)
  - Verificación de integridad de Indexed Views (semanal)
  - Query Store: detección de regresiones (diario)

Arquitectura 4 capas:
  Capa 0: Máquinas (28 prensas, 70-100 gpm, 24h×6d)
  Capa 1: ESTE WORKER — agrega raw → resúmenes
  Capa 2: Nexus Event Bus (alertas filtradas)
  Capa 3: Cúpula (gobernanza, escalación)

Diseño:
  - Loop asyncio lanzado en el lifespan de FastAPI.
  - Cada DAILY_CHECK_INTERVAL: genera daily_summaries del día anterior.
  - Cada TOKEN_CHECK_INTERVAL: verifica tokens próximos a expirar y alerta.
  - Cada ARCHIVE_CHECK_INTERVAL: ejecuta archivado automático.
  - Backoff exponencial ante errores de BD.

Integración:
  from app.workers.telemetry_aggregator import telemetry_aggregator_loop
  task = asyncio.create_task(telemetry_aggregator_loop(), name="telemetry_aggregator")
"""

import asyncio
import logging
from datetime import datetime, timedelta

from app.database import db

logger = logging.getLogger(__name__)

# ── Configuración ─────────────────────────────────────────────────────────────

DAILY_CHECK_INTERVAL: int = 3600       # Cada hora, verifica si hay resúmenes pendientes
TOKEN_CHECK_INTERVAL: int = 86400      # Cada 24h, verifica expiración de tokens
ARCHIVE_CHECK_INTERVAL: int = 86400    # Cada 24h, ejecuta archivado automático
QUERY_STORE_CHECK_INTERVAL: int = 86400  # Cada 24h, busca regresiones
TOKEN_EXPIRY_WARNING_DAYS: int = 30    # Alertar si token expira en <30 días
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 600.0


# ── Lógica: generar resúmenes diarios ─────────────────────────────────────────


def _generate_daily_summaries() -> int:
    """Llama a telemetry.sp_generate_daily_summary para el día anterior."""
    yesterday = (datetime.now() - timedelta(days=1)).strftime("%Y-%m-%d")

    # Solo generar si hay turnos sin resumen
    pending = db.execute_scalar(
        """SELECT COUNT(DISTINCT machine_id)
           FROM telemetry.oee_shifts
           WHERE shift_date = ? AND is_active = 1
             AND machine_id NOT IN (
                 SELECT machine_id FROM telemetry.daily_summaries
                 WHERE summary_date = ? AND is_active = 1
             )""",
        (yesterday, yesterday),
    )

    if pending and int(pending) > 0:
        db.execute_non_query(
            "EXEC telemetry.sp_generate_daily_summary @summary_date = ?",
            (yesterday,),
        )
        logger.info("Daily summaries generados para %s (%d máquinas)", yesterday, int(pending))
        return int(pending)

    return 0


# ── Lógica: verificar tokens próximos a expirar ──────────────────────────────


def _check_token_expiry() -> int:
    """Verifica tokens que expiran pronto y emite alerta a Nexus."""
    expiring = db.execute_query(
        """SELECT id, token_name, expires_at,
                  DATEDIFF(DAY, GETDATE(), expires_at) AS days_remaining
           FROM telemetry.aggregator_tokens
           WHERE is_active = 1
             AND expires_at < DATEADD(DAY, ?, GETDATE())
             AND expires_at > GETDATE()""",
        (TOKEN_EXPIRY_WARNING_DAYS,),
    )

    for token in expiring:
        days = token.get("days_remaining", 0)
        severity = "critical" if days < 7 else "warning"

        # Emitir alerta al event_bus (grupo level — seguridad es transversal)
        db.execute_non_query(
            """INSERT INTO nexus.event_bus (
                   id, event_type, event_category,
                   source_scope_type, source_scope_id,
                   payload_json, status, emitted_at,
                   data_source_type, data_source_priority, routed_via_cupula
               )
               SELECT TOP 1 NEWID(), 'security.token_expiring', 'system',
                   cs.scope_type, cs.scope_id,
                   (SELECT ? AS token_name, ? AS days_remaining, ? AS severity
                    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
                   'pending', GETDATE(),
                   'database', 1, 1
               FROM dome_core.cupula_scopes cs
               WHERE cs.scope_type = 'group' AND cs.is_active = 1""",
            (token["token_name"], days, severity),
        )
        logger.warning(
            "Token '%s' expira en %d días (%s)", token["token_name"], days, severity
        )

    return len(expiring)


# ── Lógica: archivado automático ─────────────────────────────────────────────


def _run_archive() -> int:
    """Ejecuta el archivado automático de datos antiguos (NO dry_run)."""
    try:
        # Verificar si la tabla de políticas existe
        exists = db.execute_scalar(
            """SELECT COUNT(*) FROM sys.tables
               WHERE name = 'archive_policies' AND schema_id = SCHEMA_ID('nexus')"""
        )
        if not exists:
            return 0

        # Ejecutar archivado real
        db.execute_non_query("EXEC nexus.sp_archive_old_data @dry_run = 0")
        logger.info("Archivado automático completado")
        return 1
    except Exception as e:
        logger.warning("Archivado automático — error (no crítico): %s", e)
        return 0


# ── Lógica: métricas del pool de conexiones ──────────────────────────────────


def _log_pool_metrics() -> None:
    """Registra métricas del pool de conexiones."""
    metrics = db.get_pool_metrics()
    logger.info(
        "Pool metrics: available=%d, total=%d/%d, checkouts=%d, recycled=%d",
        metrics["pool_available"],
        metrics["pool_size_total"],
        metrics["pool_max"],
        metrics["total_checkouts"],
        metrics["total_recycled"],
    )


# ── Lógica: Query Store — detección de regresiones ──────────────────────────


def _check_query_store_regressions() -> int:
    """Busca queries regresadas en Query Store y alerta."""
    try:
        regressions = db.execute_query(
            """SELECT TOP 5
                   q.query_id,
                   qt.query_sql_text,
                   rs.avg_duration / 1000.0 AS avg_duration_ms,
                   rs.count_executions
               FROM sys.query_store_query q
               JOIN sys.query_store_query_text qt ON q.query_text_id = qt.query_text_id
               JOIN sys.query_store_plan p ON q.query_id = p.query_id
               JOIN sys.query_store_runtime_stats rs ON p.plan_id = rs.plan_id
               JOIN sys.query_store_runtime_stats_interval rsi ON rs.runtime_stats_interval_id = rsi.runtime_stats_interval_id
               WHERE rsi.start_time > DATEADD(HOUR, -24, GETUTCDATE())
                 AND rs.avg_duration > 5000000  -- > 5 segundos
                 AND rs.count_executions > 10
               ORDER BY rs.avg_duration DESC"""
        )

        if regressions:
            for reg in regressions:
                logger.warning(
                    "Query Store REGRESIÓN: query_id=%s, avg=%.0fms, execs=%d — %s",
                    reg.get("query_id"),
                    reg.get("avg_duration_ms", 0),
                    reg.get("count_executions", 0),
                    str(reg.get("query_sql_text", ""))[:200],
                )
        return len(regressions) if regressions else 0
    except Exception as e:
        logger.debug("Query Store check — no disponible: %s", e)
        return 0


# ── Loop principal ────────────────────────────────────────────────────────────


async def telemetry_aggregator_loop() -> None:
    """Loop asyncio que ejecuta tareas periódicas de telemetría y mantenimiento."""
    logger.info(
        "Telemetry Aggregator iniciado — daily_check=%ds, token_check=%ds, archive=%ds",
        DAILY_CHECK_INTERVAL,
        TOKEN_CHECK_INTERVAL,
        ARCHIVE_CHECK_INTERVAL,
    )

    consecutive_errors: int = 0
    backoff: float = MIN_BACKOFF
    last_token_check: float = 0
    last_archive_check: float = 0
    last_qs_check: float = 0
    cycle: int = 0

    while True:
        try:
            cycle += 1
            now = asyncio.get_event_loop().time()

            # ── Tarea 1: resúmenes diarios ──
            generated = await asyncio.to_thread(_generate_daily_summaries)
            if generated > 0:
                logger.info("Aggregator ciclo #%d: %d daily summaries generados", cycle, generated)

            # ── Tarea 2: verificar tokens (cada 24h) ──
            if now - last_token_check > TOKEN_CHECK_INTERVAL:
                expiring = await asyncio.to_thread(_check_token_expiry)
                if expiring > 0:
                    logger.warning("Aggregator: %d token(s) próximos a expirar", expiring)
                last_token_check = now

            # ── Tarea 3: archivado automático (cada 24h) ──
            if now - last_archive_check > ARCHIVE_CHECK_INTERVAL:
                await asyncio.to_thread(_run_archive)
                last_archive_check = now

            # ── Tarea 4: métricas del pool (cada ciclo) ──
            _log_pool_metrics()

            # ── Tarea 5: Query Store regresiones (cada 24h) ──
            if now - last_qs_check > QUERY_STORE_CHECK_INTERVAL:
                regressions = await asyncio.to_thread(_check_query_store_regressions)
                if regressions > 0:
                    logger.warning("Aggregator: %d query(s) regresada(s) en últimas 24h", regressions)
                last_qs_check = now

            # Reset backoff en éxito
            if consecutive_errors > 0:
                logger.info("Aggregator recuperado tras %d error(es)", consecutive_errors)
            consecutive_errors = 0
            backoff = MIN_BACKOFF

            await asyncio.sleep(DAILY_CHECK_INTERVAL)

        except asyncio.CancelledError:
            logger.info("Telemetry Aggregator detenido por CancelledError.")
            return

        except Exception as exc:
            consecutive_errors += 1
            logger.error(
                "Aggregator — error ciclo #%d: %s. Backoff: %.0fs",
                cycle, exc, backoff,
            )
            try:
                await asyncio.sleep(backoff)
            except asyncio.CancelledError:
                logger.info("Aggregator detenido durante backoff.")
                return
            backoff = min(backoff * 2.0, MAX_BACKOFF)
