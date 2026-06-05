"""
IATF Compliance Audit Worker — Worker 28 (PaverOS / Grupo Pàver)

Worker asyncio nightly que valida cumplimiento IATF 16949 en runtime.
Audit-ready 100% requiere que las INV IATF se ejecuten PERIÓDICAMENTE
(no solo en migrations apply).

Programado: 02:00 UTC cada noche (cron-style via comprobación de horario en loop).

Tareas por ciclo nocturno:
  1) Ejecuta TODAS las INV `category = 'compliance'` activas en
     dbo.business_invariants, además de las 5 INV IATF recambios:
        - INV-IATF-R3-LOT-TRACE           (V681)
        - INV-IATF-R9-ENG-SIGNOFF         (V682)
        - INV-IATF-R13-PPAP-RETENTION     (V683)
        - INV-IATF-R14-RUN-AT-RATE        (V684)
        - INV-IATF-R18-8D-SPARE-LINK      (V685)
  2) Por cada violación detectada:
        - INSERT en dome_audit.audit_log (event_type='iatf.compliance.violation')
        - INSERT en knowledge.action_items (P0/P1 según severity) — deduplica
        - Si severity='critical' y streak >= 3 días consecutivos -> INSERT
          en dome_core.director_escalations (V661)
  3) Genera reporte resumido:
        - INSERT en compliance.audit_reports si la tabla existe (V686 futura)
        - Si NO existe, fall back gracefully a dome_audit.audit_log con
          event_type='iatf.compliance.report' (no es fallo)
  4) Cobertura < 100% durante 7 días seguidos -> marca dome_core.director_escalations
     con reason_code='IATF_COVERAGE_DEGRADED' severity='HIGH' (Director attention).

Cumplimiento normativo:
  - IATF 16949 §9.2.2 — internal audit programme runtime evidence
  - IATF 16949 §10.2 — nonconformity & corrective action
  - VDA 6.3 — process audit periodicity
  - ISO 19011 — auditing management systems

Diseño:
  - Conexión pyodbc DEDICADA fuera del pool (norma
    `pool_connection_dedicated_waitfor` Sonnet 2026-05-28 / V537). Aunque este
    worker no hace WAITFOR, ejecuta queries largas (INV verification queries
    contra tablas con millones de rows) y mantiene la conn varios segundos —
    el aislamiento del pool evita exhaustion durante el ciclo nocturno.
  - Comprobación de hora cada 60s; ejecuta cuando hora == 02:00 UTC.
  - Idempotente intra-día: si ya ejecutó hoy, no repite (marca via fingerprint
    en dome_audit.audit_log o en compliance.audit_reports).
  - Modo NORMAL (norma system_mode_normal_definitivo): corre siempre, vacío o no.
  - Doctrina cero parches: NO repara automáticamente, escala a Director.
  - Logger estructurado sin str(e) leakage de payloads.

Integración main.py:
  from app.workers.iatf_compliance_audit_worker import iatf_compliance_audit_worker_loop
  task = asyncio.create_task(
      iatf_compliance_audit_worker_loop(),
      name="iatf_compliance_audit",
  )

Referencias:
  - Brief: F:/PaverOS/GrupoPaver/audits/2026-06-03-worker-iatf-compliance-audit-brief.md
  - Norma: Normas/01-Filesystem-y-Datos/pool_connection_dedicated_waitfor.md
  - Norma: Normas/02-Sistema-PaverOS/system_mode_normal_definitivo.md
  - Migración V661 dome_core.director_escalations
  - Migración V664 knowledge.action_items
  - Migración V681-V685 INV IATF recambios
  - Concilio firma 5-0: Rol 1 (BD) + Rol 19 (QA) + Rol 22 (IATF) + Rol 35 (Calidad) + Rol 38 (ISO 25010)
"""

from __future__ import annotations

import asyncio
import logging
import os
import json
from datetime import datetime, timezone, date, timedelta
from typing import Any, Dict, List, Optional, Tuple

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

logger = logging.getLogger(__name__)

# ── Configuración ────────────────────────────────────────────────────────────

IATF_COMPLIANCE_WORKER_ENABLED: bool = os.environ.get(
    "IATF_COMPLIANCE_WORKER_ENABLED", "true"
).lower() in ("1", "true", "yes")

# Cron schedule: 02:00 UTC
SCHEDULE_HOUR: int = int(os.environ.get("IATF_COMPLIANCE_HOUR_UTC", "2"))
SCHEDULE_MINUTE: int = int(os.environ.get("IATF_COMPLIANCE_MINUTE_UTC", "0"))

# Frecuencia de comprobación de horario (segundos)
TIME_CHECK_INTERVAL_SECONDS: int = int(
    os.environ.get("IATF_COMPLIANCE_TIME_CHECK_INTERVAL", "60")
)

# Streak severo: días consecutivos críticos antes de escalar
CRITICAL_STREAK_THRESHOLD_DAYS: int = int(
    os.environ.get("IATF_COMPLIANCE_CRITICAL_STREAK", "3")
)

# Cobertura degradada: días consecutivos <100% antes de notificar Director
COVERAGE_DEGRADED_STREAK_DAYS: int = int(
    os.environ.get("IATF_COMPLIANCE_COVERAGE_STREAK", "7")
)

# Backoff ante errores
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 1800.0

# INV IATF recambios obligatorias del brief (siempre verificadas, aunque no
# estén en category='compliance' en BD).
IATF_INV_CODES_REQUIRED: Tuple[str, ...] = (
    "INV-IATF-R3-LOT-TRACE",
    "INV-IATF-R9-ENG-SIGNOFF",
    "INV-IATF-R13-PPAP-RETENTION",
    "INV-IATF-R14-RUN-AT-RATE",
    "INV-IATF-R18-8D-SPARE-LINK",
)

# Mapeo severity → priority knowledge.action_items
PRIORITY_BY_SEVERITY: Dict[str, str] = {
    "critical": "P0",
    "high": "P1",
    "medium": "P2",
    "low": "P3",
}

# Constantes
REPORT_TYPE: str = "IATF_DAILY"
EVENT_TYPE_VIOLATION: str = "iatf.compliance.violation"
EVENT_TYPE_REPORT: str = "iatf.compliance.report"
EVENT_TYPE_ESCALATION: str = "iatf.compliance.escalation"
WORKER_NAME: str = "iatf_compliance_audit_worker"
AUDIT_USER: str = "iatf_compliance_audit_worker"


# ── Conexión dedicada (FIX P0 2026-05-28, norma pool_connection_dedicated) ──

_dedicated_conn: Optional[_pyodbc.Connection] = None


def _get_worker_connection() -> _pyodbc.Connection:
    """Devuelve la conexión dedicada del worker (crea si no existe o murió).

    Norma pool_connection_dedicated_waitfor: workers que ejecutan queries largas
    (las INV verification queries pueden tardar segundos) DEBEN usar pyodbc
    directo fuera del pool compartido para evitar pool exhaustion en cascada.
    """
    global _dedicated_conn
    if _dedicated_conn is None:
        _dedicated_conn = _pyodbc.connect(
            _settings.get_connection_string(), autocommit=True
        )
        try:
            cur = _dedicated_conn.cursor()
            cur.execute("SET QUOTED_IDENTIFIER ON")
            cur.execute("SET ANSI_NULLS ON")
            cur.execute("SET NOCOUNT ON")
            cur.close()
        except Exception:
            pass
        # V703: admin bypass para worker interno (no hay middleware en conn dedicada).
        set_admin_session_context(_dedicated_conn)
        logger.info(
            "%s: conexión pyodbc DEDICADA creada (fuera del pool).", WORKER_NAME
        )
    return _dedicated_conn


def _reset_worker_connection() -> None:
    global _dedicated_conn
    if _dedicated_conn is not None:
        try:
            _dedicated_conn.close()
        except Exception:
            pass
    _dedicated_conn = None


# ── Helpers BD ───────────────────────────────────────────────────────────────


def _table_exists(conn: _pyodbc.Connection, schema: str, name: str) -> bool:
    """True si la tabla existe en el catálogo SQL Server."""
    try:
        cur = conn.cursor()
        cur.execute(
            """SELECT 1
               FROM sys.tables t
               JOIN sys.schemas s ON s.schema_id = t.schema_id
               WHERE s.name = ? AND t.name = ?""",
            (schema, name),
        )
        row = cur.fetchone()
        cur.close()
        return row is not None
    except Exception:
        return False


def _resolve_company_id(conn: _pyodbc.Connection) -> Optional[str]:
    """Resuelve company_id Grupo Pàver para los INSERTs (RLS ADR-005).

    Estrategia robusta: env override → primer company activo no-demo →
    primer company activo. Si no se puede resolver, retorna None y los
    INSERTs que requieran company_id se omiten (degraded mode).
    """
    env_cid = os.environ.get("PAVER_DEFAULT_COMPANY_ID")
    if env_cid:
        return env_cid
    try:
        cur = conn.cursor()
        cur.execute(
            """SELECT TOP 1 CAST(id AS NVARCHAR(36)) AS cid
               FROM dbo.companies
               WHERE is_active = 1
               ORDER BY ISNULL(is_demo_data, 1) ASC, created_at ASC"""
        )
        row = cur.fetchone()
        cur.close()
        if row and row[0]:
            return str(row[0])
    except Exception:
        pass
    return None


def _resolve_director_staff_id(conn: _pyodbc.Connection) -> Optional[str]:
    """Director Xavier Fontcuberta — único usuario real (security_level=7)."""
    try:
        cur = conn.cursor()
        cur.execute(
            """SELECT TOP 1 CAST(id AS NVARCHAR(36))
               FROM dbo.staff
               WHERE security_level = 7 AND is_active = 1
               ORDER BY created_at"""
        )
        row = cur.fetchone()
        cur.close()
        if row and row[0]:
            return str(row[0])
    except Exception:
        pass
    return None


# ── 1. Carga del catálogo de invariantes compliance ──────────────────────────


def _fetch_compliance_invariants(
    conn: _pyodbc.Connection,
) -> List[Dict[str, Any]]:
    """Devuelve TODAS las invariantes con category='compliance' activas,
    además de las 5 INV IATF requeridas del brief (aunque su categoría no
    fuera compliance estricta).

    Cada item: {code, name, severity, verification_query}.
    """
    rows: List[Dict[str, Any]] = []
    try:
        cur = conn.cursor()
        # Tomamos compliance + las IATF requeridas (UNION) — sin duplicar code.
        placeholders = ",".join(["?"] * len(IATF_INV_CODES_REQUIRED))
        cur.execute(
            f"""SELECT code, name, violation_severity, verification_query
                FROM dbo.business_invariants
                WHERE is_active = 1
                  AND verification_query IS NOT NULL
                  AND LEN(verification_query) > 0
                  AND (category = 'compliance' OR code IN ({placeholders}))
                ORDER BY violation_severity DESC, code""",
            tuple(IATF_INV_CODES_REQUIRED),
        )
        for r in cur.fetchall():
            rows.append({
                "code": r[0],
                "name": r[1],
                "severity": (r[2] or "medium").lower(),
                "verification_query": r[3],
            })
        cur.close()
    except Exception as exc:
        logger.warning(
            "%s: no se pudo leer dbo.business_invariants: %s",
            WORKER_NAME, str(exc)[:200],
        )
    return rows


# ── 2. Ejecutar INV y detectar violaciones ───────────────────────────────────


def _run_invariant(
    conn: _pyodbc.Connection, inv: Dict[str, Any]
) -> Optional[int]:
    """Ejecuta la verification_query de un INV. Devuelve el número de
    violaciones (int >= 0) o None si la query falla por error de schema/query.
    """
    q = inv.get("verification_query") or ""
    if not q.strip():
        return None
    try:
        cur = conn.cursor()
        cur.execute(q)
        row = cur.fetchone()
        cur.close()
        if row is None or row[0] is None:
            return 0
        return int(row[0])
    except Exception as exc:
        logger.warning(
            "%s: INV %s verification_query error: %s",
            WORKER_NAME, inv.get("code"), str(exc)[:200],
        )
        try:
            conn.rollback()
        except Exception:
            pass
        return None


def _check_all_inv(
    conn: _pyodbc.Connection,
) -> Tuple[List[Dict[str, Any]], int, int]:
    """Ejecuta TODAS las INV compliance + IATF requeridas.

    Returns:
        (violations, total_checked, errored)
        - violations: lista de dicts {code, name, severity, violations_count}
        - total_checked: cantidad de INV cuya query ejecutó OK
        - errored: cantidad de INV cuya query falló (no cuenta como violación)
    """
    inv_catalog = _fetch_compliance_invariants(conn)
    violations: List[Dict[str, Any]] = []
    total_checked = 0
    errored = 0

    for inv in inv_catalog:
        result = _run_invariant(conn, inv)
        if result is None:
            errored += 1
            continue
        total_checked += 1
        if result > 0:
            violations.append({
                "code": inv["code"],
                "name": inv.get("name") or inv["code"],
                "severity": inv.get("severity") or "medium",
                "violations_count": result,
            })

    return violations, total_checked, errored


# ── 3. Logging a dome_audit.audit_log ────────────────────────────────────────


def _log_violations(
    conn: _pyodbc.Connection, violations: List[Dict[str, Any]]
) -> None:
    """INSERT por violación en dome_audit.audit_log con metadata estructurada."""
    if not violations:
        return
    if not _table_exists(conn, "dome_audit", "audit_log"):
        logger.warning(
            "%s: dome_audit.audit_log no existe — no se loguean violaciones.",
            WORKER_NAME,
        )
        return
    try:
        cur = conn.cursor()
        for v in violations:
            # Schema dome_audit.audit_log (V565):
            #   table_name, operation, operation_timestamp, affected_row_count, audit_user
            cur.execute(
                """INSERT INTO dome_audit.audit_log
                       (table_name, operation, operation_timestamp,
                        affected_row_count, audit_user)
                   VALUES (?, ?, SYSUTCDATETIME(), ?, ?)""",
                (
                    f"iatf.{v['code']}",
                    EVENT_TYPE_VIOLATION,
                    int(v.get("violations_count") or 0),
                    AUDIT_USER,
                ),
            )
        cur.close()
        logger.info(
            "%s: %d violaciones IATF logueadas a dome_audit.audit_log.",
            WORKER_NAME, len(violations),
        )
    except Exception as exc:
        logger.warning(
            "%s: error logueando violaciones: %s", WORKER_NAME, str(exc)[:200],
        )


# ── 4. Action items (deduplicado) ────────────────────────────────────────────


def _action_item_already_open_today(
    conn: _pyodbc.Connection, inv_code: str
) -> bool:
    """True si ya hay un action_item open/in_progress hoy para este INV."""
    try:
        cur = conn.cursor()
        cur.execute(
            """SELECT 1
               FROM knowledge.action_items
               WHERE source_table = 'dbo.business_invariants'
                 AND source_id = ?
                 AND status IN ('open','in_progress')
                 AND CAST(created_at AS DATE) = CAST(SYSUTCDATETIME() AS DATE)""",
            (inv_code,),
        )
        row = cur.fetchone()
        cur.close()
        return row is not None
    except Exception:
        return False


def _create_action_items(
    conn: _pyodbc.Connection,
    violations: List[Dict[str, Any]],
    company_id: Optional[str],
    director_staff_id: Optional[str],
) -> int:
    """Crea un action_item por violación si no existe abierto hoy.

    Devuelve número de action_items creados.
    """
    if not violations:
        return 0
    if not _table_exists(conn, "knowledge", "action_items"):
        logger.warning(
            "%s: knowledge.action_items no existe — sin action_items.",
            WORKER_NAME,
        )
        return 0
    if not company_id:
        logger.warning(
            "%s: company_id no resoluble — action_items omitidos.", WORKER_NAME,
        )
        return 0

    created = 0
    cur = conn.cursor()
    for v in violations:
        code = v["code"]
        if _action_item_already_open_today(conn, code):
            continue
        severity = v.get("severity") or "medium"
        priority = PRIORITY_BY_SEVERITY.get(severity, "P2")
        title = (
            f"IATF {code} — {v.get('violations_count') or 0} violaciones detectadas "
            f"(severity={severity})"
        )
        metadata = json.dumps({
            "inv_code": code,
            "inv_name": v.get("name") or code,
            "severity": severity,
            "violations_count": int(v.get("violations_count") or 0),
            "worker": WORKER_NAME,
        })
        try:
            cur.execute(
                """INSERT INTO knowledge.action_items
                       (id, title, priority, status, source_table, source_id,
                        assigned_to_staff_id, metadata_json,
                        company_id, created_at, created_by,
                        modified_at, modified_by)
                   VALUES (NEWID(), ?, ?, 'open',
                           'dbo.business_invariants', ?, ?, ?, ?,
                           SYSUTCDATETIME(), ?, SYSUTCDATETIME(), ?)""",
                (
                    title,
                    priority,
                    code,
                    director_staff_id,
                    metadata,
                    company_id,
                    WORKER_NAME,
                    WORKER_NAME,
                ),
            )
            created += 1
        except Exception as exc:
            logger.warning(
                "%s: error creando action_item code=%s: %s",
                WORKER_NAME, code, str(exc)[:200],
            )
            try:
                conn.rollback()
            except Exception:
                pass
    cur.close()
    if created > 0:
        logger.info(
            "%s: %d action_items creados (deduplicados intra-día).",
            WORKER_NAME, created,
        )
    return created


# ── 5. Escalado Director (3 días críticos consecutivos) ──────────────────────


def _consecutive_critical_streak_days(
    conn: _pyodbc.Connection, inv_code: str
) -> int:
    """Cuenta días consecutivos (incluyendo hoy) en que este INV ha tenido
    al menos un evento iatf.compliance.violation en dome_audit.audit_log.

    Si el log no existe, retorna 1 (se considera el evento de hoy como streak=1).
    """
    if not _table_exists(conn, "dome_audit", "audit_log"):
        return 1
    try:
        # Días distintos con eventos para este INV en últimos 30 días.
        cur = conn.cursor()
        cur.execute(
            """SELECT DISTINCT CAST(operation_timestamp AS DATE) AS d
               FROM dome_audit.audit_log
               WHERE table_name = ?
                 AND operation = ?
                 AND operation_timestamp >= DATEADD(DAY, -30, SYSUTCDATETIME())
               ORDER BY d DESC""",
            (f"iatf.{inv_code}", EVENT_TYPE_VIOLATION),
        )
        days = [r[0] for r in cur.fetchall()]
        cur.close()
        if not days:
            return 1  # hoy cuenta como 1 día de streak mínimo
        # Contar racha consecutiva terminando hoy o ayer.
        today = date.today()
        streak = 0
        expected = today
        for d in days:
            if d == expected or d == expected - timedelta(days=1):
                streak += 1
                expected = d - timedelta(days=1)
            else:
                break
        return max(streak, 1)
    except Exception:
        return 1


def _escalation_already_open(
    conn: _pyodbc.Connection, inv_code: str
) -> bool:
    """True si ya hay un director_escalation no resuelto para este INV."""
    try:
        cur = conn.cursor()
        cur.execute(
            """SELECT 1
               FROM dome_core.director_escalations
               WHERE source_schema = 'dbo'
                 AND source_table = 'business_invariants'
                 AND reason_code = ?
                 AND resolved_at_utc IS NULL""",
            (f"IATF_CRITICAL:{inv_code}"[:40],),
        )
        row = cur.fetchone()
        cur.close()
        return row is not None
    except Exception:
        return False


def _insert_director_escalation(
    conn: _pyodbc.Connection,
    reason_code: str,
    severity: str,
    company_id: str,
    source_row_uuid: Optional[str] = None,
) -> bool:
    """INSERT en dome_core.director_escalations. severity ∈ LOW|MEDIUM|HIGH|CRITICAL."""
    if not _table_exists(conn, "dome_core", "director_escalations"):
        return False
    try:
        cur = conn.cursor()
        # source_row_uuid es NOT NULL en V661 — usamos NEWID() si no se pasa.
        if source_row_uuid:
            cur.execute(
                """INSERT INTO dome_core.director_escalations
                       (source_schema, source_table, source_row_uuid,
                        reason_code, severity, company_id)
                   VALUES ('dbo', 'business_invariants', ?, ?, ?, ?)""",
                (source_row_uuid, reason_code[:40], severity, company_id),
            )
        else:
            cur.execute(
                """INSERT INTO dome_core.director_escalations
                       (source_schema, source_table, source_row_uuid,
                        reason_code, severity, company_id)
                   VALUES ('dbo', 'business_invariants', NEWID(), ?, ?, ?)""",
                (reason_code[:40], severity, company_id),
            )
        cur.close()
        return True
    except Exception as exc:
        logger.warning(
            "%s: error INSERT director_escalation %s: %s",
            WORKER_NAME, reason_code, str(exc)[:200],
        )
        try:
            conn.rollback()
        except Exception:
            pass
        return False


def _maybe_escalate(
    conn: _pyodbc.Connection,
    violations: List[Dict[str, Any]],
    company_id: Optional[str],
) -> int:
    """Escala a Director si severity='critical' y streak >= 3 días.

    Devuelve número de escalations insertadas.
    """
    if not violations:
        return 0
    if not company_id:
        return 0
    escalated = 0
    for v in violations:
        if (v.get("severity") or "").lower() != "critical":
            continue
        streak = _consecutive_critical_streak_days(conn, v["code"])
        if streak < CRITICAL_STREAK_THRESHOLD_DAYS:
            continue
        if _escalation_already_open(conn, v["code"]):
            continue
        reason_code = f"IATF_CRITICAL:{v['code']}"
        if _insert_director_escalation(
            conn, reason_code, "CRITICAL", company_id,
        ):
            escalated += 1
            logger.warning(
                "%s: ESCALATION Director — INV %s critical streak=%d días",
                WORKER_NAME, v["code"], streak,
            )
            # Log de la escalation a audit_log para hash-chain.
            try:
                cur = conn.cursor()
                cur.execute(
                    """INSERT INTO dome_audit.audit_log
                           (table_name, operation, operation_timestamp,
                            affected_row_count, audit_user)
                       VALUES (?, ?, SYSUTCDATETIME(), ?, ?)""",
                    (
                        f"iatf.{v['code']}",
                        EVENT_TYPE_ESCALATION,
                        streak,
                        AUDIT_USER,
                    ),
                )
                cur.close()
            except Exception:
                pass
    return escalated


# ── 6. Reporte resumido (compliance.audit_reports si existe, fallback log) ──


def _report_already_today(
    conn: _pyodbc.Connection, company_id: str
) -> bool:
    """True si ya existe un report IATF_DAILY hoy para este company."""
    if not _table_exists(conn, "compliance", "audit_reports"):
        return False
    try:
        cur = conn.cursor()
        cur.execute(
            """SELECT 1
               FROM compliance.audit_reports
               WHERE report_date = CAST(SYSUTCDATETIME() AS DATE)
                 AND report_type = ?
                 AND company_id = ?""",
            (REPORT_TYPE, company_id),
        )
        row = cur.fetchone()
        cur.close()
        return row is not None
    except Exception:
        return False


def _compute_risk_score(
    violations: List[Dict[str, Any]], total_checked: int
) -> float:
    """Risk score 0-100. Pondera severity (critical=10, high=5, medium=2, low=1).
    Normalizado contra total INV chequeadas."""
    if total_checked <= 0:
        return 0.0
    weights = {"critical": 10.0, "high": 5.0, "medium": 2.0, "low": 1.0}
    score = 0.0
    for v in violations:
        w = weights.get((v.get("severity") or "").lower(), 1.0)
        score += w
    raw = (score / float(total_checked)) * 10.0
    return round(min(100.0, max(0.0, raw)), 2)


def _generate_audit_report(
    conn: _pyodbc.Connection,
    violations: List[Dict[str, Any]],
    total_checked: int,
    errored: int,
    company_id: Optional[str],
) -> bool:
    """Genera reporte resumido. Si compliance.audit_reports existe lo persiste
    estructurado; si no, fall back a dome_audit.audit_log (no es fallo).

    Devuelve True si reporte persistido en su tabla canónica.
    """
    violations_count = sum(int(v.get("violations_count") or 0) for v in violations)
    coverage_pct = 100.0
    if total_checked + errored > 0:
        coverage_pct = round(
            (total_checked / float(total_checked + errored)) * 100.0, 2
        )
    risk_score = _compute_risk_score(violations, total_checked)
    inv_codes_failed = json.dumps([v["code"] for v in violations])

    if _table_exists(conn, "compliance", "audit_reports") and company_id:
        if _report_already_today(conn, company_id):
            logger.info(
                "%s: reporte IATF_DAILY ya existe hoy (idempotencia).",
                WORKER_NAME,
            )
            return True
        try:
            cur = conn.cursor()
            cur.execute(
                """INSERT INTO compliance.audit_reports
                       (report_date, report_type, total_inv_checked,
                        violations_count, coverage_pct, risk_score,
                        inv_codes_failed, director_notified, company_id)
                   VALUES (CAST(SYSUTCDATETIME() AS DATE), ?, ?, ?, ?, ?, ?, 0, ?)""",
                (
                    REPORT_TYPE,
                    total_checked,
                    violations_count,
                    coverage_pct,
                    risk_score,
                    inv_codes_failed,
                    company_id,
                ),
            )
            cur.close()
            logger.info(
                "%s: reporte persistido compliance.audit_reports "
                "(checked=%d, violations=%d, coverage=%.2f%%, risk=%.2f).",
                WORKER_NAME, total_checked, violations_count,
                coverage_pct, risk_score,
            )
            return True
        except Exception as exc:
            logger.warning(
                "%s: error INSERT compliance.audit_reports: %s — fallback log.",
                WORKER_NAME, str(exc)[:200],
            )

    # Fallback: dome_audit.audit_log
    if _table_exists(conn, "dome_audit", "audit_log"):
        try:
            cur = conn.cursor()
            cur.execute(
                """INSERT INTO dome_audit.audit_log
                       (table_name, operation, operation_timestamp,
                        affected_row_count, audit_user)
                   VALUES (?, ?, SYSUTCDATETIME(), ?, ?)""",
                (
                    f"compliance.audit_reports.IATF_DAILY",
                    EVENT_TYPE_REPORT,
                    int(violations_count),
                    AUDIT_USER,
                ),
            )
            cur.close()
            logger.info(
                "%s: reporte fallback log (checked=%d, violations=%d, "
                "coverage=%.2f%%, risk=%.2f).",
                WORKER_NAME, total_checked, violations_count,
                coverage_pct, risk_score,
            )
        except Exception as exc:
            logger.warning(
                "%s: error fallback log reporte: %s",
                WORKER_NAME, str(exc)[:200],
            )
    return False


# ── 7. Streak cobertura degradada (7 días <100%) ─────────────────────────────


def _check_streak_failure(
    conn: _pyodbc.Connection, company_id: Optional[str]
) -> bool:
    """Si la cobertura ha sido <100% durante COVERAGE_DEGRADED_STREAK_DAYS
    consecutivos, escala a Director vía dome_core.director_escalations
    (reason_code='IATF_COVERAGE_DEGRADED').

    Solo aplica si compliance.audit_reports existe (necesita historia).
    """
    if not _table_exists(conn, "compliance", "audit_reports"):
        return False
    if not company_id:
        return False
    try:
        cur = conn.cursor()
        cur.execute(
            """SELECT TOP (?) report_date, coverage_pct
               FROM compliance.audit_reports
               WHERE report_type = ?
                 AND company_id = ?
               ORDER BY report_date DESC""",
            (COVERAGE_DEGRADED_STREAK_DAYS, REPORT_TYPE, company_id),
        )
        rows = cur.fetchall()
        cur.close()
        if len(rows) < COVERAGE_DEGRADED_STREAK_DAYS:
            return False
        all_below_100 = all(
            (r[1] is not None and float(r[1]) < 100.0) for r in rows
        )
        if not all_below_100:
            return False
        # Escalar (dedup vía resolved_at_utc IS NULL)
        if _escalation_already_open_coverage(conn):
            return False
        if _insert_director_escalation(
            conn, "IATF_COVERAGE_DEGRADED", "HIGH", company_id,
        ):
            logger.warning(
                "%s: ESCALATION coverage <100%% %d días consecutivos.",
                WORKER_NAME, COVERAGE_DEGRADED_STREAK_DAYS,
            )
            return True
    except Exception as exc:
        logger.warning(
            "%s: error _check_streak_failure: %s", WORKER_NAME, str(exc)[:200],
        )
    return False


def _escalation_already_open_coverage(conn: _pyodbc.Connection) -> bool:
    try:
        cur = conn.cursor()
        cur.execute(
            """SELECT 1
               FROM dome_core.director_escalations
               WHERE reason_code = 'IATF_COVERAGE_DEGRADED'
                 AND resolved_at_utc IS NULL"""
        )
        row = cur.fetchone()
        cur.close()
        return row is not None
    except Exception:
        return False


# ── 8. Ciclo principal (sync work) ───────────────────────────────────────────


def _run_one_cycle() -> Dict[str, Any]:
    """Ejecuta UN ciclo completo del worker (sync, llamado vía to_thread).

    Devuelve estructura resumen con métricas del ciclo.
    """
    conn = _get_worker_connection()
    summary: Dict[str, Any] = {
        "ts_utc": datetime.now(timezone.utc).isoformat(),
        "checked": 0,
        "errored": 0,
        "violations": 0,
        "action_items_created": 0,
        "escalations": 0,
        "coverage_escalation": False,
        "report_persisted": False,
    }
    try:
        company_id = _resolve_company_id(conn)
        director_staff_id = _resolve_director_staff_id(conn)

        violations, total_checked, errored = _check_all_inv(conn)
        summary["checked"] = total_checked
        summary["errored"] = errored
        summary["violations"] = len(violations)

        if violations:
            _log_violations(conn, violations)
            summary["action_items_created"] = _create_action_items(
                conn, violations, company_id, director_staff_id,
            )
            summary["escalations"] = _maybe_escalate(
                conn, violations, company_id,
            )

        summary["report_persisted"] = _generate_audit_report(
            conn, violations, total_checked, errored, company_id,
        )
        summary["coverage_escalation"] = _check_streak_failure(
            conn, company_id,
        )

        logger.info(
            "%s ciclo OK: checked=%d errored=%d violations=%d "
            "action_items=%d escalations=%d coverage_esc=%s",
            WORKER_NAME, summary["checked"], summary["errored"],
            summary["violations"], summary["action_items_created"],
            summary["escalations"], summary["coverage_escalation"],
        )
    except Exception:
        # Si error catastrófico (p.ej. conn rota), reset y propagar.
        logger.exception("%s ciclo fallido — resetting conexión", WORKER_NAME)
        _reset_worker_connection()
        raise
    return summary


# ── 9. Cron loop (02:00 UTC nightly) ─────────────────────────────────────────


def _seconds_until_next_run() -> float:
    """Calcula segundos hasta el próximo 02:00 UTC."""
    now = datetime.now(timezone.utc)
    target = now.replace(
        hour=SCHEDULE_HOUR, minute=SCHEDULE_MINUTE, second=0, microsecond=0,
    )
    if target <= now:
        target = target + timedelta(days=1)
    return max(1.0, (target - now).total_seconds())


async def iatf_compliance_audit_worker_loop() -> None:
    """Loop principal: duerme hasta 02:00 UTC, ejecuta ciclo, repite.

    Ante CancelledError sale limpio. Ante errores aplica backoff exponencial.
    """
    if not IATF_COMPLIANCE_WORKER_ENABLED:
        logger.info(
            "%s desactivado (IATF_COMPLIANCE_WORKER_ENABLED=False).",
            WORKER_NAME,
        )
        return

    logger.info(
        "%s iniciado — schedule diario %02d:%02d UTC.",
        WORKER_NAME, SCHEDULE_HOUR, SCHEDULE_MINUTE,
    )
    backoff = MIN_BACKOFF
    while True:
        try:
            wait_s = _seconds_until_next_run()
            logger.info(
                "%s: esperando %.0fs hasta próximo ciclo (%02d:%02d UTC).",
                WORKER_NAME, wait_s, SCHEDULE_HOUR, SCHEDULE_MINUTE,
            )
            await asyncio.sleep(wait_s)
            # Ciclo principal
            summary = await asyncio.to_thread(_run_one_cycle)
            # Reset backoff
            backoff = MIN_BACKOFF
            _ = summary  # silenciar lint; el logger ya volcó info
        except asyncio.CancelledError:
            logger.info("%s cancelado.", WORKER_NAME)
            _reset_worker_connection()
            raise
        except Exception as exc:
            logger.error(
                "%s error en ciclo: %s — backoff %.0fs",
                WORKER_NAME, str(exc)[:200], backoff,
            )
            try:
                await asyncio.sleep(backoff)
            except asyncio.CancelledError:
                _reset_worker_connection()
                raise
            backoff = min(backoff * 2.0, MAX_BACKOFF)
