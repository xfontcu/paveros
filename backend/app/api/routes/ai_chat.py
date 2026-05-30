"""
AI Chat Router - PaverBD
Sistema de chat conversacional con modelos IA locales (Ollama).
Gestiona conversaciones persistentes, memoria de usuario, system prompts,
valoraciones y exportacion a markdown.

Integra:
  - M365 context enrichment (emails, calendario, SharePoint)
  - AI Learning (few-shot examples, user memory)

Endpoints:
  GET  /models                      — Modelos activos
  GET  /conversations               — Conversaciones del usuario (paginadas)
  POST /conversations               — Crear conversacion
  GET  /conversations/{id}/messages  — Mensajes de una conversacion
  POST /conversations/{id}/chat     — Enviar mensaje y obtener respuesta IA
  POST /conversations/{id}/rate     — Valorar mensaje (1-5 estrellas)
  GET  /conversations/{id}/export   — Exportar conversacion como markdown
  GET  /learning/stats              — Estadisticas del sistema de aprendizaje
  POST /learning/consolidate        — Consolidar aprendizaje (L5)
"""
import logging
import re
import uuid
from datetime import datetime
from typing import Optional, List

import httpx
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field

from app.services.ai_comprehension import build_comprehension_context

from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.api.error_handling_standard import _log_exception_safely
from app.api.pagination import PaginationParams, get_pagination, paginate_query, paginated_response
from app.database import db
from app.services.ai_learning import (
    enrich_with_learning,
    process_rating_feedback,
    track_conversation_patterns,
    consolidate_learning,
    get_learning_stats,
)
from app.services.m365_service import m365_service
from app.services.copilot_gateway import copilot_gateway

logger = logging.getLogger(__name__)

OLLAMA_BASE = "http://127.0.0.1:11434"

# ══════════════════════════════════════════════════════════════════════════════
# CRÍTICO: Prompt Injection Prevention (2026-10-27 GRUPO 4-6)
# ══════════════════════════════════════════════════════════════════════════════

_SQL_KEYWORDS = {
    'select', 'insert', 'update', 'delete', 'drop', 'create', 'alter',
    'exec', 'execute', 'union', 'declare', 'set', 'fetch', 'go',
    'script', 'eval', 'import', 'from', 'import sys', 'os.system',
}

_ALLOWED_OPERATIONS = {
    'list': True,  # list_manufacturing_orders, list_work_orders, etc.
    'get': True,   # get_component_info, get_cost, etc.
    'calculate': True,  # calculate_payroll, estimate_duration, etc.
    'show': True,  # show_quality_data, show_schedule, etc.
    'summarize': True,  # summarize_production_status
    'forecast': True,  # forecast_demand, forecast_maintenance
    'report': True,  # generate_report, production_report, etc.
    'analyze': True,  # analyze_trends, analyze_quality, etc.
    'compare': True,  # compare_costs, compare_schedules
}

@catch_api_errors
def _sanitize_user_prompt(user_input: str, user_id: str = "") -> str:
    """
    SONNET REQUIREMENT: Multi-layer prompt sanitization (defense-in-depth)
    Uses error_handling_standard.sanitize_prompt_multi_layer for unified 5-layer defense:

    - LAYER 1: Length check (DoS prevention)
    - LAYER 2: Null/empty check
    - LAYER 3: Dangerous patterns (code execution)
    - LAYER 4: SQL injection (context-aware)
    - LAYER 5: Sensitive data requests
    """
    from app.api.error_handling_standard import sanitize_prompt_multi_layer

    return sanitize_prompt_multi_layer(user_input, user_id)

# ── M365 Enrichment Helper (FIX C1-C5) ──────────────────────────────────────

@catch_api_errors
async def _enrich_with_m365_safe(service_name: str, fetch_func, question: str = "") -> str:
    """Helper consolidado para M365 enrichment con error handling estandarizado.

    Aplica patrón: try fetch_func → si falla → loguea stack + graceful degradation

    Args:
        service_name: "emails", "calendar", "sharepoint", "teams"
        fetch_func: async function que retorna datos M365
        question: context para logging

    Returns:
        str con datos enriquecidos, o "" si falla (graceful degradation)
    """
    try:
        result = await fetch_func()
        return result if result else ""
    except (TimeoutError, ConnectionError) as timeout_err:
        logger.warning("M365 %s enrichment timeout/connection: %s", service_name, timeout_err)
        return ""  # Fallback: empty string
    except (KeyError, ValueError) as data_err:
        logger.warning("M365 %s enrichment data error: %s", service_name, data_err)
        return ""  # Fallback: empty string
    except Exception as e:
        _log_exception_safely(f"M365 {service_name} enrichment", e)
        logger.warning(f"M365_{service_name.upper()}_ENRICHMENT_FAILED - graceful degradation (continuing without enrichment)")
        return ""  # Fallback: empty string


# ── Chart Generation Helper ─────────────────────────────────────────────────

_CHART_JSON_TEMPLATE = (
    '{"chart_type":"bar|line|area|pie|radar|scatter|composed|radialBar|treemap|funnel",'
    '"title":"Titulo","sql":"SELECT ... (SQL Server, solo SELECT, TOP 50 max)",'
    '"x_key":"columna_X","y_keys":[{"key":"col","label":"Etiqueta","color":"#hex"}],'
    '"summary":"Frase explicativa"}'
)

@catch_api_errors
async def _generate_chart(question: str, database) -> dict | None:
    """Genera chart_config llamando a 32B para SQL + config grafico.
    Retorna dict con data si OK, None si falla."""
    import json as _json
    try:
        from app.services.nl2sql_service import NL2SQLService
        nl2sql = NL2SQLService(database)
        schema = nl2sql.get_schema_summary()
        domain = nl2sql.get_domain_context(question)
        fshots = ""
        if hasattr(nl2sql, 'get_relevant_few_shots'):
            fshots = nl2sql.get_relevant_few_shots(question)

        chart_system = (
            "Eres el motor de visualizacion de PaverBD. Genera SQL + config grafico.\n"
            "Responde SOLO con JSON valido:\n"
            + _CHART_JSON_TEMPLATE + "\n\n"
            "TIPOS: bar=comparaciones, line=tendencias, area=volumenes, pie=distribuciones, "
            "radar=KPIs multidim, scatter=correlaciones, composed=barras+lineas, "
            "radialBar=KPIs circular, treemap=jerarquias, funnel=procesos.\n"
            "COLORES: #3b82f6 #22c55e #f59e0b #ef4444 #a855f7 #06b6d4 #ec4899 #6366f1\n\n"
            "ESQUEMAS BD:\n" + schema[:3000] + "\n"
            + domain[:800] + "\n"
            + fshots[:800] + "\n\n"
            "Solo SELECT. TOP 50. Alias claros en espanol."
        )

        chart_msgs = [
            {"role": "system", "content": chart_system},
            {"role": "user", "content": "Genera grafico para: " + question},
        ]

        # Detectar mejor modelo disponible
        model_32b = "paverbd-unified:72b"
        try:
            async with httpx.AsyncClient(timeout=5.0) as tc:
                tags_resp = await tc.get(OLLAMA_BASE + "/api/tags")
                available = [m.get("name", "") for m in tags_resp.json().get("models", [])]
            for candidate in ["paverbd-unified:72b", "qwen2.5:72b", "qwen2.5-coder:32b", "paverbd-experts:7b"]:
                if candidate in available:
                    model_32b = candidate
                    break
        except httpx.ConnectError as conn_err:
            logger.debug("Ollama tags unavailable (using default model): %s", conn_err)
        except httpx.TimeoutException as timeout_err:
            logger.debug("Ollama tags timeout (using default model): %s", timeout_err)
        except (ValueError, KeyError) as parse_err:
            logger.debug("Ollama tags parsing error (using default model): %s", parse_err)
        except Exception as e:
            logger.debug("Unexpected error fetching Ollama tags (using default): %s", e)

        logger.info("Chart generation using model: %s", model_32b)

        async with httpx.AsyncClient(timeout=120.0) as hc:
            cresp = await hc.post(
                OLLAMA_BASE + "/api/chat",
                json={
                    "model": model_32b,
                    "messages": chart_msgs,
                    "stream": False,
                    "options": {"temperature": 0.1, "num_predict": 1500},
                },
            )
            cresp.raise_for_status()
            raw = cresp.json().get("message", {}).get("content", "")

        # Parsear JSON de la respuesta
        jt = raw.strip()
        if "```json" in jt:
            jt = jt.split("```json")[1].split("```")[0].strip()
        elif "```" in jt:
            jt = jt.split("```")[1].split("```")[0].strip()
        start = jt.find("{")
        end = jt.rfind("}") + 1
        if start >= 0 and end > start:
            jt = jt[start:end]

        config = _json.loads(jt)
        sql = config.get("sql", "")

        if sql:
            result = nl2sql.execute_sql_safe(sql)
            if result.get("success") and result.get("data"):
                config["data"] = result["data"]
                config["columns"] = result.get("columns", [])
                config["row_count"] = result.get("row_count", 0)
                return config
            else:
                logger.warning("Chart SQL failed: %s", result.get("error"))
                return None
        return None

    except (ImportError, ModuleNotFoundError) as import_err:
        logger.warning("Chart generation: missing dependency: %s", import_err)
        return None
    except (ValueError, KeyError) as parse_err:
        logger.warning("Chart generation: parsing error: %s", parse_err)
        return None
    except (IOError, OSError) as io_err:
        logger.warning("Chart generation: file/IO error: %s", io_err)
        return None
    except Exception as e:
        logger.warning("Chart generation failed: %s", e, exc_info=True)
        return None

# ── Claude Session Memory (shared with all local AIs) ────────────────────────
import os as _os
import glob as _glob
from app.api.error_handler_fixed import catch_api_errors
from app.security.rls_decorator import rls_required

_MEMORY_DIR = r"C:\Users\xfontcuberta\.claude\projects\F--\memory"
_MEMORY_CACHE: dict = {"text": "", "mtime": 0.0}

@catch_api_errors
def _load_claude_session_memory(max_chars: int = 4000) -> str:
    """Lee los archivos de memoria de Claude Code y los devuelve como contexto.
    Cache de 60s para no releer disco en cada request."""
    try:
        index_path = _os.path.join(_MEMORY_DIR, "MEMORY.md")
        if not _os.path.isfile(index_path):
            return ""

        mtime = _os.path.getmtime(index_path)
        if mtime == _MEMORY_CACHE["mtime"] and _MEMORY_CACHE["text"]:
            return _MEMORY_CACHE["text"]

        # Leer el indice principal
        with open(index_path, "r", encoding="utf-8", errors="replace") as f:
            index_content = f.read()

        # Extraer las lineas que son resúmenes de sesiones (contienen —)
        lines = []
        for line in index_content.split("\n"):
            if "—" in line and (".md" in line or "session" in line.lower()):
                # Quitar el link markdown, dejar solo la descripción
                desc = line.split("—", 1)[-1].strip() if "—" in line else line.strip()
                if desc:
                    lines.append(desc)

        # Leer los archivos pending_* para tareas pendientes
        pending_files = _glob.glob(_os.path.join(_MEMORY_DIR, "pending_*.md"))
        for pf in pending_files:
            try:
                with open(pf, "r", encoding="utf-8", errors="replace") as f:
                    content = f.read(500)
                    first_line = content.split("\n")[0].strip("# \t")
                    if first_line:
                        lines.append(f"PENDIENTE: {first_line}")
            except (IOError, OSError) as io_err:
                logger.debug("AI chat pending file read error: %s", io_err)
            except (ValueError, KeyError, IndexError) as parse_err:
                logger.debug("AI chat parse error: %s", parse_err)
            except Exception as e:
                logger.debug("AI chat pending file non-critical error: %s", e)

        if not lines:
            return ""

        text = "## Conocimiento actualizado (sesiones Claude Code):\n"
        text += "\n".join(f"- {l}" for l in lines[-30:])  # Ultimas 30 entradas

        # Truncar si excede
        if len(text) > max_chars:
            text = text[:max_chars] + "\n..."

        _MEMORY_CACHE["text"] = text
        _MEMORY_CACHE["mtime"] = mtime
        return text

    except FileNotFoundError as file_err:
        logger.debug("Claude memory file not found: %s", file_err)
        return ""
    except (IOError, OSError) as io_err:
        logger.debug("Claude memory file IO error: %s", io_err)
        return ""
    except (ValueError, KeyError, IndexError, UnicodeDecodeError) as parse_err:
        logger.debug("Claude memory parsing error: %s", parse_err)
        return ""
    except Exception as e:
        logger.debug("Claude memory load error: %s", e)
        return ""

@catch_api_errors
def _load_ai_shared_memory(db_ref) -> str:
    """Lee la memoria compartida entre IAs (ai.user_memory con staff_id NULL = global)."""
    try:
        rows = db_ref.execute_query("""
            SELECT TOP 20 context_key, context_value
            FROM ai.user_memory
            WHERE staff_id IS NULL AND is_active = 1
            ORDER BY last_used_at DESC
        """)
        if not rows:
            return ""
        text = "## Memoria compartida IA:\n"
        text += "\n".join(f"- {r['context_key']}: {r['context_value']}" for r in rows)
        return text
    except (KeyError, IndexError) as data_err:
        logger.warning("AI shared memory: key/index error: %s", data_err)
        return ""
    except ValueError as val_err:
        logger.warning("AI shared memory: value error: %s", val_err)
        return ""
    except Exception as e:
        logger.error("AI shared memory load error: %s", e, exc_info=True)
        return ""

# ── Privilege-aware context for AI ────────────────────────────────────────────

@catch_api_errors
def _build_privilege_context(user: dict, cursor) -> str:
    """Build privilege-aware context block for AI system prompt.

    Tells the AI what the current user CAN and CANNOT see based on
    security_level, department, role, and schema access rules.
    """
    sec_level = user.get("security_level", 1)
    dept_code = user.get("department_code", "")
    dept_name = user.get("department_name", dept_code)
    role_code = user.get("role_code", "")

    lines = [
        "=== CONTEXTO DE PRIVILEGIOS DEL USUARIO ===",
        f"Nivel de seguridad: {sec_level}/5",
        f"Departamento: {dept_name} ({dept_code})",
        f"Rol: {role_code}",
    ]

    # Define what each level can access
    if sec_level >= 5:
        lines.append(
            "ACCESO: TOTAL. Puede ver toda la informacion de todas las empresas y departamentos."
        )
        lines.append(
            "Puede ver: salarios, costes, margenes, datos financieros, configuracion de seguridad, auditoria."
        )
    elif sec_level >= 4:
        lines.append("ACCESO: GERENTE. Puede ver toda la informacion de su empresa.")
        lines.append("Puede ver: costes, margenes, KPIs, datos de personal de su empresa.")
        lines.append(
            "NO puede ver: configuracion de seguridad, datos de otras empresas, salarios individuales de otros gerentes."
        )
    elif sec_level >= 3:
        lines.append("ACCESO: SUPERVISOR. Puede ver informacion de su departamento.")
        lines.append(
            "Puede ver: OEE, produccion, calidad, mantenimiento de su departamento."
        )
        lines.append(
            "NO puede ver: salarios, margenes comerciales, datos financieros, datos de otros departamentos."
        )
    elif sec_level >= 2:
        lines.append("ACCESO: TECNICO. Puede ver informacion operativa.")
        lines.append(
            "Puede ver: OFs, OTs, troqueles, maquinas, fases, calidad de su area."
        )
        lines.append(
            "NO puede ver: costes, salarios, margenes, datos financieros, auditoria, configuracion."
        )
    else:
        lines.append("ACCESO: LECTURA. Solo informacion basica de produccion.")
        lines.append(
            "Puede ver: estado de sus OFs, sus fases, sus badges, su ILUO."
        )
        lines.append(
            "NO puede ver: datos de otros operarios, costes, configuracion, auditoria."
        )

    # Department-specific access
    dept_access = {
        "produccion": "produccion, OFs, OEE, fases, kiosco, micro-paradas",
        "ingenieria": "troqueles, disenos, CNC, VISI, componentes, feasibility",
        "mantenimiento": "OTs, recambios, stock, GMAO, HIM, predictivo",
        "calidad": "NCRs, SPC, PPAP, auditorias, pautas control, metrologia",
        "comercial": "pedidos, clientes, ofertas, facturacion, envios",
        "rrhh": "personal, ILUO, formacion, IFC, asignaciones, badges",
        "administracion": "finanzas, contabilidad, GCT, presupuestos",
    }
    if dept_code.lower() in dept_access:
        lines.append(
            f"Especialidad departamental: {dept_access[dept_code.lower()]}"
        )

    # Schema access rules from DB
    try:
        accessible = cursor.execute_query(
            """
            SELECT schema_name, notes
            FROM ai.schema_access_rules
            WHERE min_security_level <= ? AND is_active = 1
            ORDER BY schema_name
            """,
            (sec_level,),
        )
        if accessible:
            schemas = [f"{r['schema_name']} ({r['notes']})" for r in accessible]
            lines.append(f"Schemas accesibles: {', '.join(schemas)}")
    except (KeyError, IndexError) as data_err:
        logger.debug("Schema access rules: key/index error: %s", data_err)
    except ValueError as val_err:
        logger.debug("Schema access rules: value error: %s", val_err)
    except Exception as e:
        logger.debug("Schema access rules query failed (table may not exist): %s", e)

    lines.append("")
    lines.append(
        "REGLA ABSOLUTA: Si el usuario pregunta por informacion que NO tiene privilegios para ver,"
    )
    lines.append(
        "responde amablemente: 'No tienes permisos suficientes para acceder a esa informacion.'"
    )
    lines.append("NUNCA reveles datos fuera del nivel de acceso del usuario.")
    lines.append(
        "Si el usuario tiene nivel 1-2, NUNCA menciones cifras de costes, salarios o margenes."
    )
    lines.append("=== FIN CONTEXTO PRIVILEGIOS ===")

    return "\n".join(lines)

# ── Copilot trigger patterns ─────────────────────────────────────────────────

_COPILOT_TRIGGER = re.compile(
    r"\b(pregunta\s+a\s+copilot|ask\s+copilot|consulta\s+copilot|copilot\s+help)\b",
    re.IGNORECASE,
)

_LOW_CONFIDENCE_PATTERNS = [
    "no estoy seguro", "no estoy segura", "no tengo certeza",
    "no puedo confirmar", "no dispongo de esa información",
    "i'm not sure", "i am not sure", "i don't know",
    "no tengo datos suficientes", "fuera de mi conocimiento",
]

router = APIRouter()

OLLAMA_BASE = "http://127.0.0.1:11434"

# ── M365 keyword detection ──────────────────────────────────────────────────

_M365_KEYWORDS_EMAIL = re.compile(
    r"\b(email|emails|correo|correos|mail|mails|mensaje|mensajes)\b", re.IGNORECASE
)
_M365_KEYWORDS_CALENDAR = re.compile(
    r"\b(calendario|calendar|reunion|reunión|reuniones|meeting|meetings|agenda|cita|citas|evento|eventos)\b",
    re.IGNORECASE,
)
_M365_KEYWORDS_SHAREPOINT = re.compile(
    r"\b(sharepoint|documento|documentos|document|documents|archivo|archivos|file|files)\b",
    re.IGNORECASE,
)
_M365_KEYWORDS_TEAMS = re.compile(
    r"\b(teams|chat\s+teams|mensaje\s+de\s+teams|teams\s+message)\b", re.IGNORECASE
)

@catch_api_errors
async def _enrich_context_with_m365(user_message: str) -> str:
    """Detecta keywords M365 en el mensaje del usuario y consulta Graph API.

    Devuelve un bloque de texto con resultados relevantes para inyectar
    en el contexto del modelo IA. Si M365 no esta configurado o no hay
    keywords, devuelve cadena vacia.
    """
    if not m365_service.is_configured:
        return ""

    parts = []

    # Buscar emails
    if _M365_KEYWORDS_EMAIL.search(user_message):
        try:
            # Extraer posible query del mensaje (simple: usar las primeras palabras significativas)
            query = _extract_search_query(user_message)
            emails = await m365_service.search_emails(query=query, top=3)
            if emails:
                parts.append("\n--- Emails recientes relevantes (Microsoft 365) ---")
                for e in emails:
                    parts.append(
                        f"- De: {e['from']} | Asunto: {e['subject']} | "
                        f"Fecha: {e['received']}"
                    )
                    if e.get("preview"):
                        parts.append(f"  Preview: {e['preview'][:150]}")
        except (KeyError, IndexError) as data_err:
            logger.debug("M365 email data structure error: %s", data_err)
        except (TimeoutError, ConnectionError) as conn_err:
            logger.debug("M365 email connection error: %s", conn_err)
        except Exception as ex:
            logger.warning("M365 email enrichment error: %s", ex)

    # Buscar calendario
    if _M365_KEYWORDS_CALENDAR.search(user_message):
        try:
            events = await m365_service.get_calendar_events(days_ahead=7)
            if events:
                parts.append("\n--- Proximos eventos de calendario (Microsoft 365) ---")
                for ev in events[:5]:
                    location = f" | Lugar: {ev['location']}" if ev.get("location") else ""
                    online = " [Online]" if ev.get("is_online") else ""
                    parts.append(
                        f"- {ev['subject']} | {ev['start']} - {ev['end']}"
                        f"{location}{online}"
                    )
        except (KeyError, IndexError) as data_err:
            logger.debug("M365 calendar data structure error: %s", data_err)
        except (TimeoutError, ConnectionError) as conn_err:
            logger.debug("M365 calendar connection error: %s", conn_err)
        except Exception as ex:
            logger.warning("M365 calendar enrichment error: %s", ex)

    # Buscar SharePoint
    if _M365_KEYWORDS_SHAREPOINT.search(user_message):
        try:
            query = _extract_search_query(user_message)
            docs = await m365_service.search_sharepoint(query=query)
            if docs:
                parts.append("\n--- Documentos SharePoint relevantes (Microsoft 365) ---")
                for d in docs[:3]:
                    parts.append(
                        f"- {d['name']} | Modificado: {d['last_modified']} | "
                        f"Por: {d['created_by']}"
                    )
        except (KeyError, IndexError) as data_err:
            logger.debug("M365 SharePoint data structure error: %s", data_err)
        except (TimeoutError, ConnectionError) as conn_err:
            logger.debug("M365 SharePoint connection error: %s", conn_err)
        except Exception as ex:
            logger.warning("M365 SharePoint enrichment error: %s", ex)

    # Buscar Teams
    if _M365_KEYWORDS_TEAMS.search(user_message):
        try:
            query = _extract_search_query(user_message)
            msgs = await m365_service.search_teams_messages(query=query)
            if msgs:
                parts.append("\n--- Mensajes Teams relevantes (Microsoft 365) ---")
                for m in msgs[:3]:
                    parts.append(
                        f"- De: {m['from']} | {m['created']} | "
                        f"{m['content_preview'][:150]}"
                    )
        except (KeyError, IndexError) as data_err:
            logger.debug("M365 Teams data structure error: %s", data_err)
        except (TimeoutError, ConnectionError) as conn_err:
            logger.debug("M365 Teams connection error: %s", conn_err)
        except Exception as ex:
            logger.warning("M365 Teams enrichment error: %s", ex)

    return "\n".join(parts)

@catch_api_errors
def _extract_search_query(message: str) -> str:
    """Extrae una query de busqueda simple del mensaje del usuario.
    Elimina stop words y keywords M365 para quedarse con el contenido relevante."""
    stop = {
        "email", "correo", "correos", "emails", "mail", "mails",
        "calendario", "calendar", "reunion", "reunión", "meeting",
        "sharepoint", "documento", "documentos", "teams",
        "busca", "buscar", "encuentra", "mostrar", "muestra", "dame",
        "quiero", "necesito", "ver", "hay", "tiene", "sobre", "acerca",
        "el", "la", "los", "las", "un", "una", "de", "del", "en",
        "por", "para", "con", "que", "me", "mi", "se", "al",
    }
    words = re.findall(r"\b[a-zA-ZáéíóúñÁÉÍÓÚÑ0-9]{2,}\b", message.lower())
    filtered = [w for w in words if w not in stop]
    return " ".join(filtered[:6]) if filtered else message[:50]

# ── Pydantic Schemas ────────────────────────────────────────────────────────

class CreateConversationRequest(BaseModel):
    model_config = {"from_attributes": True, "protected_namespaces": ()}

    title: Optional[str] = None
    model_id: Optional[int] = None
    context_type: Optional[str] = None  # 'general', 'module', 'expert', etc.
    context_ref: Optional[str] = None   # referencia al contexto (module name, expert id, etc.)

class ChatMessageRequest(BaseModel):
    content: str = Field(..., min_length=1, max_length=10000)
    system_prompt_id: Optional[int] = None  # override puntual del system prompt

class RateMessageRequest(BaseModel):
    message_id: int
    rating: int = Field(..., ge=1, le=5)
    feedback: Optional[str] = None

# ── GET /models ─────────────────────────────────────────────────────────────

@router.get("/models")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def list_models(current_user: dict = Depends(get_current_user)):
    """Lista modelos IA activos configurados en ai.models."""
    rows = db.execute_query("""
        SELECT id, model_name, model_family, model_size,
               capability, timeout_seconds, is_default, description,
               FORMAT(created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at
        FROM ai.models
        WHERE is_active = 1
        ORDER BY is_default DESC, model_name
    """)
    return {"models": rows}

# ── GET /conversations ──────────────────────────────────────────────────────

@router.get("/conversations")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def list_conversations(
    context_type: Optional[str] = Query(None, description="Filtrar por tipo de contexto"),
    pagination: PaginationParams = Depends(get_pagination),
    current_user: dict = Depends(get_current_user),
):
    """Lista conversaciones del usuario actual (paginadas, filtro por context_type)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "c.")
    staff_id = current_user["staff_id"]
    conditions = ["c.staff_id = ?", "c.is_active = 1"]
    params: list = [staff_id]
    conditions.append(rls_sql)
    params.extend(rls_params)

    if context_type:
        conditions.append("c.context_type = ?")
        params.append(context_type)

    where = " AND ".join(conditions)

    total = db.execute_scalar(
        "SELECT COUNT(*) FROM ai.conversations c WHERE {}".format(where),
        tuple(params),
    )

    base_sql = """
        SELECT c.id, c.title, c.context_type, c.context_ref,
               m.model_name,
               c.message_count, c.total_tokens,
               FORMAT(c.created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at,
               FORMAT(c.updated_at, 'yyyy-MM-ddTHH:mm:ss') AS updated_at
        FROM ai.conversations c
        LEFT JOIN ai.models m ON m.id = c.model_id
        WHERE {}
        ORDER BY c.updated_at DESC
    """.format(where)
    rows = db.execute_query(paginate_query(base_sql, pagination), tuple(params))
    return paginated_response(rows, total or 0, pagination)

# ── POST /conversations ─────────────────────────────────────────────────────

@router.post("/conversations")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def create_conversation(
    body: CreateConversationRequest,
    current_user: dict = Depends(get_current_user),
):
    """Crea una nueva conversacion para el usuario."""
    staff_id = current_user["staff_id"]

    # Determinar modelo: explícito o default
    if body.model_id:
        model = db.execute_query(
            "SELECT id, model_name FROM ai.models WHERE id = ? AND is_active = 1",
            (body.model_id,),
        )
        if not model:
            raise HTTPException(status_code=404, detail="Modelo no encontrado o inactivo")
        model_id = model[0]["id"]
    else:
        model = db.execute_query(
            "SELECT TOP 1 id, model_name FROM ai.models WHERE is_default = 1 AND is_active = 1",
        )
        if not model:
            raise HTTPException(status_code=500, detail="No hay modelo por defecto configurado")
        model_id = model[0]["id"]

    title = body.title or f"Conversacion {datetime.now().strftime('%Y-%m-%d %H:%M')}"

    conv_id = db.execute_insert_returning_id("""
        INSERT INTO ai.conversations (staff_id, model_id, title, context_type, context_ref)
        VALUES (?, ?, ?, ?, ?)
    """, (staff_id, model_id, title, body.context_type, body.context_ref))

    return {
        "id": conv_id,
        "title": title,
        "model_id": model_id,
        "context_type": body.context_type,
        "context_ref": body.context_ref,
    }

# ── GET /conversations/{id}/messages ────────────────────────────────────────

@router.get("/conversations/{conversation_id}/messages")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def get_messages(
    conversation_id: str,
    pagination: PaginationParams = Depends(get_pagination),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Obtiene los mensajes de una conversacion (paginados, orden cronologico)."""
    staff_id = current_user["staff_id"]

    # Verificar propiedad
    owner = db.execute_scalar(
        "SELECT staff_id FROM ai.conversations WHERE id = ? AND is_active = 1",
        (conversation_id,),
    )
    if not owner or str(owner) != str(staff_id):
        raise HTTPException(status_code=404, detail="Conversacion no encontrada")

    total = db.execute_scalar(
        "SELECT COUNT(*) FROM ai.messages WHERE conversation_id = ?",
        (conversation_id,),
    )

    base_sql = """
        SELECT id, role, content, tokens_used, model_name,
               rating, feedback,
               FORMAT(created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at
        FROM ai.messages
        WHERE conversation_id = ?
        ORDER BY created_at ASC
    """
    rows = db.execute_query(paginate_query(base_sql, pagination), (conversation_id,))
    return paginated_response(rows, total or 0, pagination)

# ── POST /conversations/{id}/chat ───────────────────────────────────────────

@router.post("/conversations/{conversation_id}/chat")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def chat(
    conversation_id: str,
    body: ChatMessageRequest,
    current_user: dict = Depends(get_current_user),
):
    """Envia un mensaje a la IA y obtiene respuesta.

    1. Verifica propiedad de la conversacion
    2. Sanitiza el prompt del usuario (prevent injection)
    3. Carga modelo, system prompt, memoria del usuario
    4. Construye historial de mensajes
    5. Llama a Ollama API
    6. Almacena mensaje del usuario + respuesta IA en ai.messages
    """
    staff_id = current_user["staff_id"]

    # CRÍTICO 3: Sanitize user prompt to prevent injection attacks
    body.content = _sanitize_user_prompt(body.content)

    # 1. Cargar conversacion y verificar propiedad
    conv_rows = db.execute_query("""
        SELECT c.id, c.model_id, c.context_type, c.context_ref, c.staff_id,
               m.model_name, m.timeout_seconds
        FROM ai.conversations c
        JOIN ai.models m ON m.id = c.model_id
        WHERE c.id = ? AND c.is_active = 1
    """, (conversation_id,))

    if not conv_rows or str(conv_rows[0]["staff_id"]) != str(staff_id):
        raise HTTPException(status_code=404, detail="Conversacion no encontrada")

    conv = conv_rows[0]
    model_name = conv["model_name"]
    timeout_seconds = min(conv["timeout_seconds"] or 120, 600)

    # 2. Cargar system prompt
    model_id = conv.get("model_id") or conv.get("id")
    system_content = None
    if body.system_prompt_id:
        sp = db.execute_query(
            "SELECT prompt_text FROM ai.system_prompts WHERE id = ? AND is_active = 1",
            (body.system_prompt_id,),
        )
        if sp:
            system_content = sp[0]["prompt_text"]

    if not system_content:
        # Buscar system prompt del modelo especifico de esta conversacion (version mas alta)
        sp = db.execute_query("""
            SELECT TOP 1 prompt_text FROM ai.system_prompts
            WHERE model_id = ? AND prompt_name = 'default' AND is_active = 1
            ORDER BY version DESC
        """, (conv["model_id"],))
        if sp:
            system_content = sp[0]["prompt_text"]

    if not system_content:
        # Buscar por context_type (prompt_name = context_type, ej: 'sql_expert', 'quality_inspector')
        ctx_type = conv.get("context_type") or "default"
        sp = db.execute_query("""
            SELECT TOP 1 prompt_text FROM ai.system_prompts
            WHERE prompt_name = ? AND is_active = 1
            ORDER BY version DESC
        """, (ctx_type,))
        if sp:
            system_content = sp[0]["prompt_text"]

    if not system_content:
        # Fallback global: cualquier prompt 'default', version mas alta
        sp = db.execute_query("""
            SELECT TOP 1 prompt_text FROM ai.system_prompts
            WHERE prompt_name = 'default' AND is_active = 1
            ORDER BY version DESC
        """)
        if sp:
            system_content = sp[0]["prompt_text"]
        else:
            system_content = (
                "Eres un asistente experto de PaverBD, el sistema GMAO de Grupo Paver. "
                "Responde en espanol, de forma concisa y tecnica. "
                "Si no sabes algo, admitelo. Nunca inventes datos."
            )

    # 3. Cargar memoria del usuario (contexto persistente)
    memory_rows = db.execute_query("""
        SELECT context_key, context_value FROM ai.user_memory
        WHERE staff_id = ? AND is_active = 1
        ORDER BY last_used_at DESC
    """, (staff_id,))

    if memory_rows:
        memory_text = "\n".join(
            f"- {r['context_key']}: {r['context_value']}" for r in memory_rows[:20]
        )
        system_content += (
            f"\n\nMemoria del usuario (contexto persistente):\n{memory_text}"
        )

    # 3a. Cargar memoria de sesiones Claude (conocimiento actualizado diariamente)
    claude_memory = _load_claude_session_memory()
    if claude_memory:
        system_content += f"\n\n{claude_memory}"

    # 3b-extra. Cargar memoria compartida entre IAs (32B enseña a 7B)
    shared_memory = _load_ai_shared_memory(db)
    if shared_memory:
        system_content += f"\n\n{shared_memory}"

    # 3b-privilege. Inyectar contexto de privilegios del usuario
    try:
        privilege_context = _build_privilege_context(current_user, db)
        if privilege_context:
            system_content += "\n\n" + privilege_context
    except (KeyError, IndexError) as data_err:
        logger.debug("Privilege context: key/index error: %s", data_err)
    except ValueError as val_err:
        logger.debug("Privilege context: value error: %s", val_err)
    except Exception as e:
        logger.warning("Privilege context error: %s", e)

    # 3b. Enriquecer con AI Learning (few-shot examples relevantes)
    try:
        learning_context = enrich_with_learning(
            staff_id=staff_id,
            user_input=body.content,
            context_type=conv.get("context_type"),
            max_examples=3,
        )
        if learning_context:
            system_content += f"\n{learning_context}"
    except (KeyError, IndexError) as data_err:
        logger.debug("Learning enrichment: key/index error: %s", data_err)
    except ValueError as val_err:
        logger.debug("Learning enrichment: value error: %s", val_err)
    except Exception as e:
        logger.warning("Learning enrichment error: %s", e)

    # 3c. Enriquecer con Microsoft 365 (si hay keywords relevantes)
    try:
        m365_context = await _enrich_context_with_m365(body.content)
        if m365_context:
            system_content += f"\n{m365_context}"
    except (TimeoutError, ConnectionError) as conn_err:
        logger.debug("M365 enrichment: connection error: %s", conn_err)
    except (KeyError, ValueError) as data_err:
        logger.debug("M365 enrichment: data error: %s", data_err)
    except Exception as e:
        logger.warning("M365 enrichment error: %s", e)

    # 3d. Comprehension context — preprocessing layer for intuition
    try:
        comprehension_ctx = build_comprehension_context(body.content)
        if comprehension_ctx:
            system_content += "\n\n" + comprehension_ctx
    except (KeyError, IndexError) as data_err:
        logger.debug("Comprehension context: key/index error: %s", data_err)
    except (ValueError, TypeError) as type_err:
        logger.debug("Comprehension context: type/value error: %s", type_err)
    except Exception as e:
        logger.warning("Comprehension context error: %s", e)

    # 4. Construir historial de mensajes (ultimos 20 mensajes para contexto)
    history = db.execute_query("""
        SELECT TOP 20 role, content
        FROM ai.messages
        WHERE conversation_id = ?
        ORDER BY created_at DESC
    """, (conversation_id,))
    # Invertir para orden cronologico
    history.reverse()

    ollama_messages = []
    if system_content:
        ollama_messages.append({"role": "system", "content": system_content})
    for msg in history:
        ollama_messages.append({"role": msg["role"], "content": msg["content"]})
    # Anadir mensaje actual del usuario
    ollama_messages.append({"role": "user", "content": body.content})

    # 5. Guardar mensaje del usuario
    user_msg_id = db.execute_insert_returning_id("""
        INSERT INTO ai.messages (conversation_id, role, content, model_name)
        VALUES (?, 'user', ?, ?)
    """, (conversation_id, body.content, model_name))

    # 5b. CHART INTERCEPT: si el usuario pide un grafico, delegar a 32B
    chart_config = None
    _chart_keywords = [
        'grafico', 'grafica', 'grafic', 'chart', 'graph',
        'diagrama', 'visualiza', 'dibuja', 'pinta', 'plotea',
        'evolucion de', 'tendencia de', 'comparativa de',
        'distribucion de', 'desglose de', 'representacion grafica',
    ]
    _q_lower = body.content.lower()
    _is_chart_request = any(kw in _q_lower for kw in _chart_keywords)

    if _is_chart_request:
        chart_config = await _generate_chart(body.content, db)

    # 6. Llamar a Ollama
    ai_response_text = ""
    tokens_used = 0
    error_detail = None

    try:
        async with httpx.AsyncClient(timeout=httpx.Timeout(timeout_seconds)) as client:
            resp = await client.post(
                f"{OLLAMA_BASE}/api/chat",
                json={
                    "model": model_name,
                    "messages": ollama_messages,
                    "stream": False,
                },
            )
            resp.raise_for_status()
            data = resp.json()

            ai_response_text = data.get("message", {}).get("content", "")
            # Ollama devuelve eval_count como tokens generados
            tokens_used = (
                data.get("eval_count", 0)
                + data.get("prompt_eval_count", 0)
            )

    except httpx.TimeoutException as timeout_err:
        error_detail = f"Timeout ({timeout_seconds}s) al esperar respuesta del modelo {model_name}"
        logger.warning("Ollama timeout conv=%s: %s", conversation_id, timeout_err)
        ai_response_text = f"[Error: {error_detail}]"
    except httpx.HTTPStatusError as http_err:
        error_detail = f"Ollama HTTP {http_err.response.status_code}: {http_err.response.text[:300]}"
        logger.error("Ollama HTTP error conv=%s: %s", conversation_id, http_err)
        ai_response_text = f"[Error: {error_detail}]"
    except httpx.ConnectError as conn_err:
        error_detail = "Error de conexión con Ollama (conexión rechazada)"
        logger.error("Ollama connection failed conv=%s: %s", conversation_id, conn_err)
        ai_response_text = f"[Error: {error_detail}]"
    except (ValueError, KeyError) as parse_err:
        error_detail = "Error al procesar respuesta de Ollama"
        logger.error("Ollama response parsing error conv=%s: %s", conversation_id, parse_err)
        ai_response_text = f"[Error: {error_detail}]"
    except Exception as e:
        error_detail = "Error de conexion con Ollama"
        logger.exception("Unexpected error in Ollama communication conv=%s", conversation_id)
        ai_response_text = f"[Error: {error_detail}]"

    if error_detail:
        logger.error("AI Chat error conv=%s: %s", conversation_id, error_detail)

    # 7. Guardar respuesta IA
    ai_msg_id = db.execute_insert_returning_id("""
        INSERT INTO ai.messages (conversation_id, role, content, tokens_used, model_name)
        VALUES (?, 'assistant', ?, ?, ?)
    """, (conversation_id, ai_response_text, tokens_used, model_name))

    # 8. Actualizar contadores de conversacion
    db.execute_non_query("""
        UPDATE ai.conversations
        SET message_count = message_count + 2,
            total_tokens = total_tokens + ?,
            updated_at = GETDATE()
        WHERE id = ?
    """, (tokens_used, conversation_id))

    # 9. Track conversation patterns para aprendizaje
    try:
        # Detectar si la IA hizo preguntas de clarificacion
        ai_had_clarification = bool(
            ai_response_text
            and ("?" in ai_response_text)
            and any(w in ai_response_text.lower() for w in [
                "podrias", "podrías", "puedes", "quieres decir",
                "te refieres", "could you", "do you mean", "clarif",
            ])
        )
        track_conversation_patterns(
            staff_id=staff_id,
            user_input=body.content,
            ai_had_clarification=ai_had_clarification,
        )
    except (KeyError, IndexError) as data_err:
        logger.debug("Track patterns: key/index error: %s", data_err)
    except ValueError as val_err:
        logger.debug("Track patterns: value error: %s", val_err)
    except Exception as e:
        logger.warning("Track conversation patterns error: %s", e)

    # 10. Copilot integration: route through gateway if user explicitly asks,
    #     or offer Copilot when local AI has low confidence
    copilot_hint = None
    copilot_response = None

    if _COPILOT_TRIGGER.search(body.content):
        # User explicitly asked to consult Copilot
        if copilot_gateway.is_configured:
            try:
                # Detect context from conversation
                ctx = "general"
                content_lower = body.content.lower()
                if any(w in content_lower for w in ["sql", "query", "index", "tabla", "trigger"]):
                    ctx = "sql"
                elif any(w in content_lower for w in ["python", "fastapi", "backend", "api"]):
                    ctx = "python"
                elif any(w in content_lower for w in ["react", "typescript", "frontend", "component"]):
                    ctx = "frontend"

                copilot_result = await copilot_gateway.ask_copilot(
                    question=body.content,
                    context=ctx,
                    staff_id=str(staff_id),
                )
                if not copilot_result.get("was_blocked") and copilot_result.get("answer"):
                    copilot_response = copilot_result["answer"]
                    copilot_hint = copilot_result["disclaimer"]
            except (KeyError, IndexError) as data_err:
                logger.debug("Copilot response: key/index error: %s", data_err)
            except (TimeoutError, ConnectionError) as conn_err:
                logger.debug("Copilot connection error: %s", conn_err)
            except Exception as e:
                logger.warning("Copilot routing error: %s", e)
        else:
            copilot_hint = "Copilot no está configurado. Configure COPILOT_ENABLED=true en .env."

    elif ai_response_text and not error_detail:
        # Check for low confidence in the local AI response
        response_lower = ai_response_text.lower()
        if any(p in response_lower for p in _LOW_CONFIDENCE_PATTERNS):
            if copilot_gateway.is_configured:
                copilot_hint = (
                    "La IA local no está segura de esta respuesta. "
                    "¿Quieres que consulte a Copilot? (sin enviar datos internos)"
                )
            elif copilot_gateway.enabled:
                copilot_hint = (
                    "La IA local no está segura. Copilot está habilitado pero no configurado completamente."
                )

    result = {
        "user_message_id": user_msg_id,
        "assistant_message_id": ai_msg_id,
        "response": ai_response_text,
        "model": model_name,
        "tokens_used": tokens_used,
        "error": error_detail,
        "copilot_available": copilot_gateway.is_configured,
        "copilot_hint": copilot_hint,
        "copilot_response": copilot_response,
    }
    if chart_config:
        result["chart_config"] = chart_config
        if not ai_response_text or ai_response_text.startswith("[Error"):
            result["response"] = chart_config.get("summary", "Grafico generado.")
    return result

# ── POST /conversations/{id}/rate ───────────────────────────────────────────

@router.post("/conversations/{conversation_id}/rate")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def rate_message(
    conversation_id: str,
    body: RateMessageRequest,
    current_user: dict = Depends(get_current_user),
):
    """Valora un mensaje de la IA (1-5 estrellas + feedback opcional)."""
    staff_id = current_user["staff_id"]

    # Verificar propiedad
    owner = db.execute_scalar(
        "SELECT staff_id FROM ai.conversations WHERE id = ? AND is_active = 1",
        (conversation_id,),
    )
    if not owner or str(owner) != str(staff_id):
        raise HTTPException(status_code=404, detail="Conversacion no encontrada")

    # Verificar que el mensaje pertenece a esta conversacion y es del assistant
    msg = db.execute_query("""
        SELECT id, role FROM ai.messages
        WHERE id = ? AND conversation_id = ?
    """, (body.message_id, conversation_id))

    if not msg:
        raise HTTPException(status_code=404, detail="Mensaje no encontrado en esta conversacion")
    if msg[0]["role"] != "assistant":
        raise HTTPException(status_code=400, detail="Solo se pueden valorar mensajes de la IA")

    db.execute_non_query("""
        UPDATE ai.messages
        SET rating = ?, feedback = ?, rated_at = GETDATE()
        WHERE id = ?
    """, (body.rating, body.feedback, body.message_id))

    # Procesar feedback para AI Learning (few-shot si rating >= 4)
    learned = False
    try:
        learned = process_rating_feedback(
            staff_id=staff_id,
            conversation_id=conversation_id,
            message_id=body.message_id,
            rating=body.rating,
            feedback=body.feedback,
        )
    except (KeyError, IndexError) as data_err:
        logger.debug("Rating feedback: key/index error: %s", data_err)
    except (ValueError, TypeError) as type_err:
        logger.debug("Rating feedback: type/value error: %s", type_err)
    except Exception as e:
        logger.warning("process_rating_feedback error: %s", e)

    return {
        "message_id": body.message_id,
        "rating": body.rating,
        "learned": learned,
        "status": "ok",
    }

# ── GET /conversations/{id}/export ──────────────────────────────────────────

@router.get("/conversations/{conversation_id}/export")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def export_conversation(
    conversation_id: str,
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "c.")
    f"""Exporta una conversacion completa como markdown."""
    staff_id = current_user["staff_id"]

    sql_conv = """
        SELECT c.id, c.title, c.context_type, c.context_ref,
               m.model_name,
               FORMAT(c.created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at
        FROM ai.conversations c
        LEFT JOIN ai.models m ON m.id = c.model_id
        WHERE c.id = ? AND c.staff_id = ? AND c.is_active = 1
        AND """ + rls_sql + """
    """
    conv = db.execute_query(sql_conv, (conversation_id, staff_id) + tuple(rls_params))

    if not conv:
        raise HTTPException(status_code=404, detail="Conversacion no encontrada")

    conv = conv[0]

    sql_messages = """
        SELECT role, content, model_name, rating,
               FORMAT(created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at
        FROM ai.messages
        WHERE conversation_id = ?
        AND """ + rls_sql + """
        ORDER BY created_at ASC
    """
    messages = db.execute_query(sql_messages, (conversation_id,) + tuple(rls_params))

    # Construir markdown
    lines = [
        f"# {conv['title']}",
        f"",
        f"- **Modelo**: {conv.get('model_name', 'N/A')}",
        f"- **Contexto**: {conv.get('context_type', 'general')} / {conv.get('context_ref', '-')}",
        f"- **Creada**: {conv['created_at']}",
        f"- **Mensajes**: {len(messages)}",
        f"",
        f"---",
        f"",
    ]

    for msg in messages:
        role_label = "**Usuario**" if msg["role"] == "user" else f"**IA** ({msg.get('model_name', '')})"
        rating_str = f" | Rating: {'*' * msg['rating']}" if msg.get("rating") else ""
        lines.append(f"### {role_label} — {msg['created_at']}{rating_str}")
        lines.append(f"")
        lines.append(msg["content"])
        lines.append(f"")
        lines.append(f"---")
        lines.append(f"")

    markdown = "\n".join(lines)

    return {
        "conversation_id": conversation_id,
        "title": conv["title"],
        "format": "markdown",
        "content": markdown,
        "message_count": len(messages),
    }

# ── GET /learning/stats ───────────────────────────────────────────────────────

@router.get("/learning/stats")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def learning_stats(current_user: dict = Depends(get_current_user)):
    """Estadisticas del sistema de aprendizaje IA.

    Muestra total de ejemplos, por categoria, calidad promedio, etc.
    """
    return get_learning_stats()

# ── POST /learning/consolidate ────────────────────────────────────────────────

@router.post("/learning/consolidate")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def learning_consolidate(
    current_user: dict = Depends(require_security_level(5)),
):
    """Ejecuta consolidacion del aprendizaje IA.

    Promueve ejemplos de alta calidad, demota ejemplos sin uso.
    Requiere security_level >= 5 (Admin Sistema o superior).
    """
    result = consolidate_learning()
    return {
        "status": "ok",
        "consolidation": result,
    }

class SharedMemoryEntry(BaseModel):
    key: str = Field(..., min_length=2, max_length=200)
    value: str = Field(..., min_length=2, max_length=2000)

@router.get("/shared-memory")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def list_shared_memory(
    current_user: dict = Depends(get_current_user),
):
    """Lista la memoria compartida entre todas las IAs locales."""
    rows = db.execute_query("""
        SELECT id, context_key, context_value, confidence, usage_count, last_used_at
        FROM ai.user_memory
        WHERE staff_id IS NULL AND is_active = 1
        ORDER BY last_used_at DESC
    """)
    return {"entries": rows, "count": len(rows)}

@router.post("/shared-memory")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def add_shared_memory(
    entry: SharedMemoryEntry,
    current_user: dict = Depends(require_security_level(3)),
):
    """Anada un recuerdo a la memoria compartida entre IAs.
    La 32B puede escribir aqui y la 7B lo leera en cada respuesta."""
    # Upsert: si ya existe la key, actualizar
    existing = db.execute_query(
        "SELECT id FROM ai.user_memory WHERE staff_id IS NULL AND context_key = ?",
        (entry.key,),
    )
    if existing:
        db.execute_non_query("""
            UPDATE ai.user_memory
            SET context_value = ?, last_used_at = SYSUTCDATETIME(), usage_count = usage_count + 1
            WHERE id = ?
        """, (entry.value, existing[0]["id"]))
        return {"updated": True, "key": entry.key}
    else:
        new_id = str(uuid.uuid4())
        db.execute_non_query("""
            INSERT INTO ai.user_memory (id, staff_id, memory_type, context_key, context_value, confidence, usage_count, last_used_at, created_at)
            VALUES (?, NULL, 'shared', ?, ?, 0.8, 1, SYSUTCDATETIME(), SYSUTCDATETIME())
        """, (new_id, entry.key, entry.value))
        return {"created": True, "key": entry.key, "id": new_id}

@router.delete("/shared-memory/{key}")
@rls_required("ai.chat_sessions")
@catch_api_errors
async def delete_shared_memory(
    key: str,
    current_user: dict = Depends(require_security_level(4)),
):
    """Elimina un recuerdo de la memoria compartida."""
    db.execute_non_query(
        "UPDATE ai.user_memory SET is_active = 0 WHERE staff_id IS NULL AND context_key = ?",
        (key,),
    )
    return {"deleted": True, "key": key}
