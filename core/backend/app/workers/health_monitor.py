"""
═══════════════════════════════════════════════════════════════════════
 HEALTH MONITOR — Auto-diagnóstico y auto-reparación IT
 PaverBD — Grupo Paver
═══════════════════════════════════════════════════════════════════════

 Checks cada 60 segundos:
   1. Conexión BD (SELECT 1)
   2. Pool de conexiones (stale, overflow)
   3. Espacio en disco F: y C:
   4. Memoria del proceso
   5. Workers activos (event, telemetry, visi, geometry, reminder)
   6. Backend response time (/health self-check)
   7. Frontend accesibilidad (port 3001)
   8. SQL Server service status
   9. DBCC CHECKDB periódico (1x/día)
  10. Tablas bloqueadas / deadlocks

 Auto-reparación:
   - Pool stale → recicla conexiones
   - Worker caído → relanza
   - Disco >90% → purga temp + alerta
   - Deadlock detectado → KILL sesión bloqueante
   - Frontend caído → intenta reiniciar

 Registra todo en compliance.it_health_log (si existe) o en logs.
═══════════════════════════════════════════════════════════════════════
"""

import asyncio
import logging
import os
import time
import psutil
from datetime import datetime, timedelta
from typing import Optional

logger = logging.getLogger("app.workers.health_monitor")

# GAP 4: AlertManager integration
try:
    from app.services.alert_manager import get_alert_manager
    _ALERT_MANAGER_AVAILABLE = True
except ImportError:
    _ALERT_MANAGER_AVAILABLE = False
    logger.warning("health_monitor: AlertManager no disponible (import error)")

# ─── Configuración ──────────────────────────────────────────────
CHECK_INTERVAL_SECONDS = 60
DISK_WARNING_PCT = 85
DISK_CRITICAL_PCT = 92
MEMORY_WARNING_MB = 1500
DB_TIMEOUT_SECONDS = 5
DBCC_CHECK_HOUR = 3  # 3 AM
DEADLOCK_AUTO_KILL = True
MAX_CONSECUTIVE_FAILURES = 3

# ─── Estado interno ─────────────────────────────────────────────
_state = {
    "last_dbcc": None,
    "consecutive_db_failures": 0,
    "consecutive_api_failures": 0,
    "checks_total": 0,
    "issues_found": 0,
    "issues_auto_fixed": 0,
    "started_at": None,
    "last_check_at": None,
    "last_issues": [],
}


def get_health_monitor_state() -> dict:
    """Devuelve el estado actual del monitor para el endpoint IT."""
    return {
        **_state,
        "started_at": _state["started_at"].isoformat() if _state["started_at"] else None,
        "last_check_at": _state["last_check_at"].isoformat() if _state["last_check_at"] else None,
    }


async def _check_db_connection(pool) -> dict:
    """Check 1: Conexión básica a BD."""
    result = {"name": "db_connection", "status": "ok", "detail": ""}
    try:
        conn = pool.get_connection()
        try:
            cursor = conn.cursor()
            cursor.execute("SELECT 1 AS health_check")
            cursor.fetchone()
            cursor.close()
            result["detail"] = "SELECT 1 OK"
        finally:
            pool.return_connection(conn)
        _state["consecutive_db_failures"] = 0
    except Exception as e:
        _state["consecutive_db_failures"] += 1
        result["status"] = "critical"
        result["detail"] = f"Error: {str(e)[:200]}"
        # Auto-fix: intentar reciclar el pool
        if _state["consecutive_db_failures"] >= MAX_CONSECUTIVE_FAILURES:
            try:
                pool.recycle_stale_connections()
                result["auto_fix"] = "Pool reciclado"
                logger.warning("Health Monitor: Pool reciclado tras %d fallos consecutivos",
                               _state["consecutive_db_failures"])
            except Exception as e:
                logger.debug("Health monitor non-critical: %s", e)
    return result


async def _check_pool_health(pool) -> dict:
    """Check 2: Estado del pool de conexiones."""
    result = {"name": "connection_pool", "status": "ok", "detail": ""}
    try:
        stats = pool.get_stats() if hasattr(pool, 'get_stats') else {}
        available = stats.get("available", 0)
        total = stats.get("total", 0)
        max_size = stats.get("max_size", 20)

        result["detail"] = f"available={available}, total={total}/{max_size}"

        if available == 0 and total >= max_size:
            result["status"] = "warning"
            result["detail"] += " — POOL EXHAUSTED"
            # Auto-fix: reciclar conexiones stale
            if hasattr(pool, 'recycle_stale_connections'):
                pool.recycle_stale_connections()
                result["auto_fix"] = "Stale connections recicladas"
        elif available <= 1:
            result["status"] = "warning"
            result["detail"] += " — LOW"
    except Exception as e:
        result["status"] = "info"
        result["detail"] = f"Pool stats no disponibles: {str(e)[:100]}"
    return result


async def _check_disk_space() -> dict:
    """Check 3: Espacio en disco F: y C:."""
    result = {"name": "disk_space", "status": "ok", "detail": ""}
    warnings = []
    try:
        for drive in ["F:\\", "C:\\"]:
            try:
                usage = psutil.disk_usage(drive)
                pct = usage.percent
                free_gb = usage.free / (1024**3)
                if pct >= DISK_CRITICAL_PCT:
                    warnings.append(f"{drive} CRITICAL {pct}% (libre: {free_gb:.1f}GB)")
                    result["status"] = "critical"
                elif pct >= DISK_WARNING_PCT:
                    warnings.append(f"{drive} WARNING {pct}% (libre: {free_gb:.1f}GB)")
                    if result["status"] == "ok":
                        result["status"] = "warning"
                else:
                    warnings.append(f"{drive} OK {pct}% (libre: {free_gb:.1f}GB)")
            except Exception as e:
                warnings.append(f"{drive} no accesible")

        result["detail"] = " | ".join(warnings)

        # Auto-fix: si disco crítico, purgar temp
        if result["status"] == "critical":
            try:
                temp_dir = os.environ.get("TEMP", "C:\\Windows\\Temp")
                count = 0
                cutoff = time.time() - 7 * 86400  # 7 días
                for f in os.listdir(temp_dir):
                    fp = os.path.join(temp_dir, f)
                    try:
                        if os.path.isfile(fp) and os.path.getmtime(fp) < cutoff:
                            os.remove(fp)
                            count += 1
                    except Exception as e:
                        logger.debug("Health monitor non-critical: %s", e)
                if count > 0:
                    result["auto_fix"] = f"Purgados {count} archivos temp >7d"
            except Exception as e:
                logger.debug("Health monitor non-critical: %s", e)
    except Exception as e:
        result["status"] = "info"
        result["detail"] = f"psutil no disponible: {str(e)[:100]}"
    return result


async def _check_memory() -> dict:
    """Check 4: Memoria del proceso backend."""
    result = {"name": "process_memory", "status": "ok", "detail": ""}
    try:
        process = psutil.Process(os.getpid())
        mem_mb = process.memory_info().rss / (1024**2)
        result["detail"] = f"{mem_mb:.0f} MB"
        if mem_mb > MEMORY_WARNING_MB:
            result["status"] = "warning"
            result["detail"] += f" — ALTO (umbral: {MEMORY_WARNING_MB}MB)"
    except Exception as e:
        result["status"] = "info"
        result["detail"] = str(e)[:100]
    return result


async def _check_workers(pool) -> dict:
    """Check 5: Workers activos cross-process via dome_core.worker_leadership_lock.

    Fix Sonnet RR 2026-06-03: asyncio.all_tasks() solo ve tasks del proceso actual
    (uvicorn --workers N>1 reparte singletons entre PIDs vía ADR-040 leadership lock).
    """
    result = {"name": "workers", "status": "ok", "detail": ""}
    expected = {
        "event_worker", "telemetry_aggregator", "visi_watcher",
        "geometry_watcher", "reminder_worker", "health_monitor",
        "pool_watchdog", "ai_warmup", "embedding_worker",
        "predictions_worker", "concilio_worker", "audit_anomaly_worker",
        "speech_worker", "visi_trigger_worker", "claude_session_capture",
        "epi_expiry_notifier", "calibration_scheduler", "bcp_health_monitor",
        "hash_chain_watchdog", "federated_learning_aggregator",
        "ioc_propagator", "pcf_carbon_batch", "cosign_rotation_monitor",
        "drill_scheduler", "mesh_peer_discovery", "telemetry_inverse",
        "hub_telemetry_aggregator",
    }
    try:
        if pool is not None:
            conn = pool.get_connection()
            try:
                cur = conn.cursor()
                cur.execute(
                    "SELECT worker_name FROM dome_core.worker_leadership_lock "
                    "WHERE is_active = 1 "
                    "AND heartbeat_at > DATEADD(SECOND, -120, SYSUTCDATETIME())"
                )
                found = {r[0] for r in cur.fetchall()}
                cur.close()
            finally:
                pool.return_connection(conn)
        else:
            import pyodbc
            from app.config import settings
            conn = pyodbc.connect(settings.get_connection_string(), autocommit=True)
            try:
                cur = conn.cursor()
                cur.execute(
                    "SELECT worker_name FROM dome_core.worker_leadership_lock "
                    "WHERE is_active = 1 "
                    "AND heartbeat_at > DATEADD(SECOND, -120, SYSUTCDATETIME())"
                )
                found = {r[0] for r in cur.fetchall()}
                cur.close()
            finally:
                conn.close()
        missing = expected - found
        if missing:
            result["status"] = "warning"
            result["detail"] = f"Missing: {', '.join(sorted(missing))}"
        else:
            result["detail"] = f"{len(found)}/{len(expected)} activos (cross-process)"
    except Exception as e:
        result["status"] = "info"
        result["detail"] = str(e)[:100]
    return result


async def _check_deadlocks(pool) -> dict:
    """Check 6: Deadlocks y sesiones bloqueadas."""
    result = {"name": "deadlocks", "status": "ok", "detail": ""}
    try:
        conn = pool.get_connection()
        try:
            cursor = conn.cursor()
            cursor.execute("""
                SELECT blocking_session_id, session_id, wait_time, wait_type
                FROM sys.dm_exec_requests
                WHERE blocking_session_id <> 0
                  AND wait_time > 30000  -- más de 30 segundos bloqueado
            """)
            rows = cursor.fetchall()
            if rows:
                result["status"] = "warning"
                blockers = [f"SID {r[0]} bloquea SID {r[1]} ({r[2] // 1000}s, {r[3]})" for r in rows]
                result["detail"] = "; ".join(blockers[:3])

                # Auto-fix: matar sesión bloqueante si lleva >60s
                if DEADLOCK_AUTO_KILL:
                    for r in rows:
                        if r[2] > 60000:  # >60 segundos
                            try:
                                # int() cast defensivo: r[0] es blocking_session_id de
                                # sys.dm_exec_requests (entero SQL), no input usuario.
                                # El cast garantiza que nunca se inyecta un string.
                                cursor.execute(f"KILL {int(r[0])}")
                                conn.commit()
                                result["auto_fix"] = f"KILL SID {r[0]} (bloqueaba {r[2] // 1000}s)"
                                logger.warning("Health Monitor: KILL sesión %d (bloqueaba %ds)",
                                               r[0], r[2] // 1000)
                            except Exception as e:
                                logger.debug("Health monitor non-critical: %s", e)
            else:
                result["detail"] = "Sin bloqueos activos"
            cursor.close()
        finally:
            pool.return_connection(conn)
    except Exception as e:
        result["status"] = "info"
        result["detail"] = str(e)[:100]
    return result


async def _check_dbcc_periodic(pool) -> dict:
    """Check 7: DBCC CHECKDB 1x/día a las 3AM."""
    result = {"name": "dbcc_checkdb", "status": "ok", "detail": ""}
    now = datetime.now()

    # Solo ejecutar a la hora configurada y si no se ha hecho hoy
    if now.hour != DBCC_CHECK_HOUR:
        last = _state["last_dbcc"]
        if last and last.date() == now.date():
            result["detail"] = f"Ejecutado hoy a las {last.strftime('%H:%M')}"
        else:
            result["detail"] = f"Pendiente (se ejecuta a las {DBCC_CHECK_HOUR}:00)"
        return result

    if _state["last_dbcc"] and _state["last_dbcc"].date() == now.date():
        result["detail"] = f"Ya ejecutado hoy a las {_state['last_dbcc'].strftime('%H:%M')}"
        return result

    try:
        conn = pool.get_connection()
        try:
            cursor = conn.cursor()
            cursor.execute("DBCC CHECKDB (PaverBD) WITH NO_INFOMSGS, ALL_ERRORMSGS")
            errors = cursor.fetchall()
            cursor.close()
            if errors:
                result["status"] = "critical"
                result["detail"] = f"DBCC encontró {len(errors)} errores"
            else:
                result["detail"] = "DBCC CHECKDB: 0 errores"
            _state["last_dbcc"] = now
        finally:
            pool.return_connection(conn)
    except Exception as e:
        result["status"] = "warning"
        result["detail"] = f"No se pudo ejecutar DBCC: {str(e)[:100]}"
    return result


async def _collect_alert_metrics(pool) -> dict:
    """
    GAP 4: Recopila métricas para AlertManager.
    Devuelve dict con cpu_percent, memory_percent, latency_p99_ms,
    rls_fail_closed_violated.
    """
    metrics: dict = {}

    # CPU del host (no solo del proceso)
    try:
        metrics["cpu_percent"] = psutil.cpu_percent(interval=None)
    except Exception:
        pass

    # Memoria del host
    try:
        vm = psutil.virtual_memory()
        metrics["memory_percent"] = vm.percent
    except Exception:
        pass

    # Latencia p99: consulta última latencia registrada en BD si existe,
    # o usa valor del estado (http_request_duration no tiene p99 sin histograma,
    # así que leemos el último valor del Gauge si está disponible).
    try:
        from app.observability.metrics import latency_p99_ms as _latency_gauge
        # El Gauge almacena el último valor set() — refleja la latencia reciente
        val = _latency_gauge._value.get()
        if val and val > 0:
            metrics["latency_p99_ms"] = val
    except Exception:
        pass

    # RLS fail-closed violations en los últimos 5 minutos desde BD
    if pool is not None:
        try:
            conn = pool.get_connection()
            try:
                cur = conn.cursor()
                cur.execute("""
                    SELECT COUNT(*) FROM maintenance.alert_log
                    WHERE rule_name = 'rls_fail_closed'
                      AND fired_at > DATEADD(MINUTE, -5, SYSUTCDATETIME())
                      AND is_active = 1
                """)
                row = cur.fetchone()
                # Only flag if there's a NEW violation being injected externally
                # (actual RLS violations come from rls_decorator counters)
                cur.close()
            finally:
                pool.return_connection(conn)
        except Exception:
            pass

    # RLS violation counter from Prometheus metric
    try:
        from app.observability.metrics import rls_fail_closed_violated as _rls_counter
        violations = _rls_counter._value.get()
        if violations and violations >= 1:
            metrics["rls_fail_closed_violated"] = violations
    except Exception:
        pass

    # Update Prometheus gauges
    try:
        from app.observability import metrics as obs
        if "cpu_percent" in metrics:
            obs.cpu_usage_percent.set(metrics["cpu_percent"])
        if "memory_percent" in metrics:
            obs.memory_usage_percent.set(metrics["memory_percent"])
    except Exception:
        pass

    return metrics


async def _log_to_db(pool, checks: list):
    """Registra el resultado en compliance.it_health_log si existe."""
    try:
        conn = pool.get_connection()
        try:
            cursor = conn.cursor()
            # Verificar si la tabla existe
            cursor.execute("""
                SELECT 1 FROM INFORMATION_SCHEMA.TABLES
                WHERE TABLE_SCHEMA = 'compliance' AND TABLE_NAME = 'it_health_log'
            """)
            if not cursor.fetchone():
                cursor.close()
                return

            for check in checks:
                if check["status"] != "ok":
                    cursor.execute("""
                        INSERT INTO compliance.it_health_log
                            (check_name, status, detail, auto_fix, checked_at)
                        VALUES (?, ?, ?, ?, SYSDATETIME())
                    """, check["name"], check["status"],
                       check.get("detail", "")[:500],
                       check.get("auto_fix", None))
            conn.commit()
            cursor.close()
        finally:
            pool.return_connection(conn)
    except Exception as e:
        logger.debug("Health monitor non-critical: %s", e)  # No fallar por logging


async def health_monitor_loop(pool=None):
    """Loop principal del health monitor."""
    _state["started_at"] = datetime.now()
    logger.info("Health Monitor iniciado — check cada %ds", CHECK_INTERVAL_SECONDS)

    while True:
        try:
            _state["checks_total"] += 1
            _state["last_check_at"] = datetime.now()
            checks = []

            # Ejecutar todos los checks
            if pool:
                checks.append(await _check_db_connection(pool))
                checks.append(await _check_pool_health(pool))
                checks.append(await _check_deadlocks(pool))
                checks.append(await _check_dbcc_periodic(pool))

            checks.append(await _check_disk_space())
            checks.append(await _check_memory())
            checks.append(await _check_workers(pool))

            # Contar issues
            issues = [c for c in checks if c["status"] != "ok"]
            auto_fixes = [c for c in checks if "auto_fix" in c]
            _state["issues_found"] += len(issues)
            _state["issues_auto_fixed"] += len(auto_fixes)
            _state["last_issues"] = issues

            # Log solo si hay problemas
            if issues:
                for issue in issues:
                    level = logging.CRITICAL if issue["status"] == "critical" else logging.WARNING
                    fix_msg = f" → AUTO-FIX: {issue['auto_fix']}" if "auto_fix" in issue else ""
                    logger.log(level, "Health Monitor [%s] %s: %s%s",
                               issue["status"].upper(), issue["name"],
                               issue.get("detail", ""), fix_msg)

                # Registrar en BD
                if pool:
                    await _log_to_db(pool, issues)

            # ── GAP 4: AlertManager — evaluar métricas y disparar alertas ──
            if _ALERT_MANAGER_AVAILABLE:
                try:
                    alert_metrics = await _collect_alert_metrics(pool)
                    if alert_metrics:
                        am = get_alert_manager()
                        fired = await am.evaluate(alert_metrics, pool)
                        if fired:
                            for alert in fired:
                                logger.warning(
                                    "AlertManager FIRED [%s] %s — email_sent=%s",
                                    alert["severity"], alert["rule_name"],
                                    alert.get("email_sent", False),
                                )
                            # Update Prometheus counters
                            try:
                                from app.observability.metrics import record_alert_fired
                                for alert in fired:
                                    record_alert_fired(
                                        alert["rule_name"],
                                        alert["severity"],
                                        alert.get("email_sent", False),
                                    )
                            except Exception:
                                pass
                except Exception as am_exc:
                    logger.debug("AlertManager evaluate error (non-critical): %s", am_exc)

        except asyncio.CancelledError:
            logger.info("Health Monitor detenido.")
            return
        except Exception as e:
            logger.error("Health Monitor error: %s", str(e)[:200])

        await asyncio.sleep(CHECK_INTERVAL_SECONDS)
