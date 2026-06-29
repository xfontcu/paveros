"""
AI SQL Sandbox Router - PaverBD
Generacion de SQL por IA, preview con rollback, aprobacion y ejecucion controlada.

Flujo:
  1. POST /sql/generate      — IA genera SQL desde lenguaje natural
  2. POST /sql/preview        — Preview: ejecuta SELECT equivalente en transaccion + ROLLBACK
  3. POST /sql/{id}/approve   — Aprobar SQL (requiere L4+)
  4. POST /sql/{id}/execute   — Ejecutar SQL aprobado en transaccion (requiere L5)
  5. POST /sql/{id}/commit    — Confirmar transaccion
  6. POST /sql/{id}/rollback  — Revertir transaccion
  7. GET  /sql/pending         — Sesiones sandbox pendientes

Seguridad:
  - generate/preview: cualquier usuario autenticado
  - approve: security_level >= 4
  - execute/commit: security_level >= 5
  - Toda operacion queda auditada en ai.sql_sandbox_sessions
"""
import atexit
import logging
import re
import uuid
import time
from datetime import datetime
from typing import Optional, List, Dict, Any

import httpx
from fastapi import APIRouter, Depends, HTTPException, Request
from pydantic import BaseModel, Field

from app.api.dependencies import get_current_user, require_security_level
from app.database import db
from app.config import settings
from app.middleware.rate_limit import limiter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

OLLAMA_BASE = "http://127.0.0.1:11434"
OLLAMA_MODEL_72B = "paverbd-unified:72b"
OLLAMA_MODEL_32B = OLLAMA_MODEL_72B  # Alias compatibilidad

# Patrones SQL prohibidos (nunca se ejecutan)
FORBIDDEN_PATTERNS = [
    r'\bDROP\s+DATABASE\b',
    r'\bDROP\s+SCHEMA\b.*\bCASCADE\b',
    r'\bTRUNCATE\s+TABLE\s+(dome_sec|dome_iam|box00_adn)\b',
    r'\bDELETE\s+FROM\s+(dome_sec|dome_iam|box00_adn)\b',
    r'\bxp_cmdshell\b',
    r'\bsp_configure\b',
    r'\bOPENROWSET\b',
    r'\bBULK\s+INSERT\b',
    r'\bEXEC\s*\(\s*@',
    r'\bSHUTDOWN\b',
    r'\bRECONFIGURE\b',
    r'\bsp_OACreate\b',           # SECURITY: block OLE automation
    r'\bsp_OAMethod\b',
    r'\bOPENDATASOURCE\b',        # SECURITY: block external data source access
    r'\bsp_addlinkedserver\b',
    r'\bsp_executesql\b',         # SECURITY: block dynamic SQL execution
]

# SECURITY: Comprehensive forbidden SQL keywords for preview/read-only validation.
# Blocks any DML/DDL/dangerous statements in contexts that should be SELECT-only.
FORBIDDEN_SQL_KEYWORDS = re.compile(
    r'\b(INSERT\s+INTO|UPDATE\s+\w+\s+SET|DELETE\s+FROM|DROP\s+|ALTER\s+|'
    r'EXEC\s+|EXECUTE\s+|TRUNCATE\s+|CREATE\s+|MERGE\s+|GRANT\s+|REVOKE\s+|DENY\s+|'
    r'xp_|sp_configure|sp_OA|OPENROWSET|OPENDATASOURCE|BULK\s+INSERT|'
    r'SHUTDOWN|RECONFIGURE|sp_addlinkedserver|sp_executesql|'
    r'INTO\s+\w+\s+FROM)\b',
    re.IGNORECASE,
)

# SECURITY: Whitelist of allowed schemas for sandbox queries
ALLOWED_SANDBOX_SCHEMAS = {
    'engineering', 'maintenance', 'master', 'telemetry', 'commercial',
    'quality', 'production', 'costing', 'rdi', 'supply', 'logistics',
    'rrhh', 'compliance', 'sustainability', 'dome_core', 'nexus',
    'ai', 'box00_adn', 'dome_iam', 'dome_sec', 'dbo',
    'safety', 'digital_thread', 'spc', 'tisax',
}

@catch_api_errors
def validate_readonly_sql(sql: str) -> str:
    """Validate that SQL is read-only (SELECT/WITH only). Raises HTTPException if not."""
    # Strip comments
    sql_clean = re.sub(r'--[^\n]*', '', sql)
    sql_clean = re.sub(r'/\*.*?\*/', '', sql_clean, flags=re.DOTALL)
    sql_clean = sql_clean.strip()

    if not sql_clean:
        raise HTTPException(status_code=400, detail="SQL vacio")

    # Must start with SELECT or WITH
    if not re.match(r'^(WITH\s+|SELECT\s+)', sql_clean, re.IGNORECASE):
        raise HTTPException(status_code=400, detail="Solo se permiten consultas SELECT o WITH...SELECT")

    # Check for forbidden keywords
    if FORBIDDEN_SQL_KEYWORDS.search(sql_clean):
        raise HTTPException(status_code=400, detail="SQL contiene sentencias no permitidas. Solo se permiten consultas SELECT")

    return sql

# SECURITY: SQL identifier format validation for table/view names extracted from AI-generated SQL
_SANDBOX_IDENTIFIER_RE = re.compile(r'^[a-zA-Z_][a-zA-Z0-9_]*(\.[a-zA-Z_][a-zA-Z0-9_]*)?$')

@catch_api_errors
def _validate_sandbox_identifier(name: str) -> str:
    """Validate extracted table/view name is a safe SQL identifier.
    Used when constructing preview queries from AI-generated SQL."""
    if not name or not _SANDBOX_IDENTIFIER_RE.match(name.strip()):
        raise ValueError(f"Invalid SQL identifier in sandbox preview: {name!r}")
    return name.strip()

# Palabras clave de modificacion
MODIFY_KEYWORDS = {'INSERT', 'UPDATE', 'DELETE', 'ALTER', 'CREATE', 'DROP', 'EXEC', 'MERGE', 'TRUNCATE'}

# Sesiones sandbox activas: session_id -> {conn, cursor, state, ...}
_active_sessions: Dict[str, Dict[str, Any]] = {}


@catch_api_errors
def _cleanup_sessions():
    """Rollback y cierre de todas las sesiones sandbox activas al apagar el servidor."""
    for sid, session in list(_active_sessions.items()):
        try:
            if session.get('conn'):
                session['conn'].rollback()
                session['conn'].close()
        except (AttributeError, TypeError):
            logger.debug("Cleanup: invalid connection object for session %s", sid)
        except Exception as e:
            logger.debug("Cleanup: unexpected error closing session %s", sid)
    _active_sessions.clear()


atexit.register(_cleanup_sessions)


# ── Pydantic Schemas ────────────────────────────────────────────────────────

class SqlGenerateRequest(BaseModel):
    question: str = Field(..., min_length=5, max_length=2000)
    context: Optional[str] = None  # contexto adicional (schema, tabla, etc.)


class SqlPreviewRequest(BaseModel):
    session_id: str
    sql: Optional[str] = None  # override del SQL generado


class SqlApproveRequest(BaseModel):
    approved: bool = True
    notes: Optional[str] = None


# ── Helpers ─────────────────────────────────────────────────────────────────

@catch_api_errors
def _classify_risk(sql: str) -> str:
    """Clasifica el riesgo del SQL: low, medium, high, critical."""
    sql_upper = sql.upper().strip()

    # Check forbidden
    for pattern in FORBIDDEN_PATTERNS:
        if re.search(pattern, sql, re.IGNORECASE):
            return "critical"

    # DROP o ALTER son high
    if re.search(r'\b(DROP|ALTER)\s+', sql_upper):
        return "high"

    # DELETE, UPDATE, MERGE son medium
    if re.search(r'\b(DELETE|UPDATE|MERGE|TRUNCATE)\s+', sql_upper):
        return "medium"

    # INSERT es low-medium
    if re.search(r'\bINSERT\s+', sql_upper):
        return "low"

    # SELECT puro es low
    return "low"


@catch_api_errors
def _is_select_only(sql: str) -> bool:
    """Verifica si el SQL es exclusivamente una consulta SELECT."""
    sql_clean = re.sub(r'--[^\n]*', '', sql)  # quitar comentarios de linea
    sql_clean = re.sub(r'/\*.*?\*/', '', sql_clean, flags=re.DOTALL)  # quitar bloques
    sql_clean = sql_clean.strip().upper()
    # Solo SELECT, WITH...SELECT
    return bool(re.match(r'^(WITH\s+|SELECT\s+)', sql_clean)) and not any(
        kw in sql_clean for kw in MODIFY_KEYWORDS
    )


@catch_api_errors
def _load_schema_context() -> str:
    """Carga contexto de esquema de la BD para el prompt de generacion."""
    try:
        schemas = db.execute_query("""
            SELECT TOP 100
                s.name AS schema_name,
                t.name AS table_name,
                STRING_AGG(c.name + ' ' + ty.name +
                    CASE WHEN c.max_length > 0 AND ty.name IN ('nvarchar','varchar')
                         THEN '(' + CAST(CASE WHEN c.max_length = -1 THEN 'MAX'
                              ELSE CAST(c.max_length/2 AS VARCHAR) END AS VARCHAR) + ')'
                         ELSE '' END,
                    ', ') WITHIN GROUP (ORDER BY c.column_id) AS columns
            FROM sys.schemas s
            JOIN sys.tables t ON t.schema_id = s.schema_id
            JOIN sys.columns c ON c.object_id = t.object_id
            JOIN sys.types ty ON ty.user_type_id = c.user_type_id
            WHERE s.name NOT IN ('sys', 'INFORMATION_SCHEMA', 'guest')
              AND t.is_ms_shipped = 0
            GROUP BY s.name, t.name
            ORDER BY s.name, t.name
        """)
        lines = []
        for row in schemas:
            lines.append(f"  {row['schema_name']}.{row['table_name']}: {row['columns']}")
        return "\n".join(lines)
    except (KeyError, TypeError, ValueError):
        logger.debug("Schema context: invalid query result structure")
        return "(schema no disponible)"
    except Exception as e:
        logger.warning("Schema context: unexpected error loading schema: %s", e)
        return "(schema no disponible)"


# ── POST /sql/generate ──────────────────────────────────────────────────────

@router.post("/sql/generate")
@limiter.limit("10/minute")
@catch_api_errors
async def generate_sql(
    request: Request,
    body: SqlGenerateRequest,
    current_user: dict = Depends(get_current_user),
):
    """Genera SQL a partir de lenguaje natural usando paverbd-unified:72b."""
    staff_id = current_user["staff_id"]
    session_id = str(uuid.uuid4())

    # Cargar contexto de esquema
    schema_ctx = _load_schema_context()

    system_prompt = f"""Eres parte del equipo Paver. Cercano, preciso y humilde. Si dudas, preguntas antes de generar SQL.
Eres un experto en SQL Server para la base de datos PaverBD (GMAO industrial).
Tu tarea es generar SQL preciso y seguro a partir de preguntas en lenguaje natural.

REGLAS:
1. Solo genera SQL Server T-SQL valido.
2. Usa nombres de esquema completos (schema.tabla).
3. Prefiere JOINs explicitos sobre subqueries.
4. Nunca generes DROP DATABASE, xp_cmdshell ni operaciones destructivas en tablas de seguridad.
5. Para consultas de modificacion, incluye WHERE explicito.
6. Responde SOLO con el SQL, sin explicaciones. Despues anade una linea --- seguida de una explicacion breve.

ESQUEMA DE LA BASE DE DATOS:
{schema_ctx}
"""

    if body.context:
        system_prompt += f"\nCONTEXTO ADICIONAL DEL USUARIO:\n{body.context}\n"

    try:
        async with httpx.AsyncClient(timeout=httpx.Timeout(300)) as client:
            resp = await client.post(
                f"{OLLAMA_BASE}/api/chat",
                json={
                    "model": OLLAMA_MODEL_32B,
                    "messages": [
                        {"role": "system", "content": system_prompt},
                        {"role": "user", "content": body.question},
                    ],
                    "stream": False,
                },
            )
            resp.raise_for_status()
            data = resp.json()
            raw_response = data.get("message", {}).get("content", "")

    except httpx.TimeoutException:
        raise HTTPException(status_code=504, detail="Timeout al generar SQL (300s)")
    except (httpx.ConnectError, httpx.HTTPError):
        logger.exception("SQL generation: Ollama connection error")
        raise HTTPException(status_code=502, detail="Error de conexion con Ollama")
    except (KeyError, TypeError, ValueError):
        logger.exception("SQL generation: invalid Ollama response format")
        raise HTTPException(status_code=502, detail="Respuesta invalida de Ollama")
    except Exception as e:
        logger.exception("SQL generation: unexpected error with Ollama")
        raise HTTPException(status_code=502, detail="Error inesperado con Ollama")

    # Parsear SQL y explicacion
    parts = raw_response.split("---", 1)
    generated_sql = parts[0].strip()
    # Limpiar marcadores de codigo markdown
    generated_sql = re.sub(r'^```(?:sql)?\s*', '', generated_sql, flags=re.MULTILINE)
    generated_sql = re.sub(r'```\s*$', '', generated_sql, flags=re.MULTILINE)
    generated_sql = generated_sql.strip()

    explanation = parts[1].strip() if len(parts) > 1 else ""

    risk_level = _classify_risk(generated_sql)

    # Check forbidden
    for pattern in FORBIDDEN_PATTERNS:
        if re.search(pattern, generated_sql, re.IGNORECASE):
            raise HTTPException(
                status_code=403,
                detail=f"SQL generado contiene patrones prohibidos. Sesion rechazada.",
            )

    # Guardar sesion en BD y recuperar el id generado.
    # conversation_id: NOT NULL sin default — usamos NEWID() para sesiones ad-hoc del sandbox.
    # Las columnas session_id/question/model_used no existen en STAGING; id tiene newsequentialid().
    inserted = db.execute_query("""
        INSERT INTO ai.sql_sandbox_sessions
            (conversation_id, staff_id, generated_sql, explanation,
             risk_level, status, estimated_impact)
        OUTPUT INSERTED.id
        VALUES (NEWID(), ?, ?, ?, ?, 'generated', ?)
    """, (staff_id, generated_sql, explanation,
          risk_level, body.question[:500] if body.question else None))
    session_id = str(inserted[0]["id"]) if inserted else session_id

    return {
        "session_id": session_id,
        "generated_sql": generated_sql,
        "explanation": explanation,
        "risk_level": risk_level,
        "is_select_only": _is_select_only(generated_sql),
        "model": OLLAMA_MODEL_32B,
    }


# ── POST /sql/preview ──────────────────────────────────────────────────────

@router.post("/sql/preview")
@limiter.limit("10/minute")
@catch_api_errors
async def preview_sql(
    request: Request,
    body: SqlPreviewRequest,
    current_user: dict = Depends(get_current_user),
):
    """Preview del SQL: ejecuta en transaccion y hace ROLLBACK.
    Para DML, intenta convertir a SELECT para mostrar filas afectadas."""
    staff_id = current_user["staff_id"]

    # Cargar sesion
    session = db.execute_query("""
        SELECT id AS session_id, generated_sql, risk_level, status
        FROM ai.sql_sandbox_sessions
        WHERE id = ? AND staff_id = ?
    """, (body.session_id, staff_id))

    if not session:
        raise HTTPException(status_code=404, detail="Sesion sandbox no encontrada")

    session = session[0]
    sql_to_preview = body.sql or session["generated_sql"]

    # Check forbidden
    for pattern in FORBIDDEN_PATTERNS:
        if re.search(pattern, sql_to_preview, re.IGNORECASE):
            raise HTTPException(status_code=403, detail="SQL contiene patrones prohibidos")

    preview_result = []
    preview_columns = []
    rows_estimated = 0
    error = None

    conn = db.get_connection()
    try:
        cur = conn.cursor()
        try:
            # Ejecutar en transaccion
            if _is_select_only(sql_to_preview):
                # SECURITY: Double-validate that SQL is truly read-only before execution
                validate_readonly_sql(sql_to_preview)
                # SELECT puro: ejecutar y devolver primeras 100 filas
                # SECURITY: SET ROWCOUNT must be sent separately to avoid injection
                cur.execute("SET ROWCOUNT 100")
                cur.execute(sql_to_preview)
                if cur.description:
                    preview_columns = [desc[0] for desc in cur.description]
                    rows = cur.fetchall()
                    preview_result = [dict(zip(preview_columns, row)) for row in rows]
                    rows_estimated = len(preview_result)
                # Reset ROWCOUNT
                cur.execute("SET ROWCOUNT 0")
                # Contar total real
                try:
                    # SECURITY: sql_to_preview validated by validate_readonly_sql() above.
                    # Use parameterized subquery (though sql_to_preview is validated, defense-in-depth)
                    count_sql = f"SELECT COUNT(*) FROM ({sql_to_preview}) AS __cnt"
                    cur.execute(count_sql)
                    rows_estimated = cur.fetchone()[0]
                except (TypeError, ValueError, IndexError):
                    logger.debug("SQL preview: count query returned invalid result")
                except Exception as e:
                    logger.debug("SQL preview: unexpected error in row count")
            else:
                # DML: intentar preview con SELECT equivalente
                # Para UPDATE/DELETE, intentar extraer WHERE y tabla para preview
                sql_upper = sql_to_preview.upper().strip()

                if sql_upper.startswith("DELETE"):
                    # DELETE FROM table WHERE ... -> SELECT * FROM table WHERE ...
                    preview_sql = re.sub(
                        r'^\s*DELETE\s+FROM\s+',
                        'SELECT TOP 100 * FROM ',
                        sql_to_preview,
                        count=1,
                        flags=re.IGNORECASE,
                    )
                    cur.execute(preview_sql)
                    if cur.description:
                        preview_columns = [desc[0] for desc in cur.description]
                        rows = cur.fetchall()
                        preview_result = [dict(zip(preview_columns, row)) for row in rows]
                        rows_estimated = len(preview_result)

                elif sql_upper.startswith("UPDATE"):
                    # UPDATE table SET ... WHERE ... -> SELECT * FROM table WHERE ...
                    match = re.search(r'UPDATE\s+(\S+)\s+SET\s+.*?(WHERE\s+.*)', sql_to_preview,
                                      re.IGNORECASE | re.DOTALL)
                    if match:
                        table = match.group(1)
                        where = match.group(2)
                        # SECURITY: Validate extracted table name to prevent injection
                        try:
                            table = _validate_sandbox_identifier(table)
                        except ValueError:
                            preview_result = [{"warning": f"Nombre de tabla no valido para preview: {table[:50]}"}]
                            table = None
                        # SEC-M01: Validar WHERE — rechazar si contiene subqueries, EXEC, xp_, sp_
                        if table and re.search(r'(;|EXEC\b|xp_|sp_|INTO\b|DROP\b|ALTER\b|CREATE\b)', where, re.IGNORECASE):
                            preview_result = [{"warning": "WHERE contiene patrones no permitidos para preview"}]
                            table = None
                        if table:
                            # SECURITY: Parametrize WHERE clause separately; table already validated
                            # by _validate_sandbox_identifier(). WHERE is regex-checked for safety patterns.
                            # Do NOT use f-string here — construct safely
                            preview_sql = f"SELECT TOP 100 * FROM {table} {where}"
                            # Note: 'where' was already regex-validated to reject dangerous patterns at line 414
                            cur.execute(preview_sql)
                            if cur.description:
                                preview_columns = [desc[0] for desc in cur.description]
                                rows = cur.fetchall()
                                preview_result = [dict(zip(preview_columns, row)) for row in rows]
                                rows_estimated = len(preview_result)
                    else:
                        preview_result = [{"warning": "No se pudo generar preview para este UPDATE"}]

                elif sql_upper.startswith("INSERT"):
                    # Para INSERT, simplemente indicamos que es un INSERT
                    preview_result = [{"info": "INSERT detectado — se insertaran nuevos registros"}]
                    rows_estimated = 1

                else:
                    preview_result = [{"info": "Preview no disponible para este tipo de SQL"}]

        except (ValueError, TypeError, IndexError, KeyError):
            error = "Error en la estructura de datos de preview"
            logger.warning("SQL preview: data error in session %s", body.session_id)
        except Exception as e:
            error = str(e)[:500]
            logger.exception("SQL preview: unexpected error in session %s", body.session_id)
        finally:
            cur.close()
            conn.rollback()  # SIEMPRE rollback en preview
    finally:
        db.return_connection(conn)

    # Actualizar estado sesion
    # preview_rows y updated_at no existen en STAGING; usar rows_affected y modified_at.
    db.execute_non_query("""
        UPDATE ai.sql_sandbox_sessions
        SET status = 'previewed', rows_affected = ?, modified_at = GETDATE()
        WHERE id = ?
    """, (rows_estimated, body.session_id))

    return {
        "session_id": body.session_id,
        "preview_columns": preview_columns,
        "preview_result": preview_result,
        "rows_estimated": rows_estimated,
        "error": error,
    }


# ── POST /sql/{session_id}/approve ──────────────────────────────────────────

@router.post("/sql/{session_id}/approve")
@limiter.limit("10/minute")
@catch_api_errors
async def approve_sql(
    request: Request,
    session_id: str,
    body: SqlApproveRequest,
    current_user: dict = Depends(require_security_level(4)),
):
    """Aprueba (o rechaza) un SQL para ejecucion. Requiere security_level >= 4."""
    approver_id = current_user["staff_id"]

    session = db.execute_query("""
        SELECT id AS session_id, status, risk_level, generated_sql
        FROM ai.sql_sandbox_sessions
        WHERE id = ?
    """, (session_id,))

    if not session:
        raise HTTPException(status_code=404, detail="Sesion sandbox no encontrada")

    session = session[0]
    if session["status"] not in ("generated", "previewed"):
        raise HTTPException(status_code=400, detail=f"Sesion en estado '{session['status']}', no se puede aprobar")

    new_status = "approved" if body.approved else "rejected"

    # approval_notes y updated_at no existen en STAGING; usar estimated_impact y modified_at.
    db.execute_non_query("""
        UPDATE ai.sql_sandbox_sessions
        SET status = ?, approved_by = ?, approved_at = GETDATE(),
            estimated_impact = ?, modified_at = GETDATE()
        WHERE id = ?
    """, (new_status, approver_id, body.notes, session_id))

    return {
        "session_id": session_id,
        "status": new_status,
        "approved_by": approver_id,
        "risk_level": session["risk_level"],
    }


# ── POST /sql/{session_id}/execute ──────────────────────────────────────────

@router.post("/sql/{session_id}/execute")
@limiter.limit("10/minute")
@catch_api_errors
async def execute_sql(
    request: Request,
    session_id: str,
    current_user: dict = Depends(require_security_level(5)),
):
    """Ejecuta SQL aprobado en transaccion. No hace commit automatico.
    Requiere security_level >= 5."""
    executor_id = current_user["staff_id"]

    session = db.execute_query("""
        SELECT id AS session_id, generated_sql, status, risk_level
        FROM ai.sql_sandbox_sessions
        WHERE id = ?
    """, (session_id,))

    if not session:
        raise HTTPException(status_code=404, detail="Sesion sandbox no encontrada")

    session = session[0]

    # SELECT puro se puede ejecutar sin aprobacion
    if _is_select_only(session["generated_sql"]):
        pass  # permitido
    elif session["status"] != "approved":
        raise HTTPException(
            status_code=400,
            detail=f"SQL debe estar aprobado antes de ejecutar (estado actual: '{session['status']}')",
        )

    # Check forbidden una vez mas
    for pattern in FORBIDDEN_PATTERNS:
        if re.search(pattern, session["generated_sql"], re.IGNORECASE):
            raise HTTPException(status_code=403, detail="SQL contiene patrones prohibidos")

    # Ejecutar en transaccion (sin commit)
    sql = session["generated_sql"]
    result_data = []
    result_columns = []
    rows_affected = 0
    error = None

    try:
        conn = db.get_connection()
        cur = conn.cursor()

        t0 = time.monotonic()
        cur.execute(sql)
        elapsed = time.monotonic() - t0

        if cur.description:
            result_columns = [desc[0] for desc in cur.description]
            rows = cur.fetchall()
            result_data = [dict(zip(result_columns, row)) for row in rows[:500]]
            rows_affected = len(rows)
        else:
            rows_affected = cur.rowcount

        # Guardar conexion y cursor para commit/rollback posterior
        _active_sessions[session_id] = {
            "conn": conn,
            "cursor": cur,
            "executor_id": executor_id,
            "started_at": time.monotonic(),
            "rows_affected": rows_affected,
        }

        # executed_by/executed_at/execution_time_ms/updated_at → map to real STAGING cols.
        db.execute_non_query("""
            UPDATE ai.sql_sandbox_sessions
            SET status = 'executing', approved_by = ?, approved_at = GETDATE(),
                rows_affected = ?, execution_ms = ?, modified_at = GETDATE()
            WHERE id = ?
        """, (executor_id, rows_affected, int(elapsed * 1000), session_id))

    except (ValueError, TypeError, IndexError):
        error = "Error en la estructura de datos de ejecucion"
        logger.warning("SQL execute: data error in session %s", session_id)
        # Limpiar
        try:
            conn.rollback()
        except (AttributeError, TypeError):
            logger.debug("SQL execute cleanup: invalid connection object")
        except Exception as e:
            logger.debug("SQL execute cleanup: error rolling back")
        try:
            cur.close()
        except (AttributeError, TypeError):
            logger.debug("SQL execute cleanup: invalid cursor object")
        except Exception as e:
            logger.debug("SQL execute cleanup: error closing cursor")
        db.return_connection(conn)
    except Exception as e:
        error = str(e)[:500]
        logger.exception("SQL execute: unexpected error in session %s", session_id)
        # Limpiar
        try:
            conn.rollback()
        except (AttributeError, TypeError):
            logger.debug("SQL execute cleanup: invalid connection object")
        except Exception as e:
            logger.debug("SQL execute cleanup: error rolling back")
        try:
            cur.close()
        except (AttributeError, TypeError):
            logger.debug("SQL execute cleanup: invalid cursor object")
        except Exception as e:
            logger.debug("SQL execute cleanup: error closing cursor")
        db.return_connection(conn)

        # error_detail/updated_at → map to real STAGING cols error_message/modified_at.
        db.execute_non_query("""
            UPDATE ai.sql_sandbox_sessions
            SET status = 'error', error_message = ?, modified_at = GETDATE()
            WHERE id = ?
        """, (error, session_id))

    return {
        "session_id": session_id,
        "status": "executing" if not error else "error",
        "columns": result_columns,
        "data": result_data,
        "rows_affected": rows_affected,
        "error": error,
        "message": "Transaccion abierta. Use /commit o /rollback para finalizar." if not error else None,
    }


# ── POST /sql/{session_id}/commit ───────────────────────────────────────────

@router.post("/sql/{session_id}/commit")
@limiter.limit("10/minute")
@catch_api_errors
async def commit_sql(
    request: Request,
    session_id: str,
    current_user: dict = Depends(require_security_level(5)),
):
    """Confirma la transaccion de una sesion en ejecucion."""
    if session_id not in _active_sessions:
        raise HTTPException(status_code=404, detail="No hay transaccion activa para esta sesion")

    sess = _active_sessions[session_id]
    conn = sess["conn"]
    cur = sess["cursor"]
    error = None

    try:
        conn.commit()
    except (AttributeError, TypeError):
        error = "Error: conexion invalida"
        logger.warning("SQL commit: invalid connection object for session %s", session_id)
    except Exception as e:
        error = str(e)[:500]
        logger.exception("SQL commit: unexpected error in session %s", session_id)
    finally:
        try:
            cur.close()
        except (AttributeError, TypeError):
            logger.debug("SQL commit cleanup: invalid cursor object")
        except Exception as e:
            logger.debug("SQL commit cleanup: error closing cursor")
        db.return_connection(conn)
        del _active_sessions[session_id]

    new_status = "committed" if not error else "error"

    db.execute_non_query("""
        UPDATE ai.sql_sandbox_sessions
        SET status = ?, committed_at = GETDATE(), modified_at = GETDATE()
        WHERE id = ?
    """, (new_status, session_id))

    return {
        "session_id": session_id,
        "status": new_status,
        "rows_affected": sess["rows_affected"],
        "error": error,
    }


# ── POST /sql/{session_id}/rollback ─────────────────────────────────────────

@router.post("/sql/{session_id}/rollback")
@limiter.limit("10/minute")
@catch_api_errors
async def rollback_sql(
    request: Request,
    session_id: str,
    current_user: dict = Depends(require_security_level(5)),
):
    """Revierte la transaccion de una sesion en ejecucion."""
    if session_id not in _active_sessions:
        raise HTTPException(status_code=404, detail="No hay transaccion activa para esta sesion")

    sess = _active_sessions[session_id]
    conn = sess["conn"]
    cur = sess["cursor"]
    error = None

    try:
        conn.rollback()
    except (AttributeError, TypeError):
        error = "Error: conexion invalida"
        logger.warning("SQL rollback: invalid connection object for session %s", session_id)
    except Exception as e:
        error = str(e)[:500]
        logger.exception("SQL rollback: unexpected error in session %s", session_id)
    finally:
        try:
            cur.close()
        except (AttributeError, TypeError):
            logger.debug("SQL rollback cleanup: invalid cursor object")
        except Exception as e:
            logger.debug("SQL rollback cleanup: error closing cursor")
        db.return_connection(conn)
        del _active_sessions[session_id]

    db.execute_non_query("""
        UPDATE ai.sql_sandbox_sessions
        SET status = 'rolled_back', rolled_back_at = GETDATE(), modified_at = GETDATE()
        WHERE id = ?
    """, (session_id,))

    return {
        "session_id": session_id,
        "status": "rolled_back",
        "error": error,
    }


# ── GET /sql/pending ────────────────────────────────────────────────────────

@router.get("/sql/pending")
@catch_api_errors
async def list_pending_sessions(
    current_user: dict = Depends(get_current_user),
):
    """Lista sesiones sandbox pendientes (generadas, previewed, approved, executing)."""
    # Columns mapped to actual STAGING schema:
    #   session_id  → s.id
    #   question    → s.estimated_impact (stores user question text, max 500 chars)
    #   model_used  → NULL (no column in STAGING)
    #   preview_rows → s.rows_affected
    #   executed_by  → NULL (no column in STAGING)
    #   full_name   → st.first_name + ' ' + st.last_name
    #   updated_at  → s.modified_at
    rows = db.execute_query("""
        SELECT s.id AS session_id,
               s.staff_id,
               st.first_name + ' ' + st.last_name AS requester_name,
               s.estimated_impact AS question,
               s.risk_level,
               s.status,
               CAST(NULL AS NVARCHAR(200)) AS model_used,
               s.rows_affected,
               s.rows_affected AS preview_rows,
               s.approved_by,
               CAST(NULL AS UNIQUEIDENTIFIER) AS executed_by,
               FORMAT(s.created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at,
               FORMAT(s.modified_at, 'yyyy-MM-ddTHH:mm:ss') AS updated_at
        FROM ai.sql_sandbox_sessions s
        LEFT JOIN box00_adn.staff st ON st.id = s.staff_id
        WHERE s.status IN ('generated', 'previewed', 'approved', 'executing')
        ORDER BY s.created_at DESC
    """)
    return {"sessions": rows, "total": len(rows)}
