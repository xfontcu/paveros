"""Rate limiting middleware — PaverBD v27
Uses slowapi with in-memory storage for brute-force protection.

Global default: 200 requests/minute per IP.
Per-endpoint overrides: use @limiter.limit("N/period") decorator on individual
endpoints for stricter limits (e.g. emergency code validation, login).

Path-based rules (applied via PathRateLimitMiddleware) enforce stricter limits
on sensitive endpoint groups without requiring decorator changes in each file."""
import logging
import re
import time
from collections import defaultdict
from starlette.middleware.base import BaseHTTPMiddleware
from slowapi import Limiter
from slowapi.util import get_remote_address
from slowapi.errors import RateLimitExceeded
from fastapi import Request
from fastapi.responses import JSONResponse

logger = logging.getLogger(__name__)

# Global default: 200/minute. Individual endpoints can override with @limiter.limit()
limiter = Limiter(key_func=get_remote_address, default_limits=["200/minute"])

# ── Path-based rate limit rules ──────────────────────────────────────────────
# Each rule: (path_regex, method_filter, max_requests, window_seconds, label)
# method_filter: None = all methods, "POST" = only POST, etc.
# Rules are evaluated in order; first match wins.
_PATH_RATE_RULES: list[tuple[re.Pattern, str | None, int, int, str]] = [
    # AI generation endpoints — 10/minute
    (re.compile(r"^/api/v1/ai/(chat|generate|copilot/ask|db-admin/chat|db-admin/execute|vision/inspect|sql-sandbox)"), "POST", 10, 60, "ai_generation"),
    # Security AI (Director-only) — 10/minute (Sonnet-AA2 2026-06-03)
    (re.compile(r"^/api/v1/security-ai/chat"), "POST", 10, 60, "security_ai_chat"),
    # Ingenieria chat (dept Ingenieria) — 60/minute (Sonnet-AA2 2026-06-03)
    (re.compile(r"^/api/v1/ingenieria-chat/chat"), "POST", 60, 60, "ingenieria_chat"),
    # SQL sandbox — 5/minute (stricter)
    (re.compile(r"^/api/v1/ai/sql-sandbox"), None, 5, 60, "sql_sandbox"),
    # Auth login/register/dev-login — 5/minute (already has @limiter but this catches any gaps)
    (re.compile(r"^/api/v1/auth/(login|dev-login|biometric-checkin|register)$"), "POST", 5, 60, "auth_login"),
    # File upload endpoints — 20/minute
    (re.compile(r"^/api/v1/(documents/upload|images/|docvault/.*/upload|geometry/.*/upload)"), "POST", 20, 60, "file_upload"),
    # Generic POST resource creation — 30/minute
    (re.compile(r"^/api/v1/(work-orders|manufacturing-orders|dies|components|products|incidents|spare-parts|suppliers|meetings|design-projects|it/tickets|procurement|approvals)(/[^/]*)?$"), "POST", 30, 60, "resource_creation"),
]

# In-memory sliding window counters: {(ip, rule_label): [(timestamp, ...),]}
_rate_counters: dict[tuple[str, str], list[float]] = defaultdict(list)


def _check_path_rate_limit(ip: str, path: str, method: str) -> tuple[bool, str, int]:
    """Check if request exceeds path-based rate limit.
    Returns (is_blocked, rule_label, retry_after_seconds).

    Prefiere Redis (compartido entre workers) si REDIS_URL está configurado;
    fallback in-memory si Redis no disponible.
    """
    from app.middleware.rate_limit_redis import check_rate_limit as _redis_check
    now = time.monotonic()
    for pattern, method_filter, max_req, window, label in _PATH_RATE_RULES:
        if method_filter and method.upper() != method_filter:
            continue
        if not pattern.search(path):
            continue

        # Intentar Redis primero
        blocked, retry = _redis_check(ip, label, max_req, window)
        if blocked:
            return (True, label, retry)
        if retry == 0 and blocked is False:
            # Si retry == 0 y not blocked, Redis pudo no estar disponible;
            # comprobar in-memory como fallback.
            pass

        # In-memory sliding window (siempre como fallback consistente)
        key = (ip, label)
        _rate_counters[key] = [t for t in _rate_counters[key] if now - t < window]
        if len(_rate_counters[key]) >= max_req:
            oldest = _rate_counters[key][0]
            retry_after = int(window - (now - oldest)) + 1
            return (True, label, max(retry_after, 1))
        _rate_counters[key].append(now)
        return (False, label, 0)
    return (False, "", 0)


class PathRateLimitMiddleware(BaseHTTPMiddleware):
    """Middleware that enforces path-based rate limits on sensitive endpoint groups.
    Works in addition to slowapi per-endpoint decorators.
    Adds X-RateLimit-* headers to responses for client awareness."""

    async def dispatch(self, request: Request, call_next):
        ip = get_remote_address(request)
        path = request.url.path
        method = request.method

        blocked, label, retry_after = _check_path_rate_limit(ip, path, method)
        if blocked:
            logger.warning(
                "Path rate limit [%s] excedido: %s %s desde %s",
                label, method, path, ip,
            )
            return JSONResponse(
                status_code=429,
                content={"detail": f"Demasiadas peticiones ({label}). Intenta de nuevo en {retry_after}s."},
                headers={"Retry-After": str(retry_after)},
            )

        # Get rate limit info for this request
        now = time.monotonic()
        for pattern, method_filter, max_req, window, rule_label in _PATH_RATE_RULES:
            if method_filter and method.upper() != method_filter:
                continue
            if not pattern.search(path):
                continue
            # Found matching rule - track limit info
            key = (ip, rule_label)
            current_count = len([t for t in _rate_counters.get(key, []) if now - t < window])
            limit = max_req
            remaining = max(0, limit - current_count - 1)  # -1 for current request
            reset_timestamp = int(now + window)

            response = await call_next(request)
            # Add rate limit headers
            response.headers["X-RateLimit-Limit"] = str(limit)
            response.headers["X-RateLimit-Remaining"] = str(remaining)
            response.headers["X-RateLimit-Reset"] = str(reset_timestamp)
            return response

        # No path rule matched, use slowapi default (200/minute)
        response = await call_next(request)
        response.headers["X-RateLimit-Limit"] = "200"
        response.headers["X-RateLimit-Remaining"] = "199"
        response.headers["X-RateLimit-Reset"] = str(int(time.monotonic() + 60))
        return response


async def rate_limit_exceeded_handler(request: Request, exc: RateLimitExceeded):
    """Handler personalizado para cuando se excede el rate limit.
    Incluye header Retry-After para indicar al cliente cuanto esperar."""
    logger.warning("Rate limit excedido: %s %s desde %s", request.method, request.url.path, get_remote_address(request))
    # Extract retry_after from the exception if available, default to 60s
    retry_after = getattr(exc, "retry_after", None)
    if retry_after is None:
        retry_after = 60
    return JSONResponse(
        status_code=429,
        content={"detail": "Demasiadas peticiones. Intenta de nuevo en unos minutos."},
        headers={"Retry-After": str(retry_after)},
    )
