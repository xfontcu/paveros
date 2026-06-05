"""
Maintenance Scheduler Routes
PaverOS V712 - Endpoints REST sobre ops.maintenance_history (task #73)

Endpoints:
  GET    /maintenance/history?limit=50      ultimas ejecuciones
  GET    /maintenance/upcoming              proximas ventanas 7d (calc dinamico)
  POST   /maintenance/run/{frequency}       trigger manual (admin-only sec_level>=4)
  GET    /maintenance/status                ultimo por frecuencia

Patron espejo stt.py / workers_health.py.
RLS no aplica (system-wide table).
Auth via Depends(get_current_user) + require_security_level para POST.
"""
import logging
from datetime import datetime, timezone
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.api.dependencies import get_current_user, require_security_level
from app.database import Database, get_db
from app.schemas.maintenance_schemas import (
    VALID_FREQUENCIES,
    MaintenanceErrorResponse,
    MaintenanceHistoryItem,
    MaintenanceRunResponse,
    MaintenanceStatusSummary,
    MaintenanceUpcomingItem,
)

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/maintenance", tags=["Maintenance"])

# ── Constantes ──────────────────────────────────────────────────────────────
_MAX_HISTORY_LIMIT = 500
_DEFAULT_HISTORY_LIMIT = 50


# ── Helper: calcular proxima ventana ────────────────────────────────────────


def _next_run_for(frequency: str, now_local: datetime) -> datetime:
    """Calcula proxima ventana programada local para una frecuencia.

    Mirror de maintenance_scheduler._next_run_estimates pero standalone para
    no acoplar route → worker (evita import circular si worker no cargado).
    """
    from datetime import timedelta

    # Default hours (los reales estan en worker via env)
    import os

    def _h(key: str, default: int) -> int:
        try:
            return int(os.environ.get(key, str(default)))
        except (ValueError, TypeError):
            return default

    MAINT_DAILY_HOUR = _h("MAINT_DAILY_HOUR", 3)
    MAINT_WEEKLY_HOUR = _h("MAINT_WEEKLY_HOUR", 2)
    MAINT_MONTHLY_HOUR = _h("MAINT_MONTHLY_HOUR", 1)
    MAINT_QUARTERLY_HOUR = _h("MAINT_QUARTERLY_HOUR", 0)
    MAINT_ANNUAL_HOUR = _h("MAINT_ANNUAL_HOUR", 0)

    if frequency == "daily":
        candidate = now_local.replace(hour=MAINT_DAILY_HOUR, minute=0, second=0, microsecond=0)
        if candidate <= now_local:
            candidate += timedelta(days=1)
        return candidate

    if frequency == "weekly":
        days_until_sunday = (6 - now_local.weekday()) % 7
        candidate = now_local.replace(hour=MAINT_WEEKLY_HOUR, minute=0, second=0, microsecond=0)
        candidate = candidate + timedelta(days=days_until_sunday)
        if candidate <= now_local:
            candidate += timedelta(days=7)
        return candidate

    if frequency == "monthly":
        # Primer domingo del mes actual o siguiente
        candidate = now_local.replace(day=1, hour=MAINT_MONTHLY_HOUR, minute=0, second=0, microsecond=0)
        while candidate.weekday() != 6:
            candidate += timedelta(days=1)
        if candidate <= now_local:
            if candidate.month == 12:
                candidate = candidate.replace(year=candidate.year + 1, month=1, day=1)
            else:
                candidate = candidate.replace(month=candidate.month + 1, day=1)
            while candidate.weekday() != 6:
                candidate += timedelta(days=1)
        return candidate

    if frequency == "quarterly":
        quarter_months = (1, 4, 7, 10)
        year = now_local.year
        for m in quarter_months:
            candidate = datetime(year, m, 1, MAINT_QUARTERLY_HOUR, 0, 0)
            while candidate.weekday() != 6:
                candidate += timedelta(days=1)
            if candidate > now_local:
                return candidate
        # Saltar al primer trimestre del año siguiente
        candidate = datetime(year + 1, 1, 1, MAINT_QUARTERLY_HOUR, 0, 0)
        while candidate.weekday() != 6:
            candidate += timedelta(days=1)
        return candidate

    if frequency == "annual":
        candidate = datetime(now_local.year + 1, 1, 1, MAINT_ANNUAL_HOUR, 0, 0)
        if candidate <= now_local:
            candidate = datetime(now_local.year + 2, 1, 1, MAINT_ANNUAL_HOUR, 0, 0)
        return candidate

    raise ValueError(f"frequency invalida: {frequency!r}")


def _overdue_for(frequency: str, last_success: Optional[datetime], now_utc: datetime) -> bool:
    """True si la ventana esperada ya paso y no hay success reciente."""
    if last_success is None:
        return True
    if last_success.tzinfo is None:
        last_success = last_success.replace(tzinfo=timezone.utc)
    hours_ago = (now_utc - last_success).total_seconds() / 3600.0
    thresholds = {
        "daily": 26.0,
        "weekly": 8 * 24.0,
        "monthly": 32 * 24.0,
        "quarterly": 100 * 24.0,
        "annual": 380 * 24.0,
    }
    return hours_ago > thresholds.get(frequency, float("inf"))


# ── GET /maintenance/history ────────────────────────────────────────────────


@router.get(
    "/history",
    response_model=List[MaintenanceHistoryItem],
    summary="Ultimas ejecuciones del scheduler",
    responses={
        401: {"model": MaintenanceErrorResponse, "description": "No autenticado"},
        500: {"model": MaintenanceErrorResponse, "description": "Error BD"},
    },
)
async def list_history(
    limit: int = Query(_DEFAULT_HISTORY_LIMIT, ge=1, le=_MAX_HISTORY_LIMIT),
    frequency: Optional[str] = Query(None, description="Filtrar por frequency"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> List[MaintenanceHistoryItem]:
    """Devuelve las ultimas N ejecuciones ordenadas por started_at DESC."""

    if frequency is not None and frequency not in VALID_FREQUENCIES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"frequency invalida {frequency!r}. Permitidas: {VALID_FREQUENCIES}",
        )

    sql_parts = [
        "SELECT TOP (?) maint_id, frequency, task_code, started_at, finished_at, "
        "duration_ms, success, rows_affected, output_summary, error_message, executed_by ",
        "FROM ops.maintenance_history ",
    ]
    params: list = [limit]

    if frequency is not None:
        sql_parts.append("WHERE frequency = ? ")
        params.append(frequency)

    sql_parts.append("ORDER BY started_at DESC")
    sql = "".join(sql_parts)

    rows = db.execute_query(sql, params)
    return [MaintenanceHistoryItem(**dict(r)) for r in rows]


# ── GET /maintenance/upcoming ───────────────────────────────────────────────


@router.get(
    "/upcoming",
    response_model=List[MaintenanceUpcomingItem],
    summary="Proximas ventanas programadas (calculadas dinamicamente)",
)
async def list_upcoming(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> List[MaintenanceUpcomingItem]:
    """Devuelve un item por frequency con la proxima ventana programada.

    Calcula dinamicamente segun hora local del servidor + MAINT_*_HOUR env.
    overdue=True si la ventana esperada ya paso y no hay success.
    """
    now_local = datetime.now()
    now_utc = datetime.now(timezone.utc)

    sql = (
        "SELECT frequency, MAX(started_at) AS last_success_at "
        "FROM ops.maintenance_history "
        "WHERE success = 1 "
        "GROUP BY frequency"
    )
    rows = db.execute_query(sql, [])
    last_by_freq = {dict(r)["frequency"]: dict(r).get("last_success_at") for r in rows}

    items: List[MaintenanceUpcomingItem] = []
    for freq in VALID_FREQUENCIES:
        last = last_by_freq.get(freq)
        items.append(MaintenanceUpcomingItem(
            frequency=freq,
            next_run_at=_next_run_for(freq, now_local),
            overdue=_overdue_for(freq, last, now_utc),
            last_success_at=last,
        ))
    return items


# ── POST /maintenance/run/{frequency} ───────────────────────────────────────


@router.post(
    "/run/{frequency}",
    response_model=MaintenanceRunResponse,
    status_code=status.HTTP_202_ACCEPTED,
    summary="Trigger manual de mantenimiento (admin-only sec_level>=4)",
    responses={
        400: {"model": MaintenanceErrorResponse, "description": "frequency invalida"},
        401: {"model": MaintenanceErrorResponse, "description": "No autenticado"},
        403: {"model": MaintenanceErrorResponse, "description": "Permisos insuficientes (requiere sec_level>=4)"},
        500: {"model": MaintenanceErrorResponse, "description": "Error BD"},
    },
)
async def run_maintenance(
    frequency: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
) -> MaintenanceRunResponse:
    """Dispara manualmente sp_maint_<frequency>.

    Requiere security_level >= 4 (MANAGEMENT). Ejecuta sincrono (blocking) y
    devuelve resumen. Si el SP tarda mucho, el cliente debe esperar.
    """
    if frequency not in VALID_FREQUENCIES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"frequency invalida {frequency!r}. Permitidas: {VALID_FREQUENCIES}",
        )

    sp_name = f"dbo.sp_maint_{frequency}"
    triggered_at = datetime.now(timezone.utc)

    try:
        db.execute_non_query(f"SET XACT_ABORT ON; EXEC {sp_name};", [])
        detail = f"{sp_name} ejecutado OK sincrono."
    except Exception as exc:
        logger.exception("maintenance.run %s FAILED: %s", sp_name, exc)
        # El SP registra fallo en ops.maintenance_history por su propio TRY/CATCH.
        # Aqui propagamos 500 para que el cliente sepa que algo paso.
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Error ejecutando {sp_name}: {type(exc).__name__}: {str(exc)[:200]}",
        )

    return MaintenanceRunResponse(
        frequency=frequency,
        triggered_at=triggered_at,
        triggered_by=current_user.get("email", "unknown"),
        sp_name=sp_name,
        detail=detail,
    )


# ── GET /maintenance/status ─────────────────────────────────────────────────


@router.get(
    "/status",
    response_model=List[MaintenanceStatusSummary],
    summary="Ultimo intento + ultimo success por frecuencia",
)
async def get_status(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> List[MaintenanceStatusSummary]:
    """Devuelve un item por frequency con ultimo intento y ultimo success.

    Util para dashboard: detectar red/yellow/green inmediato.
    """
    # Ultimo intento (cualquier success) por frecuencia
    sql_last_attempt = (
        "WITH r AS ( "
        "  SELECT frequency, started_at, success, duration_ms, error_message, "
        "         ROW_NUMBER() OVER (PARTITION BY frequency ORDER BY started_at DESC) AS rn "
        "  FROM ops.maintenance_history "
        ") "
        "SELECT frequency, started_at, success, duration_ms, error_message "
        "FROM r WHERE rn = 1"
    )
    rows_attempt = db.execute_query(sql_last_attempt, [])
    attempt_by_freq = {dict(r)["frequency"]: dict(r) for r in rows_attempt}

    # Ultimo success por frecuencia
    sql_last_success = (
        "SELECT frequency, MAX(started_at) AS last_success_at "
        "FROM ops.maintenance_history "
        "WHERE success = 1 "
        "GROUP BY frequency"
    )
    rows_succ = db.execute_query(sql_last_success, [])
    succ_by_freq = {dict(r)["frequency"]: dict(r).get("last_success_at") for r in rows_succ}

    items: List[MaintenanceStatusSummary] = []
    for freq in VALID_FREQUENCIES:
        attempt = attempt_by_freq.get(freq)
        items.append(MaintenanceStatusSummary(
            frequency=freq,
            last_run_at=attempt.get("started_at") if attempt else None,
            last_success_at=succ_by_freq.get(freq),
            last_success=bool(attempt.get("success")) if attempt else None,
            last_duration_ms=attempt.get("duration_ms") if attempt else None,
            last_error_message=attempt.get("error_message") if attempt else None,
        ))
    return items
