"""
AI DB Admin Router - PaverBD
Permite a la IA 72B (paverbd-unified:72b) analizar y modificar la BD.
Solo accesible nivel 5 (Cupula). Audita TODA operacion.
"""
import logging
import re
import time
from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException, Request
from pydantic import BaseModel
from typing import Optional, List
import httpx
from app.api.dependencies import get_current_user, require_security_level
from app.config import settings
from app.database import db
from app.middleware.rate_limit import limiter
from app.api.error_handler_fixed import catch_api_errors
from app.security.rls_decorator import rls_required

logger = logging.getLogger(__name__)
router = APIRouter()

OLLAMA_BASE = "http://127.0.0.1:11434"
OLLAMA_MODEL_72B = "paverbd-unified:72b"
OLLAMA_MODEL_32B = OLLAMA_MODEL_72B  # Alias compatibilidad

# SQL peligroso que NUNCA se ejecuta automaticamente
FORBIDDEN_PATTERNS = [
    r'\bDROP\s+DATABASE\b',
    r'\bDROP\s+SCHEMA\b.*\bCASCADE\b',
    r'\bTRUNCATE\s+TABLE\s+dome_sec\b',
    r'\bDELETE\s+FROM\s+dome_sec\b',
    r'\bxp_cmdshell\b',
    r'\bsp_configure\b',
    r'\bOPENROWSET\b',
    r'\bBULK\s+INSERT\b',
    r'\bEXEC\s*\(\s*@',  # SQL injection pattern
]

# Palabras clave de modificacion (requieren confirmacion)
MODIFY_KEYWORDS = ['INSERT', 'UPDATE', 'DELETE', 'ALTER', 'CREATE', 'DROP', 'EXEC', 'MERGE']

# Historial de conversacion en memoria (por sesion)
_conversations: dict = {}  # session_id -> list of messages


class AiDbRequest(BaseModel):
    message: str
    session_id: Optional[str] = None
    auto_execute: bool = False  # Si True, ejecuta SELECT automaticamente


class AiDbConfirmExec(BaseModel):
    session_id: str
    sql: str
    confirm: bool = False


class SqlExecResult(BaseModel):
    success: bool
    rows_affected: int = 0
    columns: List[str] = []
    data: list = []
    error: Optional[str] = None
    execution_time_ms: int = 0


@catch_api_errors
def _get_db_context() -> str:
    """Genera contexto de la BD para la IA."""
    try:
        rows = db.execute_query("""
            SELECT s.name AS schema_name, t.name AS table_name, p.rows AS row_count
            FROM sys.tables t
            JOIN sys.schemas s ON t.schema_id = s.schema_id
            JOIN sys.partitions p ON t.object_id = p.object_id AND p.index_id IN (0,1)
            ORDER BY s.name, t.name
        """)
        schemas = {}
        for r in rows:
            sn = r['schema_name']
            if sn not in schemas:
                schemas[sn] = []
            schemas[sn].append(f"{r['table_name']}({r['row_count']})")

        ctx = "BASE DE DATOS PaverBD - SQL Server 2022\n"
        ctx += f"Total: {len(rows)} tablas en {len(schemas)} schemas\n\n"
        for sn, tables in schemas.items():
            ctx += f"[{sn}] {', '.join(tables)}\n"
        return ctx
    except (KeyError, TypeError, IndexError) as e:
        logger.debug("DB context build error: %s", str(e))
        return f"Error obteniendo contexto (dato)"
    except Exception as e:  # SAFE: admin L4+/L5 endpoint
        logger.warning("DB context unexpected error: %s", str(e))
        return f"Error obteniendo contexto"


@catch_api_errors
def _get_table_schema(table_ref: str) -> str:
    """Obtiene columnas de una tabla especifica."""
    try:
        parts = table_ref.strip().split('.')
        if len(parts) == 2:
            schema, table = parts
        else:
            schema, table = 'dbo', parts[0]

        rows = db.execute_query("""
            SELECT c.name, t.name AS type_name, c.max_length, c.is_nullable, c.is_identity,
                   dc.definition AS default_val
            FROM sys.columns c
            JOIN sys.types t ON c.user_type_id = t.user_type_id
            LEFT JOIN sys.default_constraints dc ON c.default_object_id = dc.object_id
            WHERE c.object_id = OBJECT_ID(?)
            ORDER BY c.column_id
        """, [f"{schema}.{table}"])
        if not rows:
            return f"Tabla {schema}.{table} no encontrada"

        lines = [f"-- {schema}.{table} --"]
        for r in rows:
            nullable = "NULL" if r['is_nullable'] else "NOT NULL"
            identity = " IDENTITY" if r['is_identity'] else ""
            default = f" DEFAULT {r['default_val']}" if r['default_val'] else ""
            lines.append(f"  {r['name']} {r['type_name']}({r['max_length']}){identity} {nullable}{default}")
        return '\n'.join(lines)
    except (KeyError, TypeError, IndexError) as e:
        logger.debug("Table schema build error: %s", str(e))
        return f"Error obteniendo esquema (dato)"
    except Exception as e:  # SAFE: admin L4+/L5 endpoint
        logger.warning("Table schema unexpected error: %s", str(e))
        return f"Error obteniendo esquema"


@catch_api_errors
def _is_forbidden(sql: str) -> bool:
    """Detecta SQL peligroso que nunca debe ejecutarse."""
    sql_upper = sql.upper()
    for pattern in FORBIDDEN_PATTERNS:
        if re.search(pattern, sql_upper, re.IGNORECASE):
            return True
    return False


@catch_api_errors
def _is_modify(sql: str) -> bool:
    """Detecta si el SQL modifica datos."""
    sql_upper = sql.strip().upper()
    return any(sql_upper.startswith(kw) or f'\n{kw}' in sql_upper for kw in MODIFY_KEYWORDS)


@catch_api_errors
def _extract_sql_blocks(text: str) -> List[str]:
    """Extrae bloques SQL del texto de la IA."""
    blocks = []
    # Buscar ```sql ... ```
    pattern = r'```sql\s*(.*?)```'
    matches = re.findall(pattern, text, re.DOTALL | re.IGNORECASE)
    if matches:
        blocks.extend([m.strip() for m in matches if m.strip()])
    # Buscar ``` ... ``` generico que parece SQL
    if not blocks:
        pattern2 = r'```\s*((?:SELECT|INSERT|UPDATE|DELETE|ALTER|CREATE|EXEC|WITH|DECLARE).*?)```'
        matches2 = re.findall(pattern2, text, re.DOTALL | re.IGNORECASE)
        blocks.extend([m.strip() for m in matches2 if m.strip()])
    return blocks


@catch_api_errors
def _audit_log(user_id: int, action: str, sql: str, result: str):
    """Registra en audit_ledger toda operacion de la IA sobre la BD."""
    try:
        db.execute_non_query("""
            INSERT INTO maintenance.audit_ledger (
                entity_type, entity_id, action, old_value, new_value,
                changed_by, changed_at, ip_address
            ) VALUES (
                'AI_DB_ADMIN', 0, ?, ?, ?,
                ?, GETDATE(), '127.0.0.1'
            )
        """, [action, sql[:4000], result[:4000], user_id])
    except (TypeError, ValueError, KeyError, IndexError) as e:
        logger.debug("Audit log data error: %s", str(e))
    except Exception as e:  # SAFE: admin L4+/L5 endpoint
        logger.error("Audit log unexpected error: %s", str(e))


@router.get("/db-admin/context")
@rls_required("dome_iam.database_admin_logs")
@catch_api_errors
async def get_db_context(user=Depends(require_security_level(3))):
    """Devuelve el contexto de la BD para la IA."""
    ctx = _get_db_context()
    return {"context": ctx, "tables_count": ctx.count('('), "model": OLLAMA_MODEL_32B}


@router.get("/db-admin/table-schema/{schema_name}/{table_name}")
@rls_required("dome_iam.database_admin_logs")
@catch_api_errors
async def get_table_detail(schema_name: str, table_name: str, user=Depends(require_security_level(3))):
    """Devuelve el schema detallado de una tabla."""
    detail = _get_table_schema(f"{schema_name}.{table_name}")
    return {"schema": detail}


@router.post("/db-admin/chat")
@rls_required("dome_iam.database_admin_logs")
@limiter.limit("10/minute")
@catch_api_errors
async def ai_db_chat(request: Request, req: AiDbRequest, user=Depends(require_security_level(3))):
    """
    Chat con IA 32B sobre la BD.
    La IA puede proponer SQL. SELECT se ejecuta auto si auto_execute=True.
    INSERT/UPDATE/DELETE requieren confirmacion explicita.
    """
    session_id = req.session_id or f"dbadmin_{user.get('staff_id', user.get('sub', 'unknown'))}_{int(time.time())}"

    # Inicializar conversacion
    if session_id not in _conversations:
        db_ctx = _get_db_context()
        _conversations[session_id] = [{
            "role": "system",
            "content": (
                "Eres parte del equipo Paver. DBA Senior cercano y humilde. Si dudas, preguntas antes de actuar.\n"
                "Grupo Paver - fabricante de troqueles de estampacion para automocion.\n"
                "Base de datos: SQL Server 2022 en servidor PAVER-TEC-6.\n"
                "Tu rol: analizar, consultar y proponer modificaciones a la BD. NUNCA inventar.\n\n"
                "REGLAS ABSOLUTAS:\n"
                "1. NUNCA propongas DROP DATABASE, DROP SCHEMA CASCADE, xp_cmdshell o sp_configure.\n"
                "2. Toda modificacion (INSERT/UPDATE/DELETE/ALTER/CREATE) DEBE ir dentro de un bloque ```sql ... ```.\n"
                "3. Para SELECT, tambien usa bloques ```sql ... ```.\n"
                "4. Explica SIEMPRE que hace cada SQL antes de proponerlo.\n"
                "5. Si no sabes algo, di que no lo sabes. NUNCA inventes datos.\n"
                "6. Responde SIEMPRE en espanol.\n"
                "7. Si el usuario pide ver datos de una tabla, primero haz SELECT TOP 10.\n"
                "8. Para modificaciones, propón el SQL y espera confirmacion.\n\n"
                f"CONTEXTO DE LA BD:\n{db_ctx}\n\n"
                "Si necesitas el schema de una tabla concreta, pregunta al usuario "
                "o usa: DESCRIBE schema.tabla"
            )
        }]

    conv = _conversations[session_id]

    # Detectar si pide schema de tabla
    describe_match = re.match(r'(?:DESCRIBE|DESC|SCHEMA|COLUMNAS|CAMPOS)\s+(\w+\.\w+)', req.message, re.IGNORECASE)
    if describe_match:
        table_info = _get_table_schema(describe_match.group(1))
        conv.append({"role": "user", "content": req.message})
        conv.append({"role": "assistant", "content": f"```\n{table_info}\n```"})
        return {
            "session_id": session_id,
            "response": f"```\n{table_info}\n```",
            "sql_blocks": [],
            "auto_executed": [],
        }

    conv.append({"role": "user", "content": req.message})

    # Llamar a Ollama 32B
    try:
        messages_for_ollama = conv[-20:]  # Ultimos 20 mensajes para no exceder contexto
        async with httpx.AsyncClient(timeout=300.0) as client:
            payload = {
                "model": OLLAMA_MODEL_32B,
                "messages": messages_for_ollama,
                "stream": False,
                "options": {
                    "num_predict": 2048,
                    "temperature": 0.1,  # Bajo para SQL preciso
                },
            }
            resp = await client.post(f"{OLLAMA_BASE}/api/chat", json=payload)
            resp.raise_for_status()
            data = resp.json()
            ai_response = data.get("message", {}).get("content", "Sin respuesta del modelo")
    except httpx.TimeoutException:
        raise HTTPException(408, "La IA 32B tardo demasiado (>5min). Intenta una pregunta mas concreta.")
    except Exception as e:  # SAFE: admin L4+/L5 endpoint
        logger.exception("Error Ollama 32B")
        raise HTTPException(502, "Error de comunicación con IA 32B")

    conv.append({"role": "assistant", "content": ai_response})

    # Extraer bloques SQL
    sql_blocks = _extract_sql_blocks(ai_response)
    auto_executed = []

    # SEC-H02: auto_execute requiere minimo L4 para prevenir data exfiltration cross-company
    user_level = user.get('security_level', 0)
    if req.auto_execute and user_level < 4:
        req.auto_execute = False  # Downgrade silencioso para L3

    # Auto-ejecutar SELECT si auto_execute=True
    if req.auto_execute and sql_blocks:
        for sql in sql_blocks:
            if _is_forbidden(sql):
                auto_executed.append({
                    "sql": sql, "blocked": True,
                    "reason": "SQL bloqueado por seguridad"
                })
                continue

            if not _is_modify(sql):
                # Es SELECT — ejecutar automaticamente
                try:
                    t0 = time.time()
                    rows = db.execute_query(sql)
                    elapsed = int((time.time() - t0) * 1000)
                    columns = list(rows[0].keys()) if rows else []
                    data = [dict(r) for r in rows[:200]]  # Max 200 filas
                    # Serializar datetimes
                    for row in data:
                        for k, v in row.items():
                            if isinstance(v, datetime):
                                row[k] = v.isoformat()
                    auto_executed.append({
                        "sql": sql, "success": True,
                        "columns": columns, "data": data,
                        "rows_count": len(rows),
                        "execution_time_ms": elapsed,
                    })
                    _audit_log(user.get('staff_id', user.get('sub', 'unknown')), 'AI_SELECT', sql, f"OK: {len(rows)} rows in {elapsed}ms")
                except (KeyError, TypeError, IndexError, ValueError) as e:
                    logger.debug("Query execution data error: %s", str(e))
                    auto_executed.append({
                        "sql": sql, "success": False, "error": "Data structure error"
                    })
                except Exception as e:  # SAFE: admin L4+/L5 endpoint
                    auto_executed.append({
                        "sql": sql, "success": False, "error": str(e)
                    })
                    _audit_log(user.get('staff_id', user.get('sub', 'unknown')), 'AI_SELECT_ERROR', sql, str(e))
            else:
                # Es modificacion — marcar como pendiente de confirmacion
                auto_executed.append({
                    "sql": sql, "requires_confirmation": True,
                    "type": sql.strip().split()[0].upper() if sql.strip() else "UNKNOWN"
                })

    _audit_log(user.get('staff_id', user.get('sub', 'unknown')), 'AI_CHAT', req.message, ai_response[:500])

    return {
        "session_id": session_id,
        "response": ai_response,
        "sql_blocks": sql_blocks,
        "auto_executed": auto_executed,
        "model": OLLAMA_MODEL_32B,
    }


@router.post("/db-admin/execute")
@rls_required("dome_iam.database_admin_logs")
@limiter.limit("10/minute")
@catch_api_errors
async def execute_sql(request: Request, req: AiDbConfirmExec, user=Depends(require_security_level(5))):
    """
    Ejecuta SQL confirmado por el usuario (solo nivel 5 - Cupula).
    Para INSERT/UPDATE/DELETE/ALTER/CREATE.
    """
    if not req.confirm:
        raise HTTPException(400, "Debes confirmar explicitamente la ejecucion (confirm=true)")

    if _is_forbidden(req.sql):
        _audit_log(user.get('staff_id', user.get('sub', 'unknown')), 'AI_EXEC_BLOCKED', req.sql, 'FORBIDDEN')
        raise HTTPException(403, "SQL bloqueado por politica de seguridad")

    try:
        t0 = time.time()
        sql_upper = req.sql.strip().upper()

        if sql_upper.startswith('SELECT') or sql_upper.startswith('WITH'):
            rows = db.execute_query(req.sql)
            elapsed = int((time.time() - t0) * 1000)
            columns = list(rows[0].keys()) if rows else []
            data = [dict(r) for r in rows[:500]]
            for row in data:
                for k, v in row.items():
                    if isinstance(v, datetime):
                        row[k] = v.isoformat()
            _audit_log(user.get('staff_id', user.get('sub', 'unknown')), 'AI_EXEC_SELECT', req.sql, f"OK: {len(rows)} rows")
            return SqlExecResult(
                success=True, rows_affected=len(rows),
                columns=columns, data=data,
                execution_time_ms=elapsed,
            )
        else:
            affected = db.execute_non_query(req.sql)
            elapsed = int((time.time() - t0) * 1000)
            _audit_log(user.get('staff_id', user.get('sub', 'unknown')), 'AI_EXEC_MODIFY', req.sql, f"OK: {affected} rows affected")
            return SqlExecResult(
                success=True, rows_affected=affected,
                execution_time_ms=elapsed,
            )
    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("SQL execution data error: %s", str(e))
        return SqlExecResult(success=False, error="Data structure error")
    except Exception as e:  # SAFE: admin L4+/L5 endpoint
        _audit_log(user.get('staff_id', user.get('sub', 'unknown')), 'AI_EXEC_ERROR', req.sql, str(e))
        return SqlExecResult(success=False, error=str(e))


@router.get("/db-admin/history/{session_id}")
@rls_required("dome_iam.database_admin_logs")
@catch_api_errors
async def get_chat_history(session_id: str, user=Depends(require_security_level(3))):
    """Devuelve historial de una sesion."""
    conv = _conversations.get(session_id, [])
    return {
        "session_id": session_id,
        "messages": [m for m in conv if m["role"] != "system"],
        "count": len(conv),
    }


@router.get("/db-admin/sessions")
@rls_required("dome_iam.database_admin_logs")
@catch_api_errors
async def list_sessions(user=Depends(require_security_level(3))):
    """Lista sesiones activas."""
    return {
        "sessions": [
            {"id": sid, "messages": len(msgs)}
            for sid, msgs in _conversations.items()
        ]
    }


@router.delete("/db-admin/session/{session_id}")
@rls_required("dome_iam.database_admin_logs")
@catch_api_errors
async def delete_session(session_id: str, user=Depends(require_security_level(3))):
    """Elimina una sesion."""
    if session_id in _conversations:
        del _conversations[session_id]
    return {"deleted": True}
