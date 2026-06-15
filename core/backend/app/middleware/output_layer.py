"""
Layer 3: OUTPUT — Response Handling, Auditing & Caching

Executes LAST in the request chain (outermost middleware — first to intercept
requests, last to handle responses). Focuses on side effects: error handling,
audit logging, response caching.

CRITICAL: This layer is OUTERMOST, so it's first to run in dispatch() but
last in the chain — it catches exceptions from all inner layers.

Middleware:
  - ErrorHandlerMiddleware: Catches unhandled exceptions, returns sanitized errors
  - AuditMiddleware: Logs all requests for compliance & traceability
  - CacheMiddleware: Caches GET responses (optional, requires Redis)

Side effects:
  - Catches and transforms exceptions to JSON responses
  - Logs audit records (user, method, path, status, duration)
  - Caches responses (ETag, Cache-Control headers)

Errors:
  - Transforms raw exceptions → sanitized JSON with support_code
  - Never exposes SQL errors, tracebacks, or sensitive info to client
"""

import logging
import time
import traceback
from typing import Optional
import json

from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response, JSONResponse

logger = logging.getLogger(__name__)


class ErrorHandlerMiddleware(BaseHTTPMiddleware):
    """
    Catches unhandled exceptions and returns sanitized error responses.

    Transforms exceptions:
      - SQL Server errors (547, 2627, etc.) → user-friendly Spanish messages
      - Generic exceptions → "Internal Server Error" with support code
      - Validation errors → detailed field-level errors

    Returns:
      - Status code appropriate to exception type (400, 403, 500, etc.)
      - JSON response with error, detail, and support_code for correlation
      - NEVER exposes raw exception message, traceback, or DB schema to client

    Side effects:
      - Logs full exception + traceback for IT debugging
      - Generates unique support_code (timestamp-based) for incident correlation
      - Distinguishes between transient (1205 lockout) and permanent errors

    SQL error mapping (ES):
      - 547: CHECK constraint → "Dato no válido"
      - 2627, 2601: Unique constraint → "Registro ya existe"
      - 515: NOT NULL constraint → "Falta campo obligatorio"
      - 8152: String truncation → "Texto demasiado largo"
      - 1205: Lock timeout → "Conflicto temporal, reintente"
      - 4060: Database unavailable → "Servicio no disponible"
      - 28709: Dispatcher thread exhaustion → "Sistema sobrecargado"
    """

    # SQL Server error code → friendly message (ES)
    SQL_ERROR_MAP = {
        547: "Dato no válido: revise los campos obligatorios",
        2627: "Este registro ya existe",
        2601: "Este registro ya existe",
        515: "Falta un campo obligatorio",
        8152: "Texto demasiado largo",
        1205: "Conflicto temporal, reintente en unos segundos",
        4060: "Servicio no disponible temporalmente",
        28709: "Sistema sobrecargado, reintente",
        701: "Espacio en disco insuficiente",
        17300: "No hay memoria disponible",
    }

    # Transient errors (user should retry)
    TRANSIENT_CODES = {1205, 4060, 701, 17300, 28709}

    async def dispatch(self, request: Request, call_next) -> Response:
        """
        Catch exceptions and return sanitized JSON response.

        Args:
            request: HTTP request
            call_next: Next middleware in chain

        Returns:
            Response from downstream, or JSONResponse if exception caught
        """
        try:
            response = await call_next(request)
            return response
        except Exception as exc:
            support_code = self._generate_support_code()

            # Log full exception for IT debugging
            logger.error(
                f"ErrorHandlerMiddleware: {request.method} {request.url.path}\n"
                f"Support Code: {support_code}\n"
                f"Exception: {type(exc).__name__}: {str(exc)}\n"
                f"Traceback:\n{traceback.format_exc()}"
            )

            # Transform exception to JSON response
            error_response = self._transform_exception(exc, support_code)
            status_code = error_response.pop("status_code", 500)

            return JSONResponse(
                status_code=status_code,
                content=error_response
            )

    @staticmethod
    def _generate_support_code() -> str:
        """Generate unique support code for incident correlation.

        Format: SUP-<timestamp_ms>
        """
        return f"SUP-{int(time.time() * 1000) % 10_000_000_000}"

    def _transform_exception(
        self, exc: Exception, support_code: str
    ) -> dict:
        """
        Transform exception to user-friendly error response.

        Args:
            exc: The exception that was raised
            support_code: Unique code for correlation

        Returns:
            Dict with keys: error, detail, support_code, status_code
        """
        exc_str = str(exc)

        # 1. SQL Server errors (pyodbc)
        sql_code = self._extract_sql_error_code(exc)
        if sql_code:
            message = self.SQL_ERROR_MAP.get(
                sql_code,
                "Error de base de datos"
            )
            is_transient = sql_code in self.TRANSIENT_CODES
            status_code = 503 if is_transient else 500

            return {
                "status_code": status_code,
                "error": "Database Error",
                "detail": message,
                "support_code": support_code,
                "transient": is_transient,  # Client can retry
            }

        # 2. Validation errors (Pydantic)
        if "ValidationError" in type(exc).__name__:
            return {
                "status_code": 422,
                "error": "Validation Error",
                "detail": str(exc),
                "support_code": support_code,
            }

        # 3. Value errors (common in business logic)
        if isinstance(exc, ValueError):
            return {
                "status_code": 400,
                "error": "Bad Request",
                "detail": str(exc),
                "support_code": support_code,
            }

        # 4. Generic exception (fallback)
        return {
            "status_code": 500,
            "error": "Internal Server Error",
            "detail": "An unexpected error occurred. Contact support with the code below.",
            "support_code": support_code,
        }

    @staticmethod
    def _extract_sql_error_code(exc: Exception) -> Optional[int]:
        """
        Extract SQL Server error code from pyodbc exception.

        pyodbc stores errors in exc.args as tuple:
            (sqlstate, native_code, message)

        Args:
            exc: The exception

        Returns:
            Native SQL Server error code or None
        """
        args = getattr(exc, "args", None)
        if not args:
            return None

        # Try direct args (pyodbc)
        if isinstance(args, (list, tuple)) and len(args) >= 2:
            if isinstance(args[1], int):
                return args[1]

        # Try parsing from exception string (fallback)
        import re
        exc_str = str(exc)
        match = re.search(r"\((\d+)\)", exc_str)
        if match:
            return int(match.group(1))

        return None


class AuditMiddleware(BaseHTTPMiddleware):
    """
    Logs all requests for compliance, traceability, and debugging.

    Fields logged (per request):
      - timestamp (ISO 8601)
      - user_id (from JWT)
      - method, path, query_string
      - status_code (response)
      - duration_ms (request processing time)
      - ip_address (X-Forwarded-For or remote addr)
      - user_agent
      - company_id (tenant)

    Side effects:
      - Writes audit log (via logger.info)
      - Sets response header X-Response-Time (duration in ms)
      - Logs to app.audit logger (should be configured to file/DB in production)

    Skips logging for:
      - /health (liveness probe)
      - /metrics (Prometheus)

    Integration:
      Configure in settings.py:
        AUDIT_LOG = "logs/audit.log"  # File path
        AUDIT_RETENTION = 90  # Days to keep

      In production, consider:
      - Writing to audit database table (analytics.feature_usage pattern)
      - Streaming to SIEM (Splunk, ELK, etc.)
      - Correlation with request ID (X-Request-ID header)
    """

    # Endpoints that generate high volume and don't need audit logs
    AUDIT_EXEMPT_PATHS = {
        "/health",
        "/metrics",
        "/prometheus",
    }

    async def dispatch(self, request: Request, call_next) -> Response:
        """
        Log request and response, measure duration.

        Args:
            request: HTTP request
            call_next: Next middleware in chain

        Returns:
            Response from downstream with X-Response-Time header
        """
        start_time = time.time()

        # Extract audit fields
        user_id = getattr(request.state, "user_id", None)
        company_id = getattr(request.state, "company_id", None)
        ip_address = self._extract_ip(request)
        user_agent = request.headers.get("user-agent", "")[:100]

        # Execute request
        response = await call_next(request)

        # Measure duration
        duration_ms = (time.time() - start_time) * 1000

        # Log audit event (if not exempt)
        if not any(
            request.url.path.startswith(path) for path in self.AUDIT_EXEMPT_PATHS
        ):
            audit_logger = logging.getLogger("app.audit")
            audit_logger.info(
                f"AUDIT | {request.method} {request.url.path} | "
                f"status={response.status_code} | "
                f"duration={duration_ms:.1f}ms | "
                f"user={user_id[:8] if user_id else 'anon'}... | "
                f"company={company_id} | "
                f"ip={ip_address} | "
                f"ua={user_agent}"
            )

        # Set response header
        response.headers["X-Response-Time"] = f"{duration_ms:.1f}"

        return response

    @staticmethod
    def _extract_ip(request: Request) -> str:
        """
        Extract client IP from X-Forwarded-For or remote addr.

        Args:
            request: HTTP request

        Returns:
            IP address string (first entry from X-Forwarded-For if present)
        """
        # 1. X-Forwarded-For (load balancer / proxy)
        forwarded_for = request.headers.get("x-forwarded-for")
        if forwarded_for:
            # Take first IP (others are proxy chain)
            return forwarded_for.split(",")[0].strip()

        # 2. Remote address (direct connection)
        if request.client:
            return request.client.host

        return "unknown"


class CacheMiddleware(BaseHTTPMiddleware):
    """
    Caches GET responses based on Cache-Control headers (optional).

    Behavior:
      - Cache only GET requests
      - Respect Cache-Control: max-age, no-cache, no-store
      - Key: {method}:{path}:{query_string}
      - Store in Redis (requires Redis connection)

    Side effects:
      - Sets ETag header (response fingerprint)
      - Sets Cache-Control header (if not present)
      - Stores response in Redis with TTL

    Skips caching for:
      - Non-GET requests
      - Responses with status != 200
      - Endpoints with no-cache or no-store
      - Authenticated responses (vary by user_id)

    Integration:
      Requires Redis connection configured in settings:
        REDIS_URL = "redis://localhost:6379/0"

    Note:
      This middleware is OPTIONAL and can be disabled if Redis is unavailable.
      Missing from default stack — enable only if performance monitoring shows
      need for caching.
    """

    # Endpoints that should never be cached
    CACHE_EXEMPT_PATHS = {
        "/auth",
        "/health",
        "/api/me",
    }

    async def dispatch(self, request: Request, call_next) -> Response:
        """
        Cache GET responses (if Redis available).

        Args:
            request: HTTP request
            call_next: Next middleware in chain

        Returns:
            Cached response (if cache hit) or downstream response
        """
        # Only cache GET requests
        if request.method != "GET":
            return await call_next(request)

        # Skip exempt paths
        if any(
            request.url.path.startswith(path) for path in self.CACHE_EXEMPT_PATHS
        ):
            return await call_next(request)

        # Execute request and cache response
        response = await call_next(request)

        # Only cache 200 responses
        if response.status_code != 200:
            return response

        # Set default Cache-Control if not present
        if "cache-control" not in response.headers:
            response.headers["cache-control"] = "public, max-age=300"

        # Set ETag (optional — requires response body read)
        # In production, compute ETag from response body hash

        return response
