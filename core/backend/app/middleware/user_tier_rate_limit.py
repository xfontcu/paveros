"""
User-Tier Rate Limiting Middleware — GAP 6 Advanced Rate-Limiting
=================================================================
Extiende el sistema de rate-limiting A5 (solo /auth/login) a TODOS los
endpoints POST con diferenciación por tier de usuario:

  - Tier ADMIN  (security_level >= 5): SIN límite (bypass completo)
  - Tier USER   (security_level  < 5): 100 req/min por (user_id + IP)
  - Tier ANON   (sin JWT válido):       30 req/min por IP

Integración con Redis:
  - Si REDIS_URL configurado: contador distribuido compartido entre 4 workers.
  - Fallback transparente a in-memory (sliding window) si Redis no disponible.

Auditoría:
  - INSERT en dome_sec.audit_rate_limit en cada evento de bloqueo (blocked=1)
    y cada N-th request permitido (para sampling de visibilidad, cada 50).
  - Escritura asíncrona (no bloquea la respuesta).

Response 429:
  {
    "status": "rate_limited",
    "detail": "...",
    "retry_after_seconds": N,
    "user_tier": "user|anon",
    "limit": 100,
    "window_seconds": 60
  }

Headers en todas las respuestas POST:
  X-RateLimit-Limit      — límite máximo
  X-RateLimit-Remaining  — restantes en la ventana
  X-RateLimit-Reset      — timestamp Unix del reset
  X-RateLimit-Tier       — admin|user|anon
  Retry-After            — solo en 429
"""
from __future__ import annotations

import asyncio
import json
import logging
import time
import uuid
from collections import defaultdict
from typing import Optional, Tuple

import jwt
from fastapi import Request
from fastapi.responses import JSONResponse
from starlette.middleware.base import BaseHTTPMiddleware

from app.config import settings

logger = logging.getLogger("app.middleware.user_tier_rate_limit")

# ─── Constantes por tier ────────────────────────────────────────────────────────
TIER_ADMIN = "admin"
TIER_USER  = "user"
TIER_ANON  = "anon"

# Límites por tier: (max_requests, window_seconds)
TIER_LIMITS: dict[str, tuple[int, int]] = {
    TIER_ADMIN: (0,  60),   # 0 = sin límite
    TIER_USER:  (100, 60),
    TIER_ANON:  (30,  60),
}

# Security level mínimo para tier admin (SOVEREIGN = 5)
ADMIN_MIN_SECURITY_LEVEL = 5

# Prefijo Redis para contadores user-tier (separado del prefijo A5 "rl:")
_RL_TIER_PREFIX = "rl_tier:"

# Sampling de auditoría para requests permitidos (1 de cada N)
_AUDIT_SAMPLE_ALLOWED = 50

# Paths excluidos: GET, health, auth, metrics, static
_EXCLUDED_PATHS = {
    "/api/v1/auth/login",
    "/api/v1/auth/dev-login",
    "/api/v1/auth/refresh",
    "/health",
    "/health/gate",
    "/health/ready",
    "/metrics",
    "/openapi.json",
    "/docs",
    "/redoc",
}

_EXCLUDED_PREFIXES = (
    "/api/v1/auth/",   # auth ya tiene AuthRateLimitMiddleware
    "/static/",
    "/assets/",
)

# ─── Contadores in-memory fallback ────────────────────────────────────────────
# key: str (ver _build_key) -> list[float] timestamps
_in_memory_counters: dict[str, list[float]] = defaultdict(list)
# Contador de requests para sampling de auditoría
_allowed_counter: dict[str, int] = defaultdict(int)


def _build_key(tier: str, identifier: str) -> str:
    """Construye clave única para el contador.
    - Admin: nunca se crea contador (bypass)
    - User: 'user:{user_id}:{ip}'
    - Anon: 'anon:{ip}'
    """
    return f"{tier}:{identifier}"


def _extract_user_info(request: Request) -> tuple[str, Optional[str], Optional[uuid.UUID], int]:
    """Extrae tier, identifier, user_id y security_level del JWT (si existe).

    Retorna (tier, identifier, user_id, security_level).
    Nunca lanza excepciones: en caso de fallo retorna tier anon.
    """
    ip = _get_client_ip(request)

    token: Optional[str] = None
    # 1. Cookie httpOnly (prioridad)
    token = request.cookies.get("access_token")
    # 2. Header Authorization: Bearer ...
    if not token:
        auth = request.headers.get("Authorization", "")
        if auth.startswith("Bearer "):
            token = auth[7:]

    if not token:
        return (TIER_ANON, ip, None, 0)

    try:
        payload = jwt.decode(
            token,
            settings.JWT_SECRET,
            algorithms=[settings.JWT_ALGORITHM],
            options={"verify_exp": True},
        )
        security_level = int(payload.get("security_level", 1))
        user_id_str = payload.get("staff_id") or payload.get("sub")
        user_id = None
        if user_id_str:
            try:
                user_id = uuid.UUID(str(user_id_str))
            except (ValueError, AttributeError):
                pass

        if security_level >= ADMIN_MIN_SECURITY_LEVEL:
            # Admin: sin límite. identifier no se usa.
            return (TIER_ADMIN, ip, user_id, security_level)

        # User tier: clave = user_id (o ip si no hay user_id)
        identifier = str(user_id) if user_id else ip
        return (TIER_USER, f"{identifier}:{ip}", user_id, security_level)

    except Exception:
        # JWT inválido o expirado => tratar como anon
        return (TIER_ANON, ip, None, 0)


def _get_client_ip(request: Request) -> str:
    """IP real del cliente (considera X-Forwarded-For de Nginx)."""
    forwarded = request.headers.get("X-Forwarded-For")
    if forwarded:
        return forwarded.split(",")[0].strip()
    if request.client:
        return request.client.host
    return "unknown"


# ─── Redis helpers ─────────────────────────────────────────────────────────────
_redis_client = None


def _get_redis():
    """Retorna cliente Redis singleton. None si no disponible."""
    global _redis_client
    if _redis_client is not None:
        return _redis_client if _redis_client is not False else None
    if not settings.REDIS_URL:
        _redis_client = False
        return None
    try:
        import redis as _redis_lib
        client = _redis_lib.from_url(
            settings.REDIS_URL,
            decode_responses=True,
            socket_connect_timeout=2,
            socket_timeout=2,
            health_check_interval=30,
        )
        client.ping()
        _redis_client = client
        logger.info("user_tier_rate_limit: Redis conectado (%s)", settings.REDIS_URL)
        return _redis_client
    except Exception as exc:
        logger.warning("user_tier_rate_limit: Redis no disponible (%s), fallback in-memory", exc)
        _redis_client = False
        return None


def _redis_check_and_increment(
    key: str, max_requests: int, window_seconds: int
) -> tuple[bool, int, int, str]:
    """Sliding-window counter en Redis.

    Retorna (blocked, current_count, retry_after_seconds, backend).
    Si Redis no disponible, delega a in-memory y retorna backend='in-memory'.
    """
    r = _get_redis()
    now_ms = int(time.time() * 1000)
    window_ms = window_seconds * 1000
    cutoff = now_ms - window_ms
    redis_key = f"{_RL_TIER_PREFIX}{key}"

    if r:
        try:
            pipe = r.pipeline()
            pipe.zremrangebyscore(redis_key, 0, cutoff)
            pipe.zcard(redis_key)
            pipe.zadd(redis_key, {f"{now_ms}-{key[:20]}": now_ms})
            pipe.expire(redis_key, window_seconds + 1)
            _, count, _, _ = pipe.execute()

            if count >= max_requests:
                oldest = r.zrange(redis_key, 0, 0, withscores=True)
                retry_after = window_seconds
                if oldest:
                    oldest_ms = int(oldest[0][1])
                    retry_after = max(1, (oldest_ms + window_ms - now_ms) // 1000 + 1)
                return (True, count, retry_after, "redis")
            return (False, count, 0, "redis")
        except Exception as exc:
            logger.warning("user_tier_rate_limit Redis error: %s, fallback in-memory", exc)

    # In-memory fallback
    now = time.monotonic()
    window_counters = _in_memory_counters
    window_counters[key] = [t for t in window_counters[key] if now - t < window_seconds]
    count = len(window_counters[key])

    if count >= max_requests:
        oldest = window_counters[key][0] if window_counters[key] else now
        retry_after = max(1, int(window_seconds - (now - oldest)) + 1)
        return (True, count, retry_after, "in-memory")

    window_counters[key].append(now)
    return (False, count + 1, 0, "in-memory")


# ─── Auditoría asíncrona ────────────────────────────────────────────────────────
def _audit_async(
    *,
    client_ip: str,
    user_id: Optional[uuid.UUID],
    username: Optional[str],
    user_tier: str,
    endpoint: str,
    http_method: str,
    rule_label: str,
    limit_max: int,
    window_seconds: int,
    current_count: int,
    blocked: bool,
    retry_after_seconds: Optional[int],
    backend: str,
) -> None:
    """Lanza escritura de auditoría en background (fire-and-forget).
    Nunca bloquea la respuesta HTTP.
    """
    async def _write() -> None:
        try:
            from app.database import Database
            db = Database()
            db.execute_non_query(
                """
                INSERT INTO dome_sec.audit_rate_limit
                    (client_ip, user_id, username, user_tier, endpoint, http_method,
                     rule_label, limit_max, window_seconds, current_count,
                     blocked, retry_after_seconds, backend)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    client_ip,
                    str(user_id) if user_id else None,
                    username,
                    user_tier,
                    endpoint[:500],
                    http_method,
                    rule_label,
                    limit_max,
                    window_seconds,
                    current_count,
                    1 if blocked else 0,
                    retry_after_seconds,
                    backend,
                ),
            )
        except Exception as exc:
            logger.debug("audit_rate_limit write error (non-critical): %s", exc)

    try:
        loop = asyncio.get_event_loop()
        if loop.is_running():
            asyncio.ensure_future(_write())
    except Exception:
        pass


# ─── Middleware principal ───────────────────────────────────────────────────────
class UserTierRateLimitMiddleware(BaseHTTPMiddleware):
    """
    Middleware de rate-limiting por tier de usuario para todos los endpoints POST.

    Tier logic:
      - ADMIN (security_level >= 5): sin límite, pasa sin contar.
      - USER  (security_level  < 5): 100 req/min por (user_id:ip).
      - ANON  (sin JWT válido):       30 req/min por IP.

    Backends:
      1. Redis (compartido entre workers) — si REDIS_URL configurado.
      2. In-memory sliding window — fallback.

    Auditoría: dome_sec.audit_rate_limit (INSERT asíncrono).
    """

    async def dispatch(self, request: Request, call_next):
        # Solo POST (y solo rutas que no están excluidas)
        if request.method != "POST":
            return await call_next(request)

        path = request.url.path

        # Excluir paths auth (ya cubiertos por AuthRateLimitMiddleware) y otros
        if path in _EXCLUDED_PATHS:
            return await call_next(request)
        for prefix in _EXCLUDED_PREFIXES:
            if path.startswith(prefix):
                return await call_next(request)

        # Extraer tier e identidad
        tier, identifier, user_id, security_level = _extract_user_info(request)
        ip = _get_client_ip(request)

        # ADMIN: bypass total
        if tier == TIER_ADMIN:
            response = await call_next(request)
            response.headers["X-RateLimit-Tier"] = TIER_ADMIN
            response.headers["X-RateLimit-Limit"] = "unlimited"
            response.headers["X-RateLimit-Remaining"] = "unlimited"
            return response

        # USER / ANON: aplicar límite
        max_req, window_sec = TIER_LIMITS[tier]
        rule_label = f"post_global_{tier}"
        key = _build_key(tier, identifier)

        blocked, count, retry_after, backend = _redis_check_and_increment(
            key, max_req, window_sec
        )

        remaining = max(0, max_req - count)
        reset_ts = int(time.time() + window_sec)

        # Auditoría: siempre en bloqueo, sampling en permitidos
        _allowed_counter[key] += 1
        should_audit_allowed = (_allowed_counter[key] % _AUDIT_SAMPLE_ALLOWED) == 0

        username = None
        if user_id:
            try:
                auth_header = request.headers.get("Authorization", "")
                if auth_header.startswith("Bearer "):
                    payload = jwt.decode(
                        auth_header[7:],
                        settings.JWT_SECRET,
                        algorithms=[settings.JWT_ALGORITHM],
                        options={"verify_exp": False},
                    )
                    username = payload.get("email") or payload.get("sub")
            except Exception:
                pass

        if blocked:
            logger.warning(
                "USER_TIER_RATE_LIMIT [%s] bloqueado: %s %s ip=%s count=%d limit=%d retry=%ds backend=%s",
                tier, request.method, path, ip, count, max_req, retry_after, backend,
            )
            _audit_async(
                client_ip=ip,
                user_id=user_id,
                username=username,
                user_tier=tier,
                endpoint=path,
                http_method=request.method,
                rule_label=rule_label,
                limit_max=max_req,
                window_seconds=window_sec,
                current_count=count,
                blocked=True,
                retry_after_seconds=retry_after,
                backend=backend,
            )
            return JSONResponse(
                status_code=429,
                content={
                    "status": "rate_limited",
                    "detail": (
                        f"Demasiadas peticiones. Límite: {max_req} POST/{window_sec}s "
                        f"para tier '{tier}'. Espera {retry_after}s."
                    ),
                    "retry_after_seconds": retry_after,
                    "user_tier": tier,
                    "limit": max_req,
                    "window_seconds": window_sec,
                },
                headers={
                    "Retry-After": str(retry_after),
                    "X-RateLimit-Limit": str(max_req),
                    "X-RateLimit-Remaining": "0",
                    "X-RateLimit-Reset": str(reset_ts),
                    "X-RateLimit-Tier": tier,
                    "X-RateLimit-Backend": backend,
                },
            )

        # Permitido
        if should_audit_allowed:
            _audit_async(
                client_ip=ip,
                user_id=user_id,
                username=username,
                user_tier=tier,
                endpoint=path,
                http_method=request.method,
                rule_label=rule_label,
                limit_max=max_req,
                window_seconds=window_sec,
                current_count=count,
                blocked=False,
                retry_after_seconds=None,
                backend=backend,
            )

        response = await call_next(request)
        response.headers["X-RateLimit-Limit"] = str(max_req)
        response.headers["X-RateLimit-Remaining"] = str(remaining)
        response.headers["X-RateLimit-Reset"] = str(reset_ts)
        response.headers["X-RateLimit-Tier"] = tier
        response.headers["X-RateLimit-Backend"] = backend
        return response
