"""Middleware feature_usage — auto-tracking de cada request autenticada.
Cierra obsesiones #15 Gestión Cambio (adoption metrics) + #21 ROI (feature usage).

Inserta en analytics.feature_usage de forma asíncrona (fire-and-forget).
Si la BD está lenta o caída, NO bloquea la request del usuario.
"""
from __future__ import annotations
import logging
import time
from typing import Optional

from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response

logger = logging.getLogger(__name__)

# Paths a IGNORAR (ruido, no aportan a métricas adoption)
_IGNORE_PATHS = (
    "/openapi.json",
    "/docs",
    "/redoc",
    "/healthz",
    "/health",
    "/favicon.ico",
    "/static/",
)


def _extract_module(path: str) -> Optional[str]:
    """Extrae el módulo de un path tipo /api/v1/work-orders/123 → 'work-orders'."""
    parts = path.strip("/").split("/")
    if len(parts) >= 3 and parts[0] == "api":
        return parts[2]
    return None


def _extract_action(method: str, path: str) -> str:
    """Heurística simple: GET /x → list, GET /x/{id} → detail, POST → create, etc."""
    method = method.upper()
    if method == "GET":
        return "detail" if path.count("/") >= 4 else "list"
    if method == "POST":
        return "create"
    if method == "PUT" or method == "PATCH":
        return "update"
    if method == "DELETE":
        return "delete"
    return method.lower()


class FeatureUsageMiddleware(BaseHTTPMiddleware):
    """Trackea cada request autenticada en analytics.feature_usage.

    Diseño:
    - NO bloquea la request (try/except amplio en el track call)
    - Solo trackea requests con staff_id en request.state (set por get_current_user)
    - Ignora paths estáticos / healthcheck / docs
    - Latencia medida hasta el send de response
    """

    async def dispatch(self, request: Request, call_next):
        # Filtros baratos antes de medir tiempo
        path = request.url.path
        if any(path.startswith(p) for p in _IGNORE_PATHS):
            return await call_next(request)

        t0 = time.monotonic()
        response = await call_next(request)
        latency_ms = int((time.monotonic() - t0) * 1000)

        # Tracking fire-and-forget REAL: lanzar en thread aparte sin esperar.
        # Antes la query se await-eaba en linea bloqueando la response al cliente
        # si el SP era lento. Ahora la response se envia inmediato y el tracking
        # corre en background. Si falla, log debug. Si cuelga, no afecta UX.
        # Ver ADR-008.3 fix middleware bloqueante.
        try:
            user = getattr(request.state, "current_user", None)
            staff_id = user.get("staff_id") if user else None
            company_id = user.get("company_id") if user else None

            # Si no hay user, no trackear (anonymous/health/login fail)
            if not staff_id:
                return response

            # Lanzar tracking sin esperar (background asyncio task)
            client_type = _detect_client_type(request)
            session_id = request.headers.get("X-Session-Id", "")[:128] or None
            method = request.method[:10]
            feature_module = _extract_module(path)
            action = _extract_action(request.method, path)
            status_code = response.status_code
            feature_path = path[:500]

            def _track_sync():
                try:
                    from app.database import db
                    db.execute_non_query(
                        """EXEC analytics.sp_track_feature_usage
                            @staff_id=?, @company_id=?, @feature_path=?, @feature_method=?,
                            @feature_module=?, @action=?, @latency_ms=?, @status_code=?,
                            @session_id=?, @client_type=?""",
                        (
                            staff_id, company_id, feature_path, method,
                            feature_module, action,
                            latency_ms, status_code,
                            session_id, client_type,
                        ),
                    )
                except Exception as e:
                    logger.debug("feature_usage tracking failed (silent): %s", e)

            # Fire-and-forget: ejecuta en thread pool, NO se espera
            import asyncio
            asyncio.create_task(asyncio.to_thread(_track_sync))
        except Exception as e:
            logger.debug("feature_usage dispatch error (silent): %s", e)

        return response


def _detect_client_type(request: Request) -> str:
    """Distingue kiosko / mobile / web por User-Agent o header explícito."""
    explicit = request.headers.get("X-Client-Type", "").lower().strip()
    if explicit in ("kiosk", "mobile", "web", "api"):
        return explicit
    ua = request.headers.get("user-agent", "").lower()
    if "kiosk" in ua:
        return "kiosk"
    if "mobile" in ua or "android" in ua or "iphone" in ua:
        return "mobile"
    if ua.startswith("python") or "axios" in ua or "curl" in ua:
        return "api"
    return "web"
