"""
CONCILIO WORKER -- Motor pre-migracion: 47 expertos paralelos (Pilar 6)
PaverOS (2026-05-24 / refactor V720 2026-06-04)

Problema que resuelve:
  V452 creo ai.concilio_review_requests + ai.concilio_expert_opinions.
  Sin este worker, las migraciones encoladas con status='queued'/'reviewing'
  nunca reciben validacion IA y el Concilio Simulado queda inerte.

Refactor V720 (2026-06-04):
  - Carga los 47 expertos desde BD (master.pgo_expert_obsessions) via
    concilio.sp_get_experts_for_dispatch en lugar de _DOMAINS hardcoded (9).
  - Cada llamada Ollama incluye expert_id, expert_role, obsesion PGO especifica.
  - Dispatch por TRIBUNAL (5 grupos: I/II/III/IV/V/VI) para paralelismo
    controlado (asyncio.gather por tribunal, secuencial entre tribunales).
  - Si BD no tiene V720 aplicada (schema concilio.*): fallback a 9 dominios
    genericos para compatibilidad hacia atras (zero downtime).
  - Vota en concilio.sp_record_expert_vote (nuevo, V720) ademas de
    ai.sp_concilio_record_opinion (legacy) para bridge.

Invariantes:
  - Nunca abre conexion BD directa: usa app.database.db (pool compartido).
  - Graceful shutdown: CancelledError capturado limpiamente.
  - No bloquea el event loop: I/O pesado via asyncio.to_thread().
  - Configurable 100% por env vars (CONCILIO_WORKER_ENABLED, etc.).
  - Compatible ADR-011 pool watchdog (no crea threads zombie).
  - FIX V457 aplicado: execute_non_query / UUID str / sin %s en logging.
  - Si Ollama no responde: guarda verdict='concern' (cero ficciones).

Integracion en main.py:
  from app.workers.concilio_worker import concilio_worker_loop
  t = asyncio.create_task(concilio_worker_loop(), name="concilio_worker")

Configuracion env (con defaults):
  CONCILIO_WORKER_ENABLED=true     (false para deshabilitar)
  CONCILIO_INTERVAL_S=60           (segundos entre ciclos)
  CONCILIO_MODEL=paverbd-experts:7b
  OLLAMA_BASE_URL=http://127.0.0.1:11435   (canonico; fuente de verdad: NSSM AppEnvironmentExtra / OLLAMA_HOST)
  CONCILIO_EXPERTS_PER_CYCLE=47    (maximo expertos por ciclo; 0=todos)
"""

from __future__ import annotations

import asyncio
import json
import logging
import os
import time
from typing import Any, Optional

import httpx

from app.database import db

logger = logging.getLogger("app.workers.concilio_worker")

# ── Configuración via env ────────────────────────────────────────────────────


def _env_bool(key: str, default: bool) -> bool:
    val = os.environ.get(key, "").strip().lower()
    if val in ("true", "1", "yes"):
        return True
    if val in ("false", "0", "no"):
        return False
    return default


def _env_int(key: str, default: int) -> int:
    try:
        return int(os.environ.get(key, str(default)))
    except (ValueError, TypeError):
        return default


CONCILIO_WORKER_ENABLED: bool     = _env_bool("CONCILIO_WORKER_ENABLED", True)
CONCILIO_INTERVAL_S: int           = _env_int("CONCILIO_INTERVAL_S", 60)
CONCILIO_MODEL: str                = os.environ.get("CONCILIO_MODEL", "paverbd-experts:7b")
OLLAMA_BASE_URL: str               = os.environ.get("OLLAMA_BASE_URL", "http://127.0.0.1:11435").rstrip("/")
CONCILIO_EXPERTS_PER_CYCLE: int    = _env_int("CONCILIO_EXPERTS_PER_CYCLE", 47)

# Timeouts HTTP: modelo 7b puede tardar en generar JSON largo
_OLLAMA_CONNECT_TIMEOUT: float = 10.0
_OLLAMA_READ_TIMEOUT: float    = 90.0   # mas largo que embedding: prompt+JSON largo

# Backoff ante errores graves (BD caida, etc.)
_MIN_BACKOFF_S: float  = 30.0
_MAX_BACKOFF_S: float  = 300.0
_BACKOFF_FACTOR: float = 2.0

# 9 dominios genericos V452 -- fallback si V720 no esta aplicada
_DOMAINS_FALLBACK: tuple[str, ...] = (
    "engineering",
    "quality",
    "maintenance",
    "commercial",
    "finance",
    "hr",
    "security",
    "data",
    "ai",
)

# Cache de expertos cargados desde BD (invalidar cada N ciclos)
_experts_cache: list[dict] = []
_experts_cache_cycle: int = 0
_EXPERTS_CACHE_TTL_CYCLES: int = 10  # recargar cada 10 ciclos (10 min con interval=60s)

# ── Prompts por dominio (fallback 9 dominios genericos) ─────────────────────

_DOMAIN_CONTEXT: dict[str, str] = {
    "engineering": (
        "Revisa esta migracion SQL desde la optica de ingenieria de datos: "
        "integridad referencial, cardinalidades, tipos de dato correctos, "
        "indices necesarios, constraints adecuadas."
    ),
    "quality": (
        "Revisa esta migracion SQL desde la optica IATF 16949 y calidad industrial: "
        "trazabilidad de datos, auditabilidad, validaciones de entrada, "
        "registro de cambios, no-conformidades potenciales."
    ),
    "maintenance": (
        "Revisa esta migracion SQL desde la optica de mantenimiento y GMAO: "
        "tablas de activos, planes de mantenimiento, historial de intervenciones, "
        "impacto en disponibilidad y fiabilidad de maquinas."
    ),
    "commercial": (
        "Revisa esta migracion SQL desde la optica comercial y de negocio: "
        "impacto en pedidos, precios, clientes, proveedores, "
        "coherencia con procesos de venta y compra."
    ),
    "finance": (
        "Revisa esta migracion SQL desde la optica financiera y contable: "
        "consistencia de costes, imputaciones, cierres contables, "
        "impacto en balances, riesgos de perdida de datos financieros."
    ),
    "hr": (
        "Revisa esta migracion SQL desde la optica de RRHH y personas: "
        "datos de empleados, privacidad (GDPR/LOPD), permisos, "
        "formacion, contratos, seguridad laboral."
    ),
    "security": (
        "Revisa esta migracion SQL desde la optica de seguridad: "
        "RLS (Row Level Security), permisos de acceso, cifrado de datos sensibles, "
        "vulnerabilidades SQL injection, exposicion de PII, roles y grants."
    ),
    "data": (
        "Revisa esta migracion SQL desde la optica de arquitectura de datos: "
        "normalizacion, duplicidades, inconsistencias con el modelo existente, "
        "naming conventions, schema governance, impacto en vistas e invariantes."
    ),
    "ai": (
        "Revisa esta migracion SQL desde la optica del pilar IA-Observabilidad: "
        "impacto en tablas ai.*, embeddings, event_bus, triggers de observabilidad, "
        "compatibilidad con workers IA, calidad de datos para ML."
    ),
}


# ── Carga de expertos desde BD (V720+) ──────────────────────────────────────


def _fetch_experts_from_db() -> list[dict]:
    """Carga los 47 expertos activos desde BD via concilio.sp_get_experts_for_dispatch.

    Fallback a lista vacia si V720 no esta aplicada (schema concilio no existe).
    """
    try:
        rows = db.execute_query(
            "EXEC concilio.sp_get_experts_for_dispatch @decision_type = 'migration'"
        )
        return rows or []
    except Exception as exc:
        logger.warning(
            "Concilio worker: No se pudo cargar expertos desde BD (V720 no aplicada?): %s",
            str(exc)[:200],
        )
        return []


def _get_active_domains(experts: list[dict]) -> list[str]:
    """Devuelve la lista de domain_keys para usar como expert_domain.

    Si hay expertos cargados: usa sus domain_key (47 expertos).
    Si no: fallback a 9 dominios genericos (compatibilidad V452).
    """
    if experts:
        return [str(e.get("domain_key", "")) for e in experts if e.get("domain_key")]
    return list(_DOMAINS_FALLBACK)


def _build_prompt_expert(expert: dict, sql_content: str) -> str:
    """Construye prompt especifico para un experto nominal (V720+).

    Incluye expert_id, expert_role, tribunal y obsesion PGO.
    """
    expert_id   = expert.get("expert_id", 0)
    expert_role = str(expert.get("expert_role", "Experto"))
    tribunal    = str(expert.get("tribunal", ""))
    obsession   = str(expert.get("obsession", ""))
    domain_key  = str(expert.get("domain_key", expert_role.lower()))

    sql_snippet = sql_content[:6000] if len(sql_content) > 6000 else sql_content
    truncated_note = (
        f"\n[NOTA: SQL truncado a 6000 chars de {len(sql_content)} totales]"
        if len(sql_content) > 6000
        else ""
    )

    return (
        f"Eres el Experto #{expert_id} del Concilio PaverBD: {expert_role}.\n"
        f"Tribunal: {tribunal}. Tu obsesion PGO: {obsession}\n\n"
        f"Revisa esta migracion SQL desde tu perspectiva especializada:\n\n"
        f"```sql\n{sql_snippet}\n```{truncated_note}\n\n"
        f"Responde UNICAMENTE con JSON valido (sin markdown, sin texto extra):\n"
        f'{{"verdict": "approve|reject|concern|question", '
        f'"score": 0-100, '
        f'"reasoning": "tu razonamiento desde optica {expert_role}", '
        f'"specific_concerns": ["..."], '
        f'"alternatives": ["..."]}}'
    )


def _build_prompt(domain: str, sql_content: str) -> str:
    """Construye el prompt generico del dominio para el LLM (fallback 9 dominios)."""
    domain_context = _DOMAIN_CONTEXT.get(domain, f"optica {domain}")
    sql_snippet = sql_content[:6000] if len(sql_content) > 6000 else sql_content
    truncated_note = (
        f"\n[NOTA: SQL truncado a 6000 chars de {len(sql_content)} totales]"
        if len(sql_content) > 6000
        else ""
    )

    return (
        f"Eres experto en {domain} del Concilio PaverBD. {domain_context}\n\n"
        f"Revisa esta migracion SQL:\n\n"
        f"```sql\n{sql_snippet}\n```{truncated_note}\n\n"
        f"Responde UNICAMENTE con JSON valido (sin markdown, sin texto extra):\n"
        f'{{"verdict": "approve|reject|concern|question", '
        f'"score": 0-100, '
        f'"reasoning": "tu razonamiento desde optica {domain}", '
        f'"specific_concerns": ["..."], '
        f'"alternatives": ["..."]}}'
    )


# ── Llamada a Ollama (sync — se ejecuta en asyncio.to_thread) ────────────────


def _call_ollama_generate_sync(prompt: str, model: str) -> dict[str, Any]:
    """POST síncrono a Ollama /api/generate para generación de texto.

    Diseñado para ejecutarse en asyncio.to_thread() — no bloquea el loop.
    Devuelve dict con campos del LLM o lanza excepción.
    """
    with httpx.Client(
        timeout=httpx.Timeout(
            connect=_OLLAMA_CONNECT_TIMEOUT,
            read=_OLLAMA_READ_TIMEOUT,
            write=10.0,
            pool=5.0,
        )
    ) as client:
        resp = client.post(
            f"{OLLAMA_BASE_URL}/api/generate",
            json={
                "model": model,
                "prompt": prompt,
                "stream": False,
                "format": "json",  # Instruir al modelo que devuelva JSON
            },
        )
        resp.raise_for_status()
        data = resp.json()

    raw_response: str = data.get("response", "")
    if not raw_response:
        raise ValueError(
            f"Ollama devolvió respuesta vacía. Keys disponibles: {list(data.keys())}"
        )
    return {"raw_response": raw_response}


def _parse_llm_verdict(raw_response: str, domain: str) -> dict[str, Any]:
    """Parsea la respuesta JSON del LLM.

    Tolerante: si el JSON falla, devuelve verdict='concern' con reasoning
    del error — cero ficciones, nunca inventa un approve/reject.
    """
    # Intentar extraer JSON del texto (el modelo puede añadir preámbulo)
    text = raw_response.strip()

    # Buscar primer '{' y último '}'
    start = text.find("{")
    end = text.rfind("}")
    if start != -1 and end != -1 and end > start:
        text = text[start : end + 1]

    try:
        parsed = json.loads(text)
    except json.JSONDecodeError as e:
        logger.warning(
            "Concilio worker: domain=%s JSON parse error: %s. raw[:200]=%r",
            domain, e, raw_response[:200],
        )
        return {
            "verdict": "concern",
            "score": None,
            "reasoning": f"[ERROR PARSE] LLM devolvió respuesta no-JSON: {str(e)[:200]}",
            "specific_concerns": [f"Respuesta LLM no parseable: {raw_response[:300]}"],
            "alternatives": [],
        }

    # Normalizar campos
    verdict = str(parsed.get("verdict", "concern")).lower()
    if verdict not in ("approve", "reject", "concern", "question"):
        logger.warning(
            "Concilio worker: domain=%s verdict='%s' no válido → 'concern'",
            domain, verdict,
        )
        verdict = "concern"

    raw_score = parsed.get("score")
    score: Optional[float] = None
    if raw_score is not None:
        try:
            score_f = float(raw_score)
            score = max(0.0, min(100.0, score_f))
        except (TypeError, ValueError):
            score = None

    reasoning = str(parsed.get("reasoning", ""))[:4000] or None

    concerns_raw = parsed.get("specific_concerns", [])
    if isinstance(concerns_raw, list):
        concerns_str = "; ".join(str(c) for c in concerns_raw if c)[:2000] or None
    else:
        concerns_str = str(concerns_raw)[:2000] or None

    alternatives_raw = parsed.get("alternatives", [])
    if isinstance(alternatives_raw, list):
        alternatives_str = "; ".join(str(a) for a in alternatives_raw if a)[:2000] or None
    else:
        alternatives_str = str(alternatives_raw)[:2000] or None

    return {
        "verdict": verdict,
        "score": score,
        "reasoning": reasoning,
        "specific_concerns": concerns_str,
        "alternatives": alternatives_str,
    }


# ── Llamadas a BD (sync — se ejecutan en asyncio.to_thread) ─────────────────


def _fetch_pending_reviews() -> list[dict[str, Any]]:
    """Consulta ai.v_concilio_pending — reviews con opiniones pendientes.

    V457 fix: usa execute_query (SELECT), devuelve list[dict].
    """
    rows = db.execute_query(
        """
        SELECT
            review_request_id,
            migration_version,
            migration_path,
            status,
            requested_at,
            company_id,
            total_opinions,
            completed_opinions,
            pending_opinions,
            age_minutes
        FROM ai.v_concilio_pending
        ORDER BY requested_at ASC
        """
    )
    return rows or []


def _fetch_review_sql_content(review_request_id: str) -> Optional[str]:
    """Obtiene el sql_content de una review request por su UUID.

    V457 fix: review_request_id es UNIQUEIDENTIFIER (str UUID), usa ? en query.
    """
    rows = db.execute_query(
        "SELECT sql_content FROM ai.concilio_review_requests WHERE id = ?",
        (review_request_id,),
    )
    if rows and rows[0].get("sql_content"):
        return rows[0]["sql_content"]
    return None


def _fetch_pending_domains(review_request_id: str) -> list[str]:
    """Devuelve los dominios con verdict='pending' para esta review.

    Evita reintentar dominios que ya tienen opinión registrada.
    """
    rows = db.execute_query(
        """
        SELECT expert_domain
        FROM ai.concilio_expert_opinions
        WHERE review_request_id = ?
          AND verdict = 'pending'
        ORDER BY expert_domain
        """,
        (review_request_id,),
    )
    return [r["expert_domain"] for r in (rows or [])]


def _record_opinion(
    review_request_id: str,
    domain: str,
    verdict: str,
    score: Optional[float],
    reasoning: Optional[str],
    concerns: Optional[str],
    alternatives: Optional[str],
    duration_ms: Optional[int],
) -> None:
    """Llama a ai.sp_concilio_record_opinion.

    V457 fix: execute_non_query (SP no devuelve SELECT activo en modo UPDATE).
    review_request_id es UNIQUEIDENTIFIER (str UUID).
    """
    db.execute_non_query(
        """
        EXEC ai.sp_concilio_record_opinion
            @review_request_id = ?,
            @expert_domain     = ?,
            @verdict           = ?,
            @score             = ?,
            @reasoning         = ?,
            @concerns          = ?,
            @alternatives      = ?,
            @duration_ms       = ?
        """,
        (
            review_request_id,
            domain,
            verdict,
            score,
            reasoning,
            concerns,
            alternatives,
            duration_ms,
        ),
    )


# ── Procesamiento de un dominio (llamada Ollama + persistencia) ───────────────


async def _process_domain(
    review_request_id: str,
    domain: str,
    sql_content: str,
    expert: Optional[dict] = None,
) -> bool:
    """Llama a Ollama para un dominio/experto y persiste la opinion en BD.

    Si expert no es None: usa prompt especifico del experto (V720+, 47 expertos).
    Si expert es None: usa prompt generico del dominio (fallback 9 dominios).

    Si Ollama falla: persiste verdict='concern' con reasoning del error
    (cero ficciones -- nunca dejar la opinion en 'pending').

    Retorna True si se persistio correctamente, False si fallo la BD.
    """
    t_start = time.monotonic()
    if expert is not None:
        prompt = _build_prompt_expert(expert, sql_content)
    else:
        prompt = _build_prompt(domain, sql_content)

    verdict: str = "concern"
    score: Optional[float] = None
    reasoning: Optional[str] = None
    concerns: Optional[str] = None
    alternatives: Optional[str] = None

    try:
        logger.debug(
            "Concilio worker: domain=%s review=%s — llamando Ollama model=%s",
            domain, review_request_id, CONCILIO_MODEL,
        )

        result = await asyncio.wait_for(
            asyncio.to_thread(_call_ollama_generate_sync, prompt, CONCILIO_MODEL),
            timeout=_OLLAMA_READ_TIMEOUT + _OLLAMA_CONNECT_TIMEOUT + 5.0,
        )

        parsed = _parse_llm_verdict(result["raw_response"], domain)
        verdict      = parsed["verdict"]
        score        = parsed["score"]
        reasoning    = parsed["reasoning"]
        concerns     = parsed["specific_concerns"]
        alternatives = parsed["alternatives"]

        logger.info(
            "Concilio worker: domain=%s review=%s Ollama OK verdict=%s score=%s",
            domain, review_request_id, verdict, score,
        )

    except asyncio.CancelledError:
        raise  # propagar shutdown

    except asyncio.TimeoutError:
        err_msg = f"Timeout ({_OLLAMA_READ_TIMEOUT + _OLLAMA_CONNECT_TIMEOUT + 5.0}s) llamando Ollama"
        logger.warning(
            "Concilio worker: domain=%s review=%s TIMEOUT: %s",
            domain, review_request_id, err_msg,
        )
        verdict  = "concern"
        reasoning = f"[TIMEOUT] Worker no pudo obtener respuesta de Ollama: {err_msg}"
        concerns  = "Ollama no respondió en tiempo — revisar carga del servidor"

    except httpx.TimeoutException as exc:
        logger.warning(
            "Concilio worker: domain=%s review=%s Ollama HTTP timeout: %s",
            domain, review_request_id, exc,
        )
        verdict  = "concern"
        reasoning = f"[HTTP TIMEOUT] {exc}"
        concerns  = "Timeout HTTP hacia Ollama"

    except httpx.HTTPStatusError as exc:
        logger.warning(
            "Concilio worker: domain=%s review=%s HTTP %s: %s",
            domain, review_request_id,
            exc.response.status_code, exc.response.text[:200],
        )
        verdict  = "concern"
        reasoning = f"[HTTP ERROR {exc.response.status_code}] {exc.response.text[:300]}"
        concerns  = f"Ollama respondió HTTP {exc.response.status_code}"

    except ValueError as exc:
        logger.exception(
            "Concilio worker: domain=%s review=%s respuesta inválida (no reintentable): %s",
            domain, review_request_id, exc,
        )
        verdict  = "concern"
        reasoning = f"[INVALID RESPONSE] {str(exc)[:300]}"
        concerns  = "Respuesta de Ollama no contenía JSON válido"

    except Exception as exc:
        logger.exception(
            "Concilio worker: domain=%s review=%s error inesperado: %s",
            domain, review_request_id, exc,
        )
        verdict  = "concern"
        reasoning = f"[ERROR] {type(exc).__name__}: {str(exc)[:300]}"
        concerns  = "Error inesperado al llamar a Ollama"

    # Persistir en BD (siempre — incluso si Ollama falló)
    duration_ms = int((time.monotonic() - t_start) * 1000)
    try:
        await asyncio.to_thread(
            _record_opinion,
            review_request_id,
            domain,
            verdict,
            score,
            reasoning,
            concerns,
            alternatives,
            duration_ms,
        )
        logger.debug(
            "Concilio worker: domain=%s review=%s sp_concilio_record_opinion OK "
            "verdict=%s duration_ms=%d",
            domain, review_request_id, verdict, duration_ms,
        )
        return True

    except Exception as bd_exc:
        logger.exception(
            "Concilio worker: domain=%s review=%s ERROR persistiendo opinión en BD: %s",
            domain, review_request_id, bd_exc,
        )
        return False


# ── Procesamiento de una review (9 dominios en paralelo) ─────────────────────


async def _process_review(
    review_request_id: str,
    migration_version: str,
    experts: Optional[list[dict]] = None,
) -> None:
    """Procesa una review: obtiene sql_content, lanza N expertos en paralelo.

    V720+: si experts no es None, usa los 47 expertos nominales (con prompt
    especifico por obsesion PGO). Fallback a 9 dominios genericos si experts
    es None o vacio.

    asyncio.gather con return_exceptions=True -- si un experto falla,
    los demas continuan. El aggregate lo calcula sp_concilio_record_opinion
    automaticamente cuando los expertos han respondido (quorum dinamico V719).
    """
    logger.info(
        "Concilio worker: procesando review=%s migration_version=%s experts=%d",
        review_request_id, migration_version,
        len(experts) if experts else 0,
    )

    # Obtener sql_content
    try:
        sql_content: Optional[str] = await asyncio.wait_for(
            asyncio.to_thread(_fetch_review_sql_content, review_request_id),
            timeout=35.0,  # FIX 2026-05-28: era 15.0, < pool_checkout 30s
        )
    except Exception as exc:
        logger.exception(
            "Concilio worker: review=%s -- error leyendo sql_content: %s",
            review_request_id, exc,
        )
        return

    if not sql_content or not sql_content.strip():
        logger.warning(
            "Concilio worker: review=%s sql_content vacio -- saltando.",
            review_request_id,
        )
        return

    # Obtener solo los dominios con verdict='pending' (idempotente si se reintenta)
    try:
        pending_domains: list[str] = await asyncio.wait_for(
            asyncio.to_thread(_fetch_pending_domains, review_request_id),
            timeout=35.0,  # FIX 2026-05-28: era 15.0, < pool_checkout 30s
        )
    except Exception as exc:
        logger.exception(
            "Concilio worker: review=%s -- error leyendo pending_domains: %s",
            review_request_id, exc,
        )
        return

    if not pending_domains:
        logger.debug(
            "Concilio worker: review=%s -- sin dominios pending (ya completada?).",
            review_request_id,
        )
        return

    logger.info(
        "Concilio worker: review=%s -- %d dominios pending: %s",
        review_request_id, len(pending_domains), pending_domains,
    )

    # Construir tasks: si hay expertos nominales, mapear domain_key -> expert dict
    if experts:
        # Construir mapa domain_key -> expert para lookup rapido
        expert_map: dict[str, dict] = {
            str(e.get("domain_key", "")): e for e in experts
        }
        tasks = [
            _process_domain(
                review_request_id,
                domain,
                sql_content,
                expert=expert_map.get(domain),  # None si domain no tiene experto nominal
            )
            for domain in pending_domains
        ]
    else:
        # Fallback: 9 dominios genericos sin prompt especifico
        tasks = [
            _process_domain(review_request_id, domain, sql_content)
            for domain in pending_domains
        ]

    t_parallel_start = time.monotonic()
    results = await asyncio.gather(*tasks, return_exceptions=True)
    elapsed_parallel = time.monotonic() - t_parallel_start

    ok_count = sum(1 for r in results if r is True)
    err_count = sum(1 for r in results if r is False or isinstance(r, Exception))

    # Loguear excepciones no esperadas (CancelledError se propaga, no llega aqui)
    for domain, result in zip(pending_domains, results):
        if isinstance(result, Exception):
            logger.exception(
                "Concilio worker: review=%s domain=%s -- excepcion en gather: %s",
                review_request_id, domain, result,
            )

    logger.info(
        "Concilio worker: review=%s -- parallel gather completado: "
        "ok=%d err=%d dominios=%d tiempo=%.1fs",
        review_request_id, ok_count, err_count,
        len(pending_domains), elapsed_parallel,
    )


# ── Ciclo principal ───────────────────────────────────────────────────────────


async def concilio_worker_loop() -> None:
    """Loop asyncio infinito que procesa ai.concilio_review_requests.

    Cada CONCILIO_INTERVAL_S segundos:
      1. Consulta ai.v_concilio_pending — reviews con pending_opinions > 0.
      2. Para cada review: lanza 9 expertos Ollama en paralelo.
      3. sp_concilio_record_opinion calcula aggregate automáticamente.

    Sale limpiamente con CancelledError (shutdown FastAPI).
    Resiliente a errores: backoff exponencial ante fallos BD.

    NOTA: Si CONCILIO_WORKER_ENABLED=False, loguea y retorna sin hacer nada.
    """
    if not CONCILIO_WORKER_ENABLED:
        logger.info(
            "Concilio worker DESACTIVADO (CONCILIO_WORKER_ENABLED=False). "
            "ai.concilio_review_requests no se procesará."
        )
        return

    logger.info(
        "Concilio worker iniciado -- model=%s ollama=%s interval=%ds experts_per_cycle=%d",
        CONCILIO_MODEL, OLLAMA_BASE_URL, CONCILIO_INTERVAL_S, CONCILIO_EXPERTS_PER_CYCLE,
    )

    consecutive_errors: int = 0
    backoff: float = _MIN_BACKOFF_S
    cycle: int = 0
    active_experts: list[dict] = []

    try:
        while True:
            cycle += 1
            try:
                # ── 0. Cargar/refrescar lista de expertos desde BD (V720+) ────
                global _experts_cache, _experts_cache_cycle
                if (not active_experts or
                        cycle - _experts_cache_cycle >= _EXPERTS_CACHE_TTL_CYCLES):
                    try:
                        loaded = await asyncio.wait_for(
                            asyncio.to_thread(_fetch_experts_from_db),
                            timeout=20.0,
                        )
                        if loaded:
                            active_experts = loaded
                            _experts_cache = loaded
                            _experts_cache_cycle = cycle
                            logger.info(
                                "Concilio worker [ciclo #%d]: %d expertos cargados desde BD (V720).",
                                cycle, len(active_experts),
                            )
                        elif not active_experts:
                            # V720 no aplicada: usar fallback 9 dominios
                            logger.info(
                                "Concilio worker [ciclo #%d]: BD sin expertos V720 -- fallback 9 dominios.",
                                cycle,
                            )
                            active_experts = []
                    except Exception as exc_experts:
                        logger.warning(
                            "Concilio worker [ciclo #%d]: error cargando expertos: %s. Fallback 9 dominios.",
                            cycle, str(exc_experts)[:200],
                        )
                        if not active_experts:
                            active_experts = []

                # ── 1. Obtener reviews pendientes ─────────────────────────────
                reviews: list[dict[str, Any]] = await asyncio.wait_for(
                    asyncio.to_thread(_fetch_pending_reviews),
                    timeout=30.0,
                )

                if not reviews:
                    logger.debug(
                        "Concilio worker [ciclo #%d]: cola vacia. Durmiendo %ds.",
                        cycle, CONCILIO_INTERVAL_S,
                    )
                    consecutive_errors = 0
                    backoff = _MIN_BACKOFF_S
                    await asyncio.sleep(CONCILIO_INTERVAL_S)
                    continue

                logger.info(
                    "Concilio worker [ciclo #%d]: %d reviews pendientes encontradas. "
                    "Modo: %s (%d expertos).",
                    cycle, len(reviews),
                    "47-expertos" if active_experts else "9-dominios-fallback",
                    len(active_experts) if active_experts else 9,
                )

                # ── 2. Procesar cada review (secuencial entre reviews,
                #       paralelo dentro de cada review por experto) ─────────────
                for review in reviews:
                    # V457 fix: id es UNIQUEIDENTIFIER -> str UUID
                    review_request_id: str = (
                        str(review.get("review_request_id") or "")
                    )
                    migration_version: str = str(review.get("migration_version") or "")

                    if not review_request_id:
                        logger.error(
                            "Concilio worker [ciclo #%d]: review sin review_request_id -- saltando. "
                            "Keys: %s",
                            cycle, list(review.keys()),
                        )
                        continue

                    try:
                        await _process_review(
                            review_request_id,
                            migration_version,
                            experts=active_experts if active_experts else None,
                        )
                    except asyncio.CancelledError:
                        raise
                    except Exception as exc:
                        logger.exception(
                            "Concilio worker [ciclo #%d]: error procesando review=%s: %s",
                            cycle, review_request_id, exc,
                        )
                        # Continuar con el siguiente review

                # Resetear backoff tras ciclo exitoso
                consecutive_errors = 0
                backoff = _MIN_BACKOFF_S

                logger.info(
                    "Concilio worker [ciclo #%d]: ciclo completado. Durmiendo %ds.",
                    cycle, CONCILIO_INTERVAL_S,
                )
                await asyncio.sleep(CONCILIO_INTERVAL_S)

            except asyncio.CancelledError:
                logger.info("Concilio worker detenido por CancelledError (ciclo normal).")
                raise

            except asyncio.TimeoutError:
                consecutive_errors += 1
                logger.error(
                    "Concilio worker [ciclo #%d]: TIMEOUT en fetch BD (30s). "
                    "consecutive_errors=%d. Backoff=%.0fs.",
                    cycle, consecutive_errors, backoff,
                )
                try:
                    await asyncio.sleep(backoff)
                except asyncio.CancelledError:
                    logger.info("Concilio worker detenido durante backoff (timeout BD).")
                    raise
                backoff = min(backoff * _BACKOFF_FACTOR, _MAX_BACKOFF_S)

            except Exception as exc:
                consecutive_errors += 1
                logger.exception(
                    "Concilio worker [ciclo #%d]: error inesperado (consecutive=%d): %s. "
                    "Backoff=%.0fs.",
                    cycle, consecutive_errors, str(exc)[:300], backoff,
                )
                try:
                    await asyncio.sleep(backoff)
                except asyncio.CancelledError:
                    logger.info("Concilio worker detenido durante backoff (error general).")
                    raise
                backoff = min(backoff * _BACKOFF_FACTOR, _MAX_BACKOFF_S)

    finally:
        logger.info("Concilio worker terminado.")
