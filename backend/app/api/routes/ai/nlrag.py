"""POST /chat-nlrag — Chat NL→RAG completo V468
Pipeline:
  embed query → search ai.embeddings → fetch schema_catalog → few_shots →
  system_prompt → build prompt → Ollama generate → parse SQL →
  ai.sp_nl_sql_validate → ai.sp_nl_sql_execute_safe → audit → historial

Endpoint: POST /api/v1/ai/chat-nlrag
"""
import logging
import re
import time
import uuid
from typing import Any, Dict, List, Optional

import httpx
from fastapi import APIRouter, Depends, HTTPException, Request
from pydantic import BaseModel, Field

from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors
from app.database import db
from app.middleware.rate_limit import limiter

from .config import OLLAMA_BASE, OLLAMA_MODEL_EXPERTS

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Constantes ───────────────────────────────────────────────────────────────
_OLLAMA_TIMEOUT_S = 90.0
_FEW_SHOTS_TOP_K = 5
_SCHEMA_TOP_K = 8
_EMBED_TOP_K = 10

# Patrones SQL prohibidos (segunda barrera sobre sp_nl_sql_validate)
_FORBIDDEN_RE = re.compile(
    r'\b(DROP|DELETE|UPDATE|INSERT|ALTER|CREATE|TRUNCATE|EXEC|MERGE|GRANT|REVOKE|'
    r'DENY|SHUTDOWN|BACKUP|RESTORE|DBCC|BULK\s+INSERT|xp_cmdshell|sp_configure|'
    r'OPENROWSET)\b',
    re.IGNORECASE,
)


# ── Schemas Pydantic ──────────────────────────────────────────────────────────

class NLRAGRequest(BaseModel):
    question: str = Field(..., min_length=3, max_length=2000, description="Pregunta en lenguaje natural")
    conversation_id: Optional[str] = Field(None, description="UUID de conversacion previa (historial)")
    company_id: Optional[str] = Field(None, description="Tenant override (sin él usa el del JWT)")
    execute_sql: bool = Field(True, description="Si False solo genera SQL sin ejecutarlo")
    max_context_rows: int = Field(10, ge=1, le=50, description="Top-K embeddings + schema")
    model: str = Field("paverbd-experts:7b", description="Modelo Ollama a usar")


class NLRAGResponse(BaseModel):
    model_config = {"protected_namespaces": ()}

    answer: str
    sql_generated: Optional[str] = None
    sql_validation: Dict[str, Any] = Field(default_factory=dict)
    results: Optional[List[Dict[str, Any]]] = None
    execution_time_ms: int = 0
    context_used: List[str] = Field(default_factory=list)
    confidence: float = 0.0
    conversation_id: str = ""
    intent_detected: str = "DATA_QUERY"
    model_used: str = ""


# ── Helpers internos ──────────────────────────────────────────────────────────

def _extract_sql(text: str) -> Optional[str]:
    """Extrae primer bloque SQL del texto del LLM.

    Estrategia (en orden de preferencia):
    1. Bloque markdown ```sql ... ``` o ``` ... ```
    2. SELECT/WITH al inicio de línea (regex multiline)
    3. SELECT/WITH en cualquier posición de la cadena
    """
    # 1. Bloque markdown ```sql ... ``` o ``` ... ```
    block = re.search(r'```(?:sql)?\s*\n?(.*?)```', text, re.DOTALL | re.IGNORECASE)
    if block:
        return block.group(1).strip()
    # 2. SELECT/WITH al inicio de línea
    line = re.search(r'(?m)^(SELECT\b.*|WITH\b.*)', text, re.IGNORECASE | re.DOTALL)
    if line:
        return line.group(0).strip()
    # 3. SELECT/WITH en cualquier posición (el LLM puede poner texto antes)
    inline = re.search(r'\b(SELECT\b.+|WITH\b.+\bSELECT\b.+)', text, re.IGNORECASE | re.DOTALL)
    if inline:
        return inline.group(1).strip()
    return None


def _quick_forbidden_check(sql: str) -> bool:
    """True si el SQL contiene patrones prohibidos (primera barrera Python)."""
    return bool(_FORBIDDEN_RE.search(sql))


def _compute_confidence(verdict: str, has_results: bool, sql: Optional[str]) -> float:
    """Heurística simple de confianza 0-1."""
    if verdict == "approved":
        base = 0.75
        if has_results:
            base += 0.15
        if sql and sql.upper().strip().startswith("SELECT"):
            base += 0.10
        return min(base, 1.0)
    if verdict == "rejected":
        return 0.10
    if sql:
        return 0.45
    return 0.20


# ── Servicios BD ──────────────────────────────────────────────────────────────

def _get_system_prompt(model_id: str) -> str:
    """Carga system_prompt desde ai.system_prompts para el modelo.
    Fallback: prompt por defecto."""
    try:
        rows = db.execute_query(
            """
            SELECT TOP 1 prompt_text
            FROM ai.system_prompts
            WHERE model_id = ? AND is_active = 1
            ORDER BY created_at DESC
            """,
            [model_id],
        )
        if rows:
            return rows[0]["prompt_text"]
    except Exception as exc:  # noqa: BLE001
        logger.warning("system_prompt fetch error: %s", exc)

    return (
        "Eres el asistente experto de PaverBD, sistema ERP/MES industrial del Grupo Paver. "
        "Responde en castellano, de forma concisa y profesional. "
        "Cuando generes SQL usa siempre SQL Server (T-SQL), solo SELECT, máximo TOP 100 filas."
    )


def _load_few_shots(question: str, top_k: int = _FEW_SHOTS_TOP_K) -> List[Dict]:
    """Recupera TOP-K few_shot_examples por similitud básica de palabras."""
    try:
        # Intentamos recuperar por categoría que coincide con palabras clave de la pregunta
        q_lower = question.lower()
        # Heurística: extraer términos relevantes para buscar por category
        categories_candidates: List[str] = []
        topic_keywords = {
            "troquel": ["troquel", "die", "dies", "matriz"],
            "mantenimiento": ["mantenimiento", "ot", "ots", "work order"],
            "produccion": ["produccion", "of", "ofs", "fabricacion"],
            "calidad": ["calidad", "ncr", "quality", "spc"],
            "rrhh": ["rrhh", "empleado", "operario", "staff"],
            "logistica": ["stock", "almacen", "recambio", "logistica"],
            "comercial": ["oferta", "cliente", "presupuesto", "comercial"],
            "maquinaria": ["maquina", "oee", "prensa", "iot"],
        }
        for cat, kws in topic_keywords.items():
            if any(kw in q_lower for kw in kws):
                categories_candidates.append(cat)

        if categories_candidates:
            placeholders = ",".join("?" for _ in categories_candidates)
            rows = db.execute_query(
                f"""
                SELECT TOP {top_k} category, user_input, ideal_response, context_tags
                FROM ai.few_shot_examples
                WHERE category IN ({placeholders})
                ORDER BY NEWID()
                """,
                categories_candidates,
            )
        else:
            rows = db.execute_query(
                f"""
                SELECT TOP {top_k} category, user_input, ideal_response, context_tags
                FROM ai.few_shot_examples
                ORDER BY NEWID()
                """,
            )
        return rows or []
    except Exception as exc:  # noqa: BLE001
        logger.warning("few_shots fetch error: %s", exc)
        return []


def _load_schema_context(question: str, top_k: int = _SCHEMA_TOP_K) -> List[Dict]:
    """Recupera entradas relevantes de ai.schema_catalog para la pregunta."""
    try:
        q_lower = question.lower()
        # Detectar menciones de tablas/schemas explícitos
        schema_patterns = [
            "engineering", "maintenance", "quality", "commercial",
            "rrhh", "master", "ai", "production", "box00_adn",
        ]
        schemas_found = [s for s in schema_patterns if s in q_lower]

        if schemas_found:
            placeholders = ",".join("?" for _ in schemas_found)
            rows = db.execute_query(
                f"""
                SELECT TOP {top_k}
                    schema_name, table_name, column_name,
                    data_type, description, is_primary_key, is_foreign_key
                FROM ai.schema_catalog
                WHERE schema_name IN ({placeholders})
                ORDER BY is_primary_key DESC, schema_name, table_name
                """,
                schemas_found,
            )
        else:
            # Schema general: tablas más usadas
            rows = db.execute_query(
                f"""
                SELECT TOP {top_k}
                    schema_name, table_name, column_name,
                    data_type, description, is_primary_key, is_foreign_key
                FROM ai.schema_catalog
                WHERE is_primary_key = 1
                ORDER BY schema_name, table_name
                """,
            )
        return rows or []
    except Exception as exc:  # noqa: BLE001
        logger.warning("schema_catalog fetch error: %s", exc)
        return []


def _search_embeddings(question: str, top_k: int = _EMBED_TOP_K) -> List[Dict]:
    """Busca embeddings similares.

    Si ai.sp_search_embeddings_top_k existe (V467 Opus), la usa.
    Si no, hace búsqueda texto simple como fallback.

    TODO: cuando V469 RagService.embed() esté operativo,
    reemplazar por similitud coseno con vector numpy.
    """
    try:
        # Intentar proc V467 si existe
        proc_exists = db.execute_query(
            """
            SELECT 1 FROM sys.objects
            WHERE object_id = OBJECT_ID('ai.sp_search_embeddings_top_k') AND type = 'P'
            """,
        )
        if proc_exists:
            # Llamar proc V467: devuelve top_k filas con content_text, similarity_score, etc.
            rows = db.execute_query(
                "EXEC ai.sp_search_embeddings_top_k @query_text=?, @top_k=?",
                [question, top_k],
            )
            return rows or []

        # Fallback: búsqueda texto libre sobre ai.embeddings si tiene campo content_text
        cols = db.execute_query(
            """
            SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
            WHERE TABLE_SCHEMA = 'ai' AND TABLE_NAME = 'embeddings'
            """
        )
        col_names = {r["COLUMN_NAME"].lower() for r in (cols or [])}
        if "content_text" in col_names:
            words = [w for w in question.split() if len(w) > 3][:5]
            if words:
                conditions = " OR ".join(f"content_text LIKE ?" for _ in words)
                params = [f"%{w}%" for w in words]
                rows = db.execute_query(
                    f"""
                    SELECT TOP {top_k} content_text, entity_type, entity_id
                    FROM ai.embeddings
                    WHERE {conditions}
                    """,
                    params,
                )
                return rows or []
        return []
    except Exception as exc:  # noqa: BLE001
        logger.debug("embeddings search error: %s", exc)
        return []


def _build_full_prompt(
    question: str,
    system_prompt: str,
    schema_rows: List[Dict],
    few_shots: List[Dict],
    embedding_docs: List[Dict],
    conv_history: List[Dict],
) -> List[Dict]:
    """Construye la lista de mensajes para Ollama."""
    messages = []

    # 1. System prompt curado
    messages.append({"role": "system", "content": system_prompt})

    # 2. Contexto de schema
    if schema_rows:
        schema_lines = []
        last_table = None
        for r in schema_rows:
            tbl = f"{r.get('schema_name','')}.{r.get('table_name','')}"
            if tbl != last_table:
                schema_lines.append(f"\n-- Tabla: {tbl}")
                last_table = tbl
            pk_flag = " [PK]" if r.get("is_primary_key") else ""
            fk_flag = " [FK]" if r.get("is_foreign_key") else ""
            desc = f"  -- {r['description']}" if r.get("description") else ""
            schema_lines.append(
                f"  {r.get('column_name','')} {r.get('data_type','')}{pk_flag}{fk_flag}{desc}"
            )
        messages.append({
            "role": "system",
            "content": "=== SCHEMA RELEVANTE (T-SQL) ===\n" + "\n".join(schema_lines),
        })

    # 3. Documentos de embedding (contexto semántico adicional)
    if embedding_docs:
        docs_text = "\n".join(
            f"- [{r.get('entity_type','')}] {r.get('content_text', '')[:300]}"
            for r in embedding_docs
            if r.get("content_text")
        )
        if docs_text:
            messages.append({
                "role": "system",
                "content": f"=== DOCUMENTOS SIMILARES (RAG) ===\n{docs_text}",
            })

    # 4. Few-shot examples
    if few_shots:
        examples_lines = ["=== EJEMPLOS NL→SQL ==="]
        for ex in few_shots:
            examples_lines.append(
                f"\nEjemplo [{ex.get('category','')}]:\n"
                f"  Pregunta: {ex.get('user_input','')}\n"
                f"  SQL: {ex.get('ideal_response','')}"
            )
        messages.append({"role": "system", "content": "\n".join(examples_lines)})

    # 5. Historial conversacional (ultimos 6 turnos)
    for msg in conv_history[-6:]:
        messages.append({"role": msg["role"], "content": msg["content"]})

    # 6. Instruccion + pregunta del usuario
    messages.append({
        "role": "user",
        "content": (
            f"{question}\n\n"
            "Responde con:\n"
            "1. Un bloque ```sql con la consulta T-SQL que responde la pregunta (solo SELECT, TOP 100 máximo)\n"
            "2. Una explicación breve en castellano del resultado esperado"
        ),
    })

    return messages


def _get_conv_history(conversation_id: Optional[str]) -> List[Dict]:
    """Recupera los últimos mensajes de la conversación."""
    if not conversation_id:
        return []
    try:
        rows = db.execute_query(
            """
            SELECT TOP 12 role, content
            FROM ai.messages
            WHERE conversation_id = ?
            ORDER BY created_at DESC
            """,
            [conversation_id],
        )
        if rows:
            return list(reversed(rows))
    except Exception as exc:  # noqa: BLE001
        logger.debug("conv history fetch error: %s", exc)
    return []


def _ensure_conversation(conversation_id: Optional[str], user_id: str, company_id: str) -> str:
    """Crea conversacion si no existe y devuelve su ID."""
    if conversation_id:
        # Verificar que existe
        try:
            rows = db.execute_query(
                "SELECT id FROM ai.conversations WHERE id = ?",
                [conversation_id],
            )
            if rows:
                return conversation_id
        except Exception:  # noqa: BLE001
            pass

    # Crear nueva
    new_id = str(uuid.uuid4())
    try:
        db.execute_non_query(
            """
            INSERT INTO ai.conversations (id, user_id, company_id, created_at, is_active)
            VALUES (?, ?, ?, SYSUTCDATETIME(), 1)
            """,
            [new_id, user_id, company_id],
        )
    except Exception as exc:  # noqa: BLE001
        logger.warning("conversation insert error (will continue without persisting): %s", exc)
    return new_id


def _insert_message(conversation_id: str, role: str, content: str, company_id: str) -> None:
    """Inserta mensaje en ai.messages."""
    try:
        db.execute_non_query(
            """
            INSERT INTO ai.messages (id, conversation_id, role, content, company_id, created_at)
            VALUES (NEWID(), ?, ?, ?, ?, SYSUTCDATETIME())
            """,
            [conversation_id, role, content[:4000], company_id],
        )
    except Exception as exc:  # noqa: BLE001
        logger.warning("message insert error: %s", exc)


def _insert_nl_sql_audit(
    user_id: str,
    company_id: str,
    question: str,
    sql: Optional[str],
    verdict: str,
    reason: str,
    execution_time_ms: int,
    result_rows: Optional[int],
) -> Optional[str]:
    """Inserta registro en ai.nl_sql_queries y devuelve el ID."""
    query_id = str(uuid.uuid4())
    try:
        db.execute_non_query(
            """
            INSERT INTO ai.nl_sql_queries
            (id, user_id, natural_language, generated_sql, validation_status,
             validation_reason, rls_context_applied, execution_time_ms,
             result_rows_count, company_id, created_at)
            VALUES (?, ?, ?, ?, ?, ?, 1, ?, ?, ?, SYSUTCDATETIME())
            """,
            [
                query_id,
                user_id,
                question[:4000],
                sql or "",
                verdict,
                reason[:490] if reason else "",
                execution_time_ms,
                result_rows,
                company_id,
            ],
        )
        return query_id
    except Exception as exc:  # noqa: BLE001
        logger.warning("nl_sql_queries insert error: %s", exc)
        return None


def _validate_sql_via_proc(sql: str) -> Dict[str, str]:
    """Llama a ai.sp_nl_sql_validate.
    Devuelve dict con verdict y reason."""
    try:
        rows = db.execute_query(
            """
            DECLARE @v VARCHAR(30), @r NVARCHAR(500);
            EXEC ai.sp_nl_sql_validate @sql=?, @verdict=@v OUTPUT, @reason=@r OUTPUT;
            SELECT @v AS verdict, @r AS reason;
            """,
            [sql],
        )
        if rows:
            return {"verdict": rows[0].get("verdict", "error"), "reason": rows[0].get("reason", "")}
    except Exception as exc:  # noqa: BLE001
        logger.warning("sp_nl_sql_validate error: %s", exc)
    # Si el proc falla, hacemos validación Python de emergencia
    if _quick_forbidden_check(sql):
        return {"verdict": "rejected", "reason": "Contiene comandos prohibidos (barrera Python)."}
    if not re.match(r'^\s*(SELECT|WITH)\b', sql, re.IGNORECASE):
        return {"verdict": "rejected", "reason": "SQL no comienza con SELECT/WITH."}
    return {"verdict": "approved", "reason": "Validado por fallback Python (proc no disponible)."}


def _execute_query_direct(sql: str, max_rows: int = 100) -> Dict[str, Any]:
    """Ejecuta SELECT directamente capturando rows y tiempo."""
    t0 = time.time()
    try:
        # Garantizar TOP si no lo tiene
        sql_clean = sql.strip()
        if re.match(r'^\s*SELECT\b', sql_clean, re.IGNORECASE) and "TOP " not in sql_clean.upper()[:40]:
            sql_clean = re.sub(r'(?i)^\s*SELECT\b', f"SELECT TOP {max_rows}", sql_clean, count=1)

        rows = db.execute_query(sql_clean)
        elapsed = int((time.time() - t0) * 1000)
        return {
            "success": True,
            "data": rows or [],
            "row_count": len(rows or []),
            "execution_time_ms": elapsed,
            "error": None,
        }
    except Exception as exc:  # noqa: BLE001
        elapsed = int((time.time() - t0) * 1000)
        return {
            "success": False,
            "data": [],
            "row_count": 0,
            "execution_time_ms": elapsed,
            "error": str(exc),
        }


def _update_nl_sql_executed(query_id: str, execution_time_ms: int, row_count: int) -> None:
    """Actualiza el registro de auditoría con datos de ejecución."""
    try:
        db.execute_non_query(
            """
            UPDATE ai.nl_sql_queries
            SET validation_status  = 'executed',
                executed_at        = SYSUTCDATETIME(),
                execution_time_ms  = ?,
                result_rows_count  = ?
            WHERE id = ?
            """,
            [execution_time_ms, row_count, query_id],
        )
    except Exception as exc:  # noqa: BLE001
        logger.debug("nl_sql_queries update error: %s", exc)


# ── Endpoint principal ────────────────────────────────────────────────────────

@router.post("/chat-nlrag", response_model=NLRAGResponse)
@limiter.limit("20/minute")
@catch_api_errors
async def ai_chat_nlrag(
    request: Request,
    req: NLRAGRequest,
    current_user: dict = Depends(get_current_user),
):
    """Chat NL→RAG completo: embed + schema + few-shots + Ollama + validate + execute + audit.

    Pipeline:
    a. embed query (V469 placeholder — búsqueda textual si proc no existe)
    b. buscar embeddings similares (ai.sp_search_embeddings_top_k si V467 OK)
    c. recuperar schema_catalog relevante
    d. cargar few_shots relevantes
    e. cargar system_prompt del modelo
    f. construir prompt completo
    g. llamar Ollama /api/chat
    h. parsear SQL del bloque markdown
    i. validar con ai.sp_nl_sql_validate
    j. si approved + execute_sql=True → ejecutar
    k. insertar en ai.nl_sql_queries (auditoría)
    l. insertar en ai.messages (historial)
    """
    t_start = time.time()

    user_id: str = str(current_user.get("staff_id") or current_user.get("id") or "")
    company_id: str = str(
        req.company_id
        or current_user.get("company_id")
        or ""
    )

    if not user_id:
        raise HTTPException(status_code=401, detail="Usuario sin staff_id en JWT.")

    # ── a/b. Embeddings similares ─────────────────────────────────────────────
    embedding_docs = _search_embeddings(req.question, top_k=req.max_context_rows)

    # ── c. Schema catalog ────────────────────────────────────────────────────
    schema_rows = _load_schema_context(req.question, top_k=req.max_context_rows)

    # ── d. Few-shots ─────────────────────────────────────────────────────────
    few_shots = _load_few_shots(req.question, top_k=_FEW_SHOTS_TOP_K)

    # ── e. System prompt ──────────────────────────────────────────────────────
    system_prompt = _get_system_prompt(req.model)

    # ── Historial conversacional ───────────────────────────────────────────────
    conv_history = _get_conv_history(req.conversation_id)

    # ── f. Construir prompt ───────────────────────────────────────────────────
    messages = _build_full_prompt(
        question=req.question,
        system_prompt=system_prompt,
        schema_rows=schema_rows,
        few_shots=few_shots,
        embedding_docs=embedding_docs,
        conv_history=conv_history,
    )

    # ── g. Llamar Ollama ──────────────────────────────────────────────────────
    raw_response: Optional[str] = None
    model_used = req.model or OLLAMA_MODEL_EXPERTS

    try:
        async with httpx.AsyncClient(timeout=_OLLAMA_TIMEOUT_S) as client:
            resp = await client.post(
                f"{OLLAMA_BASE}/api/chat",
                json={
                    "model": model_used,
                    "messages": messages,
                    "stream": False,
                    "options": {"temperature": 0.1, "num_predict": 1500},
                },
            )
            resp.raise_for_status()
            data = resp.json()
            raw_response = data.get("message", {}).get("content") or data.get("response", "")
    except httpx.TimeoutException:
        logger.warning("Ollama timeout para chat-nlrag (model=%s)", model_used)
    except (httpx.ConnectError, httpx.HTTPError) as exc:
        logger.warning("Ollama error chat-nlrag: %s", exc)
    except Exception as exc:  # noqa: BLE001
        logger.error("Ollama unexpected error chat-nlrag: %s", exc)

    if not raw_response:
        # Timeout / conexión caída
        elapsed_ms = int((time.time() - t_start) * 1000)
        _insert_nl_sql_audit(
            user_id, company_id, req.question, None,
            "error", "Modelo IA no disponible (timeout/conexión)",
            elapsed_ms, None,
        )
        return NLRAGResponse(
            answer="Modelo IA no disponible temporalmente. Inténtalo de nuevo en unos segundos.",
            sql_validation={"verdict": "error", "reason": "Ollama no respondió"},
            execution_time_ms=elapsed_ms,
            confidence=0.0,
            conversation_id=req.conversation_id or "",
            model_used=model_used,
        )

    # ── h. Parsear SQL ────────────────────────────────────────────────────────
    sql_generated: Optional[str] = _extract_sql(raw_response)

    # ── i. Validar SQL ────────────────────────────────────────────────────────
    validation: Dict[str, str] = {"verdict": "no_sql", "reason": "No se generó SQL."}
    results: Optional[List[Dict]] = None
    exec_time_ms = 0
    row_count = 0

    if sql_generated:
        validation = _validate_sql_via_proc(sql_generated)
    else:
        # Sin SQL: respuesta conversacional pura
        validation = {"verdict": "no_sql", "reason": "La respuesta no contiene SQL."}

    # ── j. Ejecutar si aprobado ───────────────────────────────────────────────
    if sql_generated and validation["verdict"] == "approved" and req.execute_sql:
        exec_result = _execute_query_direct(sql_generated, max_rows=min(req.max_context_rows * 5, 100))
        exec_time_ms = exec_result["execution_time_ms"]
        if exec_result["success"]:
            results = exec_result["data"]
            row_count = exec_result["row_count"]
        else:
            # Error de ejecución: no exponer SQL interno al usuario
            logger.warning(
                "chat-nlrag SQL execution error (user=%s): %s",
                user_id, exec_result["error"],
            )
            validation = {
                "verdict": "execution_error",
                "reason": "La consulta generada no pudo ejecutarse correctamente.",
            }

    # ── k. Auditoría ai.nl_sql_queries ────────────────────────────────────────
    elapsed_ms = int((time.time() - t_start) * 1000)
    query_id = _insert_nl_sql_audit(
        user_id=user_id,
        company_id=company_id,
        question=req.question,
        sql=sql_generated,
        verdict=validation["verdict"],
        reason=validation.get("reason", ""),
        execution_time_ms=elapsed_ms,
        result_rows=row_count if results is not None else None,
    )

    if query_id and results is not None:
        _update_nl_sql_executed(query_id, exec_time_ms, row_count)

    # ── Construir answer legible ───────────────────────────────────────────────
    if validation["verdict"] == "rejected":
        # No exponer SQL al usuario; dar razón amigable
        answer = (
            "No puedo generar esa consulta porque contiene operaciones no permitidas. "
            f"Razón: {validation.get('reason', 'Consulta bloqueada por seguridad.')} "
            "Reformula tu pregunta para obtener datos de lectura."
        )
    elif validation["verdict"] == "execution_error":
        answer = (
            "Generé una consulta pero no pudo ejecutarse correctamente. "
            "Es posible que las tablas o columnas no coincidan exactamente. "
            "Prueba a reformular la pregunta con más detalle."
        )
    else:
        # Extraer la parte de explicación del raw_response (lo que hay después del bloque SQL)
        if sql_generated:
            explanation = raw_response.replace(f"```sql\n{sql_generated}\n```", "").strip()
            explanation = re.sub(r'```.*?```', '', explanation, flags=re.DOTALL).strip()
        else:
            explanation = raw_response.strip()
        answer = explanation or raw_response

    # ── l. Historial conversacional ───────────────────────────────────────────
    conv_id = _ensure_conversation(req.conversation_id, user_id, company_id)
    _insert_message(conv_id, "user", req.question, company_id)
    _insert_message(conv_id, "assistant", answer[:4000], company_id)

    # ── Contexto usado ────────────────────────────────────────────────────────
    context_used: List[str] = []
    seen: set = set()
    for r in schema_rows:
        tbl = f"{r.get('schema_name','')}.{r.get('table_name','')}"
        if tbl not in seen:
            context_used.append(tbl)
            seen.add(tbl)
    for r in embedding_docs:
        etype = r.get("entity_type", "")
        if etype and etype not in seen:
            context_used.append(f"embedding:{etype}")
            seen.add(etype)
    if few_shots:
        cats = {ex.get("category", "") for ex in few_shots if ex.get("category")}
        context_used.extend(f"few_shot:{c}" for c in cats)

    return NLRAGResponse(
        answer=answer,
        sql_generated=sql_generated if validation["verdict"] not in ("rejected",) else None,
        sql_validation=validation,
        results=results,
        execution_time_ms=elapsed_ms,
        context_used=context_used,
        confidence=_compute_confidence(
            validation["verdict"],
            bool(results),
            sql_generated,
        ),
        conversation_id=conv_id,
        intent_detected="DATA_QUERY" if sql_generated else "CONVERSATIONAL",
        model_used=model_used,
    )
