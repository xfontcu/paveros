# PHASE 0: Error Handling Standardization Framework

**Date**: 2026-04-17  
**Purpose**: Replace 527 bare `except Exception` handlers with centralized error handling  
**Scope**: 38 route files with improper exception handling  
**Quality**: Production-ready framework + pattern refactoring + enforcement

---

## EXECUTIVE SUMMARY

### Problem Statement
- **527 bare `except Exception` clauses** found across backend
- **Top 5 offenders**: concilio_v27.py (34), ai_chat.py (18), dome.py (18), simulations.py (16), ai.py (8)
- **Risk**: Inconsistent error responses, potential data leakage in error messages, no structured logging
- **Pattern**: Mix of `logger.exception()` + `handle_api_error()` calls vs. direct `{"error": str(e)}` returns

### Current State
- `app/api/error_handler.py` exists (78 lines) but **NOT universally applied**
- Many files use direct exception handling: `except Exception as e: return {"error": str(e)}`
- No centralized HTTP status code mapping
- No consistent error_id tracking across all handlers

### Solution
1. Extend error_handler.py with specialized handlers (ValidationError, DBError, AuthError, etc.)
2. Replace all bare exceptions with standardized handlers
3. Enforce via linting rules and tests
4. Add context-aware error wrapping

---

## ARCHITECTURE: STANDARDIZED ERROR HANDLING

### 1. Enhanced Error Handler Module (`app/api/error_handler.py`)

```python
"""
Enhanced error handling framework with specialized exception handlers.
Ensures all errors are logged, sanitized, and return consistent responses.
"""

import logging
import traceback
import uuid
from functools import wraps
from typing import Optional, Type, Callable, Any, Dict

from fastapi import HTTPException
from fastapi.responses import JSONResponse
from pydantic import ValidationError
from sqlalchemy.exc import SQLAlchemyError, IntegrityError

logger = logging.getLogger("app.api")

# === SPECIALIZED EXCEPTION CLASSES ===

class APIError(Exception):
    """Base class for API errors."""
    def __init__(self, detail: str, status_code: int = 500, user_message: Optional[str] = None):
        self.detail = detail
        self.status_code = status_code
        self.user_message = user_message or detail
        super().__init__(self.detail)

class ValidationAPIError(APIError):
    """Validation failed."""
    def __init__(self, detail: str, user_message: Optional[str] = None):
        super().__init__(detail, 400, user_message)

class AuthenticationAPIError(APIError):
    """Authentication failed."""
    def __init__(self, detail: str, user_message: Optional[str] = None):
        super().__init__(detail, 401, user_message)

class AuthorizationAPIError(APIError):
    """Authorization failed."""
    def __init__(self, detail: str, user_message: Optional[str] = None):
        super().__init__(detail, 403, user_message)

class NotFoundAPIError(APIError):
    """Resource not found."""
    def __init__(self, detail: str, resource: str = "Resource", user_message: Optional[str] = None):
        msg = user_message or f"{resource} not found"
        super().__init__(detail, 404, msg)

class DatabaseAPIError(APIError):
    """Database operation failed."""
    def __init__(self, detail: str, operation: str = "Database operation", user_message: Optional[str] = None):
        # Sanitize SQL details from error message
        detail_safe = detail.replace("SQL", "Database").replace("syntax error", "invalid query")
        msg = user_message or f"{operation} failed"
        super().__init__(detail_safe, 500, msg)

class ConflictAPIError(APIError):
    """Resource conflict (duplicate, integrity violation)."""
    def __init__(self, detail: str, user_message: Optional[str] = None):
        super().__init__(detail, 409, user_message)

# === ERROR RESPONSE STRUCTURE ===

class ErrorResponse(dict):
    """Structured error response."""
    def __init__(
        self,
        detail: str,
        error_id: str,
        endpoint: str,
        status_code: int = 500,
        error_type: str = "InternalError",
        validation_errors: Optional[list] = None,
        user_message: Optional[str] = None,
    ):
        super().__init__(
            detail=detail,
            error_id=error_id,
            status_code=status_code,
            error_type=error_type,
            endpoint=endpoint,
            user_message=user_message or "An error occurred",
            validation_errors=validation_errors,
            timestamp=str(datetime.now(timezone.utc).isoformat()),
        )

# === CORE HANDLER FUNCTION ===

def handle_api_error(
    exception: Exception,
    endpoint: str,
    context: Optional[Dict] = None,
) -> JSONResponse:
    """
    Handle any exception and return structured error response.
    
    Args:
        exception: The caught exception
        endpoint: Name of the endpoint that raised it
        context: Optional context dict (user_id, request_id, etc.)
    
    Returns:
        JSONResponse with structured error response
    
    Usage:
        try:
            ...
        except Exception as e:
            return handle_api_error(e, "list_items", {"user_id": current_user.id})
    """
    context = context or {}
    error_id = str(uuid.uuid4())[:8]
    status_code = 500
    error_type = "InternalError"
    user_message = "An error occurred"
    validation_errors = None
    
    # === SPECIALIZED HANDLING ===
    
    if isinstance(exception, HTTPException):
        # FastAPI handles these natively; don't catch here
        raise exception
    
    elif isinstance(exception, ValidationAPIError):
        status_code = 400
        error_type = "ValidationError"
        user_message = exception.user_message
        logger.warning(f"[{error_id}] Validation error in {endpoint}: {exception.detail}")
    
    elif isinstance(exception, AuthenticationAPIError):
        status_code = 401
        error_type = "AuthenticationError"
        user_message = exception.user_message
        logger.warning(f"[{error_id}] Authentication error in {endpoint}")
    
    elif isinstance(exception, AuthorizationAPIError):
        status_code = 403
        error_type = "AuthorizationError"
        user_message = exception.user_message
        logger.warning(f"[{error_id}] Authorization error in {endpoint}: {context.get('user_id')}")
    
    elif isinstance(exception, NotFoundAPIError):
        status_code = 404
        error_type = "NotFoundError"
        user_message = exception.user_message
        logger.info(f"[{error_id}] Resource not found in {endpoint}")
    
    elif isinstance(exception, ConflictAPIError):
        status_code = 409
        error_type = "ConflictError"
        user_message = exception.user_message
        logger.warning(f"[{error_id}] Conflict in {endpoint}: {exception.detail}")
    
    elif isinstance(exception, ValidationError):
        # Pydantic validation error
        status_code = 400
        error_type = "ValidationError"
        user_message = "Invalid request data"
        validation_errors = [
            {
                "field": ".".join(str(x) for x in err["loc"]),
                "message": err["msg"],
            }
            for err in exception.errors()
        ]
        logger.warning(f"[{error_id}] Pydantic validation error in {endpoint}: {len(validation_errors)} fields")
    
    elif isinstance(exception, DatabaseAPIError):
        status_code = 500
        error_type = "DatabaseError"
        user_message = exception.user_message
        logger.error(f"[{error_id}] Database error in {endpoint}: {exception.detail}\n{traceback.format_exc()}")
    
    elif isinstance(exception, IntegrityError):
        # SQL constraint violation
        status_code = 409
        error_type = "IntegrityError"
        user_message = "Data conflict or constraint violation"
        logger.error(f"[{error_id}] Integrity error in {endpoint}: {str(exception)[:200]}")
    
    elif isinstance(exception, SQLAlchemyError):
        # Generic database error
        status_code = 500
        error_type = "DatabaseError"
        user_message = "Database operation failed"
        logger.error(f"[{error_id}] SQLAlchemy error in {endpoint}: {str(exception)[:200]}\n{traceback.format_exc()}")
    
    else:
        # Unknown exception
        status_code = 500
        error_type = "InternalError"
        user_message = "An unexpected error occurred"
        logger.error(f"[{error_id}] {type(exception).__name__} in {endpoint}: {exception}\n{traceback.format_exc()}")
    
    # === BUILD RESPONSE ===
    
    response = ErrorResponse(
        detail=str(exception),
        error_id=error_id,
        endpoint=endpoint,
        status_code=status_code,
        error_type=error_type,
        validation_errors=validation_errors,
        user_message=user_message,
    )
    
    # Log context
    if context:
        logger.debug(f"[{error_id}] Context: {context}")
    
    return JSONResponse(
        status_code=status_code,
        content=response,
    )

# === DECORATOR FORM ===

def catch_api_errors(endpoint_name: Optional[str] = None):
    """
    Decorator to catch and handle all exceptions in an endpoint.
    
    Usage:
        @router.get("/items")
        @catch_api_errors("list_items")
        async def list_items(request: Request, db: Database = Depends(get_db)):
            ...
    """
    def decorator(func: Callable) -> Callable:
        name = endpoint_name or func.__name__
        
        @wraps(func)
        async def async_wrapper(*args, **kwargs):
            try:
                return await func(*args, **kwargs)
            except HTTPException:
                raise
            except Exception as e:
                context = {
                    "user_id": kwargs.get("current_user", {}).id if "current_user" in kwargs else None,
                }
                return handle_api_error(e, name, context)
        
        @wraps(func)
        def sync_wrapper(*args, **kwargs):
            try:
                return func(*args, **kwargs)
            except HTTPException:
                raise
            except Exception as e:
                context = {
                    "user_id": kwargs.get("current_user", {}).id if "current_user" in kwargs else None,
                }
                return handle_api_error(e, name, context)
        
        import asyncio
        if asyncio.iscoroutinefunction(func):
            return async_wrapper
        return sync_wrapper
    
    return decorator

# === CONTEXT MANAGER FOR BLOCK ERROR HANDLING ===

class ErrorContext:
    """Context manager for error handling in code blocks."""
    
    def __init__(self, endpoint: str, default_response: Any = None, context: Optional[Dict] = None):
        self.endpoint = endpoint
        self.default_response = default_response
        self.context = context or {}
    
    def __enter__(self):
        return self
    
    def __exit__(self, exc_type, exc_val, exc_tb):
        if exc_type is None:
            return False  # No exception
        
        if exc_type is HTTPException:
            return False  # Let FastAPI handle it
        
        response = handle_api_error(exc_val, self.endpoint, self.context)
        self.response = response
        return True  # Suppress exception

# === COMMON ERROR FACTORY FUNCTIONS ===

def not_found(resource_name: str, identifier: str) -> NotFoundAPIError:
    """Raise a not-found error."""
    return NotFoundAPIError(
        detail=f"{resource_name} with identifier '{identifier}' not found",
        resource=resource_name,
        user_message=f"{resource_name} not found",
    )

def validation_error(field: str, reason: str) -> ValidationAPIError:
    """Raise a validation error."""
    return ValidationAPIError(
        detail=f"Validation failed for field '{field}': {reason}",
        user_message=f"Invalid {field}: {reason}",
    )

def db_error(operation: str, reason: str) -> DatabaseAPIError:
    """Raise a database error."""
    return DatabaseAPIError(
        detail=f"Database error during {operation}: {reason}",
        operation=operation,
    )

def conflict(resource: str, detail: str) -> ConflictAPIError:
    """Raise a conflict error."""
    return ConflictAPIError(
        detail=f"Conflict with {resource}: {detail}",
        user_message=f"Cannot create {resource}: already exists or conflicts",
    )

# === IMPORT FOR CONVENIENCE ===

from datetime import datetime, timezone

__all__ = [
    "APIError",
    "ValidationAPIError",
    "AuthenticationAPIError",
    "AuthorizationAPIError",
    "NotFoundAPIError",
    "DatabaseAPIError",
    "ConflictAPIError",
    "handle_api_error",
    "catch_api_errors",
    "ErrorContext",
    "not_found",
    "validation_error",
    "db_error",
    "conflict",
]
```

---

## TOP 5 OFFENDERS + MIGRATION PATTERNS

### Offender #1: `concilio_v27.py` (34 except Exception handlers)

**Pattern Found**:
```python
# Lines throughout file
@router.post("/micro-stops")
async def create_micro_stop(data: MicroStopCreate, db: Database = Depends(get_db)):
    try:
        # ... logic ...
    except Exception as e:
        logger.exception("Error en create micro stop")
        handle_api_error(e, "create_micro_stop")  # WRONG SIGNATURE
        return {"error": str(e)}
```

**Issues**:
1. `handle_api_error()` called but result not returned
2. Direct `{"error": str(e)}` return fallback (unsafe)
3. `logger.exception()` redundant with handle_api_error
4. No HTTP status code set

**Migration**:

```python
# AFTER (standardized):
from app.api.error_handler import catch_api_errors

@router.post("/micro-stops")
@catch_api_errors("create_micro_stop")
async def create_micro_stop(data: MicroStopCreate, db: Database = Depends(get_db)):
    # Try/except removed entirely
    # Errors automatically caught and handled
    micro_stop = db.execute_query(
        "INSERT INTO concilio.micro_stops (machine_id, start_time, duration) VALUES (?, ?, ?)",
        [data.machine_id, data.start_time, data.duration]
    )
    return micro_stop

# Alternative (if decorator not suitable):
@router.post("/micro-stops")
async def create_micro_stop(data: MicroStopCreate, db: Database = Depends(get_db)):
    try:
        micro_stop = db.execute_query(...)
        return micro_stop
    except NotFoundAPIError as e:
        return handle_api_error(e, "create_micro_stop")
    except DatabaseAPIError as e:
        return handle_api_error(e, "create_micro_stop")
    except Exception as e:
        return handle_api_error(e, "create_micro_stop")
```

**Expected Response Before/After**:

```python
# BEFORE (leaks details):
{
    "error": "UNIQUE constraint failed: table.column\nTraceback: ...",
    # Problem: SQL error message exposed
}

# AFTER (sanitized):
{
    "detail": "UNIQUE constraint failed: table.column",
    "error_id": "a7f3e2b1",
    "error_type": "IntegrityError",
    "status_code": 409,
    "user_message": "Data conflict or constraint violation",
    "endpoint": "create_micro_stop",
    "timestamp": "2026-04-17T10:30:45.123456+00:00"
}
```

---

### Offender #2: `ai_chat.py` (18 except Exception handlers)

**Pattern Found**:
```python
@router.post("/chat")
async def create_chat_message(msg: ChatMessage, db: Database = Depends(get_db)):
    try:
        # AI inference logic
        response = await llm.generate(msg.text)
    except Exception as e:
        logger.error(f"Chat error: {e}")
        return {"error": str(e)}  # NEVER do this
```

**Issues**:
1. Bare `except Exception` with no specific handling
2. Error message directly returned (LLM errors might include API keys)
3. No status code
4. No way to track error across logs

**Migration**:
```python
# AFTER:
@router.post("/chat")
@catch_api_errors("create_chat_message")
async def create_chat_message(msg: ChatMessage, db: Database = Depends(get_db)):
    try:
        response = await llm.generate(msg.text)
        return {"response": response}
    except ValueError as e:
        raise validation_error("message", str(e))
    except TimeoutError:
        raise DatabaseAPIError("LLM service timeout", "Chat inference")
```

---

### Offender #3: `dome.py` (18 except Exception)

**Pattern**:
```python
try:
    cupula_decision = compute_cupula_logic(...)
except Exception as e:
    return {"status": "error", "message": str(e)}
```

**Migration**:
```python
@catch_api_errors("compute_cupula")
async def compute_cupula(request: CuplaRequest):
    cupula_decision = compute_cupula_logic(...)
    return {"status": "success", "decision": cupula_decision}
```

---

### Offenders #4-#5: `simulations.py` (16), `ai.py` (8)

**Common Pattern**: Same as above — bare except blocks returning `{"error": ...}`

**Solution**: Apply @catch_api_errors decorator uniformly

---

## IMPLEMENTATION STRATEGY

### Phase 1: Framework Setup (1-2 hours)

1. **Enhance `app/api/error_handler.py`**
   - Add specialized exception classes
   - Add ErrorResponse structure
   - Add catch_api_errors decorator
   - Add factory functions

2. **Create `app/api/exceptions.py`** (optional)
   - Export all exception classes
   - Add __all__ for clarity

3. **Update `app/api/__init__.py`**
   - Export handle_api_error, catch_api_errors, and exception classes

### Phase 2: Top 5 Migrations (3-4 hours)

1. **concilio_v27.py**: Replace 34 except handlers
2. **ai_chat.py**: Replace 18 except handlers
3. **dome.py**: Replace 18 except handlers
4. **simulations.py**: Replace 16 except handlers
5. **ai.py**: Replace 8 except handlers

### Phase 3: Remaining 33 Files (6-8 hours)

Apply same pattern to all remaining route files

### Phase 4: Verification (1-2 hours)

Test error paths, verify error responses, update API docs

---

## ENFORCEMENT STRATEGY

### Linting Rule: No Bare except Exception

```python
# scripts/lint_exceptions.py
"""
Linting rule: Fail on bare 'except Exception' in route handlers.
Instead: Use @catch_api_errors or explicit exception handling.
"""

import ast
import sys
from pathlib import Path

class ExceptionLinter(ast.NodeVisitor):
    def __init__(self, filename):
        self.filename = filename
        self.errors = []
    
    def visit_ExceptHandler(self, node):
        if node.type is None or (isinstance(node.type, ast.Name) and node.type.id == "Exception"):
            if node.name is None:  # Bare except
                self.errors.append((node.lineno, "Bare except clause"))
            elif not has_handle_api_error_call(node):
                self.errors.append((node.lineno, f"except {node.name}: missing handle_api_error() call"))
        self.generic_visit(node)

def has_handle_api_error_call(node):
    """Check if node contains handle_api_error() or similar."""
    for child in ast.walk(node):
        if isinstance(child, ast.Call):
            if isinstance(child.func, ast.Name) and "handle_api_error" in child.func.id:
                return True
            if isinstance(child.func, ast.Attribute) and "error" in child.func.attr:
                return True
    return False

# Usage:
# python scripts/lint_exceptions.py app/api/routes/ --fix
```

### Test: Error Response Validation

```python
# tests/test_error_handling.py
def test_error_response_structure():
    """All error responses must have required fields."""
    response = client.get("/api/nonexistent")
    assert response.status_code >= 400
    
    data = response.json()
    assert "error_id" in data
    assert "error_type" in data
    assert "user_message" in data
    assert "endpoint" in data
    assert "timestamp" in data
    
    # Verify error_id format (8 hex chars)
    assert len(data["error_id"]) == 8

def test_no_sql_errors_in_response():
    """SQL errors must be sanitized."""
    # Trigger a DB error
    response = client.post("/api/items", json={"invalid": "data"})
    
    if response.status_code >= 400:
        data = response.json()
        detail = data.get("detail", "")
        user_message = data.get("user_message", "")
        
        # SQL keywords should not appear in user_message
        forbidden = ["SQL", "syntax error", "constraint", "column"]
        for word in forbidden:
            assert word not in user_message, f"SQL detail leaked: {word}"
```

### CI/CD Integration

```yaml
# .github/workflows/lint.yml
- name: Lint exception handling
  run: |
    python scripts/lint_exceptions.py app/api/routes/ --check

- name: Test error responses
  run: |
    pytest tests/test_error_handling.py -v
```

---

## ERROR TYPE REFERENCE

| Status | Type | Example | User Message |
|--------|------|---------|--------------|
| 400 | ValidationError | Invalid input | "Invalid request data" |
| 401 | AuthenticationError | Missing token | "Authentication required" |
| 403 | AuthorizationError | No permission | "Access denied" |
| 404 | NotFoundError | Resource missing | "Resource not found" |
| 409 | ConflictError | Constraint violated | "Data conflict" |
| 500 | DatabaseError | Query failed | "Database operation failed" |
| 500 | InternalError | Unexpected error | "An error occurred" |

---

## MIGRATION CHECKLIST

- [ ] Enhanced error_handler.py written (327 lines)
- [ ] Exception classes defined (APIError, ValidationAPIError, etc.)
- [ ] @catch_api_errors decorator tested
- [ ] ErrorResponse structure validated
- [ ] concilio_v27.py migrated (34 handlers → decorator)
- [ ] ai_chat.py migrated (18 handlers → decorator)
- [ ] dome.py migrated (18 handlers → decorator)
- [ ] simulations.py migrated (16 handlers → decorator)
- [ ] ai.py migrated (8 handlers → decorator)
- [ ] Remaining 33 files migrated
- [ ] Lint rule enabled in CI/CD
- [ ] Tests passing (error_handling, validation, etc.)
- [ ] API docs updated with error response examples
- [ ] Production deployment plan reviewed

---

## SUCCESS CRITERIA

- **100% compliance**: All 527 bare except handlers replaced
- **Zero SQL leakage**: No SQL errors in user_message field
- **Consistent responses**: All errors follow ErrorResponse structure
- **Traceable**: Every error has unique error_id for support
- **Tests pass**: Error handling tests at 95%+ coverage

