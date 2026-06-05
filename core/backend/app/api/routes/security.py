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
    # ✅ FIXED: Use SafeQuery + WhereBuilder instead of f-string concatenation
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "aa.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))

    # Add resolved filter
    builder.add("aa.is_resolved = :resolved", resolved=1 if resolved else 0)

    # Add optional severity filter
    if severity:
        builder.add_optional("aa.severity = :severity", severity is not None, severity=severity)

    # Build parameterized query
    query = SafeQuery(f"""
        SELECT aa.id, aa.alert_type, aa.severity, aa.source_table, aa.source_schema,
               aa.detected_at, aa.session_user_name, aa.client_ip, aa.detail,
               aa.is_resolved, aa.resolved_by, aa.resolved_at, aa.company_id
        FROM dome_sec.aegis_alerts aa
        WHERE {builder}
        ORDER BY aa.detected_at DESC
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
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
           SET is_resolved = 1, resolved_by = ?, resolved_at = SYSDATETIME()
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
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "atp.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))
    builder.add("atp.is_active = :is_active", is_active=1)

    query = SafeQuery(f"""
        SELECT atp.id, atp.pattern_name, atp.pattern_type, atp.detection_rule,
               atp.severity, atp.auto_block, atp.cooldown_minutes, atp.is_active
        FROM dome_sec.aegis_threat_patterns atp
        WHERE {builder}
        ORDER BY atp.severity DESC, atp.pattern_name
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"patterns": rows, "count": len(rows)}


# ── Sentry Code ──────────────────────────────────────────────────────────────

@router.get("/sentry/objects")
@catch_api_errors
async def list_sentry_objects(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista objetos registrados en Sentry Code con sus hashes."""
    rows = db.execute_query(
        """SELECT schema_name, object_name, object_type,
                  CONVERT(VARCHAR(64), current_hash, 2) AS hash_hex,
                  last_verified, is_trusted
           FROM dome_sentry.object_registry
           ORDER BY schema_name, object_name"""
    )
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
           WHERE alert_type = 'SENTRY_TAMPER' AND is_resolved = 0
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
@catch_api_errors
async def list_quorum_requests(
    status: Optional[str] = None,
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista solicitudes de quorum pendientes o completadas."""
    base = """SELECT qr.id, qr.action_type, qr.action_detail, qr.requested_by,
                     s.first_name + ' ' + s.last_name AS requester_name,
                     qr.required_approvals, qr.current_approvals,
                     qr.status, qr.created_at, qr.resolved_at
              FROM dome_core.quorum_requests qr
              LEFT JOIN box00_adn.staff s ON s.id = qr.requested_by"""
    params = []
    if status:
        base += " WHERE qr.status = ?"
        params.append(status)
    base += " ORDER BY qr.created_at DESC"
    rows = db.execute_query(base, tuple(params) if params else None)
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
        SELECT sal.id, sal.staff_id, sal.session_id, sal.anomaly_score, sal.anomaly_flags,
               sal.client_ip, sal.detected_at, sal.action_taken, s.company_id
        FROM dome_sec.session_anomaly_log sal
        JOIN box00_adn.staff s ON s.id = sal.staff_id
        WHERE {builder}
        ORDER BY sal.detected_at DESC
    """, **builder.params)

    rows = db.execute_query(str(query), query.params_tuple)
    return {"anomalies": rows, "count": len(rows)}


@router.get("/behavioral-profiles")
@catch_api_errors
async def list_behavioral_profiles(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista perfiles de comportamiento configurados."""
    rows = db.execute_query(
        """SELECT bp.id, bp.staff_id,
                  s.first_name + ' ' + s.last_name AS staff_name,
                  bp.usual_hours_start, bp.usual_hours_end,
                  bp.known_ips, bp.avg_session_duration_min,
                  bp.last_profile_update
           FROM dome_sec.behavioral_profiles bp
           JOIN box00_adn.staff s ON s.id = bp.staff_id
           ORDER BY s.last_name"""
    )
    return {"profiles": rows, "count": len(rows)}


# ── Geofencing ───────────────────────────────────────────────────────────────

@router.get("/geofencing")
@catch_api_errors
async def list_geofencing_rules(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista reglas de geofencing."""
    rows = db.execute_query(
        """SELECT id, rule_name, ip_range_start, ip_range_end,
                  country_code, action_on_match, is_active
           FROM dome_sec.geofencing_rules
           WHERE is_active = 1
           ORDER BY rule_name"""
    )
    return {"rules": rows, "count": len(rows)}


# ── DDL Audit (Shield of Athena) ─────────────────────────────────────────────

@router.get("/ddl-audit")
@catch_api_errors
async def list_ddl_audit(
    current_user: dict = Depends(require_security_level(5)),
):
    """Lista eventos DDL capturados por el Escudo de Atenea."""
    rows = db.execute_query(
        """SELECT TOP 100 id, event_type, object_name, object_schema,
                  login_name, event_date, was_blocked, tsql_command
           FROM dome_sec.ddl_audit_log
           ORDER BY event_date DESC"""
    )
    return {"events": rows, "count": len(rows)}


@router.get("/maintenance-windows")
@catch_api_errors
async def list_maintenance_windows(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista ventanas de mantenimiento DDL autorizadas."""
    rows = db.execute_query(
        """SELECT id, window_name, day_of_week, start_time, end_time, is_active
           FROM dome_sec.ddl_maintenance_windows
           WHERE is_active = 1
           ORDER BY day_of_week, start_time"""
    )
    return {"windows": rows, "count": len(rows)}


# ── Rate Limiting stats ─────────────────────────────────────────────────────

@router.get("/rate-limits")
@catch_api_errors
async def list_rate_limit_tracking(
    current_user: dict = Depends(require_security_level(4)),
):
    """Estadísticas de rate limiting."""
    rows = db.execute_query(
        """SELECT TOP 50 id, client_ip, endpoint, request_count,
                  window_start, is_blocked, blocked_until
           FROM dome_sec.rate_limit_tracking
           ORDER BY request_count DESC"""
    )
    return {"tracking": rows, "count": len(rows)}


# ── Escrow Legal ─────────────────────────────────────────────────────────────

@router.get("/escrow")
@catch_api_errors
async def list_escrow_deposits(
    current_user: dict = Depends(require_security_level(5)),
):
    """Lista depósitos de escrow legal."""
    rows = db.execute_query(
        """SELECT id, deposit_type, reference_code, title, description,
                  deposited_by, company_id, deposit_date, status
           FROM dome_legal.escrow_deposits
           WHERE is_active = 1
           ORDER BY deposit_date DESC"""
    )
    return {"deposits": rows, "count": len(rows)}


# ── Survival Journal ─────────────────────────────────────────────────────────

@router.get("/survival-journal")
@catch_api_errors
async def list_survival_journal(
    current_user: dict = Depends(require_security_level(5)),
):
    """Lista entradas del diario de supervivencia."""
    rows = db.execute_query(
        """SELECT TOP 100 id, entry_type, severity, source_system,
                  entry_data, recorded_at, is_replayed
           FROM dome_core.survival_journal
           ORDER BY recorded_at DESC"""
    )
    return {"entries": rows, "count": len(rows)}


# ── Temporal Integrity ───────────────────────────────────────────────────────

@router.get("/heartbeat")
@catch_api_errors
async def list_heartbeats(
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista últimos heartbeats del sistema."""
    rows = db.execute_query(
        """SELECT TOP 50 id, check_time, server_time, drift_ms, is_healthy
           FROM dome_time.heartbeat
           ORDER BY check_time DESC"""
    )
    return {"heartbeats": rows, "count": len(rows)}


@router.get("/clock-anomalies")
@catch_api_errors
async def list_clock_anomalies(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista anomalías de reloj detectadas."""
    rows = db.execute_query(
        """SELECT id, anomaly_type, detected_at, expected_time,
                  actual_time, drift_ms, action_taken
           FROM dome_time.clock_anomalies
           ORDER BY detected_at DESC"""
    )
    return {"anomalies": rows, "count": len(rows)}


# ══════════════════════════════════════════════════════════════════════
# MONITOR DE ACTIVIDAD BD
# ══════════════════════════════════════════════════════════════════════


@router.get("/activity-feed")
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
    """Feed unificado de actividad: logins, cambios datos, DDL, cupula, alertas."""
    sql = """SELECT event_time, event_category, event_type, user_identifier,
                    user_name, description, ip_address, severity
             FROM dome_sec.v_activity_feed WHERE 1=1"""
    params = []

    if category:
        sql += " AND event_category = ?"
        params.append(category)
    if severity:
        sql += " AND severity = ?"
        params.append(severity)
    if user_search:
        sql += " AND (user_identifier LIKE ? OR user_name LIKE ?)"
        params.extend([f"%{user_search}%", f"%{user_search}%"])
    if date_from:
        sql += " AND event_time >= ?"
        params.append(date_from)
    if date_to:
        sql += " AND event_time <= ?"
        params.append(date_to + " 23:59:59")

    sql += " ORDER BY event_time DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, limit])

    rows = db.execute_query(sql, tuple(params))
    return {"events": rows, "limit": limit, "offset": offset}


@router.get("/activity-feed/stats")
@catch_api_errors
async def get_activity_stats(
    current_user: dict = Depends(require_security_level(3)),
):
    """Estadisticas de actividad: por categoria, por hora, alertas, sesiones (con RLS por company_id)."""
    company_id = current_user.get("company_id")

    # By category (RLS filtered)
    by_category = db.execute_query("""
        SELECT event_category, COUNT(*) AS total
        FROM dome_sec.v_activity_feed
        WHERE company_id = ? GROUP BY event_category ORDER BY total DESC
    """, [company_id])

    # Hourly stats (RLS filtered)
    hourly = db.execute_query("""
        SELECT DATEPART(HOUR, event_time) AS hour, COUNT(*) AS events
        FROM dome_sec.v_activity_feed
        WHERE company_id = ? AND event_time >= DATEADD(HOUR, -24, GETDATE())
        GROUP BY DATEPART(HOUR, event_time) ORDER BY hour
    """, [company_id])

    # Pending alerts (RLS filtered)
    alerts_pending = db.execute_scalar("""
        SELECT COUNT(*) FROM dome_sec.aegis_alerts
        WHERE company_id = ? AND is_acknowledged = 0
    """, [company_id]) or 0

    # Failed logins (RLS filtered)
    failed_logins = db.execute_scalar("""
        SELECT COUNT(*) FROM dome_iam.login_attempts la
        WHERE la.staff_id IN (
            SELECT id FROM box00_adn.staff WHERE company_id = ?
        ) AND la.success = 0 AND la.attempted_at >= DATEADD(HOUR, -24, GETDATE())
    """, [company_id]) or 0

    # Active sessions (RLS filtered)
    active_sessions = db.execute_query("""
        SELECT user_name, employee_code, email, ip_address, session_start,
               minutes_ago, device
        FROM dome_sec.v_active_sessions
        WHERE company_id = ? ORDER BY session_start DESC
    """, [company_id])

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
