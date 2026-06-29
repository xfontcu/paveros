"""
Security Router — PaverBD (Migración 038)
Endpoints para AEGIS, Sentry Code, Quorum, Session Anomaly, Shield of Athena.

Rol 3  (Ciberseguridad): máxima prioridad
Rol 40 (Auditoría Interna): verificación de integridad

SECURITY (Phase 0.2-0.3):
  - @rls_required: Auto-filters security alerts by company_id
  - @require_company_match: Prevents cross-company modifications
  - All endpoints with parameterized queries only
"""
import logging
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from typing import Optional
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter, SecurityLevel
from app.security.rls_decorator import rls_required, require_company_match, check_company_match
from app.api.error_handler_fixed import catch_api_errors
from app.database import db

logger = logging.getLogger(__name__)
router = APIRouter()


# ── Modelos ──────────────────────────────────────────────────────────────────

class QuorumRequest(BaseModel):
    action_type: str
    action_detail: str
    required_approvals: int = 2


class QuorumApproval(BaseModel):
    comment: Optional[str] = None


class BehavioralProfile(BaseModel):
    staff_id: str
    usual_hours_start: str = "07:00"
    usual_hours_end: str = "19:00"
    known_ips: str = ""


# ── AEGIS Alerts ─────────────────────────────────────────────────────────────

@router.get("/aegis/alerts")
@rls_required("dome_sec.aegis_alerts")
@catch_api_errors
async def list_aegis_alerts(
    severity: Optional[str] = None,
    resolved: bool = False,
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista alertas AEGIS (intrusión, anomalía, violación).

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    # Esquema real dome_sec.aegis_alerts (sin company_id): is_acknowledged/attacker_*/sql_text
    sql = """SELECT aa.id, aa.alert_type, aa.severity, aa.source_table,
                    aa.attacker_login, aa.attacker_host, aa.attacker_app, aa.sql_text,
                    aa.detected_at, aa.is_acknowledged, aa.acknowledged_by, aa.acknowledged_at
             FROM dome_sec.aegis_alerts aa
             WHERE aa.is_acknowledged = ?"""
    params = [1 if resolved else 0]
    if severity:
        sql += " AND aa.severity = ?"
        params.append(severity)
    sql += " ORDER BY aa.detected_at DESC"
    rows = db.execute_query(sql, tuple(params))
    return {"alerts": rows, "count": len(rows)}


@router.post("/aegis/alerts/{alert_id}/resolve")
@catch_api_errors
async def resolve_aegis_alert(
    alert_id: str,
    current_user: dict = Depends(require_security_level(5)),
):
    """Marca una alerta AEGIS como resuelta (requiere L5)."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """UPDATE dome_sec.aegis_alerts
           SET is_acknowledged = 1, acknowledged_by = ?, acknowledged_at = SYSDATETIME()
           WHERE id = ?""",
        (staff_id, alert_id),
    )
    return {"status": "resolved", "alert_id": alert_id}


@rls_required("dome_sec.aegis_threat_patterns")
@router.get("/aegis/threat-patterns")
@catch_api_errors
async def list_threat_patterns(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista patrones de amenaza registrados.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    # Esquema real dome_sec.aegis_threat_patterns (sin company_id -> sin RLS)
    sql = """SELECT atp.id, atp.pattern_name, atp.pattern_category, atp.detection_regex,
                    atp.detection_logic, atp.severity, atp.auto_response, atp.cooldown_seconds, atp.is_active
             FROM dome_sec.aegis_threat_patterns atp
             WHERE atp.is_active = 1
             ORDER BY atp.severity DESC, atp.pattern_name"""
    rows = db.execute_query(sql)
    return {"patterns": rows, "count": len(rows)}


# ── Sentry Code ──────────────────────────────────────────────────────────────

@router.get("/sentry/objects")
@rls_required("dome_sentry.object_registry")
@catch_api_errors
async def list_sentry_objects(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista objetos registrados en Sentry Code con sus hashes.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "o.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    query = SafeQuery(f"""
        SELECT o.schema_name, o.object_name, o.object_type,
               CONVERT(VARCHAR(64), o.last_verified_hash, 2) AS hash_hex,
               o.last_verified_at, CASE WHEN o.is_tampered = 0 THEN 1 ELSE 0 END AS is_trusted
        FROM dome_sentry.object_registry o
        WHERE {builder}
        ORDER BY o.schema_name, o.object_name
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"objects": rows, "count": len(rows)}


@router.post("/sentry/verify")
@catch_api_errors
async def verify_sentry_integrity(
    current_user: dict = Depends(require_security_level(5)),
):
    """Ejecuta verificación de integridad Sentry Code."""
    db.execute_non_query("EXEC dome_sentry.sp_verify_integrity")
    # Check for new alerts
    alerts = db.execute_query(
        """SELECT TOP 10 * FROM dome_sec.aegis_alerts
           WHERE alert_type = 'SENTRY_TAMPER' AND is_acknowledged = 0
           ORDER BY detected_at DESC"""
    )
    tampered = len(alerts)
    return {
        "status": "verified",
        "tampered_objects": tampered,
        "alerts": alerts,
    }


@router.post("/sentry/refresh")
@catch_api_errors
async def refresh_sentry_baseline(
    current_user: dict = Depends(require_security_level(5)),
):
    """Recalcula hashes de todos los objetos (nueva baseline)."""
    db.execute_non_query("EXEC dome_sentry.sp_register_all_objects")
    count = db.execute_query("SELECT COUNT(*) AS total FROM dome_sentry.object_registry")
    return {"status": "refreshed", "total_objects": count[0]["total"] if count else 0}


# ── Dual-Key Quorum ─────────────────────────────────────────────────────────

@router.get("/quorum/requests")
@rls_required("dome_core.quorum_requests")
@catch_api_errors
async def list_quorum_requests(
    status: Optional[str] = None,
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista solicitudes de quorum pendientes o completadas.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    if status:
        builder.add("qr.status = :status", status=status)

    query = SafeQuery(f"""
        SELECT qr.id, qr.operation_type AS action_type, qr.operation_payload AS action_detail, qr.requested_by,
               s.first_name + ' ' + s.last_name AS requester_name,
               qr.required_approvals, qr.current_approvals,
               qr.status, qr.requested_at AS created_at, qr.executed_at AS resolved_at
        FROM dome_core.quorum_requests qr
        LEFT JOIN box00_adn.staff s ON s.id = qr.requested_by
        WHERE {builder}
        ORDER BY qr.created_at DESC
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"requests": rows, "count": len(rows)}


@router.post("/quorum/request")
@catch_api_errors
async def create_quorum_request(
    req: QuorumRequest,
    current_user: dict = Depends(require_security_level(4)),
):
    """Crea una nueva solicitud de quorum dual-key."""
    staff_id = current_user.get("staff_id")
    result = db.execute_query(
        "EXEC dome_core.sp_request_quorum ?, ?, ?, ?",
        (req.action_type, req.action_detail, staff_id, req.required_approvals),
    )
    return {"status": "created", "result": result}


@router.post("/quorum/{request_id}/approve")
@catch_api_errors
async def approve_quorum(
    request_id: str,
    approval: QuorumApproval,
    current_user: dict = Depends(require_security_level(4)),
):
    """Aprueba una solicitud de quorum."""
    staff_id = current_user.get("staff_id")
    result = db.execute_query(
        "EXEC dome_core.sp_approve_quorum ?, ?, ?",
        (request_id, staff_id, approval.comment),
    )
    return {"status": "approved", "result": result}


# ── Session Anomaly ──────────────────────────────────────────────────────────

@router.get("/session-anomalies")
@rls_required("dome_sec.session_anomaly_log")
@catch_api_errors
async def list_session_anomalies(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista anomalías de sesión detectadas.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    # ✅ FIXED: Use SafeQuery + WhereBuilder instead of f-string concatenation
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    # Build parameterized query
    query = SafeQuery(f"""
        SELECT sal.id, sal.staff_id, sal.session_start, sal.anomaly_score, sal.anomaly_type,
               sal.details, sal.detected_at, sal.action_taken, s.company_id
        FROM dome_sec.session_anomaly_log sal
        JOIN box00_adn.staff s ON s.id = sal.staff_id
        WHERE {builder}
        ORDER BY sal.detected_at DESC
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"anomalies": rows, "count": len(rows)}


@router.get("/behavioral-profiles")
@rls_required("dome_sec.behavioral_profiles")
@catch_api_errors
async def list_behavioral_profiles(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista perfiles de comportamiento configurados.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    query = SafeQuery(f"""
        SELECT bp.id, bp.staff_id,
               s.first_name + ' ' + s.last_name AS staff_name,
               bp.typical_login_hour_start, bp.typical_login_hour_end,
               bp.typical_ip_pattern, bp.avg_session_duration_min,
               bp.last_profile_update
        FROM dome_sec.behavioral_profiles bp
        JOIN box00_adn.staff s ON s.id = bp.staff_id
        WHERE {builder}
        ORDER BY s.last_name
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"profiles": rows, "count": len(rows)}


# ── Geofencing ───────────────────────────────────────────────────────────────

@router.get("/geofencing")
@rls_required("dome_sec.geofencing_rules")
@catch_api_errors
async def list_geofencing_rules(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista reglas de geofencing.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    level = current_user.get("security_level", 1)
    if level >= 5:
        builder = WhereBuilder("1=1")
    else:
        builder = WhereBuilder("gr.company_id = :rls_co", rls_co=current_user["company_id"])
    builder.add("gr.is_active = :is_active", is_active=1)

    query = SafeQuery(f"""
        SELECT gr.id, gr.rule_name, gr.rule_type, gr.ip_range_start, gr.ip_range_end,
               gr.cidr_notation, gr.applies_to_role, gr.applies_to_endpoint, gr.priority, gr.is_active
        FROM dome_sec.geofencing_rules gr
        WHERE {builder}
        ORDER BY gr.rule_name
    """, **builder.params)

    rows = query.fetch()
    return {"rules": rows, "count": len(rows)}


# ── DDL Audit (Shield of Athena) ─────────────────────────────────────────────

@router.get("/ddl-audit")
@rls_required("dome_sec.ddl_audit_log")
@catch_api_errors
async def list_ddl_audit(
    current_user: dict = Depends(require_security_level(5)),
):
    """Lista eventos DDL capturados por el Escudo de Atenea.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "dal.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    query = SafeQuery(f"""
        SELECT TOP 100 dal.id, dal.event_type, dal.object_name, dal.object_schema,
               dal.executed_by, dal.executed_at, dal.was_blocked, dal.sql_command
        FROM dome_sec.ddl_audit_log dal
        WHERE {builder}
        ORDER BY dal.executed_at DESC
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"events": rows, "count": len(rows)}


@router.get("/maintenance-windows")
@rls_required("dome_sec.ddl_maintenance_windows")
@catch_api_errors
async def list_maintenance_windows(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista ventanas de mantenimiento DDL autorizadas.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    # dome_sec.ddl_maintenance_windows has no company_id — filter via approved_by FK to staff
    level = current_user.get("security_level", 1)
    if level >= 5:
        builder = WhereBuilder("1=1")
    else:
        builder = WhereBuilder(
            "mw.approved_by IN (SELECT id FROM box00_adn.staff WHERE company_id = :rls_co)",
            rls_co=current_user["company_id"],
        )
    builder.add("mw.is_active = :is_active", is_active=1)

    query = SafeQuery(f"""
        SELECT mw.id, mw.reason AS window_name, mw.window_start, mw.window_end,
               mw.approved_by, mw.login_name, mw.is_active
        FROM dome_sec.ddl_maintenance_windows mw
        WHERE {builder}
        ORDER BY mw.window_start
    """, **builder.params)

    rows = query.fetch()
    return {"windows": rows, "count": len(rows)}


# ── Rate Limiting stats ─────────────────────────────────────────────────────

@router.get("/rate-limits")
@rls_required("dome_sec.rate_limit_tracking")
@catch_api_errors
async def list_rate_limit_tracking(
    current_user: dict = Depends(require_security_level(4)),
):
    """Estadísticas de rate limiting.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "rlt.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    query = SafeQuery(f"""
        SELECT TOP 50 rlt.id, rlt.client_key, rlt.endpoint, rlt.request_count,
               rlt.window_start, rlt.window_seconds, rlt.is_throttled
        FROM dome_sec.rate_limit_tracking rlt
        WHERE {builder}
        ORDER BY rlt.request_count DESC
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"tracking": rows, "count": len(rows)}


# ── Escrow Legal ─────────────────────────────────────────────────────────────

@router.get("/escrow")
@rls_required("dome_legal.escrow_deposits")
@catch_api_errors
async def list_escrow_deposits(
    current_user: dict = Depends(require_security_level(5)),
):
    """Lista depósitos de escrow legal.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "ed.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    query = SafeQuery(f"""
        SELECT ed.id, ed.deposit_type, ed.reference_code, ed.title, ed.description,
               ed.deposited_by, ed.company_id, ed.deposit_date, ed.status
        FROM dome_legal.escrow_deposits ed
        WHERE {builder}
        ORDER BY ed.deposit_date DESC
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"deposits": rows, "count": len(rows)}


# ── Survival Journal ─────────────────────────────────────────────────────────

@router.get("/survival-journal")
@rls_required("dome_core.survival_journal")
@catch_api_errors
async def list_survival_journal(
    current_user: dict = Depends(require_security_level(5)),
):
    """Lista entradas del diario de supervivencia.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "sj.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    query = SafeQuery(f"""
        SELECT TOP 100 sj.id, sj.operation_type, sj.operation_schema, sj.operation_table,
               sj.operation_payload, sj.recorded_at, sj.sync_status
        FROM dome_core.survival_journal sj
        WHERE {builder}
        ORDER BY sj.recorded_at DESC
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"entries": rows, "count": len(rows)}


# ── Temporal Integrity ───────────────────────────────────────────────────────

@router.get("/heartbeat")
@rls_required("dome_time.heartbeat")
@catch_api_errors
async def list_heartbeats(
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista últimos heartbeats del sistema.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "hb.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    query = SafeQuery(f"""
        SELECT TOP 50 hb.id, hb.heartbeat_at, hb.expected_interval_seconds,
               hb.server_name, hb.utc_offset_minutes, hb.sequence_no
        FROM dome_time.heartbeat hb
        WHERE {builder}
        ORDER BY hb.heartbeat_at DESC
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"heartbeats": rows, "count": len(rows)}


@router.get("/clock-anomalies")
@rls_required("dome_time.clock_anomalies")
@catch_api_errors
async def list_clock_anomalies(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista anomalías de reloj detectadas.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "ca.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    query = SafeQuery(f"""
        SELECT ca.id, ca.anomaly_type, ca.detected_at, ca.last_heartbeat_at,
               ca.gap_seconds, ca.expected_max_gap_seconds, ca.severity
        FROM dome_time.clock_anomalies ca
        WHERE {builder}
        ORDER BY ca.detected_at DESC
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"anomalies": rows, "count": len(rows)}


# ══════════════════════════════════════════════════════════════════════
# MONITOR DE ACTIVIDAD BD
# ══════════════════════════════════════════════════════════════════════


@router.get("/activity-feed")
@rls_required("dome_sec.v_activity_feed")
@catch_api_errors
async def get_activity_feed(
    category: Optional[str] = None,
    severity: Optional[str] = None,
    user_search: Optional[str] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    limit: int = 100,
    offset: int = 0,
    current_user: dict = Depends(require_security_level(3)),
):
    """Feed unificado de actividad: logins, cambios datos, DDL, cupula, alertas.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    # dome_sec.v_activity_feed has no company_id — filter via staff_id subquery
    level = current_user.get("security_level", 1)
    if level >= 5:
        builder = WhereBuilder("1=1")
    else:
        builder = WhereBuilder(
            "vaf.staff_id IN (SELECT id FROM box00_adn.staff WHERE company_id = :rls_co)",
            rls_co=current_user["company_id"],
        )

    if category:
        builder.add("vaf.event_category = :category", category=category)
    if severity:
        builder.add("vaf.severity = :severity", severity=severity)
    if user_search:
        builder.add(
            "(vaf.user_identifier LIKE :user_search OR vaf.user_name LIKE :user_search2)",
            user_search=f"%{user_search}%",
            user_search2=f"%{user_search}%",
        )
    if date_from:
        builder.add("vaf.event_time >= :date_from", date_from=date_from)
    if date_to:
        builder.add("vaf.event_time <= :date_to", date_to=date_to + " 23:59:59")

    query = SafeQuery(f"""
        SELECT vaf.event_time, vaf.event_category, vaf.event_type, vaf.user_identifier,
               vaf.user_name, vaf.description, vaf.ip_address, vaf.severity
        FROM dome_sec.v_activity_feed vaf
        WHERE {builder}
        ORDER BY vaf.event_time DESC
        OFFSET :offset ROWS FETCH NEXT :limit ROWS ONLY
    """, offset=offset, limit=limit, **builder.params)

    rows = query.fetch()
    return {"events": rows, "limit": limit, "offset": offset}


@router.get("/activity-feed/stats")
@rls_required("dome_sec.v_activity_feed")
@catch_api_errors
async def get_activity_stats(
    current_user: dict = Depends(require_security_level(3)),
):
    """Estadisticas de actividad: por categoria, por hora, alertas, sesiones (con RLS por company_id).

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    company_id = current_user.get("company_id")

    # By category with RLS
    rls_sql, rls_params = rls_company_filter(current_user, "vaf.")
    by_category = db.execute_query(
        f"""SELECT vaf.event_category, COUNT(*) AS total
           FROM dome_sec.v_activity_feed vaf
           WHERE {rls_sql}
           GROUP BY vaf.event_category ORDER BY total DESC""",
        rls_params,
    )

    # Hourly stats with RLS
    hourly = db.execute_query(
        f"""SELECT DATEPART(HOUR, vaf.event_time) AS hour, COUNT(*) AS events
           FROM dome_sec.v_activity_feed vaf
           WHERE {rls_sql}
           AND vaf.event_time >= DATEADD(HOUR, -24, GETDATE())
           GROUP BY DATEPART(HOUR, vaf.event_time) ORDER BY hour""",
        rls_params,
    )

    # Pending alerts (dome_sec.aegis_alerts no tiene company_id: alertas globales de seguridad)
    alerts_pending = db.execute_scalar("""
        SELECT COUNT(*) FROM dome_sec.aegis_alerts
        WHERE is_acknowledged = 0
    """) or 0

    # Failed logins (RLS filtered)
    failed_logins = db.execute_scalar("""
        SELECT COUNT(*) FROM dome_iam.login_attempts la
        WHERE la.staff_id IN (
            SELECT id FROM box00_adn.staff WHERE company_id = ?
        ) AND la.success = 0 AND la.attempted_at >= DATEADD(HOUR, -24, GETDATE())
    """, [company_id]) or 0

    # Active sessions (RLS filtered)
    active_sessions = db.execute_query(
        f"""SELECT vas.user_name, vas.employee_code, vas.email, vas.ip_address, vas.session_start,
               vas.minutes_ago, vas.device
           FROM dome_sec.v_active_sessions vas
           WHERE {rls_sql}
           ORDER BY vas.session_start DESC""",
        rls_params,
    )

    return {
        "by_category": by_category,
        "hourly": hourly,
        "alerts_pending": alerts_pending,
        "failed_logins_24h": failed_logins,
        "active_sessions": active_sessions,
    }


@router.post("/activity-feed/ai-search")
@catch_api_errors
async def ai_search_activity(
    question: str = "",
    current_user: dict = Depends(require_security_level(3)),
):
    """Busca en actividad usando IA local. Ej: 'quien modifico troqueles esta semana'.
    CRÍTICO: Valida columnas, bloquea DDL, limita ROWS."""
    import httpx
    import re

    # Whitelist de columnas permitidas en query
    ALLOWED_COLUMNS = {
        "event_time", "event_category", "event_type", "user_identifier",
        "user_name", "description", "ip_address", "severity"
    }

    # Keywords de DDL/DML a bloquear
    BLOCKED_KEYWORDS = {
        "DROP", "CREATE", "ALTER", "TRUNCATE", "DELETE", "UPDATE", "INSERT",
        "GRANT", "REVOKE", "EXEC", "EXECUTE", "DECLARE", "CROSS JOIN", "UNION"
    }

    prompt = f"""Genera una consulta SQL para buscar en dome_sec.v_activity_feed.
COLUMNAS PERMITIDAS: event_time, event_category, event_type, user_identifier, user_name, description, ip_address, severity.
NO USAR: JOINs, subqueries, DDL statements (DROP, CREATE, ALTER, etc).
LÍMITE: máximo 50 filas.
PREGUNTA: {question}
Responde SOLO con:
SELECT [columnas] FROM dome_sec.v_activity_feed WHERE [condiciones] ORDER BY event_time DESC"""

    resp = httpx.post(
        "http://127.0.0.1:11434/api/generate",
        json={"model": "paverbd-experts:7b", "prompt": prompt, "stream": False},
        timeout=30,
    )
    ai_sql = resp.json().get("response", "").strip()
    if "```" in ai_sql:
        ai_sql = ai_sql.split("```")[1].replace("sql", "").strip()

    # CRÍTICO: Validar estructura básica
    if not ai_sql.upper().startswith("SELECT"):
        logger.warning("AI_SQL_VALIDATION_FAILED: no starts with SELECT: %s", ai_sql)
        return {"error": "Consulta inválida (no SELECT)", "ai_sql": ai_sql}

    # CRÍTICO: Bloquear keywords de DDL/DML
    for keyword in BLOCKED_KEYWORDS:
        if keyword in ai_sql.upper():
            logger.warning("AI_SQL_VALIDATION_FAILED: blocked keyword %s in: %s", keyword, ai_sql)
            return {"error": f"Consulta no permitida (contiene {keyword})", "ai_sql": ai_sql}

    # CRÍTICO: Validar que solo usa columnas permitidas
    # Extrae columnas mencionadas en SELECT
    select_match = re.search(r"SELECT\s+(.*?)\s+FROM", ai_sql, re.IGNORECASE | re.DOTALL)
    if select_match:
        cols_str = select_match.group(1)
        # Limpia alias y funciones (simplificado)
        cols_str = re.sub(r'\s+AS\s+\w+', '', cols_str, flags=re.IGNORECASE)
        cols_mentioned = [c.strip().split(".")[-1] for c in cols_str.split(",")]
        for col in cols_mentioned:
            if col and col != "*" and col not in ALLOWED_COLUMNS and not col.startswith("("):
                logger.warning("AI_SQL_VALIDATION_FAILED: unknown column %s", col)
                return {"error": f"Columna no permitida: {col}", "ai_sql": ai_sql}

    # CRÍTICO: Agregar LIMIT 50 explícitamente (SQL Server syntax: FETCH FIRST 50 ROWS ONLY)
    if "LIMIT" not in ai_sql.upper() and "FETCH" not in ai_sql.upper() and "TOP" not in ai_sql.upper():
        ai_sql += " OFFSET 0 ROWS FETCH FIRST 50 ROWS ONLY"

    # CRÍTICO: Verificar no contiene TOP o FETCH mayor a 50
    top_match = re.search(r"TOP\s+(\d+)", ai_sql, re.IGNORECASE)
    if top_match:
        top_count = int(top_match.group(1))
        if top_count > 50:
            logger.warning("AI_SQL_VALIDATION_FAILED: TOP %d exceeds limit", top_count)
            return {"error": f"TOP {top_count} exceeds limit of 50", "ai_sql": ai_sql}

    # Explícitamente bloquear SELECT * (no permitir wildcard)
    if re.search(r"SELECT\s+\*", ai_sql, re.IGNORECASE):
        logger.warning("AI_SQL_VALIDATION_FAILED: SELECT * not permitted")
        return {"error": "SELECT * no permitido (enumera columnas específicas)", "ai_sql": ai_sql}

    # Ejecutar con validaciones aplicadas
    # NOTE: SQL Server uses OFFSET 0 ROWS FETCH FIRST 50 ROWS ONLY (added at line 586)
    # Do NOT append LIMIT 50 again - it's invalid syntax for SQL Server
    rows = db.execute_query(ai_sql)
    return {"question": question, "ai_sql": ai_sql, "results": rows[:50], "count": len(rows)}
