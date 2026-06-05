"""
═══════════════════════════════════════════════════════════════════════
 MAINTENANCE SCHEDULER WORKER — Programa Mantenimiento PaverOS (T73)
 PaverOS V712 fase BASELINE (2026-06-03)
═══════════════════════════════════════════════════════════════════════

 Problema que resuelve:
   V712 crea ops.maintenance_history + 5 SPs STUB (sp_maint_daily/weekly/
   monthly/quarterly/annual), pero sin worker que los invoque a la hora
   correcta los SPs nunca ejecutan. Director T73 "programa de mantenimiento
   para garantizar higiene y velocidad 50 años PGO".

 Solución estructural (cero parches, mirror exacto patrón stt_worker.py):
   Worker asyncio polling que cada SCHEDULER_INTERVAL_S segundos:
     1. Determina si toca daily/weekly/monthly/quarterly/annual según hora
        local (Europe/Madrid) y último run.
     2. Si toca, EXEC dbo.sp_maint_<frequency> con timeout grande (4h).
     3. Si falla, INSERT explícito en ops.maintenance_history success=0
        + log + alerta nexus.event_bus (best-effort).

 Lógica de scheduling (sin APScheduler):
     daily      → 03:00 local cada dia
     weekly     → domingo 02:00
     monthly    → primer domingo del mes 01:00
     quarterly  → primer domingo del trimestre 00:30
     annual     → 1 enero 00:00

 Tolerancia: dispara cuando hora_local >= hora_objetivo Y no hay ejecucion
 success=1 en la ventana esperada (24h, 7d, 28d, 90d, 365d respectivamente).
 Asi sobrevivimos a un reboot o caida del worker durante la ventana.

 Patrones obligatorios (memorias):
   - pyodbc.connect DEDICATED (NO pool) — feedback_pool_connection_dedicated_waitfor
   - SET XACT_ABORT ON antes operaciones criticas
   - Backoff exponencial si fallo BD (30s → 300s)
   - Logging coherente con resto workers (logger "app.workers.maintenance_scheduler")
   - Task name = "maintenance_scheduler" (dome_core.worker_leadership_lock — ADR-040)
   - Graceful shutdown via CancelledError (FastAPI lifespan)

 Configuración env (con defaults):
   MAINT_SCHEDULER_ENABLED=true          (false para deshabilitar)
   MAINT_SCHEDULER_INTERVAL_S=60         (segundos entre checks)
   MAINT_DAILY_HOUR=3                    (0-23, hora local)
   MAINT_WEEKLY_HOUR=2                   (domingo)
   MAINT_MONTHLY_HOUR=1                  (primer domingo del mes)
   MAINT_QUARTERLY_HOUR=0                (primer domingo del trimestre)
   MAINT_ANNUAL_HOUR=0                   (1 enero)
   MAINT_SP_TIMEOUT_S=14400              (4 horas)
═══════════════════════════════════════════════════════════════════════
"""

import asyncio
import logging
import os
from datetime import datetime, timedelta, timezone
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

logger = logging.getLogger("app.workers.maintenance_scheduler")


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

MAINT_SCHEDULER_ENABLED: bool = _env_bool("MAINT_SCHEDULER_ENABLED", True)
SCHEDULER_INTERVAL_S: int = _env_int("MAINT_SCHEDULER_INTERVAL_S", 60)
MAINT_DAILY_HOUR: int = _env_int("MAINT_DAILY_HOUR", 3)
MAINT_WEEKLY_HOUR: int = _env_int("MAINT_WEEKLY_HOUR", 2)
MAINT_MONTHLY_HOUR: int = _env_int("MAINT_MONTHLY_HOUR", 1)
MAINT_QUARTERLY_HOUR: int = _env_int("MAINT_QUARTERLY_HOUR", 0)
MAINT_ANNUAL_HOUR: int = _env_int("MAINT_ANNUAL_HOUR", 0)
MAINT_SP_TIMEOUT_S: int = _env_int("MAINT_SP_TIMEOUT_S", 14400)  # 4 horas

_MIN_BACKOFF_S: float = 30.0
_MAX_BACKOFF_S: float = 300.0
_QUERY_TIMEOUT_S: float = 35.0  # > pool_checkout 30s + buffer 5s

_FREQUENCIES = ("daily", "weekly", "monthly", "quarterly", "annual")


# ── Conexión dedicada (NO pool) ──────────────────────────────────────────────
# FIX P0 (feedback_pool_connection_dedicated_waitfor): operaciones de BD del
# worker corren sobre conexion propia para no acaparar pool. Persistente,
# autocommit, admin context fijado post-connect.

_dedicated_conn: Optional[pyodbc.Connection] = None


def _get_conn() -> pyodbc.Connection:
    """Devuelve la conexion dedicada del scheduler (crea si no existe o murio)."""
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
        # V703: admin bypass — sin middleware en conexion dedicada.
        set_admin_session_context(_dedicated_conn)
        logger.info("Maintenance scheduler: conexion DEDICADA creada (fuera del pool).")
    return _dedicated_conn


def _reset_conn() -> None:
    global _dedicated_conn
    try:
        if _dedicated_conn is not None:
            _dedicated_conn.close()
    except Exception:
        pass
    _dedicated_conn = None


# ── Helpers scheduling ───────────────────────────────────────────────────────


def _now_local() -> datetime:
    """Devuelve datetime local del sistema (Europe/Madrid en prod).

    Usamos tz-naive (datetime.now()) para alinear con hora del SO host,
    igual que SQL Server SYSUTCDATETIME vs GETDATE. La hora del SO debe
    estar bien configurada (NTP) — INV externo.
    """
    return datetime.now()


def _last_success(frequency: str) -> Optional[datetime]:
    """Devuelve started_at del ultimo run success=1 de una frecuencia, o None.

    SQL: SELECT TOP 1 started_at FROM ops.maintenance_history
         WHERE frequency = ? AND success = 1 ORDER BY started_at DESC.
    """
    sql = (
        "SELECT TOP (1) started_at FROM ops.maintenance_history "
        "WHERE frequency = ? AND success = 1 "
        "ORDER BY started_at DESC;"
    )
    conn = _get_conn()
    cur = conn.cursor()
    try:
        cur.execute(sql, (frequency,))
        row = cur.fetchone()
        if row is None or row[0] is None:
            return None
        ts = row[0]
        # pyodbc devuelve datetime tz-naive UTC. Normalizamos a aware UTC.
        if ts.tzinfo is None:
            ts = ts.replace(tzinfo=timezone.utc)
        return ts
    finally:
        cur.close()


def _is_first_sunday_of_month(d: datetime) -> bool:
    """Primer domingo del mes: weekday()==6 (sunday) y day <= 7."""
    return d.weekday() == 6 and d.day <= 7


def _is_first_sunday_of_quarter(d: datetime) -> bool:
    """Primer domingo del trimestre: primer domingo de enero/abril/julio/octubre."""
    if d.month not in (1, 4, 7, 10):
        return False
    return _is_first_sunday_of_month(d)


def _is_new_year_day(d: datetime) -> bool:
    return d.month == 1 and d.day == 1


def _hours_since(ts: Optional[datetime], now_utc: datetime) -> float:
    if ts is None:
        return float("inf")
    if ts.tzinfo is None:
        ts = ts.replace(tzinfo=timezone.utc)
    delta = now_utc - ts
    return delta.total_seconds() / 3600.0


def _should_run(frequency: str, now_local: datetime, last_success: Optional[datetime]) -> bool:
    """Decide si toca ejecutar una frecuencia dada.

    Criterios:
      - daily      → hora_local >= MAINT_DAILY_HOUR y han pasado >=20h desde
                     ultimo success.
      - weekly     → domingo + hora_local >= MAINT_WEEKLY_HOUR y >=6 dias.
      - monthly    → primer domingo del mes + hora >= MAINT_MONTHLY_HOUR y >=20 dias.
      - quarterly  → primer domingo del trimestre + hora >= MAINT_QUARTERLY_HOUR y >=80 dias.
      - annual     → 1 enero + hora >= MAINT_ANNUAL_HOUR y >=350 dias.

    Tolerancia: si el worker estuvo caido durante la ventana ideal, ejecuta
    en el siguiente check disponible (no se pierde la cadencia).
    """
    now_utc = datetime.now(timezone.utc)
    hours_ago = _hours_since(last_success, now_utc)

    if frequency == "daily":
        return now_local.hour >= MAINT_DAILY_HOUR and hours_ago >= 20.0

    if frequency == "weekly":
        is_sunday = now_local.weekday() == 6
        return is_sunday and now_local.hour >= MAINT_WEEKLY_HOUR and hours_ago >= 6 * 24

    if frequency == "monthly":
        return (
            _is_first_sunday_of_month(now_local)
            and now_local.hour >= MAINT_MONTHLY_HOUR
            and hours_ago >= 20 * 24
        )

    if frequency == "quarterly":
        return (
            _is_first_sunday_of_quarter(now_local)
            and now_local.hour >= MAINT_QUARTERLY_HOUR
            and hours_ago >= 80 * 24
        )

    if frequency == "annual":
        return (
            _is_new_year_day(now_local)
            and now_local.hour >= MAINT_ANNUAL_HOUR
            and hours_ago >= 350 * 24
        )

    return False


def _next_run_estimates(now_local: datetime) -> dict:
    """Devuelve dict {frequency: datetime_proxima_ventana_local} para visibilidad UI.

    Estimacion conservadora: cuando se abriria la siguiente ventana si hoy
    fuera el dia esperado. No considera last_success — eso lo hace _should_run.
    """
    est: dict = {}

    # daily — proximo dia a MAINT_DAILY_HOUR
    daily = now_local.replace(hour=MAINT_DAILY_HOUR, minute=0, second=0, microsecond=0)
    if daily <= now_local:
        daily += timedelta(days=1)
    est["daily"] = daily

    # weekly — proximo domingo a MAINT_WEEKLY_HOUR
    days_until_sunday = (6 - now_local.weekday()) % 7
    weekly = now_local.replace(hour=MAINT_WEEKLY_HOUR, minute=0, second=0, microsecond=0)
    weekly = weekly + timedelta(days=days_until_sunday)
    if weekly <= now_local:
        weekly += timedelta(days=7)
    est["weekly"] = weekly

    # monthly — primer domingo del mes proximo
    monthly = _first_sunday_after(now_local, MAINT_MONTHLY_HOUR)
    est["monthly"] = monthly

    # quarterly — primer domingo del proximo trimestre
    quarterly = _first_sunday_of_next_quarter(now_local, MAINT_QUARTERLY_HOUR)
    est["quarterly"] = quarterly

    # annual — 1 enero proximo
    year = now_local.year + (0 if (now_local.month, now_local.day) < (1, 1) else 1)
    annual = datetime(year + (1 if now_local.month > 1 or now_local.day >= 1 else 0), 1, 1,
                      MAINT_ANNUAL_HOUR, 0, 0)
    if annual <= now_local:
        annual = datetime(now_local.year + 1, 1, 1, MAINT_ANNUAL_HOUR, 0, 0)
    est["annual"] = annual

    return est


def _first_sunday_after(d: datetime, hour: int) -> datetime:
    """Calcula el primer domingo del mes igual o siguiente al de d, a la hora indicada."""
    # Empezamos en el primer dia del mes actual.
    candidate = d.replace(day=1, hour=hour, minute=0, second=0, microsecond=0)
    # Avanzar hasta domingo.
    while candidate.weekday() != 6:
        candidate += timedelta(days=1)
    if candidate <= d:
        # Saltar al primer dia del mes siguiente.
        if candidate.month == 12:
            candidate = candidate.replace(year=candidate.year + 1, month=1, day=1)
        else:
            candidate = candidate.replace(month=candidate.month + 1, day=1)
        while candidate.weekday() != 6:
            candidate += timedelta(days=1)
    return candidate


def _first_sunday_of_next_quarter(d: datetime, hour: int) -> datetime:
    """Primer domingo del proximo trimestre que comienza en enero/abril/julio/octubre."""
    quarter_months = (1, 4, 7, 10)
    year = d.year
    next_month = None
    for m in quarter_months:
        candidate = datetime(year, m, 1, hour, 0, 0)
        # Avanza al primer domingo
        while candidate.weekday() != 6:
            candidate += timedelta(days=1)
        if candidate > d:
            next_month = candidate
            break
    if next_month is None:
        # Saltar al primer trimestre del año siguiente
        candidate = datetime(year + 1, 1, 1, hour, 0, 0)
        while candidate.weekday() != 6:
            candidate += timedelta(days=1)
        next_month = candidate
    return next_month


# ── BD ops ───────────────────────────────────────────────────────────────────


def _exec_sp_maint(frequency: str) -> Tuple[bool, str]:
    """Ejecuta dbo.sp_maint_<frequency>. Retorna (ok, mensaje).

    El SP gestiona internamente su propio TRY/CATCH y INSERT en
    ops.maintenance_history. Si lanza excepcion, registramos un row
    de fallback explicito.
    """
    sp_name = f"dbo.sp_maint_{frequency}"
    conn = _get_conn()
    cur = conn.cursor()
    try:
        cur.execute(f"SET XACT_ABORT ON; EXEC {sp_name};")
        # Drenar resultsets si los hay
        while cur.nextset():
            pass
        return True, f"OK {sp_name}"
    except Exception as exc:
        return False, f"{type(exc).__name__}: {str(exc)[:300]}"
    finally:
        cur.close()


def _log_failure(frequency: str, error_message: str) -> None:
    """Inserta row de fallback success=0 si el SP no llego a registrarlo.

    Util cuando la conexion se rompe antes de que el SP haga INSERT.
    Best-effort: si tambien falla, solo loggea.
    """
    sql = (
        "INSERT INTO ops.maintenance_history "
        "(frequency, task_code, started_at, finished_at, duration_ms, success, "
        " output_summary, error_message, executed_by) "
        "VALUES (?, NULL, SYSUTCDATETIME(), SYSUTCDATETIME(), 0, 0, "
        " N'maintenance_scheduler fallback log', ?, SUSER_SNAME());"
    )
    try:
        conn = _get_conn()
        cur = conn.cursor()
        try:
            cur.execute(sql, (frequency, error_message[:4000]))
        finally:
            cur.close()
    except Exception:
        logger.exception("Maintenance scheduler: doble fallo registrando fail %s", frequency)


def _emit_event_bus_alert(frequency: str, error_message: str) -> None:
    """Best-effort: emite alerta a nexus.event_bus. No critico si falla."""
    sql = (
        "IF OBJECT_ID(N'nexus.event_bus', N'U') IS NOT NULL "
        "INSERT INTO nexus.event_bus (event_type, payload, severity, created_at, created_by) "
        "VALUES (N'maintenance.failure', ?, N'high', SYSUTCDATETIME(), SUSER_SNAME());"
    )
    payload = (
        '{"frequency":"' + frequency + '","error":"'
        + error_message.replace('"', "'").replace("\n", " ")[:300] + '"}'
    )
    try:
        conn = _get_conn()
        cur = conn.cursor()
        try:
            cur.execute(sql, (payload,))
        finally:
            cur.close()
    except Exception:
        logger.debug("Maintenance scheduler: nexus.event_bus alert no enviada (tabla ausente o error)")


# ── Procesamiento por frecuencia ─────────────────────────────────────────────


async def _process_frequency(frequency: str) -> bool:
    """Decide y ejecuta una frecuencia si toca. Retorna True si dispara, False si skip."""
    last = await asyncio.to_thread(_last_success, frequency)
    now_local = _now_local()
    if not _should_run(frequency, now_local, last):
        return False

    logger.info(
        "Maintenance scheduler: TOCA %s (now=%s, last_success=%s).",
        frequency, now_local.isoformat(), last.isoformat() if last else "never",
    )

    try:
        ok, msg = await asyncio.wait_for(
            asyncio.to_thread(_exec_sp_maint, frequency),
            timeout=float(MAINT_SP_TIMEOUT_S),
        )
        if ok:
            logger.info("Maintenance scheduler: %s SUCCESS (%s).", frequency, msg)
            return True
        logger.error("Maintenance scheduler: %s FAILED: %s", frequency, msg)
        await asyncio.to_thread(_log_failure, frequency, msg)
        await asyncio.to_thread(_emit_event_bus_alert, frequency, msg)
        return True
    except asyncio.TimeoutError:
        msg = f"sp_maint_{frequency} TIMEOUT (> {MAINT_SP_TIMEOUT_S}s)"
        logger.error("Maintenance scheduler: %s", msg)
        await asyncio.to_thread(_log_failure, frequency, msg)
        await asyncio.to_thread(_emit_event_bus_alert, frequency, msg)
        return True
    except Exception as exc:
        msg = f"{type(exc).__name__}: {str(exc)[:300]}"
        logger.exception("Maintenance scheduler: %s excepcion inesperada", frequency)
        await asyncio.to_thread(_log_failure, frequency, msg)
        await asyncio.to_thread(_emit_event_bus_alert, frequency, msg)
        return True


# ── Loop principal ───────────────────────────────────────────────────────────


async def maintenance_scheduler_loop() -> None:
    """Loop asyncio infinito que dispara sp_maint_<frequency> cuando toca.

    Sale limpiamente con CancelledError (shutdown FastAPI). El leadership lock
    ADR-040 lo gestiona el caller (main.py acquire_worker_leadership("maintenance_scheduler")).
    """
    if not MAINT_SCHEDULER_ENABLED:
        logger.info(
            "Maintenance scheduler DESACTIVADO (MAINT_SCHEDULER_ENABLED=false). "
            "ops.maintenance_history no recibira ejecuciones automaticas."
        )
        return

    logger.info(
        "Maintenance scheduler iniciado — daily=%02d:00 weekly=Sun_%02d:00 "
        "monthly=1erSun_%02d:00 quarterly=Q1erSun_%02d:00 annual=01-01_%02d:00 "
        "interval=%ds sp_timeout=%ds",
        MAINT_DAILY_HOUR, MAINT_WEEKLY_HOUR, MAINT_MONTHLY_HOUR,
        MAINT_QUARTERLY_HOUR, MAINT_ANNUAL_HOUR,
        SCHEDULER_INTERVAL_S, MAINT_SP_TIMEOUT_S,
    )

    consecutive_errors: int = 0
    backoff: float = _MIN_BACKOFF_S
    cycle: int = 0

    try:
        while True:
            cycle += 1
            try:
                triggered = []
                for freq in _FREQUENCIES:
                    try:
                        if await _process_frequency(freq):
                            triggered.append(freq)
                    except asyncio.CancelledError:
                        raise
                    except Exception:
                        logger.exception(
                            "Maintenance scheduler: error procesando %s ciclo #%d",
                            freq, cycle,
                        )

                if triggered:
                    logger.info(
                        "Maintenance scheduler [ciclo #%d]: disparadas=%s",
                        cycle, triggered,
                    )

                consecutive_errors = 0
                backoff = _MIN_BACKOFF_S
                await asyncio.sleep(SCHEDULER_INTERVAL_S)

            except asyncio.CancelledError:
                raise

            except pyodbc.Error as exc:
                consecutive_errors += 1
                logger.warning(
                    "Maintenance scheduler: pyodbc error ciclo #%d (%d consecutivos): %s. Reset conn.",
                    cycle, consecutive_errors, exc,
                )
                _reset_conn()
                await asyncio.sleep(backoff)
                backoff = min(backoff * 2.0, _MAX_BACKOFF_S)

            except Exception as exc:
                consecutive_errors += 1
                logger.exception(
                    "Maintenance scheduler: error ciclo #%d (%d consecutivos): %s",
                    cycle, consecutive_errors, exc,
                )
                await asyncio.sleep(backoff)
                backoff = min(backoff * 2.0, _MAX_BACKOFF_S)

    except asyncio.CancelledError:
        logger.info("Maintenance scheduler: shutdown limpio (CancelledError).")
        _reset_conn()
        raise
