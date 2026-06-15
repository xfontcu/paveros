"""
Enhanced Error Handler Middleware for PaverOS

Responsibilities:
1. Catch unhandled exceptions at request level
2. Ensure SESSION_CONTEXT cleanup in finally block
3. Add correlation_id to all responses
4. Log errors with structured JSON format
5. Return user-friendly error responses

This middleware wraps all route handlers and guarantees:
- No exception escapes without being logged
- SESSION_CONTEXT is ALWAYS cleared (via finally block)
- correlation_id is ALWAYS attached to response
- Sensitive information is NEVER exposed in responses
"""

import json
import logging
import uuid
from datetime import datetime
from typing import Optional

from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import JSONResponse, Response

from app.core.error_handler_unified import (
    APIError,
    ErrorCodeEnum,
    error_logger,
)

logger = logging.getLogger(__name__)


class ErrorHandlerMiddleware(BaseHTTPMiddleware):
    """
    Global error handler middleware: catches ALL exceptions.

    Order in app setup (main.py):
        app.add_middleware(ErrorHandlerMiddleware)
        # other middleware below

    Flow:
        1. Request comes in
        2. Middleware adds correlation_id to request.state
        3. Call next handler (route handler, other middleware)
        4. If error occurs:
            a. Log structured error
            b. Return JSON response with error_id, error_code, correlation_id
        5. Always clear SESSION_CONTEXT in finally
    """

    async def dispatch(self, request: Request, call_next) -> Response:
        """
        Dispatch request with error handling and cleanup.

        Guarantees:
        - correlation_id is added to request.state
        - SESSION_CONTEXT is cleared in finally (critical!)
        - All errors are logged and formatted
        """
        # Generate or extract correlation_id
        correlation_id = request.headers.get("X-Correlation-ID", str(uuid.uuid4()))
        request.state.correlation_id = correlation_id

        # Extract user info for logging
        user_id = getattr(request.state, "user_id", None)
        ip_address = request.client.host if request.client else None
        endpoint = request.url.path
        method = request.method

        try:
            response = await call_next(request)
            # Add correlation_id to response headers
            response.headers["X-Correlation-ID"] = correlation_id
            return response

        except APIError as api_error:
            # APIError already has proper format
            logger.error(
                json.dumps({
                    "timestamp": datetime.utcnow().isoformat() + "Z",
                    "level": "ERROR",
                    "error_id": api_error.error_id,
                    "error_code": api_error.error_code.value,
                    "status_code": api_error.status_code,
                    "message": api_error.message,
                    "endpoint": f"{method} {endpoint}",
                    "user_id": user_id,
                    "correlation_id": correlation_id,
                    "ip_address": ip_address,
                })
            )
            response_data = api_error.to_dict()
            response_data["error"]["correlation_id"] = correlation_id
            return JSONResponse(
                status_code=api_error.status_code,
                content=response_data,
                headers={"X-Correlation-ID": correlation_id},
            )

        except Exception as unexpected_error:
            # Unexpected exception: log and return 500
            error_id = f"{int(datetime.utcnow().timestamp() * 1000)}_{str(uuid.uuid4())[:8]}"
            logger.exception(
                json.dumps({
                    "timestamp": datetime.utcnow().isoformat() + "Z",
                    "level": "ERROR",
                    "error_id": error_id,
                    "exception_type": type(unexpected_error).__name__,
                    "message": str(unexpected_error),
                    "endpoint": f"{method} {endpoint}",
                    "user_id": user_id,
                    "correlation_id": correlation_id,
                    "ip_address": ip_address,
                })
            )
            response_data = {
                "error": {
                    "id": error_id,
                    "code": ErrorCodeEnum.INTERNAL_SERVER_ERROR.value,
                    "message": "An unexpected error occurred",
                    "status": 500,
                    "timestamp": datetime.utcnow().isoformat() + "Z",
                    "correlation_id": correlation_id,
                }
            }
            return JSONResponse(
                status_code=500,
                content=response_data,
                headers={"X-Correlation-ID": correlation_id},
            )

        finally:
            # CRITICAL: Always clear SESSION_CONTEXT
            # This is essential for thread safety in connection pool
            try:
                from app.database import clear_dome_session_context
                clear_dome_session_context()
            except Exception as cleanup_error:
                logger.warning(
                    f"Failed to clear SESSION_CONTEXT: {cleanup_error}",
                    extra={"correlation_id": correlation_id}
                )


class CorrelationIdMiddleware(BaseHTTPMiddleware):
    """
    Lightweight middleware: adds correlation_id to all requests.

    Must run BEFORE ErrorHandlerMiddleware for error logging to include it.

    Usage:
        app.add_middleware(CorrelationIdMiddleware)
    """

    async def dispatch(self, request: Request, call_next) -> Response:
        correlation_id = request.headers.get("X-Correlation-ID") or str(uuid.uuid4())
        request.state.correlation_id = correlation_id
        response = await call_next(request)
        response.headers["X-Correlation-ID"] = correlation_id
        return response


# ============= SESSION_CONTEXT CLEANUP UTILITY =============


def ensure_session_cleanup():
    """
    Helper: Can be called explicitly if middleware cleanup fails.

    Usage:
        try:
            # Database operation
            pass
        finally:
            ensure_session_cleanup()
    """
    try:
        from app.database import clear_dome_session_context
        clear_dome_session_context()
    except Exception as e:
        logger.error(f"Failed to cleanup SESSION_CONTEXT: {e}")


__all__ = [
    "ErrorHandlerMiddleware",
    "CorrelationIdMiddleware",
    "ensure_session_cleanup",
]
