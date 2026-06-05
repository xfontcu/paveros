"""
Ingenieria Chat Router - PaverOS
================================
Expone el pipeline RAG operativo (`paverbd-experts:7b-v3.1`) sobre el corpus
de la caja Paver/Ingenieria via FastAPI con auth JWT + RLS por departamento.

Wraps el modulo `rag_pipeline.IngenieriaLLM` que ya implementa:
  - Safety con llama-guard3:8b
  - Retrieval top-k (nomic-embed-text + cosine sim sobre SQLite)
  - Generacion con paverbd-experts:7b-v3.1
  - Log JSONL local en conocimiento/memoria/queries.jsonl

Este router añade encima:
  - Auth JWT cookie httpOnly
  - RLS: solo departamento Ingenieria (o superior L5+)
  - Audit log paralelo en BD ai.ingenieria_chat_queries (V677 pendiente)
  - cosign_signature sha256 (GDPR placeholder hasta PKI V690+)

Endpoints:
  POST /api/v1/ingenieria-chat/chat      - Endpoint canonico dept Ingenieria
                                            (tarea Sonnet-AA2 2026-06-03)
  POST /api/v1/ingenieria-chat/query     - RAG query (responder())
  GET  /api/v1/ingenieria-chat/health    - RAG DB + Ollama + chunks indexados
  GET  /api/v1/ingenieria-chat/stats     - Estadisticas indice + modelos
  POST /api/v1/ingenieria-chat/reindex   - Admin only, reindex completo

Director Xavier Fontcuberta 2026-06-02 - Carta blanca BD perfecta
PGO: si el siguiente colaborador encuentra el endpoint, encontrara el RAG.

DEPENDENCIAS BD (pendientes migracion V677):
  CREATE TABLE ai.ingenieria_chat_queries (
    id            BIGINT IDENTITY PRIMARY KEY,
    staff_id      UNIQUEIDENTIFIER NOT NULL,
    company_id    UNIQUEIDENTIFIER NULL,
    query_text    NVARCHAR(MAX) NOT NULL,
    top_k         INT NOT NULL,
    answer        NVARCHAR(MAX) NULL,
    sources_json  NVARCHAR(MAX) NULL,              -- JSON array sources
    num_chunks    INT NULL,
    safety_verdict NVARCHAR(20) NOT NULL,          -- 'safe' | 'unsafe' | 'error'
    safety_raw    NVARCHAR(MAX) NULL,
    model_name    NVARCHAR(100) NOT NULL,
    ms_total      INT NOT NULL,
    cosign_signature CHAR(64) NOT NULL,
    error_detail  NVARCHAR(500) NULL,
    created_at    DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    INDEX IX_ingenieria_chat_staff (staff_id, created_at DESC)
  );

DEPARTAMENTOS PERMITIDOS:
  - Ingenieria (oficina tecnica + taller + metrologia)
  - L5+ sovereign (bypass)
  Otros departamentos reciben 403.
"""
import hashlib
import json
import logging
import os
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Optional

import httpx
from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Request
from pydantic import BaseModel, Field

from app.api.dependencies import (
    get_current_user,
    require_security_level,
    rls_company_filter,
    set_session_context_dept_aware,
)
from app.api.error_handler_fixed import catch_api_errors
from app.api.error_handling_standard import sanitize_prompt_multi_layer
from app.database import db
from app.middleware.rate_limit import limiter
from app.schemas.llm_chat import (
    ChatSourceInfo,
    IngenieriaChatChatRequest,
    IngenieriaChatChatResponse,
)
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

# ── Resolucion de path al modulo rag_pipeline ───────────────────────────────
# Stub creado por equipo Sonnet S/B en F:\PaverOS\GrupoPaver\Paver\Ingenieria\llm\rag_pipeline.py.
# Lo añadimos a sys.path al cargar el modulo (idempotente).
_RAG_PIPELINE_DIR = Path(r"F:\PaverOS\GrupoPaver\Paver\Ingenieria\llm")

if str(_RAG_PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(_RAG_PIPELINE_DIR))

# Import lazy: si rag_pipeline.py no esta disponible no romper el arranque del backend.
# Se valida en cada endpoint via _get_llm() en lugar de import top-level.
_RAG_IMPORT_ERROR: Optional[str] = None
try:
    import rag_pipeline as _rag_module  # noqa: E402
except ImportError as exc:
    _rag_module = None
    _RAG_IMPORT_ERROR = f"rag_pipeline no importable: {exc}"
    logger.warning("Ingenieria Chat: %s. Endpoints devolveran 503.", _RAG_IMPORT_ERROR)


# Singleton del LLM (lazy init): IngenieriaLLM mantiene conexion SQLite abierta.
_llm_instance: Any = None


@catch_api_errors
def _get_llm() -> Any:
    """Devuelve instancia singleton IngenieriaLLM. Inicializa al primer uso.

    Si rag_pipeline no es importable o la DB vectorial no existe, lanza 503.
    """
    global _llm_instance
    if _rag_module is None:
        raise HTTPException(
            status_code=503,
            detail={"error": "rag_pipeline_unavailable",
                    "message": _RAG_IMPORT_ERROR},
        )
    if _llm_instance is None:
        try:
            _llm_instance = _rag_module.IngenieriaLLM()
        except Exception as exc:
            logger.exception("No pude instanciar IngenieriaLLM")
            raise HTTPException(
                status_code=503,
                detail={"error": "rag_init_failed", "message": str(exc)},
            )
    return _llm_instance


# ── Pydantic Schemas ────────────────────────────────────────────────────────
class IngenieriaChatRequest(BaseModel):
    query: str = Field(..., min_length=1, max_length=10000)
    top_k: int = Field(4, ge=1, le=20, description="Numero de chunks a recuperar")


class ChatSource(BaseModel):
    source_path: str
    chunk_idx: int
    similarity: float


class IngenieriaChatResponse(BaseModel):
    answer: str
    sources: list[ChatSource]
    model: str
    safety_verdict: str
    num_chunks: int
    ms_total: int
    cosign_signature: str
    audit_id: Optional[int] = None


# ── Helpers ─────────────────────────────────────────────────────────────────
@catch_api_errors
def _cosign(query: str, answer: str, ts: str) -> str:
    """Hash sha256 placeholder (GDPR). Igual patron que security_ai.py."""
    payload = f"{query}|{answer}|{ts}".encode("utf-8")
    return hashlib.sha256(payload).hexdigest()


@catch_api_errors
def _check_department_access(current_user: dict) -> None:
    """Verifica que el usuario tenga acceso al dominio Ingenieria.

    Permitido:
      - Departamento 'ingenieria' (cualquier nivel)
      - security_level >= 5 (sovereign cross-department)
    """
    sec_level = current_user.get("security_level", 0)
    dept_code = (current_user.get("department_code") or "").lower()
    if sec_level >= 5:
        return  # Sovereign bypass
    if dept_code == "ingenieria":
        return
    raise HTTPException(
        status_code=403,
        detail=(
            "Acceso restringido a departamento Ingenieria o L5+. "
            f"Tu departamento: {dept_code or 'sin asignar'}, "
            f"nivel: {sec_level}"
        ),
    )


@catch_api_errors
def _log_audit(
    staff_id: str,
    company_id: Optional[str],
    query: str,
    top_k: int,
    answer: str,
    sources: list[dict],
    num_chunks: int,
    safety_verdict: str,
    safety_raw: str,
    model_name: str,
    ms_total: int,
    cosign: str,
    error_detail: Optional[str] = None,
) -> Optional[int]:
    """Inserta fila en ai.ingenieria_chat_queries. Graceful si V677 pendiente."""
    try:
        audit_id = db.execute_insert_returning_id("""
            INSERT INTO ai.ingenieria_chat_queries
                (staff_id, company_id, query_text, top_k, answer,
                 sources_json, num_chunks, safety_verdict, safety_raw,
                 model_name, ms_total, cosign_signature, error_detail)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, (
            staff_id, company_id, query, top_k, answer,
            json.dumps(sources, ensure_ascii=False), num_chunks,
            safety_verdict, safety_raw[:4000] if safety_raw else None,
            model_name, ms_total, cosign, error_detail,
        ))
        return audit_id
    except Exception as e:
        logger.warning("Ingenieria Chat audit log failed (V677?): %s", e)
        return None


# ── POST /query ─────────────────────────────────────────────────────────────
@router.post("/query")
@rls_required("ai.ingenieria_chat_queries", allow_cross_company=True)
@catch_api_errors
async def ingenieria_query(
    body: IngenieriaChatRequest,
    current_user: dict = Depends(get_current_user),
):
    """RAG query a paverbd-experts:7b-v3.1 sobre corpus Ingenieria.

    Flujo (delegado a IngenieriaLLM.responder()):
      1. Safety con llama-guard3:8b
      2. Embedding query + retrieval top-k
      3. Prompt RAG + generacion
      4. Log JSONL local (rag_pipeline interno) + BD audit (este wrapper)
    """
    _check_department_access(current_user)
    staff_id = current_user["staff_id"]
    company_id = current_user.get("company_id")

    # Sanitize (defense-in-depth aunque rag_pipeline ya tenga safety)
    sanitized_query = sanitize_prompt_multi_layer(body.query, staff_id)

    llm = _get_llm()
    # IngenieriaLLM expone top_k como atributo; ajustarlo por request
    original_top_k = llm.top_k
    llm.top_k = body.top_k

    t0 = time.time()
    error_detail: Optional[str] = None
    safety_verdict = "error"
    safety_raw = ""
    answer = ""
    sources_list: list[dict] = []
    num_chunks = 0

    try:
        # rag_pipeline.responder() es sincrono y bloqueante (Ollama HTTP requests).
        # Lo ejecutamos via run_in_executor para no bloquear el event loop.
        import asyncio
        loop = asyncio.get_event_loop()
        result = await loop.run_in_executor(None, llm.responder, sanitized_query)

        if not result.get("ok"):
            # Bloqueada por safety o query vacia
            if result.get("blocked_by_safety"):
                safety_verdict = "unsafe"
                safety_raw = result.get("safety_raw", "")
                answer = result.get("respuesta", "")
                ms_total = int(result.get("ms_total") or ((time.time() - t0) * 1000))
                ts_iso = datetime.now(timezone.utc).isoformat()
                cosign = _cosign(sanitized_query, answer, ts_iso)
                audit_id = _log_audit(
                    staff_id, company_id, sanitized_query, body.top_k, answer,
                    [], 0, safety_verdict, safety_raw, llm.modelo_experts,
                    ms_total, cosign, "Bloqueada por llama-guard3:8b",
                )
                raise HTTPException(
                    status_code=422,
                    detail={
                        "error": "blocked_by_safety",
                        "model": llm.modelo_safety,
                        "safety_raw": safety_raw[:500],
                        "cosign_signature": cosign,
                        "audit_id": audit_id,
                        "message": answer,
                    },
                )
            # Query vacia u otro error logico
            raise HTTPException(status_code=400,
                                 detail=result.get("error", "query invalida"))

        # Caso OK
        safety_verdict = "safe"
        safety_raw = result.get("safety_raw", "") if "safety_raw" in result else ""
        answer = result.get("respuesta", "")
        num_chunks = result.get("num_chunks", 0)
        fuentes = result.get("fuentes", [])
        similitudes = result.get("similitudes", [])
        # rag_pipeline solo devuelve nombres + similitudes; reconstruimos sources.
        # Para tener chunk_idx exacto necesitariamos modificar rag_pipeline.
        # Por ahora chunk_idx = posicion en lista (0..n-1).
        sources_list = [
            {
                "source_path": str(fuentes[i]) if i < len(fuentes) else "",
                "chunk_idx": i,
                "similarity": float(similitudes[i]) if i < len(similitudes) else 0.0,
            }
            for i in range(num_chunks)
        ]

    except HTTPException:
        raise
    except Exception as exc:
        error_detail = f"RAG pipeline error: {type(exc).__name__}"
        logger.exception("Ingenieria Chat unexpected error staff=%s", staff_id)
        answer = f"[Error: {error_detail}]"
    finally:
        llm.top_k = original_top_k  # restaurar

    ms_total = int((time.time() - t0) * 1000)
    ts_iso = datetime.now(timezone.utc).isoformat()
    cosign = _cosign(sanitized_query, answer, ts_iso)
    audit_id = _log_audit(
        staff_id, company_id, sanitized_query, body.top_k, answer,
        sources_list, num_chunks, safety_verdict, safety_raw,
        llm.modelo_experts, ms_total, cosign, error_detail,
    )

    return IngenieriaChatResponse(
        answer=answer,
        sources=[ChatSource(**s) for s in sources_list],
        model=llm.modelo_experts,
        safety_verdict=safety_verdict,
        num_chunks=num_chunks,
        ms_total=ms_total,
        cosign_signature=cosign,
        audit_id=audit_id,
    )


# ── GET /health ─────────────────────────────────────────────────────────────
@router.get("/health")
@catch_api_errors
async def ingenieria_chat_health(
    current_user: dict = Depends(get_current_user),
):
    """Verifica RAG DB existente + Ollama 11435 + 3 modelos (experts+safety+embed)."""
    health: dict[str, Any] = {
        "rag_pipeline_loaded": _rag_module is not None,
        "rag_import_error": _RAG_IMPORT_ERROR,
        "vector_db_exists": False,
        "vector_db_path": None,
        "vector_db_size_bytes": 0,
        "ollama_reachable": False,
        "models": {
            "paverbd-experts:7b-v3.1": False,
            "llama-guard3:8b": False,
            "nomic-embed-text:latest": False,
        },
        "overall": "down",
    }

    if _rag_module is not None:
        try:
            ruta_db = _rag_module.RUTA_DB
            health["vector_db_path"] = str(ruta_db)
            if ruta_db.exists():
                health["vector_db_exists"] = True
                health["vector_db_size_bytes"] = ruta_db.stat().st_size
        except Exception as e:
            logger.debug("Health: error inspeccionando RUTA_DB: %s", e)

        ollama_base = getattr(_rag_module, "OLLAMA_BASE_URL", "http://127.0.0.1:11435")
        try:
            async with httpx.AsyncClient(timeout=5.0) as client:
                resp = await client.get(f"{ollama_base}/api/tags")
                resp.raise_for_status()
                health["ollama_reachable"] = True
                available = {m.get("name", "") for m in resp.json().get("models", [])}
                for needed in health["models"]:
                    health["models"][needed] = needed in available
        except (httpx.ConnectError, httpx.TimeoutException) as conn_err:
            logger.warning("Ingenieria Chat health: Ollama unreachable: %s", conn_err)
        except (httpx.HTTPError, ValueError, KeyError) as exc:
            logger.warning("Ingenieria Chat health: error %s", exc)

    if (health["rag_pipeline_loaded"] and health["vector_db_exists"]
            and health["ollama_reachable"] and all(health["models"].values())):
        health["overall"] = "healthy"
    elif health["rag_pipeline_loaded"] and health["vector_db_exists"]:
        health["overall"] = "degraded"
    else:
        health["overall"] = "down"

    return health


# ── GET /stats ──────────────────────────────────────────────────────────────
@router.get("/stats")
@catch_api_errors
async def ingenieria_chat_stats(
    current_user: dict = Depends(get_current_user),
):
    """Estadisticas del indice RAG: chunks, sources, DB size, versiones modelo.

    Sin restriccion de departamento: cualquier autenticado puede ver el estado
    operativo del RAG.
    """
    _check_department_access(current_user)

    if _rag_module is None:
        raise HTTPException(
            status_code=503,
            detail={"error": "rag_pipeline_unavailable",
                    "message": _RAG_IMPORT_ERROR},
        )

    try:
        indexer = _rag_module.KnowledgeIndexer()
        stats = indexer.estadisticas()
        indexer.cerrar()
    except Exception as exc:
        logger.exception("No pude leer estadisticas del indice")
        raise HTTPException(
            status_code=503,
            detail={"error": "stats_unavailable", "message": str(exc)},
        )

    return {
        "chunks": stats.get("chunks", 0),
        "sources": stats.get("sources", 0),
        "db_path": stats.get("db_path"),
        "db_size_bytes": stats.get("db_size_bytes", 0),
        "db_size_mb": round(stats.get("db_size_bytes", 0) / (1024 * 1024), 2),
        "models": {
            "experts": getattr(_rag_module, "MODELO_EXPERTOS", "?"),
            "safety": getattr(_rag_module, "MODELO_SAFETY", "?"),
            "embeddings": getattr(_rag_module, "MODELO_EMBEDDINGS", "?"),
        },
        "config": {
            "chunk_target_chars": getattr(_rag_module, "TAMANO_CHUNK_OBJETIVO_CHARS", 3000),
            "chunk_overlap_chars": getattr(_rag_module, "SOLAPAMIENTO_CHARS", 200),
            "top_k_default": getattr(_rag_module, "TOP_K_DEFAULT", 5),
            "ollama_base": getattr(_rag_module, "OLLAMA_BASE_URL", "?"),
        },
    }


# ── POST /reindex ───────────────────────────────────────────────────────────
@router.post("/reindex")
@catch_api_errors
async def ingenieria_chat_reindex(
    background_tasks: BackgroundTasks,
    current_user: dict = Depends(require_security_level(5)),
):
    """Lanza reindex completo (rag_pipeline.py --index) en background.

    Requiere security_level >= 5 (Director / Admin Sistema).
    Devuelve inmediatamente; el indexado tarda minutos sobre corpus completo.
    """
    if _rag_module is None:
        raise HTTPException(
            status_code=503,
            detail={"error": "rag_pipeline_unavailable",
                    "message": _RAG_IMPORT_ERROR},
        )

    rag_script = _RAG_PIPELINE_DIR / "rag_pipeline.py"
    if not rag_script.is_file():
        raise HTTPException(
            status_code=500,
            detail=f"rag_pipeline.py no existe en {rag_script}",
        )

    @catch_api_errors
    def _run_reindex():
        """Ejecuta `python rag_pipeline.py --index` y loguea resultado."""
        try:
            t0 = time.time()
            logger.info("Ingenieria Chat reindex iniciado por staff=%s",
                        current_user["staff_id"])
            # Reset singleton para forzar recarga tras reindex
            global _llm_instance
            try:
                if _llm_instance is not None and hasattr(_llm_instance, "retriever"):
                    _llm_instance.retriever.cerrar()
            except Exception:
                pass
            _llm_instance = None

            result = subprocess.run(
                [sys.executable, str(rag_script), "--index"],
                cwd=str(_RAG_PIPELINE_DIR),
                capture_output=True,
                text=True,
                timeout=3600,  # 1h max
            )
            dt = time.time() - t0
            if result.returncode == 0:
                logger.info("Ingenieria Chat reindex OK (%.1fs)", dt)
            else:
                logger.error("Ingenieria Chat reindex FAIL rc=%d stderr=%s",
                             result.returncode, result.stderr[:500])
        except subprocess.TimeoutExpired:
            logger.error("Ingenieria Chat reindex timeout 1h excedido")
        except Exception as exc:
            logger.exception("Ingenieria Chat reindex unexpected error: %s", exc)

    background_tasks.add_task(_run_reindex)

    return {
        "status": "started",
        "message": "Reindex lanzado en background. Consulta /stats en 5-10 min.",
        "started_by": current_user["staff_id"],
        "started_at": datetime.now(timezone.utc).isoformat(),
    }


# ─────────────────────────────────────────────────────────────────────────────
# POST /chat - endpoint canonico dept Ingenieria (tarea Sonnet-AA2 2026-06-03)
# ─────────────────────────────────────────────────────────────────────────────
#
# Diferencias vs /query:
#   - Requiere usuario del dept Ingenieria (o L5+ bypass).
#   - Persiste turn en ai.conversations + ai.messages (idempotente).
#   - Timeout fijo 60s (constraint del task).
#   - Rate limit 60/min (constraint del task) + PathRateLimitMiddleware.
#   - Usa app/services/ollama_client.py (single source of truth Ollama).
#   - Usa Depends(set_session_context_dept_aware) para SESSION_CONTEXT BD.
#   - Si rag_pipeline no disponible -> usa Ollama directo sin RAG (degraded).
#   - Si rag_pipeline disponible -> envuelve responder() en run_in_executor.

CHAT_TIMEOUT_S = 60.0  # constraint Director: timeout consulta Ollama 60s
INGENIERIA_CHAT_MODEL = "paverbd-experts:7b-v3.1"
INGENIERIA_CHAT_SAFETY_MODEL = "llama-guard3:8b"


def _resolve_or_create_ingenieria_conversation(
    conversation_id: Optional[str],
    staff_id: str,
    first_prompt: str,
) -> str:
    """Resuelve conversation_id existente (verificando ownership) o crea nueva.

    Fallback a UUID sintetico si BD no disponible (tests sin SQL Server).
    """
    import uuid as _uuid

    if conversation_id:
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

    title = first_prompt[:80] + ("..." if len(first_prompt) > 80 else "")
    try:
        model_id_row = db.execute_query(
            "SELECT TOP 1 id FROM ai.models "
            "WHERE model_name = ? AND is_active = 1",
            (INGENIERIA_CHAT_MODEL,),
        )
        model_id = model_id_row[0]["id"] if model_id_row else None

        new_id = db.execute_insert_returning_id(
            """
            INSERT INTO ai.conversations
                (staff_id, model_id, title, context_type, context_ref)
            VALUES (?, ?, ?, 'ingenieria_rag', NULL)
            """,
            (staff_id, model_id, title),
        )
        return str(new_id) if new_id is not None else str(_uuid.uuid4())
    except Exception as e:
        logger.warning(
            "ai.conversations insert failed: %s. Synthetic id.", e,
        )
        return str(_uuid.uuid4())


def _persist_ingenieria_message(
    conversation_id: str,
    role: str,
    content: str,
    *,
    tokens_used: int = 0,
    model_name: str = INGENIERIA_CHAT_MODEL,
) -> Optional[int]:
    """Inserta fila en ai.messages. Devuelve ID o None si BD no disponible."""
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


async def _ingenieria_safety_check(
    client: OllamaClient,
    prompt: str,
) -> tuple[str, str]:
    """Safety check con llama-guard3:8b. Skipped si no disponible (degraded)."""
    try:
        result = await client.generate(
            model=INGENIERIA_CHAT_SAFETY_MODEL,
            prompt=prompt,
            temperature=0.0,
            num_predict=64,
        )
        raw = result.response or ""
        verdict = "unsafe" if "unsafe" in raw.lower() else "safe"
        return verdict, raw
    except OllamaError as exc:
        logger.warning(
            "Ingenieria chat safety skipped: %s", exc,
        )
        return "skipped", f"<safety_unavailable:{exc.code}>"


def _rag_retrieve_sources(query: str, top_k: int) -> list[dict]:
    """Intenta retrieval RAG con rag_pipeline si esta disponible.

    Devuelve lista de dicts {source_path, chunk_idx, similarity, content}
    o lista vacia si rag_pipeline no esta cargado.
    """
    if _rag_module is None:
        return []
    try:
        retriever = _rag_module.KnowledgeRetriever()
        results = retriever.buscar(query, top_k=top_k)
        retriever.cerrar()
        out = []
        for r in results:
            out.append({
                "source_path": Path(r.source_path).name,
                "chunk_idx": r.chunk_idx,
                "similarity": float(r.similarity),
                "content": r.content,
            })
        return out
    except Exception as e:
        logger.warning("RAG retrieval failed (degraded): %s", e)
        return []


@router.post(
    "/chat",
    response_model=IngenieriaChatChatResponse,
    summary="Chat dept Ingenieria con paverbd-experts:7b-v3.1",
    description=(
        "Endpoint canonico dept Ingenieria. Requiere dept=Ingenieria o L5+. "
        "Rate limit 60/min. Timeout 60s. Persiste en ai.conversations + ai.messages. "
        "RAG retrieval automatico si rag_pipeline disponible."
    ),
)
@limiter.limit("60/minute")
@catch_api_errors
async def ingenieria_chat_chat(
    request: Request,
    body: IngenieriaChatChatRequest,
    current_user: dict = Depends(set_session_context_dept_aware),
):
    """POST /api/v1/ingenieria-chat/chat.

    Pipeline:
      1. Auth + dept check (Ingenieria o L5+).
      2. Sanitize prompt.
      3. Resolve/create conversation_id.
      4. Persist user message.
      5. Safety check (skipped si llama-guard no disponible).
      6. Si unsafe -> 422.
      7. RAG retrieval (top_k) si rag_pipeline disponible.
      8. Construir prompt con sources + inferir paverbd-experts (60s timeout).
      9. Persist assistant message + audit log legacy.
    """
    _check_department_access(current_user)

    staff_id = str(current_user["staff_id"])
    company_id = current_user.get("company_id")

    # 1. Sanitize
    sanitized_query = sanitize_prompt_multi_layer(body.prompt, staff_id)

    # 2. Conversacion + mensaje usuario
    conversation_id = _resolve_or_create_ingenieria_conversation(
        body.conversation_id, staff_id, sanitized_query,
    )
    user_msg_id = _persist_ingenieria_message(
        conversation_id, "user", sanitized_query,
    )

    t0 = time.time()
    safety_verdict = "error"
    safety_raw = ""
    ai_response = ""
    tokens_used = 0
    sources_list: list[dict] = []
    error_detail: Optional[str] = None

    client = get_ollama_client(timeout_s=CHAT_TIMEOUT_S)
    try:
        # 3. Safety
        safety_verdict, safety_raw = await _ingenieria_safety_check(
            client, sanitized_query,
        )
        if safety_verdict == "unsafe":
            ai_response = (
                "Tu consulta no paso el filtro de seguridad llama-guard3:8b."
            )
            assistant_msg_id = _persist_ingenieria_message(
                conversation_id, "assistant", ai_response,
            )
            ms_total = int((time.time() - t0) * 1000)
            ts_iso = datetime.now(timezone.utc).isoformat()
            cosign = _cosign(sanitized_query, ai_response, ts_iso)
            _log_audit(
                staff_id, company_id, sanitized_query, body.top_k, ai_response,
                [], 0, safety_verdict, safety_raw, INGENIERIA_CHAT_MODEL,
                ms_total, cosign, "Bloqueada por llama-guard3:8b",
            )
            raise HTTPException(
                status_code=422,
                detail={
                    "error": "blocked_by_safety",
                    "model": INGENIERIA_CHAT_SAFETY_MODEL,
                    "safety_raw": safety_raw[:500],
                    "conversation_id": conversation_id,
                    "user_message_id": user_msg_id,
                    "assistant_message_id": assistant_msg_id,
                    "cosign_signature": cosign,
                    "message": ai_response,
                },
            )

        # 4. RAG retrieval (best-effort)
        # rag_pipeline._retrieve es sincrono - run_in_executor para no bloquear.
        import asyncio
        loop = asyncio.get_event_loop()
        sources_list = await loop.run_in_executor(
            None, _rag_retrieve_sources, sanitized_query, body.top_k,
        )

        # 5. Construir prompt con contexto RAG
        if sources_list:
            chunks_text = "\n\n---\n\n".join(
                f"[{s['source_path']}] (sim={s['similarity']:.3f}, "
                f"chunk={s['chunk_idx']})\n{s['content']}"
                for s in sources_list
            )
            full_prompt = (
                "Eres un asistente experto en Ingenieria PaverOS. "
                "Responde basandote en el contexto recuperado, en castellano, "
                "citando cada afirmacion con [archivo].\n\n"
                f"Contexto recuperado:\n---\n{chunks_text}\n---\n\n"
                f"Pregunta: {sanitized_query}"
            )
        else:
            full_prompt = sanitized_query

        # 6. Inference
        result = await client.generate(
            model=INGENIERIA_CHAT_MODEL,
            prompt=full_prompt,
            temperature=body.temperature,
            num_predict=1024,
        )
        ai_response = result.response
        tokens_used = result.tokens_used

    except HTTPException:
        raise
    except OllamaTimeoutError as exc:
        error_detail = f"Timeout {CHAT_TIMEOUT_S}s en {INGENIERIA_CHAT_MODEL}"
        logger.warning(
            "Ingenieria chat timeout staff=%s: %s", staff_id, exc,
        )
        ai_response = f"[Error: {error_detail}]"
    except OllamaConnectionError as exc:
        error_detail = "Ollama 11435 no responde"
        logger.error(
            "Ingenieria chat Ollama unreachable: %s", exc,
        )
        raise HTTPException(
            status_code=503,
            detail={
                "error": "ollama_unavailable",
                "message": error_detail,
                "conversation_id": conversation_id,
            },
        )
    except OllamaError as exc:
        error_detail = f"Ollama {exc.code}"
        logger.error(
            "Ingenieria chat Ollama error: %s", exc,
        )
        ai_response = f"[Error: {error_detail}]"
    except Exception:  # pragma: no cover
        error_detail = "Error inesperado en proxy LLM"
        logger.exception(
            "Ingenieria chat unexpected error staff=%s", staff_id,
        )
        ai_response = f"[Error: {error_detail}]"

    ms_total = int((time.time() - t0) * 1000)
    ts_iso = datetime.now(timezone.utc).isoformat()
    cosign = _cosign(sanitized_query, ai_response, ts_iso)

    assistant_msg_id = _persist_ingenieria_message(
        conversation_id, "assistant", ai_response,
        tokens_used=tokens_used,
    )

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

    # Audit legacy
    _log_audit(
        staff_id, company_id, sanitized_query, body.top_k, ai_response,
        sources_list, len(sources_list), safety_verdict, safety_raw,
        INGENIERIA_CHAT_MODEL, ms_total, cosign, error_detail,
    )

    # Quitar content de sources antes de exponer (PII / data ownership)
    sources_out = [
        ChatSourceInfo(
            source_path=s["source_path"],
            chunk_idx=int(s["chunk_idx"]),
            similarity=float(s["similarity"]),
        )
        for s in sources_list
    ]

    return IngenieriaChatChatResponse(
        response=ai_response,
        model=INGENIERIA_CHAT_MODEL,
        conversation_id=conversation_id,
        user_message_id=user_msg_id,
        assistant_message_id=assistant_msg_id,
        safety_verdict=safety_verdict,
        sources=sources_out,
        num_chunks=len(sources_out),
        ms_total=ms_total,
        tokens_used=tokens_used,
        cosign_signature=cosign,
    )
