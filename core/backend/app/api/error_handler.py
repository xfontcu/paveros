"""Decorator for structured API endpoint error handling — PaverBD Audit I-08.

Usage:
    from app.api.error_handler import handle_api_error

    @router.get("/items")
    @handle_api_error
    async def list_items(...):
        ...

Catches unhandled exceptions (except HTTPException, which FastAPI handles natively),
logs full traceback with a unique error_id, and returns a structured 500 JSON response.
"""
import logging
import traceback
import uuid
from functools import wraps
from fastapi import HTTPException
from fastapi.responses import JSONResponse

logger = logging.getLogger("app.api")


def handle_api_error(func):
    """Decorator for API endpoints with structured error handling."""
    @wraps(func)
    async def async_wrapper(*args, **kwargs):
        try:
            return await func(*args, **kwargs)
        except HTTPException:
            raise  # Let FastAPI handle these
        except Exception as e:
            error_id = str(uuid.uuid4())[:8]
            logger.error(
                "[%s] %s: %s: %s\n%s",
                error_id, func.__name__, type(e).__name__, e,
                traceback.format_exc(),
            )
            return JSONResponse(
                status_code=500,
                content={
                    "detail": f"Error interno. Codigo soporte: ERR-{error_id}",
                    "error_id": error_id,
                    "endpoint": func.__name__,
                },
            )

    @wraps(func)
    def sync_wrapper(*args, **kwargs):
        try:
            return func(*args, **kwargs)
        except HTTPException:
            raise
        except Exception as e:
            error_id = str(uuid.uuid4())[:8]
            logger.error(
                "[%s] %s: %s: %s\n%s",
                error_id, func.__name__, type(e).__name__, e,
                traceback.format_exc(),
            )
            return JSONResponse(
                status_code=500,
                content={
                    "detail": f"Error interno. Codigo soporte: ERR-{error_id}",
                    "error_id": error_id,
                    "endpoint": func.__name__,
                },
            )

    import asyncio
    if asyncio.iscoroutinefunction(func):
        return async_wrapper
    return sync_wrapper
