"""
Centralized Unified Error Handler for PaverOS Backend

Provides:
1. APIError: Base class for all API errors with unified format
2. ValidationError: Schema/data validation errors (400)
3. AuthenticationError: Auth failures (401)
4. BusinessLogicError: Business rule violations (422)
5. Structured JSON logging with correlation_id, user_id, endpoint
6. PII masking decorator for sensitive data
7. Error code generation with timestamp + UUID
8. SESSION_CONTEXT cleanup guarantee (finally blocks)

Import:
    from app.core.error_handler_unified import (
        APIError,
        ValidationError,
        AuthenticationError,
        BusinessLogicError,
        unified_error_handler,
        mask_pii,
        ErrorLogger
    )

Usage:
    @unified_error_handler
    @validate_request(UserCreateSchema)
    async def create_user(req: UserCreateSchema, current_user=Depends(get_current_user)):
        # Automatic error handling + SESSION_CONTEXT cleanup
        pass

    @mask_pii(['email', 'phone', 'ssn'])
    async def process_employee(data: dict):
        # PII fields are masked in logs
        pass
"""

import json
import logging
import uuid
from datetime import datetime
from functools import wraps
from typing import Optional, Dict, Any, Callable, Type, List
from enum import Enum

from pydantic import ValidationError as PydanticValidationError
from starlette.requests import Request
from starlette.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.utils.sql_errors import is_missing_stored_proc, FEATURE_NOT_DEPLOYED_DETAIL

# ============= ERROR CODES ENUM =============


class ErrorCodeEnum(str, Enum):
    """Standardized error codes for PaverOS"""

    # 400 - Validation
    INVALID_REQUEST = "INVALID_REQUEST"
    VALIDATION_FAILED = "VALIDATION_FAILED"
    INVALID_FIELD = "INVALID_FIELD"
    INVALID_FORMAT = "INVALID_FORMAT"

    # 401 - Authentication
    AUTHENTICATION_FAILED = "AUTHENTICATION_FAILED"
    INVALID_CREDENTIALS = "INVALID_CREDENTIALS"
    TOKEN_EXPIRED = "TOKEN_EXPIRED"
    TOKEN_INVALID = "TOKEN_INVALID"
    SESSION_EXPIRED = "SESSION_EXPIRED"

    # 403 - Authorization
    AUTHORIZATION_FAILED = "AUTHORIZATION_FAILED"
    INSUFFICIENT_PERMISSIONS = "INSUFFICIENT_PERMISSIONS"
    RLS_VIOLATION = "RLS_VIOLATION"
    SECURITY_LEVEL_INSUFFICIENT = "SECURITY_LEVEL_INSUFFICIENT"

    # 404 - Not Found
    RESOURCE_NOT_FOUND = "RESOURCE_NOT_FOUND"
    ENDPOINT_NOT_FOUND = "ENDPOINT_NOT_FOUND"

    # 422 - Business Logic
    BUSINESS_RULE_VIOLATION = "BUSINESS_RULE_VIOLATION"
    WORKFLOW_STATE_INVALID = "WORKFLOW_STATE_INVALID"
    APPROVAL_REQUIRED = "APPROVAL_REQUIRED"
    OPERATION_NOT_ALLOWED = "OPERATION_NOT_ALLOWED"

    # 429 - Rate Limit
    RATE_LIMIT_EXCEEDED = "RATE_LIMIT_EXCEEDED"

    # 500 - Server Error
    INTERNAL_SERVER_ERROR = "INTERNAL_SERVER_ERROR"
    DATABASE_ERROR = "DATABASE_ERROR"
    SERVICE_UNAVAILABLE = "SERVICE_UNAVAILABLE"
    EXTERNAL_SERVICE_ERROR = "EXTERNAL_SERVICE_ERROR"


# ============= BASE API ERROR CLASS =============


class APIError(Exception):
    """
    Base class for all API errors in PaverOS.

    Attributes:
        status_code: HTTP status code (400, 401, 403, 404, 422, 429, 500, 503)
        error_code: ErrorCodeEnum for client-side error handling
        message: User-facing error message (no PII)
        detail: Technical details for logs
        context: Additional context (user_id, resource_id, etc.)
        error_id: Unique identifier for error tracking
        timestamp: When error occurred (ISO format)
    """

    def __init__(
        self,
        status_code: int,
        error_code: ErrorCodeEnum,
        message: str,
        detail: Optional[str] = None,
        context: Optional[Dict[str, Any]] = None,
        error_id: Optional[str] = None,
    ):
        self.status_code = status_code
        self.error_code = error_code
        self.message = message
        self.detail = detail or message
        self.context = context or {}
        self.error_id = error_id or self._generate_error_id()
        self.timestamp = datetime.utcnow().isoformat() + "Z"
        super().__init__(self.message)

    @staticmethod
    def _generate_error_id() -> str:
        """
        Generate unique error ID: f"{error_code}_{timestamp_ms}_{uuid4[:8]}"

        Example: VALIDATION_FAILED_1718463892150_a1b2c3d4
        """
        timestamp_ms = int(datetime.utcnow().timestamp() * 1000)
        uuid_short = str(uuid.uuid4())[:8]
        return f"{timestamp_ms}_{uuid_short}"

    def to_dict(self) -> Dict[str, Any]:
        """Convert error to response JSON"""
        return {
            "error": {
                "id": self.error_id,
                "code": self.error_code.value,
                "message": self.message,
                "status": self.status_code,
                "timestamp": self.timestamp,
                "context": self.context if self.context else None,
            }
        }


# ============= SPECIFIC ERROR TYPES =============


class ValidationError(APIError):
    """
    400 Bad Request: Data validation failed.

    Causes:
    - Invalid field type (string in integer field)
    - Invalid format (malformed email, phone)
    - Missing required field
    - Invalid enum value
    - JSON parse error
    """

    def __init__(
        self,
        message: str,
        detail: Optional[str] = None,
        field: Optional[str] = None,
        context: Optional[Dict[str, Any]] = None,
    ):
        ctx = context or {}
        if field:
            ctx["field"] = field
        super().__init__(
            status_code=400,
            error_code=ErrorCodeEnum.VALIDATION_FAILED,
            message=message,
            detail=detail,
            context=ctx,
        )

    @classmethod
    def from_pydantic(
        cls, pydantic_error: PydanticValidationError
    ) -> "ValidationError":
        """Factory: Create from Pydantic ValidationError"""
        errors = pydantic_error.errors()
        first_error = errors[0] if errors else {}
        field = first_error.get("loc", [None])[0] or "unknown"
        msg_type = first_error.get("type", "validation_error")
        message = f"Invalid value for field '{field}': {msg_type}"
        return cls(
            message=message,
            detail=str(pydantic_error),
            field=field,
            context={"pydantic_errors": [e["msg"] for e in errors[:3]]},
        )


class AuthenticationError(APIError):
    """
    401 Unauthorized: Authentication failed.

    Causes:
    - Invalid credentials (bad username/password)
    - Token expired
    - Token invalid/tampered
    - Session expired
    - Missing authentication
    """

    def __init__(
        self,
        message: str,
        detail: Optional[str] = None,
        reason: Optional[str] = None,
        context: Optional[Dict[str, Any]] = None,
    ):
        ctx = context or {}
        if reason:
            ctx["reason"] = reason
        super().__init__(
            status_code=401,
            error_code=ErrorCodeEnum.AUTHENTICATION_FAILED,
            message=message,
            detail=detail,
            context=ctx,
        )


class AuthorizationError(APIError):
    """
    403 Forbidden: Authorization failed.

    Causes:
    - User lacks required permissions
    - User security level insufficient
    - RLS violation (cross-company access)
    - Resource belongs to different company
    """

    def __init__(
        self,
        message: str,
        detail: Optional[str] = None,
        required_level: Optional[int] = None,
        user_level: Optional[int] = None,
        context: Optional[Dict[str, Any]] = None,
    ):
        ctx = context or {}
        if required_level is not None:
            ctx["required_level"] = required_level
        if user_level is not None:
            ctx["user_level"] = user_level
        super().__init__(
            status_code=403,
            error_code=ErrorCodeEnum.AUTHORIZATION_FAILED,
            message=message,
            detail=detail,
            context=ctx,
        )


class BusinessLogicError(APIError):
    """
    422 Unprocessable Entity: Business rule violation.

    Causes:
    - Violates business rule (e.g., cannot create die without design)
    - Invalid workflow transition
    - Approval required
    - Operation not allowed in current state
    """

    def __init__(
        self,
        message: str,
        detail: Optional[str] = None,
        reason: Optional[str] = None,
        context: Optional[Dict[str, Any]] = None,
    ):
        ctx = context or {}
        if reason:
            ctx["reason"] = reason
        super().__init__(
            status_code=422,
            error_code=ErrorCodeEnum.BUSINESS_RULE_VIOLATION,
            message=message,
            detail=detail,
            context=ctx,
        )


class ResourceNotFoundError(APIError):
    """
    404 Not Found: Resource does not exist.

    Causes:
    - Requested resource not found
    - Resource ID does not exist
    - Resource was deleted
    """

    def __init__(
        self,
        resource_type: str,
        resource_id: Optional[Any] = None,
        context: Optional[Dict[str, Any]] = None,
    ):
        ctx = context or {}
        ctx["resource_type"] = resource_type
        if resource_id is not None:
            ctx["resource_id"] = str(resource_id)
        message = f"{resource_type} not found"
        if resource_id is not None:
            message += f" (ID: {resource_id})"
        super().__init__(
            status_code=404,
            error_code=ErrorCodeEnum.RESOURCE_NOT_FOUND,
            message=message,
            context=ctx,
        )


# ============= ERROR LOGGER =============


class ErrorLogger:
    """Structured JSON logging for errors with correlation_id, user_id, endpoint"""

    def __init__(self, logger_name: str = "api.errors"):
        self.logger = logging.getLogger(logger_name)
        self.logger.setLevel(logging.INFO)

    def log_error(
        self,
        error: APIError,
        endpoint: str,
        method: str,
        user_id: Optional[str] = None,
        correlation_id: Optional[str] = None,
        ip_address: Optional[str] = None,
    ) -> None:
        """
        Log error in structured JSON format.

        Example output:
        {
            "timestamp": "2024-06-15T12:34:56.789Z",
            "level": "ERROR",
            "error_id": "1718463892150_a1b2c3d4",
            "error_code": "VALIDATION_FAILED",
            "status_code": 400,
            "message": "Invalid value for field 'email'",
            "endpoint": "POST /api/users",
            "user_id": "staff_123",
            "correlation_id": "req_abc123def456",
            "ip_address": "192.168.1.100",
            "context": {...}
        }
        """
        log_entry = {
            "timestamp": datetime.utcnow().isoformat() + "Z",
            "level": "ERROR",
            "error_id": error.error_id,
            "error_code": error.error_code.value,
            "status_code": error.status_code,
            "message": error.message,
            "detail": error.detail,
            "endpoint": f"{method} {endpoint}",
            "user_id": user_id,
            "correlation_id": correlation_id,
            "ip_address": ip_address,
            "context": error.context,
        }
        self.logger.error(json.dumps(log_entry))

    def log_exception(
        self,
        exception: Exception,
        endpoint: str,
        method: str,
        user_id: Optional[str] = None,
        correlation_id: Optional[str] = None,
        ip_address: Optional[str] = None,
    ) -> None:
        """Log unexpected exception with traceback"""
        log_entry = {
            "timestamp": datetime.utcnow().isoformat() + "Z",
            "level": "ERROR",
            "exception_type": type(exception).__name__,
            "message": str(exception),
            "endpoint": f"{method} {endpoint}",
            "user_id": user_id,
            "correlation_id": correlation_id,
            "ip_address": ip_address,
        }
        self.logger.exception(json.dumps(log_entry))


error_logger = ErrorLogger()


# ============= PII MASKING DECORATOR =============


class PiiMasker:
    """Masks PII fields in logged data"""

    MASK = "***MASKED***"

    @staticmethod
    def mask_dict(data: Dict[str, Any], fields_to_mask: List[str]) -> Dict[str, Any]:
        """Mask specified fields in dictionary"""
        masked = data.copy()
        for field in fields_to_mask:
            if field in masked:
                masked[field] = PiiMasker.MASK
        return masked

    @staticmethod
    def mask_value(value: Any) -> str:
        """Mask any value as string"""
        if isinstance(value, str) and len(value) > 3:
            return value[:2] + "*" * (len(value) - 4) + value[-2:]
        return PiiMasker.MASK


def mask_pii(fields: List[str]) -> Callable:
    """
    Decorator: Masks PII fields in function arguments and logs.

    Usage:
        @mask_pii(['email', 'phone', 'ssn'])
        async def process_employee(data: dict):
            # email, phone, ssn are masked in logs
            pass
    """

    def decorator(func: Callable) -> Callable:
        @wraps(func)
        async def async_wrapper(*args, **kwargs):
            # Log with masked data
            masked_kwargs = PiiMasker.mask_dict(kwargs, fields)
            logging.info(
                f"Calling {func.__name__} with kwargs: {masked_kwargs}",
                extra={"masked": True},
            )
            return await func(*args, **kwargs)

        @wraps(func)
        def sync_wrapper(*args, **kwargs):
            # Log with masked data
            masked_kwargs = PiiMasker.mask_dict(kwargs, fields)
            logging.info(
                f"Calling {func.__name__} with kwargs: {masked_kwargs}",
                extra={"masked": True},
            )
            return func(*args, **kwargs)

        return async_wrapper if hasattr(func, "__await__") else sync_wrapper

    return decorator


# ============= UNIFIED ERROR HANDLER DECORATOR =============


def unified_error_handler(
    func: Optional[Callable] = None, *, log_errors: bool = True
) -> Callable:
    """
    Decorator: Unified error handling for route handlers.

    Features:
    1. Catches APIError and formats response
    2. Catches Pydantic ValidationError and converts to ValidationError
    3. Catches unexpected exceptions and logs them
    4. Ensures SESSION_CONTEXT cleanup in finally block
    5. Adds correlation_id, user_id, endpoint to logs

    Usage:
        @unified_error_handler
        async def get_user(user_id: int, request: Request):
            # Automatic error handling
            pass

        @unified_error_handler(log_errors=False)
        async def health_check():
            # Don't log errors for health check
            pass
    """

    def decorator(func: Callable) -> Callable:
        @wraps(func)
        async def async_wrapper(request: Request, *args, **kwargs):
            correlation_id = request.headers.get(
                "X-Correlation-ID", str(uuid.uuid4())
            )
            endpoint = request.url.path
            method = request.method
            user_id = getattr(request.state, "user_id", None)
            ip_address = request.client.host if request.client else None

            try:
                response = await func(request, *args, **kwargs)
                return response

            except StarletteHTTPException:
                # FastAPI/Starlette HTTPException (404/403/409/...) must be handled
                # natively by FastAPI, NOT swallowed by the generic 500 handler below.
                raise

            except APIError as api_error:
                if log_errors:
                    error_logger.log_error(
                        api_error,
                        endpoint=endpoint,
                        method=method,
                        user_id=user_id,
                        correlation_id=correlation_id,
                        ip_address=ip_address,
                    )
                response_data = api_error.to_dict()
                response_data["error"]["correlation_id"] = correlation_id
                return JSONResponse(
                    status_code=api_error.status_code, content=response_data
                )

            except PydanticValidationError as pydantic_error:
                validation_error = ValidationError.from_pydantic(pydantic_error)
                if log_errors:
                    error_logger.log_error(
                        validation_error,
                        endpoint=endpoint,
                        method=method,
                        user_id=user_id,
                        correlation_id=correlation_id,
                        ip_address=ip_address,
                    )
                response_data = validation_error.to_dict()
                response_data["error"]["correlation_id"] = correlation_id
                return JSONResponse(status_code=400, content=response_data)

            except Exception as unexpected_error:
                if is_missing_stored_proc(unexpected_error):
                    # SQL 2812: procedimiento almacenado no instalado =>
                    # funcionalidad no desplegada. 503 honesto, no 500 crudo.
                    feature_error = APIError(
                        status_code=503,
                        error_code=ErrorCodeEnum.SERVICE_UNAVAILABLE,
                        message=FEATURE_NOT_DEPLOYED_DETAIL,
                        detail=str(unexpected_error) if log_errors else None,
                    )
                    response_data = feature_error.to_dict()
                    response_data["error"]["correlation_id"] = correlation_id
                    return JSONResponse(status_code=503, content=response_data)
                if log_errors:
                    error_logger.log_exception(
                        unexpected_error,
                        endpoint=endpoint,
                        method=method,
                        user_id=user_id,
                        correlation_id=correlation_id,
                        ip_address=ip_address,
                    )
                # Return generic 500 error without exposing details
                internal_error = APIError(
                    status_code=500,
                    error_code=ErrorCodeEnum.INTERNAL_SERVER_ERROR,
                    message="An unexpected error occurred",
                    detail=str(unexpected_error) if log_errors else None,
                )
                response_data = internal_error.to_dict()
                response_data["error"]["correlation_id"] = correlation_id
                return JSONResponse(status_code=500, content=response_data)

            finally:
                # CRITICAL: SESSION_CONTEXT cleanup
                from app.database import clear_dome_session_context

                clear_dome_session_context()

        @wraps(func)
        def sync_wrapper(request: Request, *args, **kwargs):
            correlation_id = request.headers.get(
                "X-Correlation-ID", str(uuid.uuid4())
            )
            endpoint = request.url.path
            method = request.method
            user_id = getattr(request.state, "user_id", None)
            ip_address = request.client.host if request.client else None

            try:
                response = func(request, *args, **kwargs)
                return response

            except StarletteHTTPException:
                # FastAPI/Starlette HTTPException (404/403/409/...) must be handled
                # natively by FastAPI, NOT swallowed by the generic 500 handler below.
                raise

            except APIError as api_error:
                if log_errors:
                    error_logger.log_error(
                        api_error,
                        endpoint=endpoint,
                        method=method,
                        user_id=user_id,
                        correlation_id=correlation_id,
                        ip_address=ip_address,
                    )
                response_data = api_error.to_dict()
                response_data["error"]["correlation_id"] = correlation_id
                return JSONResponse(
                    status_code=api_error.status_code, content=response_data
                )

            except PydanticValidationError as pydantic_error:
                validation_error = ValidationError.from_pydantic(pydantic_error)
                if log_errors:
                    error_logger.log_error(
                        validation_error,
                        endpoint=endpoint,
                        method=method,
                        user_id=user_id,
                        correlation_id=correlation_id,
                        ip_address=ip_address,
                    )
                response_data = validation_error.to_dict()
                response_data["error"]["correlation_id"] = correlation_id
                return JSONResponse(status_code=400, content=response_data)

            except Exception as unexpected_error:
                if is_missing_stored_proc(unexpected_error):
                    # SQL 2812: procedimiento almacenado no instalado =>
                    # funcionalidad no desplegada. 503 honesto, no 500 crudo.
                    feature_error = APIError(
                        status_code=503,
                        error_code=ErrorCodeEnum.SERVICE_UNAVAILABLE,
                        message=FEATURE_NOT_DEPLOYED_DETAIL,
                        detail=str(unexpected_error) if log_errors else None,
                    )
                    response_data = feature_error.to_dict()
                    response_data["error"]["correlation_id"] = correlation_id
                    return JSONResponse(status_code=503, content=response_data)
                if log_errors:
                    error_logger.log_exception(
                        unexpected_error,
                        endpoint=endpoint,
                        method=method,
                        user_id=user_id,
                        correlation_id=correlation_id,
                        ip_address=ip_address,
                    )
                internal_error = APIError(
                    status_code=500,
                    error_code=ErrorCodeEnum.INTERNAL_SERVER_ERROR,
                    message="An unexpected error occurred",
                    detail=str(unexpected_error) if log_errors else None,
                )
                response_data = internal_error.to_dict()
                response_data["error"]["correlation_id"] = correlation_id
                return JSONResponse(status_code=500, content=response_data)

            finally:
                # CRITICAL: SESSION_CONTEXT cleanup
                from app.database import clear_dome_session_context

                clear_dome_session_context()

        return async_wrapper if hasattr(func, "__await__") else sync_wrapper

    # Support both @unified_error_handler and @unified_error_handler() syntax
    if func is not None:
        return decorator(func)
    return decorator


__all__ = [
    "APIError",
    "ValidationError",
    "AuthenticationError",
    "AuthorizationError",
    "BusinessLogicError",
    "ResourceNotFoundError",
    "ErrorCodeEnum",
    "ErrorLogger",
    "error_logger",
    "PiiMasker",
    "mask_pii",
    "unified_error_handler",
]
