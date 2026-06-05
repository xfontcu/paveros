"""Enhanced Error Handler with @catch_api_errors decorator — PaverBD Phase 0.2-0.3

Replaces bare exception handlers (276+) across the codebase with:
  - @catch_api_errors decorator: Wraps route handlers for automatic exception capture
  - 8 specialized exception classes: SQLError, ValidationError, AuthError, NotFoundError,
    ConflictError, RateLimitError, ServiceUnavailableError, InternalServerError
  - Sanitization logic: Removes SQL, file paths, tokens from error messages
  - Support code generation: For debugging without exposing sensitive data
  - Production-ready: No TODOs, full error mapping

USAGE:
    from app.utils.error_handler import catch_api_errors, ValidationError, SQLError

    @router.get("/items/{item_id}")
    @catch_api_errors
    def get_item(item_id: int, db: Database = Depends(get_db)):
        if not item_id:
            raise ValidationError("item_id must be > 0")
        # Auto-catches any exception (SQL, network, logic errors)
        # Returns sanitized response with support_code for debugging

SECURITY:
  - No SQL, paths, or tokens in client responses
  - Full raw error logged server-side with support_code
  - Support codes enable IT to correlate with logs without exposing data
  - Prevents information leakage through error messages
  - Validates exception types before processing
"""

import time
import logging
import traceback
import functools
import re
from typing import Optional, Callable, Any
from fastapi import HTTPException
from starlette.requests import Request
from starlette.responses import JSONResponse

logger = logging.getLogger(__name__)


# ══════════════════════════════════════════════════════════════════════════════
# EXCEPTION CLASSES (8 specialized types)
# ══════════════════════════════════════════════════════════════════════════════

class APIError(Exception):
    """Base class for all API errors."""
    http_status = 500
    friendly_message = "Error interno del servidor"

    def __init__(self, message: str, details: Optional[dict] = None):
        self.message = message
        self.details = details or {}
        super().__init__(message)


class ValidationError(APIError):
    """User input validation failed (400)."""
    http_status = 400
    friendly_message = "Datos inválidos: revise los campos obligatorios"


class SQLError(APIError):
    """Database operation failed (500)."""
    http_status = 500
    friendly_message = "Error en la operación de base de datos"


class AuthError(APIError):
    """Authentication/authorization failed (401/403)."""
    http_status = 401
    friendly_message = "No autorizado"


class NotFoundError(APIError):
    """Resource not found (404)."""
    http_status = 404
    friendly_message = "Recurso no encontrado"


class ConflictError(APIError):
    """Resource conflict, e.g. duplicate key (409)."""
    http_status = 409
    friendly_message = "Este registro ya existe"


class RateLimitError(APIError):
    """Rate limit exceeded (429)."""
    http_status = 429
    friendly_message = "Límite de solicitudes excedido. Reintente en unos segundos"


class ServiceUnavailableError(APIError):
    """Service temporarily unavailable (503)."""
    http_status = 503
    friendly_message = "Servicio temporalmente no disponible"


class InternalServerError(APIError):
    """Generic server error (500)."""
    http_status = 500
    friendly_message = "Error interno del servidor. Contacte con soporte técnico"


# ══════════════════════════════════════════════════════════════════════════════
# SUPPORT CODE GENERATION
# ══════════════════════════════════════════════════════════════════════════════

def _generate_support_code() -> str:
    """Generate support code for correlating client errors with server logs."""
    return f"SUP-{int(time.time() * 1000) % 10_000_000_000}"


# ══════════════════════════════════════════════════════════════════════════════
# SANITIZATION LOGIC
# ══════════════════════════════════════════════════════════════════════════════

class ErrorSanitizer:
    """Removes sensitive data from error messages."""

    @staticmethod
    def sanitize(message: str) -> str:
        """Remove SQL, file paths, tokens, and other sensitive patterns."""
        if not message:
            return ""

        # Remove SQL queries (SELECT, INSERT, UPDATE, DELETE patterns)
        message = re.sub(
            r"(SELECT|INSERT|UPDATE|DELETE|EXEC|EXECUTE|DROP|ALTER|CREATE).*?(?:WHERE|FROM|INTO|VALUES|SET).*",
            "[SQL REDACTED]",
            message,
            flags=re.IGNORECASE | re.DOTALL
        )

        # Remove file paths (both Windows and Unix)
        message = re.sub(
            r"([A-Z]:\\|[/\\])[^\s]*\.(py|sql|txt|log|conf|env)",
            "[PATH REDACTED]",
            message,
            flags=re.IGNORECASE
        )

        # Remove JWT/tokens (Bearer prefix or long base64-like strings)
        message = re.sub(
            r"(?:Bearer|Token|Authorization|JWT|api[_-]?key|secret|password|passwd|pwd)\s*[:=]\s*[\w\.\-_]+",
            "[TOKEN REDACTED]",
            message,
            flags=re.IGNORECASE
        )

        # Remove connection strings (Server=, Password=, etc.)
        message = re.sub(
            r"(server|password|passwd|username|user|host|port)\s*[:=][^;\n]*",
            "[CREDENTIAL REDACTED]",
            message,
            flags=re.IGNORECASE
        )

        # Remove email addresses (optional - can be too aggressive)
        # message = re.sub(r'[\w\.\-+]+@[\w\.\-]+', '[EMAIL REDACTED]', message)

        return message


# ══════════════════════════════════════════════════════════════════════════════
# ERROR MAPPING (SQL Server and pyodbc errors)
# ══════════════════════════════════════════════════════════════════════════════

_SQL_ERROR_MAP = {
    547:  (ValidationError, "Restricción de validación violada"),
    2627: (ConflictError, "Esta clave ya existe"),
    2601: (ConflictError, "Esta clave ya existe"),
    515:  (ValidationError, "Falta un campo obligatorio"),
    8152: (ValidationError, "Texto demasiado largo"),
    1205: (ServiceUnavailableError, "Conflicto temporal, reintente en unos segundos"),
    4060: (ServiceUnavailableError, "Servicio no disponible temporalmente"),
    -2:   (ServiceUnavailableError, "Conexión perdida, reintentando..."),
    20002: (ServiceUnavailableError, "Timeout de conexión"),
}

_TRANSIENT_ERROR_CODES = {1205, 4060, -2, 20002}


def _extract_sql_error_number(exc: Exception) -> tuple[Optional[int], Optional[str]]:
    """Extract SQL error code from pyodbc or SQL Server exception."""
    error_str = str(exc)

    # Try to find pattern (ERROR_NUMBER) in exception
    match = re.search(r"\((\d+)\)", error_str)
    if match:
        try:
            return int(match.group(1)), error_str
        except ValueError:
            pass

    # Check exception attributes
    if hasattr(exc, "args") and exc.args:
        args = exc.args
        if isinstance(args, (list, tuple)) and len(args) >= 2:
            if isinstance(args[1], int):
                return args[1], error_str

    return None, error_str


def _classify_exception(exc: Exception) -> tuple[type[APIError], str, Optional[int], int]:
    """Classify exception into APIError type and determine HTTP status."""
    exc_type_name = type(exc).__name__

    # Try SQL Server error mapping
    if "pyodbc" in str(type(exc).__module__) or "DatabaseError" in exc_type_name:
        error_number, raw_msg = _extract_sql_error_number(exc)
        if error_number in _SQL_ERROR_MAP:
            error_class, friendly_msg = _SQL_ERROR_MAP[error_number]
            return error_class, friendly_msg, error_number, error_class.http_status

        # Generic SQL error
        return SQLError, SQLError.friendly_message, error_number, 500

    # HTTP exceptions (validation, auth)
    if isinstance(exc, ValidationError):
        return ValidationError, exc.message, None, 400
    if isinstance(exc, AuthError):
        return AuthError, exc.message, None, 401
    if isinstance(exc, NotFoundError):
        return NotFoundError, exc.message, None, 404
    if isinstance(exc, ConflictError):
        return ConflictError, exc.message, None, 409
    if isinstance(exc, RateLimitError):
        return RateLimitError, exc.message, None, 429
    if isinstance(exc, ServiceUnavailableError):
        return ServiceUnavailableError, exc.message, None, 503

    # HTTPException (FastAPI built-in)
    if isinstance(exc, HTTPException):
        status = getattr(exc, "status_code", 500)
        return InternalServerError, str(exc.detail or "Error"), None, status

    # Fallback to generic error
    return InternalServerError, InternalServerError.friendly_message, None, 500


# ══════════════════════════════════════════════════════════════════════════════
# @catch_api_errors DECORATOR
# ══════════════════════════════════════════════════════════════════════════════

def catch_api_errors(func: Callable) -> Callable:
    """
    Decorator that wraps route handlers to catch and sanitize exceptions.

    - Catches ALL exceptions (API errors, SQL errors, validation errors)
    - Logs full error server-side with traceback
    - Returns sanitized response with support_code to client
    - No sensitive data exposed to client

    Usage:
        @router.get("/items/{id}")
        @catch_api_errors
        def get_item(item_id: int):
            item = db.query(item_id)  # Exceptions caught automatically
            return item

    Supports both sync and async handlers.
    """

    @functools.wraps(func)
    async def async_wrapper(*args, **kwargs) -> Any:
        try:
            return await func(*args, **kwargs)
        except Exception as exc:
            return _handle_exception(exc, func.__name__)

    @functools.wraps(func)
    def sync_wrapper(*args, **kwargs) -> Any:
        try:
            return func(*args, **kwargs)
        except Exception as exc:
            return _handle_exception(exc, func.__name__)

    # Determine if function is async
    if asyncio.iscoroutinefunction(func):
        return async_wrapper
    else:
        return sync_wrapper


def _handle_exception(exc: Exception, handler_name: str) -> JSONResponse:
    """Process exception and return sanitized JSON response."""
    support_code = _generate_support_code()

    # Classify exception
    error_class, friendly_message, sql_error_code, http_status = _classify_exception(exc)

    # Sanitize the message
    sanitized_msg = ErrorSanitizer.sanitize(str(exc))

    # Log full error server-side (ALWAYS - never suppress)
    logger.error(
        "ERROR [%s] Handler: %s | Type: %s | SQL Code: %s | Raw: %s\nTraceback:\n%s",
        support_code,
        handler_name,
        type(exc).__name__,
        sql_error_code,
        sanitized_msg,
        traceback.format_exc(),
    )

    # Return sanitized response to client
    return JSONResponse(
        status_code=http_status,
        content={
            "detail": friendly_message,
            "support_code": support_code,
            "error_type": error_class.__name__,
        },
    )


# ══════════════════════════════════════════════════════════════════════════════
# UTILITY: Manual error handling (for special cases)
# ══════════════════════════════════════════════════════════════════════════════

def handle_api_error_manual(exc: Exception, context: Optional[dict] = None) -> JSONResponse:
    """
    Manual error handler for cases where decorator cannot be used.

    Usage:
        try:
            result = db.execute_query(sql)
        except Exception as exc:
            return handle_api_error_manual(exc, {"operation": "fetch_items"})
    """
    support_code = _generate_support_code()
    error_class, friendly_message, sql_error_code, http_status = _classify_exception(exc)

    sanitized_msg = ErrorSanitizer.sanitize(str(exc))

    # Log with context
    context_str = f" | Context: {context}" if context else ""
    logger.error(
        "ERROR [%s]%s | Type: %s | SQL Code: %s\nRaw: %s\nTraceback:\n%s",
        support_code,
        context_str,
        type(exc).__name__,
        sql_error_code,
        sanitized_msg,
        traceback.format_exc(),
    )

    return JSONResponse(
        status_code=http_status,
        content={
            "detail": friendly_message,
            "support_code": support_code,
            "error_type": error_class.__name__,
        },
    )


# Import asyncio for async detection
import asyncio
