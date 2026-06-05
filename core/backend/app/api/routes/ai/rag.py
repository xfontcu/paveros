"""POST /chat-rag — Chat RAG v2: clasifica intent, genera SQL via LLM, ejecuta vs BD real,
mantiene contexto conversacional y pide aclaraciones cuando es necesario."""
import json as _json
import logging
import time as _time

from fastapi import APIRouter, Depends, Request

from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors
from app.exceptions import DependencyFailureError
from app.middleware.rate_limit import limiter
from app.services.retry_patterns import NetworkRecoveryStrategy

from .config import OLLAMA_MODEL_32B, OLLAMA_MODEL_EXPERTS
from .helpers import _call_ollama, _call_ollama_32b
from .models import ChatRAGRequest
from .prompts import SYSTEM_PROMPT

logger = logging.getLogger(__name__)
router = APIRouter()

network_retry_strategy = NetworkRecoveryStrategy()


@router.post("/chat-rag")
@limiter.limit("30/minute")
@catch_api_errors
async def ai_chat_rag(
    request: Request, req: ChatRAGRequest,
    current_user: dict = Depends(get_current_user),
):
    """Chat RAG v2: entiende preguntas, genera SQL, ejecuta contra BD real,
    mantiene contexto conversacional y pide aclaraciones cuando es necesario.

    Flujo:
    1. Clasifica intento (DATA_QUERY / ANALYSIS / NAVIGATION / CLARIFICATION_NEEDED)
    2. Si DATA_QUERY/ANALYSIS: genera SQL via LLM, valida, ejecuta, interpreta resultados
    3. Si CLARIFICATION_NEEDED: pide al usuario que concrete
    4. Siempre mantiene historial para resolver referencias (pronombres, "sus", "este")
    5. Registra toda interaccion en integration.ai_interactions
    """
    from app.database import db as database
    from app.services.nl2sql_service import NL2SQLService
    from app.services.rag_service import RAGService

    t0 = _time.time()
    nl2sql = NL2SQLService(database)
    rag = RAGService(database, staff_id=current_user["staff_id"])

    # Build conversation history for context
    conv_history = []
    if req.conversation_history:
        for msg in req.conversation_history[-10:]:
            conv_history.append({"role": msg.role, "content": msg.content})

    # 1. Classify intent
    intent = nl2sql.classify_intent(req.question)

    # 2. CONVERSATION (greetings, thanks, chitchat)
    if intent == 'CONVERSATION':
        conv_response = nl2sql.build_conversation_response(req.question)
        elapsed_ms = int((_time.time() - t0) * 1000)
        nl2sql.log_interaction(
            staff_id=current_user.get("staff_id"),
            question=req.question, sql=None,
            response=conv_response, model="conversation",
            latency_ms=elapsed_ms, success=True,
        )
        return {
            "answer": conv_response,
            "intent": intent,
            "sql_query": None,
            "sql_result": None,
            "entities_detected": {},
            "context_sources": [],
            "restricted_topics": [],
            "model": "conversation",
        }

    # 2a-chart. CHART_QUERY — 32B genera SQL + config gráfico
    if intent == 'CHART_QUERY':
        schema_summary = nl2sql.get_schema_summary()
        domain_context = nl2sql.get_domain_context(req.question)
        few_shots = nl2sql.get_relevant_few_shots(req.question) if hasattr(nl2sql, 'get_relevant_few_shots') else ""

        chart_system_prompt = f"""Eres el motor de visualizacion de PaverBD. Tu trabajo es generar consultas SQL y configuracion de graficos.

REGLAS ESTRICTAS:
1. Responde SOLO con un bloque JSON valido, sin texto adicional antes ni despues.
2. El JSON debe tener exactamente esta estructura:
{{
  "chart_type": "bar|line|area|pie|radar|scatter|composed|radialBar|treemap|funnel",
  "title": "Titulo descriptivo del grafico",
  "sql": "SELECT ... FROM ... (SQL Server, solo SELECT, TOP 50 max)",
  "x_key": "nombre_columna_eje_X",
  "y_keys": [
    {{"key": "nombre_columna", "label": "Etiqueta visible", "color": "#hex"}}
  ],
  "summary": "Frase corta explicando el grafico"
}}

GUIA DE TIPO DE GRAFICO:
- bar: comparaciones entre categorias (OEE por maquina, costes por troquel)
- line: tendencias temporales (OEE semanal, produccion mensual)
- area: volumenes acumulados
- pie: distribuciones/porcentajes (estados, departamentos)
- radar: KPIs multidimensionales (ILUO, scores)
- scatter: correlaciones (coste vs tiempo)
- composed: barras + lineas combinadas
- radialBar: KPIs circulares
- treemap: jerarquias/proporciones
- funnel: procesos secuenciales (pipeline OTs)

COLORES PAVER:
- Azul: #3b82f6, Verde: #22c55e, Ambar: #f59e0b, Rojo: #ef4444
- Morado: #a855f7, Cyan: #06b6d4, Rosa: #ec4899, Indigo: #6366f1

ESQUEMAS BD PRINCIPALES:
{schema_summary[:3000]}

{domain_context[:1000]}

{few_shots[:1000]}

IMPORTANTE: Solo SELECT. Nunca INSERT/UPDATE/DELETE. Usa TOP 50. Alias claros en espanol."""

        chart_messages = [
            {"role": "system", "content": chart_system_prompt},
            {"role": "user", "content": f"Genera grafico para: {req.question}"},
        ]

        async def call_ollama_chart():
            return await _call_ollama_32b(chart_messages, temperature=0.1, max_tokens=1500)

        try:
            raw_response = await network_retry_strategy.execute_with_retry(
                call_ollama_chart,
                operation_name="chat_rag_ollama_chart",
            )
        except DependencyFailureError as e:
            logger.error("Chart generation via Ollama failed after retries: %s", e.detail)
            raw_response = None

        chart_config = None
        sql_query = None
        sql_result = None

        if raw_response is None:
            final_answer = "Chart generation failed: Ollama service unavailable after retries"
            elapsed_ms = int((_time.time() - t0) * 1000)
            nl2sql.log_interaction(
                staff_id=current_user.get("staff_id"),
                question=req.question, sql=None,
                response=final_answer, model=OLLAMA_MODEL_32B,
                latency_ms=elapsed_ms, success=False,
            )
            return {
                "answer": final_answer,
                "intent": "CHART_QUERY",
                "sql_query": None,
                "sql_result": None,
                "chart_config": None,
                "entities_detected": {},
                "context_sources": [],
                "restricted_topics": [],
                "model": f"{OLLAMA_MODEL_32B} (chart) - failed",
                "latency_ms": elapsed_ms,
            }

        try:
            json_text = raw_response.strip()
            if "```json" in json_text:
                json_text = json_text.split("```json")[1].split("```")[0].strip()
            elif "```" in json_text:
                json_text = json_text.split("```")[1].split("```")[0].strip()
            start = json_text.find("{")
            end = json_text.rfind("}") + 1
            if start >= 0 and end > start:
                json_text = json_text[start:end]

            chart_config = _json.loads(json_text)
            sql_query = chart_config.get("sql", "")

            if sql_query:
                sql_result = nl2sql.execute_sql_safe(sql_query)

                if sql_result.get("success") and sql_result.get("data"):
                    chart_config["data"] = sql_result["data"]
                    chart_config["columns"] = sql_result.get("columns", [])
                    chart_config["row_count"] = sql_result.get("row_count", 0)
                    final_answer = chart_config.get("summary", "Grafico generado correctamente.")
                elif sql_result.get("success") and not sql_result.get("data"):
                    final_answer = "La consulta no devolvio datos para generar el grafico."
                    chart_config = None
                else:
                    final_answer = f"Error ejecutando la consulta: {sql_result.get('error', 'desconocido')}"
                    chart_config = None
            else:
                final_answer = "No se pudo generar una consulta SQL valida."
                chart_config = None

        except (_json.JSONDecodeError, KeyError, ValueError) as e:
            logger.warning("Chart JSON parse error: %s | Raw: %s", e, raw_response[:500])
            final_answer = raw_response
            chart_config = None

        elapsed_ms = int((_time.time() - t0) * 1000)
        nl2sql.log_interaction(
            staff_id=current_user.get("staff_id"),
            question=req.question, sql=sql_query,
            response=final_answer, model=OLLAMA_MODEL_32B,
            latency_ms=elapsed_ms, success=chart_config is not None,
        )

        return {
            "answer": final_answer,
            "intent": "CHART_QUERY",
            "sql_query": sql_query,
            "sql_result": {
                "success": sql_result["success"],
                "columns": sql_result.get("columns", []),
                "data": sql_result.get("data", []),
                "row_count": sql_result.get("row_count", 0),
                "execution_time_ms": sql_result.get("execution_time_ms", 0),
                "error": sql_result.get("error"),
            } if sql_result else None,
            "chart_config": chart_config,
            "entities_detected": {},
            "context_sources": [],
            "restricted_topics": [],
            "model": f"{OLLAMA_MODEL_32B} (chart)",
            "latency_ms": elapsed_ms,
        }

    # 2a-nav. NAVIGATION
    if intent == 'NAVIGATION':
        nav_resp = nl2sql.build_navigation_response(req.question)
        elapsed_ms = int((_time.time() - t0) * 1000)
        nl2sql.log_interaction(
            staff_id=current_user.get("staff_id"),
            question=req.question, sql=None,
            response=nav_resp["answer"][:500], model="navigation",
            latency_ms=elapsed_ms, success=True,
        )
        return {
            "answer": nav_resp["answer"],
            "intent": intent,
            "navigation": nav_resp.get("navigation"),
            "sql_query": None,
            "sql_result": None,
            "entities_detected": {},
            "context_sources": [],
            "restricted_topics": [],
            "model": "navigation",
            "latency_ms": elapsed_ms,
        }

    # 2a. CLARIFICATION_NEEDED
    if intent == 'CLARIFICATION_NEEDED':
        clarification = nl2sql.get_clarification_response(req.question)
        elapsed_ms = int((_time.time() - t0) * 1000)
        nl2sql.log_interaction(
            staff_id=current_user.get("staff_id"),
            question=req.question, sql=None,
            response=clarification, model="rule_based",
            latency_ms=elapsed_ms, success=True,
        )
        return {
            "answer": clarification,
            "intent": intent,
            "sql_query": None,
            "sql_result": None,
            "entities_detected": {},
            "context_sources": [],
            "restricted_topics": [],
            "model": "rule_based",
        }

    # 2b. TUTORIAL
    if intent == 'TUTORIAL':
        tutorial_resp = nl2sql.build_tutorial_response(req.question)
        elapsed_ms = int((_time.time() - t0) * 1000)
        nl2sql.log_interaction(
            staff_id=current_user.get("staff_id"),
            question=req.question, sql=None,
            response=tutorial_resp["answer"][:500], model="tutorial",
            latency_ms=elapsed_ms, success=True,
        )
        return {
            "answer": tutorial_resp["answer"],
            "intent": "TUTORIAL",
            "tutorial": tutorial_resp.get("tutorial"),
            "related_tutorials": tutorial_resp.get("related_tutorials", []),
            "sql_query": None,
            "sql_result": None,
            "entities_detected": {},
            "context_sources": [],
            "restricted_topics": [],
            "model": "tutorial",
            "latency_ms": elapsed_ms,
        }

    # 2c. SCHEMA_QUERY
    if intent == 'SCHEMA_QUERY':
        schema_resp = nl2sql.build_schema_response(req.question)
        elapsed_ms = int((_time.time() - t0) * 1000)
        nl2sql.log_interaction(
            staff_id=current_user.get("staff_id"),
            question=req.question, sql=None,
            response=schema_resp["answer"][:500], model="schema_query",
            latency_ms=elapsed_ms, success=True,
        )
        return {
            "answer": schema_resp["answer"],
            "intent": "SCHEMA_QUERY",
            "schema_data": schema_resp.get("schema_data"),
            "sql_query": None,
            "sql_result": None,
            "entities_detected": {},
            "context_sources": [],
            "restricted_topics": [],
            "model": "schema_query",
            "latency_ms": elapsed_ms,
        }

    # 2d. GUIDED_ACTION
    if intent == 'GUIDED_ACTION':
        guided_pattern = nl2sql.classify_guided_action(req.question)
        if guided_pattern:
            guided_resp = nl2sql.build_guided_response(req.question, guided_pattern)
            elapsed_ms = int((_time.time() - t0) * 1000)
            nl2sql.log_interaction(
                staff_id=current_user.get("staff_id"),
                question=req.question, sql=None,
                response=guided_resp["answer"], model="guided_action",
                latency_ms=elapsed_ms, success=True,
            )
            return {
                "answer": guided_resp["answer"],
                "intent": "GUIDED_ACTION",
                "navigation": guided_resp["navigation"],
                "steps": guided_resp["steps"],
                "sql_query": None,
                "sql_result": None,
                "entities_detected": {},
                "context_sources": [],
                "restricted_topics": [],
                "model": "guided_action",
                "latency_ms": elapsed_ms,
            }

    # 3. Extract entities via RAG service (for permission checks)
    entities = rag.extract_entities(req.question)

    # 4. Check permissions and get classic RAG context
    rag_context = rag.retrieve_context(entities)

    # 5. Schema summary + domain context para NL2SQL
    schema_summary = nl2sql.get_schema_summary()
    domain_context = nl2sql.get_domain_context(req.question)

    # 6. Build NL2SQL prompt + call LLM to generate SQL
    nl2sql_prompt = nl2sql.build_nl2sql_prompt(
        req.question, conv_history, schema_summary, domain_context,
    )

    messages_for_llm = [
        {"role": "system", "content": SYSTEM_PROMPT},
        {
            "role": "system",
            "content": (
                f"Usuario: {current_user['full_name']} "
                f"({current_user.get('role_name', 'N/A')}, "
                f"Nivel {current_user['security_level']})"
            ),
        },
    ]

    if rag_context:
        messages_for_llm.append({
            "role": "system",
            "content": f"DATOS EN TIEMPO REAL DE LA BD:\n{rag_context}",
        })

    messages_for_llm.append({"role": "user", "content": nl2sql_prompt})

    ai_response_raw = await _call_ollama(messages_for_llm, prefer_experts=True)

    # 7. Extract and execute SQL
    sql_query = nl2sql.extract_sql_from_response(ai_response_raw)
    sql_result = None
    final_answer = ai_response_raw

    if sql_query:
        sql_result = nl2sql.execute_sql_safe(sql_query)

        if sql_result.get("success") and sql_result.get("data"):
            results_text = nl2sql.format_results_for_ai(sql_result)
            interpret_prompt = nl2sql.build_response_prompt(
                req.question, results_text, ai_response_raw,
            )
            interpret_messages = [
                {"role": "system", "content": SYSTEM_PROMPT},
                {"role": "user", "content": interpret_prompt},
            ]
            final_answer = await _call_ollama(interpret_messages, prefer_experts=True)
        elif sql_result.get("success") and not sql_result.get("data"):
            final_answer = (
                "La consulta se ejecuto correctamente pero no devolvio resultados. "
                "Es posible que no existan datos que coincidan con tu busqueda."
            )
        elif not sql_result.get("success"):
            final_answer = ai_response_raw
            logger.warning(
                "NL2SQL execution failed for question '%s': %s",
                req.question[:100], sql_result.get("error"),
            )

    # 8. Log interaction
    elapsed_ms = int((_time.time() - t0) * 1000)
    nl2sql.log_interaction(
        staff_id=current_user.get("staff_id"),
        question=req.question,
        sql=sql_query,
        response=final_answer,
        model=OLLAMA_MODEL_EXPERTS,
        latency_ms=elapsed_ms,
        success=sql_result.get("success", True) if sql_result else True,
    )

    unique_sources = list(dict.fromkeys(rag.sources))

    return {
        "answer": final_answer,
        "intent": intent,
        "sql_query": sql_query,
        "sql_result": {
            "success": sql_result["success"],
            "columns": sql_result.get("columns", []),
            "data": sql_result.get("data", []),
            "row_count": sql_result.get("row_count", 0),
            "execution_time_ms": sql_result.get("execution_time_ms", 0),
            "error": sql_result.get("error"),
        } if sql_result else None,
        "entities_detected": entities,
        "context_sources": unique_sources,
        "restricted_topics": rag.restricted_topics,
        "model": f"{OLLAMA_MODEL_EXPERTS} + RAG + NL2SQL",
        "latency_ms": elapsed_ms,
    }
