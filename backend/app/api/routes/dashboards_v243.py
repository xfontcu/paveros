"""
Dashboards V243 Router — PaverBD Sprint 3
7 vistas de dashboard por rol fractal + alertas activas + compliance fractal.
Acceso controlado por security_level según rol.
"""
import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from typing import Optional
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


def _require_level(min_level: int):
    """Factory: dependencia que exige security_level >= min_level."""
    def _dep(user: dict = Depends(get_current_user)) -> dict:
        if user.get("security_level", 0) < min_level:
            raise HTTPException(
                403,
                f"Nivel de seguridad insuficiente: requiere L{min_level}, tienes L{user.get('security_level', 0)}",
            )
        return user
    return _dep


# ══════════════════════════════════════════════════════════════════════════════
# DASHBOARDS POR ROL
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/role/operator")
@catch_api_errors
def dashboard_operator(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Dashboard del operario: KPIs personales de la sesión actual.

    Filtrado por staff_id del usuario autenticado via SESSION_CONTEXT (RLS).
    """
    return db.execute_query(
        "SELECT * FROM nexus.v_dashboard_operator WHERE staff_id = ?",
        [user["staff_id"]],
    )


@router.get("/role/supervisor")
@catch_api_errors
def dashboard_supervisor(
    company_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_level(3)),
):
    """Dashboard del supervisor: OFs activas, colas, incidencias del departamento."""
    params: list = []
    company_filter = ""
    effective_company = company_id or user.get("company_id")
    if effective_company and user.get("security_level", 0) < 5:
        company_filter = "WHERE company_id = ?"
        params.append(effective_company)

    return db.execute_query(
        f"SELECT * FROM nexus.v_dashboard_supervisor {company_filter} ORDER BY dept_pending_tasks DESC",
        params,
    )


@router.get("/role/controller")
@catch_api_errors
def dashboard_controller(
    db: Database = Depends(get_db),
    user: dict = Depends(_require_level(3)),
):
    """Dashboard del controller: costes, OEE, rentabilidad — nivel 3+."""
    return db.execute_query("SELECT * FROM nexus.v_dashboard_controller")


@router.get("/role/auditor")
@catch_api_errors
def dashboard_auditor(
    db: Database = Depends(get_db),
    user: dict = Depends(_require_level(3)),
):
    """Dashboard del auditor IATF/VDA 6.3: sesiones, scores, no conformidades."""
    return db.execute_query(
        "SELECT * FROM nexus.v_dashboard_auditor_iatf ORDER BY vda_completeness_pct ASC"
    )


@router.get("/role/director")
@catch_api_errors
def dashboard_director(
    db: Database = Depends(get_db),
    user: dict = Depends(_require_level(4)),
):
    """Dashboard del director multi-empresa: KPIs holding nivel 4+."""
    return db.execute_query("SELECT * FROM nexus.v_dashboard_director")


@router.get("/role/admin")
@catch_api_errors
def dashboard_admin(
    db: Database = Depends(get_db),
    user: dict = Depends(_require_level(5)),
):
    """Dashboard del admin soberano: estado sistema, pools, errores — nivel 5+."""
    return db.execute_query("SELECT * FROM nexus.v_dashboard_admin")


# ══════════════════════════════════════════════════════════════════════════════
# ALERTAS Y COMPLIANCE
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/alerts/active")
@catch_api_errors
def alerts_active(
    severity: Optional[str] = Query(None, description="critical | high | medium | low"),
    limit: int = Query(50, ge=1, le=500),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Alertas activas del sistema fractal (v_dashboard_alerts_active)."""
    params: list = []
    severity_filter = ""
    if severity:
        severity_filter = "WHERE severity = ?"
        params.append(severity)

    rows = db.execute_query(
        f"""
        SELECT TOP (?) *
        FROM nexus.v_dashboard_alerts_active
        {severity_filter}
        ORDER BY CASE severity
                     WHEN 'critical' THEN 1
                     WHEN 'high'     THEN 2
                     WHEN 'medium'   THEN 3
                     ELSE 4
                 END, created_at DESC
        """,
        [limit] + params,
    )
    return rows


@router.get("/fractal-compliance")
@catch_api_errors
def fractal_compliance(
    company_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_level(3)),
):
    """Informe de cumplimiento fractal (v_fractal_compliance_report).

    Incluye scores IATF, VDA 6.3, cadena notarial, ratio ACR cerrados.
    Nivel 3+ requerido; nivel < 5 filtra por su empresa.
    """
    params: list = []
    company_filter = ""
    effective_company = company_id or (
        user.get("company_id") if user.get("security_level", 0) < 5 else None
    )
    if effective_company:
        company_filter = "WHERE company_id = ?"
        params.append(effective_company)

    return db.execute_query(
        f"SELECT * FROM nexus.v_fractal_compliance_report {company_filter}",
        params,
    )
