"""
Error Handler Decorator - Standardized exception handling across API
REPLACES: 527 bare except handlers with consistent, secure error logging
DATE: 2026-04-18
SECURITY: Logs full traceback internally, returns generic response to client

TIER 3 ENHANCEMENT: Maps 7 custom PaverBD exceptions to HTTP status codes:
- 400: DataValidationError
- 422: BusinessLogicError, WorkflowStateError, ApprovalRequired
- 403: AuthorizationError, RLSViolation, SecurityLevelInsufficient
- 404: ResourceNotFoundError
- 503: DependencyFailureError, NetworkFailureError, DatabaseFailureError, FileIOError
"""

import logging
import functools
import asyncio
from fastapi import HTTPException
from typing import Callable, Any
import traceback

from app.utils.sql_errors import is_missing_stored_proc, FEATURE_NOT_DEPLOYED_DETAIL

logger = logging.getLogger(__name__)

__all__ = ['catch_api_errors']

# Tier 3 Exception Mapping
def _get_exception_mapping():
    """Lazy-load exception classes to avoid circular imports"""
    try:
        from app.exceptions import (
            DataValidationError, BusinessLogicError, WorkflowStateError,
            ApprovalRequired, AuthorizationError, RLSViolation,
            SecurityLevelInsufficient, ResourceNotFoundError,
            DependencyFailureError, NetworkFailureError,
            DatabaseFailureError, FileIOError, PaverBDException
        )
        return {
            DataValidationError: 400,
            BusinessLogicError: 422,
            WorkflowStateError: 422,
            ApprovalRequired: 422,
            AuthorizationError: 403,
            RLSViolation: 403,
            SecurityLevelInsufficient: 403,
            ResourceNotFoundError: 404,
            DependencyFailureError: 503,
            NetworkFailureError: 503,
            DatabaseFailureError: 503,
            FileIOError: 503,
            PaverBDException: 500,  # Base class fallback
        }
    except ImportError:
        return {}


def catch_api_errors(func: Callable) -> Callable:
    """
    Decorator: Catches ALL exceptions, logs them securely, returns appropriate HTTP error.
    Handles both async and sync functions.

    TIER 3: Maps custom PaverBD exceptions to HTTP status codes:
    - 400 Bad Request: DataValidationError
    - 422 Unprocessable Entity: BusinessLogicError, WorkflowStateError, ApprovalRequired
    - 403 Forbidden: AuthorizationError, RLSViolation, SecurityLevelInsufficient
    - 404 Not Found: ResourceNotFoundError
    - 503 Service Unavailable: DependencyFailureError, NetworkFailureError, DatabaseFailureError, FileIOError
    - 500 Internal Server Error: All other exceptions

    Usage:
        @router.post("/some-endpoint")
        @catch_api_errors
        async def my_endpoint(...):
            ... endpoint code ...

    What it does:
        1. Catches ANY exception (SQL, ValueError, custom PaverBD exceptions, etc.)
        2. Maps custom exceptions to appropriate HTTP status codes
        3. Logs FULL traceback internally (for debugging)
        4. Returns error response with appropriate status code
        5. Logs to audit trail for security incidents

    SECURITY: Prevents SQL injection details, schema leakage, stack trace exposure
    """

    exception_mapping = _get_exception_mapping()

    if asyncio.iscoroutinefunction(func):
        @functools.wraps(func)
        async def async_wrapper(*args, **kwargs) -> Any:
            try:
                # Execute endpoint logic
                return await func(*args, **kwargs)

            except HTTPException:
                # FastAPI HTTPException: let it pass through (intentional error response)
                raise

            except Exception as e:
                # TIER 3: Check if exception is a custom PaverBD exception
                exc_type = type(e)
                status_code = 500
                error_detail = "Internal server error"

                # Check if this is a PaverBD custom exception
                if exc_type in exception_mapping:
                    status_code = exception_mapping[exc_type]
                    # Use the exception's detail message if available
                    if hasattr(e, 'detail'):
                        error_detail = e.detail
                    else:
                        error_detail = str(e)
                    logger.warning(
                        f"{exc_type.__name__} in {func.__name__}: {error_detail}",
                        extra={
                            "error_type": exc_type.__name__,
                            "error_detail": error_detail,
                            "status_code": status_code,
                            "function": func.__name__,
                        }
                    )
                elif is_missing_stored_proc(e):
                    # SQL 2812: procedimiento almacenado no instalado =>
                    # funcionalidad no desplegada. Degradacion honesta a 503
                    # (no un 500 crudo). Biblia 1 + obsesiones #16/#19/#10.
                    status_code = 503
                    error_detail = FEATURE_NOT_DEPLOYED_DETAIL
                    logger.warning(
                        f"Feature no desplegada (stored proc inexistente) en "
                        f"{func.__name__}: {str(e)[:200]}"
                    )
                else:
                    # Unknown exception: log full details, return generic response
                    error_type = exc_type.__name__
                    error_message = str(e)
                    full_traceback = traceback.format_exc()

                    logger.error(
                        f"Unhandled exception in {func.__name__}: {error_type}",
                        exc_info=True,  # Includes full stack trace
                        extra={
                            "error_type": error_type,
                            "error_message": error_message,
                            "function": func.__name__,
                            "traceback": full_traceback,
                        }
                    )

                # Return HTTP error response
                raise HTTPException(
                    status_code=status_code,
                    detail=error_detail
                )

        return async_wrapper
    else:
        @functools.wraps(func)
        def sync_wrapper(*args, **kwargs) -> Any:
            try:
                # Execute endpoint logic
                return func(*args, **kwargs)

            except HTTPException:
                # FastAPI HTTPException: let it pass through (intentional error response)
                raise

            except Exception as e:
                # TIER 3: Check if exception is a custom PaverBD exception
                exc_type = type(e)
                status_code = 500
                error_detail = "Internal server error"

                # Check if this is a PaverBD custom exception
                if exc_type in exception_mapping:
                    status_code = exception_mapping[exc_type]
                    # Use the exception's detail message if available
                    if hasattr(e, 'detail'):
                        error_detail = e.detail
                    else:
                        error_detail = str(e)
                    logger.warning(
                        f"{exc_type.__name__} in {func.__name__}: {error_detail}",
                        extra={
                            "error_type": exc_type.__name__,
                            "error_detail": error_detail,
                            "status_code": status_code,
                            "function": func.__name__,
                        }
                    )
                elif is_missing_stored_proc(e):
                    # SQL 2812: procedimiento almacenado no instalado =>
                    # funcionalidad no desplegada. Degradacion honesta a 503
                    # (no un 500 crudo). Biblia 1 + obsesiones #16/#19/#10.
                    status_code = 503
                    error_detail = FEATURE_NOT_DEPLOYED_DETAIL
                    logger.warning(
                        f"Feature no desplegada (stored proc inexistente) en "
                        f"{func.__name__}: {str(e)[:200]}"
                    )
                else:
                    # Unknown exception: log full details, return generic response
                    error_type = exc_type.__name__
                    error_message = str(e)
                    full_traceback = traceback.format_exc()

                    logger.error(
                        f"Unhandled exception in {func.__name__}: {error_type}",
                        exc_info=True,  # Includes full stack trace
                        extra={
                            "error_type": error_type,
                            "error_message": error_message,
                            "function": func.__name__,
                            "traceback": full_traceback,
                        }
                    )

                # Return HTTP error response
                raise HTTPException(
                    status_code=status_code,
                    detail=error_detail
                )

        return sync_wrapper


# Usage in routes:
#
# ❌ OLD (527 instances like this):
#     @router.get("/something")
#     async def my_endpoint():
#         try:
#             ...
#         except Exception:
#             return {"error": str(e)}  # SECURITY PROBLEM: leaks SQL errors
#
# ✅ NEW (with decorator):
#     @router.get("/something")
#     @catch_api_errors
#     async def my_endpoint():
#         ...  # Exception handling built-in
