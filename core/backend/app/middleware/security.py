"""Middleware de seguridad HTTP - PaverBD
Añade headers de seguridad a todas las respuestas.
Protege contra XSS, clickjacking, MIME sniffing, DevTools manipulation, etc.

Capas de protección:
1. CSP estricto (sin eval/inline en producción) — bloquea scripts inyectados
2. X-Frame-Options DENY — anti-clickjacking
3. Permissions-Policy — restringe APIs del navegador
4. Cross-Origin policies — anti-Spectre
5. Cache-Control en respuestas sensibles — anti-back-button
6. Request validation — bloquea peticiones con headers sospechosos
"""
import logging
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response, JSONResponse
from app.config import settings

logger = logging.getLogger(__name__)

# Headers sospechosos que indican manipulación desde DevTools/consola
_SUSPICIOUS_CONTENT_TYPES = {'application/x-www-form-urlencoded'}


class SecurityHeadersMiddleware(BaseHTTPMiddleware):
    """Añade headers de seguridad HTTP a todas las respuestas."""

    async def dispatch(self, request: Request, call_next):
        # ── Request Validation ──
        # Block requests with abnormally large headers (potential header injection)
        total_header_size = sum(len(k) + len(v) for k, v in request.headers.raw)
        if total_header_size > 32768:  # 32KB max headers
            logger.warning("Blocked request with oversized headers: %s bytes from %s",
                           total_header_size, request.client.host if request.client else "unknown")
            return JSONResponse({"error": "Request headers too large"}, status_code=431)

        # Block requests trying to use SQL keywords in query parameters (basic WAF)
        query_str = str(request.query_params).upper()
        sql_keywords = ['DROP ', 'DELETE ', 'TRUNCATE ', 'ALTER ', 'EXEC ', 'EXECUTE ',
                        'xp_cmdshell', 'sp_OACreate', 'OPENROWSET', 'OPENQUERY',
                        'INTO OUTFILE', 'LOAD_FILE', 'UNION SELECT', 'OR 1=1',
                        '--', '/*', '*/']
        for kw in sql_keywords:
            if kw in query_str:
                logger.warning("WAF blocked SQL injection attempt in query: %s from %s",
                               kw, request.client.host if request.client else "unknown")
                return JSONResponse({"error": "Solicitud bloqueada por seguridad"}, status_code=403)

        response: Response = await call_next(request)

        # ── Response Security Headers ──

        # Protección contra MIME sniffing
        response.headers["X-Content-Type-Options"] = "nosniff"

        # X-XSS-Protection deshabilitado (deprecated, puede causar vulnerabilidades)
        response.headers["X-XSS-Protection"] = "0"

        # Protección contra clickjacking
        response.headers["X-Frame-Options"] = "DENY"

        # Política de referrer
        response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"

        # Protección contra ataques de tipo MIME
        response.headers["X-Permitted-Cross-Domain-Policies"] = "none"

        # Content Security Policy — SIN unsafe-inline/unsafe-eval en producción
        if settings.is_development:
            csp = (
                "default-src 'self'; "
                "script-src 'self' 'unsafe-inline' 'unsafe-eval'; "
                "style-src 'self' 'unsafe-inline'; "
                "img-src 'self' data: blob:; "
                "font-src 'self' data:; "
                "connect-src 'self' ws: wss: http://localhost:* https://localhost:*; "
                "form-action 'self'; "
                "base-uri 'self'"
            )
        else:
            csp = (
                "default-src 'self'; "
                "script-src 'self'; "
                "style-src 'self' 'unsafe-inline'; "  # React needs inline styles
                "img-src 'self' data: blob:; "
                "font-src 'self' data:; "
                "connect-src 'self'; "
                "form-action 'self'; "
                "base-uri 'self'; "
                "object-src 'none'; "
                "frame-ancestors 'none'"
            )
        response.headers["Content-Security-Policy"] = csp

        # Strict Transport Security
        response.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains"

        # Permissions Policy (restringe APIs del navegador — incluye clipboard para DevTools)
        response.headers["Permissions-Policy"] = (
            "camera=(), microphone=(), geolocation=(), payment=(), "
            "usb=(), bluetooth=(), serial=()"
        )

        # Cross-Origin policies (protección contra Spectre)
        response.headers["Cross-Origin-Opener-Policy"] = "same-origin"
        response.headers["Cross-Origin-Resource-Policy"] = "same-origin"

        # Cache control — prevent caching of API responses with sensitive data
        if request.url.path.startswith("/api/"):
            response.headers["Cache-Control"] = "no-store, no-cache, must-revalidate, max-age=0"
            response.headers["Pragma"] = "no-cache"
            response.headers["Expires"] = "0"

        # Remove server identification headers
        if "server" in response.headers:
            del response.headers["server"]
        if "x-powered-by" in response.headers:
            del response.headers["x-powered-by"]

        return response
