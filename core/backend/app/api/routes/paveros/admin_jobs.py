"""
paveros/admin_jobs.py — Jobs administrativos PaverOS (SPs nocturnos expuestos).

Expone los Stored Procedures de mantenimiento nocturno como endpoints REST.
Solo accesibles por usuarios con permiso paveros.admin (security_level >= 4).

Los SPs son invocados manualmente o por scheduler externo (Windows Task Scheduler
o SQL Server Agent). Este endpoint permite disparado manual con trazabilidad completa.

Endpoints:
  POST /paveros/admin/mark-overdue-loans        -> sp_mark_overdue_loans
  POST /paveros/admin/mark-expired-consumables  -> sp_mark_expired_consumables
  POST /paveros/admin/escalate-overdue-requests -> sp_escalate_overdue_requests
"""
import logging
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException

from app.api.dependencies import get_current_user, require_permission
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import AdminJobResponse

logger = logging.getLogger(__name__)
router = APIRouter()

# Nivel de seguridad minimo para ejecutar jobs admin PaverOS
_ADMIN_MIN_SECURITY_LEVEL = 4  # MANAGEMENT


def _check_admin_level(current_user: dict) -> None:
    """Verifica que el usuario tiene nivel de seguridad suficiente para jobs admin."""
    if current_user.get("security_level", 0) < _ADMIN_MIN_SECURITY_LEVEL:
        raise HTTPException(
            status_code=403,
            detail=f"Se requiere security_level >= {_ADMIN_MIN_SECURITY_LEVEL} (MANAGEMENT) "
                   "para ejecutar jobs administrativos PaverOS.",
        )


@router.post(
    "/admin/mark-overdue-loans",
    response_model=AdminJobResponse,
    summary="Marcar prestamos inter-empresa vencidos",
    description=(
        "Ejecuta sp_mark_overdue_loans: actualiza a status='overdue' todos los "
        "prestamos de master.inter_company_loans donde expected_return_date < HOY "
        "y status IN ('approved', 'shipped', 'received'). "
        "Job nocturno habitual; este endpoint permite disparo manual auditado. "
        "Requiere security_level >= 4 (MANAGEMENT)."
    ),
)
@handle_api_error
@catch_api_errors
def mark_overdue_loans(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("paveros.admin")),
):
    """Ejecuta sp_mark_overdue_loans y devuelve filas afectadas."""
    _check_admin_level(current_user)
    result = db.execute_query("EXEC master.sp_mark_overdue_loans")

    rows_affected = 0
    if result and isinstance(result, list) and result[0]:
        rows_affected = result[0].get("rows_affected", 0) or 0

    logger.info(
        "sp_mark_overdue_loans ejecutado por %s — %d filas afectadas",
        current_user.get("staff_id"),
        rows_affected,
    )
    return AdminJobResponse(
        job="sp_mark_overdue_loans",
        rows_affected=rows_affected,
        executed_at=datetime.now(timezone.utc),
        status="ok",
    )


@router.post(
    "/admin/mark-expired-consumables",
    response_model=AdminJobResponse,
    summary="Marcar lotes de consumibles caducados",
    description=(
        "Ejecuta sp_mark_expired_consumables: actualiza a lifecycle_status='caducado' "
        "todos los lotes de master.consumable_batches donde expiry_date < HOY "
        "y lifecycle_status IN ('recibido', 'abierto'). "
        "El trigger tr_prevent_use_of_expired_consumable bloquea en BD el uso "
        "de lotes caducados, pero este job los marca proactivamente. "
        "Requiere security_level >= 4 (MANAGEMENT)."
    ),
)
@handle_api_error
@catch_api_errors
def mark_expired_consumables(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("paveros.admin")),
):
    """Ejecuta sp_mark_expired_consumables y devuelve filas afectadas."""
    _check_admin_level(current_user)
    result = db.execute_query("EXEC master.sp_mark_expired_consumables")

    rows_affected = 0
    if result and isinstance(result, list) and result[0]:
        rows_affected = result[0].get("rows_affected", 0) or 0

    logger.info(
        "sp_mark_expired_consumables ejecutado por %s — %d filas afectadas",
        current_user.get("staff_id"),
        rows_affected,
    )
    return AdminJobResponse(
        job="sp_mark_expired_consumables",
        rows_affected=rows_affected,
        executed_at=datetime.now(timezone.utc),
        status="ok",
    )


@router.post(
    "/admin/escalate-overdue-requests",
    response_model=AdminJobResponse,
    summary="Escalar solicitudes de dato maestro no resueltas en SLA",
    description=(
        "Ejecuta sp_escalate_overdue_requests: identifica solicitudes en "
        "master.master_data_requests con status=pending/in_review que superan "
        "el SLA de 15 minutos definido en master.notification_routes y reescala "
        "a nivel superior (correo, Teams, in-app). "
        "Requiere security_level >= 4 (MANAGEMENT)."
    ),
)
@handle_api_error
@catch_api_errors
def escalate_overdue_requests(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("paveros.admin")),
):
    """Ejecuta sp_escalate_overdue_requests y devuelve filas escaladas."""
    _check_admin_level(current_user)
    result = db.execute_query("EXEC master.sp_escalate_overdue_requests")

    rows_affected = 0
    if result and isinstance(result, list) and result[0]:
        rows_affected = result[0].get("rows_affected", 0) or 0

    logger.info(
        "sp_escalate_overdue_requests ejecutado por %s — %d solicitudes escaladas",
        current_user.get("staff_id"),
        rows_affected,
    )
    return AdminJobResponse(
        job="sp_escalate_overdue_requests",
        rows_affected=rows_affected,
        executed_at=datetime.now(timezone.utc),
        status="ok",
        detail=f"{rows_affected} solicitudes reescaladas a nivel superior.",
    )
