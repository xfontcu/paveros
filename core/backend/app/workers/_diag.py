"""
═══════════════════════════════════════════════════════════════════════
 DIAGNOSTIC HELPERS — workers internos (ADR-011, 2026-05-20)
═══════════════════════════════════════════════════════════════════════

 Funciones de soporte para entender causas raiz cuando el pool exhibe
 sintomas anomalos. NO usan el pool principal — abren conexiones aisladas
 (con timeout corto) para no contaminar la diagnostica.

 Diseño:
   - Sin dependencias circulares con database.py (importan pyodbc directo)
   - Cada funcion timeout 5s, abre y cierra su propia conexion
   - Log estructurado en JSON-friendly (extra={...})
═══════════════════════════════════════════════════════════════════════
"""

import logging
import pyodbc

from app.config import settings

# V703 (2026-06-03): RLS fail-open eliminado en fn_rls_dept_company_demo.
# Diagnostic helpers abren conexiones aisladas sin middleware -> fijar admin context.
# Import condicional: si Sonnet-MM aun no aplico database.py, fallback no-op.
try:
    from app.database import set_admin_session_context
except ImportError:
    def set_admin_session_context(conn) -> None:  # type: ignore[misc]
        """Fallback no-op si app.database aun no exporta el helper."""
        return None

logger = logging.getLogger("app.workers._diag")


def dump_active_sql_sessions(context_tag: str, max_rows: int = 10) -> None:
    """Dump de sesiones SQL Server activas con bloqueos o waits.

    Cuando el event_worker tiene timeout (45s), llamamos a esta funcion para
    capturar evidencia de QUE estaba pasando en SQL Server. Asi, la proxima
    vez podremos diagnosticar la causa raiz real en lugar de adivinar.

    Args:
        context_tag: etiqueta para el log (p.ej. 'event_worker_timeout').
        max_rows: maximo de sesiones a dumpear.

    No lanza excepciones: silenciosamente loguea error si la conexion falla.
    """
    sql = """
    SELECT TOP (?)
        r.session_id,
        s.login_name,
        s.host_name,
        s.program_name,
        r.status,
        r.command,
        r.wait_type,
        r.wait_time,
        r.blocking_session_id,
        r.cpu_time,
        r.total_elapsed_time,
        DB_NAME(r.database_id) AS db_name,
        LEFT(t.text, 500) AS sql_text
    FROM sys.dm_exec_requests r
    JOIN sys.dm_exec_sessions s ON s.session_id = r.session_id
    OUTER APPLY sys.dm_exec_sql_text(r.sql_handle) t
    WHERE r.session_id <> @@SPID
      AND s.is_user_process = 1
      AND (
            r.blocking_session_id <> 0
         OR r.wait_type IS NOT NULL
         OR r.total_elapsed_time > 5000
          )
    ORDER BY r.total_elapsed_time DESC;
    """

    conn = None
    try:
        conn = pyodbc.connect(
            settings.get_connection_string(),
            autocommit=True,
            timeout=5,
        )
        # V703: admin bypass para diagnostic helper interno (sin middleware).
        # dm_exec_* DMVs no estan bajo RLS, pero JOINs futuros a tablas app si.
        set_admin_session_context(conn)
        cur = conn.cursor()
        cur.execute(sql, [max_rows])
        rows = cur.fetchall()
        cur.close()

        if not rows:
            logger.warning(
                "Diag[%s]: 0 sesiones SQL bloqueadas / lentas. "
                "El timeout puede deberse a problema interno del driver pyodbc.",
                context_tag,
            )
            return

        logger.critical(
            "Diag[%s]: %d sesion(es) SQL bloqueadas/lentas detectadas en momento del timeout:",
            context_tag, len(rows),
        )
        for r in rows:
            logger.critical(
                "  sid=%s login=%s prog=%s status=%s wait=%s wait_ms=%s "
                "blocked_by=%s cpu_ms=%s elapsed_ms=%s db=%s sql=%r",
                r.session_id, r.login_name, r.program_name, r.status,
                r.wait_type, r.wait_time, r.blocking_session_id,
                r.cpu_time, r.total_elapsed_time, r.db_name,
                (r.sql_text or "")[:200],
            )
    except Exception as exc:
        logger.error("Diag[%s]: no se pudo capturar diagnostico SQL: %s", context_tag, exc)
    finally:
        if conn is not None:
            try:
                conn.close()
            except Exception:
                pass
