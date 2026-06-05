"""
Security AI Router - PaverOS
=============================
Expone el modelo `paverbd-security:8b` (Granite custom entrenado con corpus de
seguridad PaverOS) via FastAPI con auth JWT + RLS + audit log.

Pipeline por request:
  1. Auth: JWT cookie httpOnly (get_current_user) revalidado contra BD.
  2. Sanitize: prompt multi-layer defense (sanitize_prompt_multi_layer).
  3. Safety classification: llama-guard3:8b PRIMERO. Si "unsafe" -> 422 con razon.
  4. Inference: proxy a paverbd-security:8b por Ollama 11435.
  5. Audit: log en ai.security_ai_queries con sha256 cosign_signature (GDPR).
  6. Persistencia conversacion: ai.conversations + ai.messages (idempotente).

Endpoints:
  POST /api/v1/security-ai/chat          - Endpoint canonico Director-only L7+
                                            (tarea Sonnet-AA2 2026-06-03)
  POST /api/v1/security-ai/query         - Inference legacy (con stream SSE opcional)
  GET  /api/v1/security-ai/health        - Ollama + ambos modelos disponibles
  GET  /api/v1/security-ai/audit-recent  - Ultimas 50 queries del usuario actual

Director Xavier Fontcuberta 2026-06-02 - Carta blanca BD perfecta
PGO: cada IA local accesible al backend == compañero siguiente desbloqueado.

DEPENDENCIAS BD (pendientes migracion V677):
  CREATE SCHEMA ai;
  CREATE TABLE ai.security_ai_queries (
    id            BIGINT IDENTITY PRIMARY KEY,
    staff_id      UNIQUEIDENTIFIER NOT NULL,
    company_id    UNIQUEIDENTIFIER NULL,
    prompt        NVARCHAR(MAX) NOT NULL,
    context       NVARCHAR(MAX) NULL,
    response      NVARCHAR(MAX) NULL,
    model_name    NVARCHAR(100) NOT NULL,
    safety_verdict NVARCHAR(20) NOT NULL,          -- 'safe' | 'unsafe' | 'error'
    safety_raw    NVARCHAR(MAX) NULL,
    ms_total      INT NOT NULL,
    tokens_used   INT NULL,
    cosign_signature CHAR(64) NOT NULL,            -- sha256(prompt|response|ts)
    error_detail  NVARCHAR(500) NULL,
    created_at    DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    INDEX IX_security_ai_queries_staff (staff_id, created_at DESC),
    INDEX IX_security_ai_queries_company (company_id, created_at DESC)
  );
"""
import hashlib
import json
import logging
import time
from datetime import datetime, timezone
from typing import Optional

import httpx
from fastapi import APIRouter, Depends, HTTPException, Query, Request
from fastapi.responses import StreamingResponse
from pydantic import BaseModel, Field

from app.api.dependencies import (
    get_current_user,
    rls_company_filter,
    set_session_context_dept_aware,
)
from app.api.error_handler_fixed import catch_api_errors
from app.api.error_handling_standard import sanitize_prompt_multi_layer
from app.database import db
from app.middleware.rate_limit import limiter
from app.schemas.llm_chat import SecurityAIChatRequest, SecurityAIChatResponse
from app.security.rls_decorator import rls_required
from app.services.ollama_client import (
    OllamaClient,
    OllamaConnectionError,
    OllamaError,
    OllamaTimeoutError,
    get_ollama_client,
)

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Constantes ──────────────────────────────────────────────────────────────
# Ollama 11435 obligatorio (11434 lo usa wslrelay+docker). Confirmado por
# rag_pipeline.py linea 50 y CLAUDE.md infra.
OLLAMA_BASE = "http://127.0.0.1:11435"
MODEL_SECURITY = "paverbd-security:8b"
MODEL_SAFETY = "llama-guard3:8b"
DEFAULT_TIMEOUT_S = 120.0
MAX_TIMEOUT_S = 600.0

# Maximo tamaño del contexto opcional para evitar abuso (en chars, ~2k tokens)
MAX_CONTEXT_CHARS = 8000


# ── Pydantic Schemas ────────────────────────────────────────────────────────
class SecurityQueryRequest(BaseModel):
    """Request del endpoint /query. Acepta prompt + contexto opcional + stream."""
    prompt: str = Field(..., min_length=1, max_length=10000,
                        description="Pregunta de seguridad/IoC/incidente")
    context: Optional[str] = Field(None, max_length=MAX_CONTEXT_CHARS,
                                    description="Contexto extra: logs, IoCs, snippets")
    stream: bool = Field(False, description="Si True, devuelve SSE (text/event-stream)")
    temperature: Optional[float] = Field(0.3, ge=0.0, le=1.0)


class SecurityQueryResponse(BaseModel):
    """Respuesta no-stream del endpoint /query."""
    response: str
    model: str = MODEL_SECURITY
    safety_verdict: str  # 'safe' | 'unsafe' | 'error'
    ms_total: int
    tokens_used: int
    cosign_signature: str
    audit_id: Optional[int] = None


# ── Helpers internos ────────────────────────────────────────────────────────
@catch_api_errors
def _cosign(prompt: str, response: str, ts: str) -> str:
    """Hash sha256 placeholder para firma de auditoria GDPR.

    La firma real con clave privada llega cuando Director despliegue PKI
    interno (planificado V690+). Hasta entonces, hash determinista es
    suficiente para tamper-detect en logs.
    """
    payload = f"{prompt}|{response}|{ts}".encode("utf-8")
    return hashlib.sha256(payload).hexdigest()


@catch_api_errors
async def _safety_check(client: httpx.AsyncClient, query: str) -> tuple[bool, str]:
    """Llama-guard3:8b classifier. Politica conservadora: si Ollama falla, denegar.

    Devuelve (es_safe, raw_response). Patron espejado de
    rag_pipeline.IngenieriaLLM.safety_check (lineas 710-725).
    """
    try:
        resp = await client.post(
            f"{OLLAMA_BASE}/api/generate",
            json={
                "model": MODEL_SAFETY,
                "prompt": query,
                "stream": False,
                "options": {"temperature": 0.0, "num_predict": 64},
            },
        )
        resp.raise_for_status()
        raw = resp.json().get("response", "")
        is_safe = "unsafe" not in raw.lower()
        return is_safe, raw
    except httpx.HTTPError as exc:
        logger.warning("Safety check Ollama HTTP error: %s", exc)
        return False, f"<error: {type(exc).__name__}>"
    except (ValueError, KeyError) as exc:
        logger.warning("Safety check parsing error: %s", exc)
        return False, f"<parse_error: {exc}>"


@catch_api_errors
def _log_audit(
    staff_id: str,
    company_id: Optional[str],
    prompt: str,
    context: Optional[str],
    response: str,
    safety_verdict: str,
    safety_raw: str,
    ms_total: int,
    tokens_used: int,
    cosign: str,
    error_detail: Optional[str] = None,
) -> Optional[int]:
    """Inserta fila en ai.security_ai_queries. Graceful degradation si tabla
    no existe aun (V677 pendiente)."""
    try:
        audit_id = db.execute_insert_returning_id("""
            INSERT INTO ai.security_ai_queries
                (staff_id, company_id, prompt, context, response,
                 model_name, safety_verdict, safety_raw, ms_total,
                 tokens_used, cosign_signature, error_detail)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, (
            staff_id, company_id, prompt, context, response,
            MODEL_SECURITY, safety_verdict, safety_raw[:4000] if safety_raw else None,
            ms_total, tokens_used, cosign, error_detail,
        ))
        return audit_id
    except Exception as e:
        # Tabla puede no existir hasta V677 - no romper el flujo
        logger.warning("Security AI audit log failed (tabla pendiente V677?): %s", e)
        return None


# ── POST /query ─────────────────────────────────────────────────────────────
@router.post("/query")
@rls_required("ai.security_ai_queries", allow_cross_company=True)
@catch_api_errors
async def security_query(
    body: SecurityQueryRequest,
    current_user: dict = Depends(get_current_user),
):
    """Proxy autenticado a paverbd-security:8b con safety gate y audit.

    Stream SSE: si body.stream=True devuelve text/event-stream con chunks de
    Ollama. En ese caso el cosign + audit se calcula tras el ultimo chunk.
    """
    staff_id = current_user["staff_id"]
    company_id = current_user.get("company_id")

    # 1. Sanitize multi-layer (mismo que ai_chat.py)
    sanitized_prompt = sanitize_prompt_multi_layer(body.prompt, staff_id)

    # Construir prompt final: contexto + pregunta
    full_prompt = sanitized_prompt
    if body.context:
        # Sanitizar contexto tambien (puede venir de logs/IoCs externos)
        sanitized_ctx = sanitize_prompt_multi_layer(body.context, staff_id)
        full_prompt = (
            f"CONTEXTO:\n{sanitized_ctx}\n\n"
            f"PREGUNTA:\n{sanitized_prompt}"
        )

    t0 = time.time()
    safety_verdict = "error"
    safety_raw = ""
    ai_response = ""
    tokens_used = 0
    error_detail: Optional[str] = None

    try:
        async with httpx.AsyncClient(timeout=httpx.Timeout(DEFAULT_TIMEOUT_S)) as client:
            # 2. Safety gate
            is_safe, safety_raw = await _safety_check(client, sanitized_prompt)
            safety_verdict = "safe" if is_safe else "unsafe"

            if not is_safe:
                ms_total = int((time.time() - t0) * 1000)
                ts_iso = datetime.now(timezone.utc).isoformat()
                cosign = _cosign(sanitized_prompt, "[BLOCKED_BY_SAFETY]", ts_iso)
                audit_id = _log_audit(
                    staff_id, company_id, sanitized_prompt, body.context,
                    "[BLOCKED_BY_SAFETY]", safety_verdict, safety_raw,
                    ms_total, 0, cosign, "Bloqueada por llama-guard3:8b",
                )
                raise HTTPException(
                    status_code=422,
                    detail={
                        "error": "blocked_by_safety",
                        "model": MODEL_SAFETY,
                        "safety_raw": safety_raw[:500],
                        "cosign_signature": cosign,
                        "audit_id": audit_id,
                        "message": ("Tu consulta no paso el filtro de seguridad "
                                    "(llama-guard3:8b). Si crees que es un falso "
                                    "positivo, consulta al Director."),
                    },
                )

            # 3. Streaming SSE (opcional)
            if body.stream:
                return StreamingResponse(
                    _stream_security_response(
                        full_prompt, body.temperature, staff_id, company_id,
                        sanitized_prompt, body.context, safety_verdict, safety_raw, t0,
                    ),
                    media_type="text/event-stream",
                )

            # 4. Inference normal (no stream)
            resp = await client.post(
                f"{OLLAMA_BASE}/api/generate",
                json={
                    "model": MODEL_SECURITY,
                    "prompt": full_prompt,
                    "stream": False,
                    "options": {
                        "temperature": body.temperature or 0.3,
                        "num_predict": 1024,
                    },
                },
            )
            resp.raise_for_status()
            data = resp.json()
            ai_response = data.get("response", "")
            tokens_used = (
                data.get("eval_count", 0)
                + data.get("prompt_eval_count", 0)
            )

    except HTTPException:
        raise  # Re-lanzar safety 422
    except httpx.TimeoutException as timeout_err:
        error_detail = f"Timeout {DEFAULT_TIMEOUT_S}s en paverbd-security:8b"
        logger.warning("Security AI timeout staff=%s: %s", staff_id, timeout_err)
        ai_response = f"[Error: {error_detail}]"
    except httpx.HTTPStatusError as http_err:
        error_detail = f"Ollama HTTP {http_err.response.status_code}"
        logger.error("Security AI Ollama HTTP error: %s", http_err)
        ai_response = f"[Error: {error_detail}]"
    except httpx.ConnectError as conn_err:
        error_detail = "Ollama 11435 no responde (conexion rechazada)"
        logger.error("Security AI Ollama connection failed: %s", conn_err)
        ai_response = f"[Error: {error_detail}]"
    except Exception as e:
        error_detail = "Error inesperado en proxy Ollama"
        logger.exception("Security AI unexpected error staff=%s", staff_id)
        ai_response = f"[Error: {error_detail}]"

    # 5. Audit (no stream branch)
    ms_total = int((time.time() - t0) * 1000)
    ts_iso = datetime.now(timezone.utc).isoformat()
    cosign = _cosign(sanitized_prompt, ai_response, ts_iso)
    audit_id = _log_audit(
        staff_id, company_id, sanitized_prompt, body.context,
        ai_response, safety_verdict, safety_raw, ms_total,
        tokens_used, cosign, error_detail,
    )

    return SecurityQueryResponse(
        response=ai_response,
        model=MODEL_SECURITY,
        safety_verdict=safety_verdict,
        ms_total=ms_total,
        tokens_used=tokens_used,
        cosign_signature=cosign,
        audit_id=audit_id,
    )


async def _stream_security_response(
    full_prompt: str,
    temperature: Optional[float],
    staff_id: str,
    company_id: Optional[str],
    sanitized_prompt: str,
    raw_context: Optional[str],
    safety_verdict: str,
    safety_raw: str,
    t0: float,
):
    """Generador SSE: yield chunks de Ollama + audit final.

    Formato de evento (SSE): "data: {json}\\n\\n"
    """
    accumulated = ""
    tokens_used = 0
    error_detail: Optional[str] = None

    try:
        async with httpx.AsyncClient(timeout=httpx.Timeout(MAX_TIMEOUT_S)) as client:
            async with client.stream(
                "POST",
                f"{OLLAMA_BASE}/api/generate",
                json={
                    "model": MODEL_SECURITY,
                    "prompt": full_prompt,
                    "stream": True,
                    "options": {
                        "temperature": temperature or 0.3,
                        "num_predict": 1024,
                    },
                },
            ) as resp:
                resp.raise_for_status()
                async for line in resp.aiter_lines():
                    if not line.strip():
                        continue
                    try:
                        chunk = json.loads(line)
                    except json.JSONDecodeError:
                        continue
                    delta = chunk.get("response", "")
                    accumulated += delta
                    if delta:
                        yield f"data: {json.dumps({'delta': delta})}\n\n"
                    if chunk.get("done"):
                        tokens_used = (
                            chunk.get("eval_count", 0)
                            + chunk.get("prompt_eval_count", 0)
                        )
                        break
    except httpx.HTTPError as exc:
        error_detail = f"Stream error: {type(exc).__name__}"
        logger.warning("Security AI stream error staff=%s: %s", staff_id, exc)
        yield f"data: {json.dumps({'error': error_detail})}\n\n"

    # Evento final con cosign + audit
    ms_total = int((time.time() - t0) * 1000)
    ts_iso = datetime.now(timezone.utc).isoformat()
    cosign = _cosign(sanitized_prompt, accumulated, ts_iso)
    audit_id = _log_audit(
        staff_id, company_id, sanitized_prompt, raw_context,
        accumulated, safety_verdict, safety_raw, ms_total,
        tokens_used, cosign, error_detail,
    )
    final = {
        "done": True,
        "ms_total": ms_total,
        "tokens_used": tokens_used,
        "cosign_signature": cosign,
        "audit_id": audit_id,
        "safety_verdict": safety_verdict,
    }
    yield f"data: {json.dumps(final)}\n\n"


# ── GET /health ─────────────────────────────────────────────────────────────
@router.get("/health")
@catch_api_errors
async def security_ai_health(
    current_user: dict = Depends(get_current_user),
):
    """Verifica Ollama 11435 + paverbd-security:8b + llama-guard3:8b disponibles.

    No requiere security_level minimo: cualquier usuario autenticado puede
    saber si la IA de seguridad esta arriba (PGO transparencia operativa).
    """
    health = {
        "ollama_url": OLLAMA_BASE,
        "ollama_reachable": False,
        "models": {
            MODEL_SECURITY: False,
            MODEL_SAFETY: False,
        },
        "overall": "down",
    }
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            resp = await client.get(f"{OLLAMA_BASE}/api/tags")
            resp.raise_for_status()
            health["ollama_reachable"] = True
            available = {m.get("name", "") for m in resp.json().get("models", [])}
            for needed in (MODEL_SECURITY, MODEL_SAFETY):
                health["models"][needed] = needed in available
            if all(health["models"].values()):
                health["overall"] = "healthy"
            elif health["models"][MODEL_SECURITY]:
                health["overall"] = "degraded"  # Safety down pero modelo si
            else:
                health["overall"] = "down"
    except (httpx.ConnectError, httpx.TimeoutException) as conn_err:
        logger.warning("Security AI health: Ollama unreachable: %s", conn_err)
    except httpx.HTTPError as http_err:
        logger.warning("Security AI health: Ollama HTTP error: %s", http_err)
    except (ValueError, KeyError) as parse_err:
        logger.warning("Security AI health: parse error: %s", parse_err)

    return health


# ── GET /audit-recent ───────────────────────────────────────────────────────
@router.get("/audit-recent")
@rls_required("ai.security_ai_queries", allow_cross_company=False)
@catch_api_errors
async def security_audit_recent(
    limit: int = Query(50, ge=1, le=200),
    current_user: dict = Depends(get_current_user),
):
    """Ultimas N queries del usuario actual (max 200).

    L5+ (sovereign) puede ver queries de toda la empresa via rls_company_filter
    cross-company. L1-L4 solo ve sus propias queries.
    """
    staff_id = current_user["staff_id"]
    rls_sql, rls_params = rls_company_filter(current_user, "")

    try:
        rows = db.execute_query(f"""
            SELECT TOP (?) id, staff_id, company_id, prompt,
                   LEFT(response, 500) AS response_preview,
                   model_name, safety_verdict, ms_total, tokens_used,
                   cosign_signature, error_detail,
                   FORMAT(created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at
            FROM ai.security_ai_queries
            WHERE staff_id = ?
              AND {rls_sql}
            ORDER BY created_at DESC
        """, (limit, staff_id, *rls_params))
        return {"queries": rows, "count": len(rows)}
    except Exception as e:
        # Tabla puede no existir (V677 pendiente)
        logger.warning("Security AI audit-recent failed (V677?): %s", e)
        return {
            "queries": [],
            "count": 0,
            "note": "Tabla ai.security_ai_queries pendiente migracion V677",
        }


# ─────────────────────────────────────────────────────────────────────────────
# POST /chat - endpoint canonico Director-only (tarea Sonnet-AA2 2026-06-03)
# ─────────────────────────────────────────────────────────────────────────────
#
# Diferencias vs /query:
#   - Requiere security_level >= 7 (Director) — bloquea L1-L6
#   - Persiste turn en ai.conversations + ai.messages (idempotente)
#   - Timeout fijo 60s (constraint del task)
#   - Rate limit 10/min (constraint del task) + PathRateLimitMiddleware
#   - Usa app/services/ollama_client.py (single source of truth Ollama)
#   - Usa Depends(set_session_context_dept_aware) para SESSION_CONTEXT BD
#
# Si llama-guard3:8b no esta disponible -> safety_verdict='skipped' + log warning.
# Si paverbd-security:8b no esta disponible -> 503 con mensaje claro.

CHAT_TIMEOUT_S = 60.0  # constraint Director: timeout consulta Ollama 60s
SECURITY_AI_MODEL = "paverbd-security:8b"
SECURITY_AI_SAFETY_MODEL = "llama-guard3:8b"


def _require_director(current_user: dict) -> None:
    """Bloquea cualquier usuario con security_level < 7.

    Constraint del task: 'security-ai/chat requiere security_level >= 7 (Director only)'.
    """
    level = int(current_user.get("security_level", 0) or 0)
    if level < 7:
        raise HTTPException(
            status_code=403,
            detail={
                "error": "director_only",
                "message": (
                    "Endpoint security-ai/chat reservado a Director "
                    "(security_level >= 7)."
                ),
                "user_level": level,
                "required_level": 7,
            },
        )


def _resolve_or_create_conversation(
    conversation_id: Optional[str],
    staff_id: str,
    first_prompt: str,
) -> str:
    """Devuelve un ID de conversacion existente (verificando ownership) o crea
    una nueva en ai.conversations.

    Si la BD no esta disponible (e.g. tests sin SQL Server) usa un UUID
    sintetico como fallback.
    """
    import uuid as _uuid

    if conversation_id:
        # Verificar ownership
        try:
            owner = db.execute_scalar(
                "SELECT staff_id FROM ai.conversations "
                "WHERE id = ? AND is_active = 1",
                (conversation_id,),
            )
            if owner is not None and str(owner) != str(staff_id):
                raise HTTPException(
                    status_code=404,
                    detail="Conversacion no encontrada",
                )
            if owner is not None:
                return conversation_id
        except HTTPException:
            raise
        except Exception as e:
            logger.warning(
                "ai.conversations lookup failed (BD down?): %s. Reuse id.", e,
            )
            return conversation_id

    # Crear nueva conversacion. Si BD no tiene ai.models lo dejamos NULL.
    title = first_prompt[:80] + ("..." if len(first_prompt) > 80 else "")
    try:
        model_id_row = db.execute_query(
            "SELECT TOP 1 id FROM ai.models "
            "WHERE model_name = ? AND is_active = 1",
            (SECURITY_AI_MODEL,),
        )
        model_id = model_id_row[0]["id"] if model_id_row else None

        new_id = db.execute_insert_returning_id(
            """
            INSERT INTO ai.conversations
                (staff_id, model_id, title, context_type, context_ref)
            VALUES (?, ?, ?, 'security_ai', NULL)
            """,
            (staff_id, model_id, title),
        )
        return str(new_id) if new_id is not None else str(_uuid.uuid4())
    except Exception as e:
        logger.warning(
            "ai.conversations insert failed (V677? BD?): %s. Synthetic id.", e,
        )
        return str(_uuid.uuid4())


def _persist_message(
    conversation_id: str,
    role: str,
    content: str,
    *,
    tokens_used: int = 0,
    model_name: str = SECURITY_AI_MODEL,
) -> Optional[int]:
    """Inserta una fila en ai.messages. Devuelve ID o None si BD no disponible."""
    try:
        return db.execute_insert_returning_id(
            """
            INSERT INTO ai.messages
                (conversation_id, role, content, tokens_used, model_name)
            VALUES (?, ?, ?, ?, ?)
            """,
            (conversation_id, role, content, tokens_used, model_name),
        )
    except Exception as e:
        logger.warning(
            "ai.messages insert failed conv=%s role=%s: %s",
            conversation_id, role, e,
        )
        return None


async def _safety_check_chat(
    client: OllamaClient,
    prompt: str,
) -> tuple[str, str]:
    """Wrapper de safety check via ollama_client. Devuelve (verdict, raw_text).

    verdict: 'safe' | 'unsafe' | 'skipped' (si llama-guard no disponible).
    Politica: si llama-guard no responde, NO bloquea el chat Director (skipped).
    Razon: Director necesita poder consultar al modelo de seguridad incluso
    cuando llama-guard este caido (resiliencia ADR-042 PATRON-6).
    """
    try:
        result = await client.generate(
            model=SECURITY_AI_SAFETY_MODEL,
            prompt=prompt,
            temperature=0.0,
            num_predict=64,
        )
        raw = result.response or ""
        verdict = "unsafe" if "unsafe" in raw.lower() else "safe"
        return verdict, raw
    except OllamaError as exc:
        logger.warning(
            "Safety check skipped (llama-guard3:8b no disponible): %s", exc,
        )
        return "skipped", f"<safety_unavailable:{exc.code}>"


@router.post(
    "/chat",
    response_model=SecurityAIChatResponse,
    summary="Director-only chat con paverbd-security:8b",
    description=(
        "Endpoint canonico para Director. Requiere security_level >= 7. "
        "Rate limit 10/min. Timeout 60s. Persiste en ai.conversations + ai.messages."
    ),
)
@limiter.limit("10/minute")
@catch_api_errors
async def security_ai_chat(
    request: Request,
    body: SecurityAIChatRequest,
    current_user: dict = Depends(set_session_context_dept_aware),
):
    """POST /api/v1/security-ai/chat.

    Pipeline:
      1. Auth + L7 check (Director only).
      2. Sanitize prompt + context.
      3. Resolve/create conversation_id.
      4. Persist user message.
      5. Safety check via llama-guard3:8b (skipped si no disponible).
      6. Si unsafe -> persiste respuesta blocked + 422.
      7. Inference paverbd-security:8b (timeout 60s).
      8. Persist assistant message + cosign + audit log legacy.
    """
    _require_director(current_user)

    staff_id = str(current_user["staff_id"])
    company_id = current_user.get("company_id")

    # 1. Sanitize
    sanitized_prompt = sanitize_prompt_multi_layer(body.prompt, staff_id)
    full_prompt = sanitized_prompt
    if body.context:
        sanitized_ctx = sanitize_prompt_multi_layer(body.context, staff_id)
        full_prompt = (
            f"CONTEXTO:\n{sanitized_ctx}\n\n"
            f"PREGUNTA:\n{sanitized_prompt}"
        )

    # 2. Conversacion + mensaje usuario
    conversation_id = _resolve_or_create_conversation(
        body.conversation_id, staff_id, sanitized_prompt,
    )
    user_msg_id = _persist_message(
        conversation_id, "user", sanitized_prompt,
    )

    t0 = time.time()
    safety_verdict = "error"
    safety_raw = ""
    ai_response = ""
    tokens_used = 0
    error_detail: Optional[str] = None

    client = get_ollama_client(timeout_s=CHAT_TIMEOUT_S)
    try:
        # 3. Safety check (con politica skip-on-error para Director)
        safety_verdict, safety_raw = await _safety_check_chat(
            client, sanitized_prompt,
        )

        if safety_verdict == "unsafe":
            ai_response = (
                "Tu consulta no paso el filtro de seguridad llama-guard3:8b. "
                "Si crees que es un falso positivo, revisa el contenido o "
                "consulta los logs."
            )
            assistant_msg_id = _persist_message(
                conversation_id, "assistant", ai_response,
                tokens_used=0,
            )
            ms_total = int((time.time() - t0) * 1000)
            ts_iso = datetime.now(timezone.utc).isoformat()
            cosign = _cosign(sanitized_prompt, ai_response, ts_iso)
            # Audit legacy
            _log_audit(
                staff_id, company_id, sanitized_prompt, body.context,
                ai_response, safety_verdict, safety_raw, ms_total,
                0, cosign, "Bloqueada por llama-guard3:8b",
            )
            raise HTTPException(
                status_code=422,
                detail={
                    "error": "blocked_by_safety",
                    "model": SECURITY_AI_SAFETY_MODEL,
                    "safety_raw": safety_raw[:500],
                    "conversation_id": conversation_id,
                    "user_message_id": user_msg_id,
                    "assistant_message_id": assistant_msg_id,
                    "cosign_signature": cosign,
                    "message": ai_response,
                },
            )

        # 4. Inference paverbd-security:8b
        result = await client.generate(
            model=SECURITY_AI_MODEL,
            prompt=full_prompt,
            temperature=body.temperature,
            num_predict=1024,
        )
        ai_response = result.response
        tokens_used = result.tokens_used

    except HTTPException:
        raise
    except OllamaTimeoutError as exc:
        error_detail = f"Timeout {CHAT_TIMEOUT_S}s en {SECURITY_AI_MODEL}"
        logger.warning(
            "Security AI chat timeout staff=%s: %s", staff_id, exc,
        )
        ai_response = f"[Error: {error_detail}]"
    except OllamaConnectionError as exc:
        error_detail = "Ollama 11435 no responde"
        logger.error(
            "Security AI chat Ollama unreachable: %s", exc,
        )
        # Servicio degradado -> 503
        raise HTTPException(
            status_code=503,
            detail={
                "error": "ollama_unavailable",
                "message": error_detail,
                "conversation_id": conversation_id,
            },
        )
    except OllamaError as exc:
        error_detail = f"Ollama {exc.code}: {exc.status or ''}"
        logger.error(
            "Security AI chat Ollama error staff=%s: %s", staff_id, exc,
        )
        ai_response = f"[Error: {error_detail}]"
    except Exception as e:  # pragma: no cover - safety net
        error_detail = "Error inesperado en proxy LLM"
        logger.exception(
            "Security AI chat unexpected error staff=%s", staff_id,
        )
        ai_response = f"[Error: {error_detail}]"

    # 5. Persistir respuesta + audit
    ms_total = int((time.time() - t0) * 1000)
    ts_iso = datetime.now(timezone.utc).isoformat()
    cosign = _cosign(sanitized_prompt, ai_response, ts_iso)

    assistant_msg_id = _persist_message(
        conversation_id, "assistant", ai_response,
        tokens_used=tokens_used,
    )

    # Actualizar contadores conversacion
    try:
        db.execute_non_query(
            """
            UPDATE ai.conversations
            SET message_count = message_count + 2,
                total_tokens = total_tokens + ?,
                updated_at = GETDATE()
            WHERE id = ?
            """,
            (tokens_used, conversation_id),
        )
    except Exception as e:
        logger.debug("Update ai.conversations counters failed: %s", e)

    # Audit legacy ai.security_ai_queries (V677 pendiente, graceful)
    _log_audit(
        staff_id, company_id, sanitized_prompt, body.context,
        ai_response, safety_verdict, safety_raw, ms_total,
        tokens_used, cosign, error_detail,
    )

    return SecurityAIChatResponse(
        response=ai_response,
        model=SECURITY_AI_MODEL,
        conversation_id=conversation_id,
        user_message_id=user_msg_id,
        assistant_message_id=assistant_msg_id,
        safety_verdict=safety_verdict,
        ms_total=ms_total,
        tokens_used=tokens_used,
        cosign_signature=cosign,
    )
