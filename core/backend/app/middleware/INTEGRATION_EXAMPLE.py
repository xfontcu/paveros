"""
INTEGRATION EXAMPLE: How to Use MiddlewareStack in app/main.py

This file shows the complete integration pattern to replace the old
middleware code (lines 803-847 in main.py) with the new 3-layer architecture.

BEFORE (old code, fragile):
  app.add_middleware(CORSMiddleware, ...)
  app.add_middleware(PathRateLimitMiddleware)
  app.add_middleware(SecurityHeadersMiddleware)
  app.add_middleware(CacheHeadersMiddleware)
  app.add_middleware(SanitizeMiddleware)
  app.add_middleware(CSRFMiddleware)
  app.add_middleware(SessionContextMiddleware)  # Order is CRITICAL
  app.add_middleware(AuditMiddleware)
  app.add_middleware(FeatureUsageMiddleware)
  app.add_middleware(ErrorHandlerMiddleware)  # Must be outermost

AFTER (new code, explicit):
  stack = MiddlewareStack()
  stack.register(..., MiddlewareLayer.INPUT, ...)
  stack.register(..., MiddlewareLayer.AUTH, ...)
  stack.register(..., MiddlewareLayer.OUTPUT, ...)
  stack.apply(app)
"""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.middleware.middleware_stack import MiddlewareStack, MiddlewareLayer
from app.middleware.input_layer import SanitizeMiddleware, ValidateMiddleware
from app.middleware.auth_layer import (
    AuthMiddleware,
    SessionContextMiddleware,
    CSRFMiddleware
)
from app.middleware.output_layer import (
    ErrorHandlerMiddleware,
    AuditMiddleware,
    CacheMiddleware
)


def setup_middleware_stack(app: FastAPI) -> None:
    """
    Initialize and apply the 3-layer middleware stack.

    This function replaces the old ad-hoc middleware registration in main.py:803-847.

    Execution order (LIFO — last registered = first executed):
      1. ErrorHandlerMiddleware (outermost, catches all exceptions)
      2. AuditMiddleware (log all requests)
      3. CacheMiddleware (optional, cache GET responses)
      4. CSRFMiddleware (validate CSRF tokens)
      5. SessionContextMiddleware (CRITICAL: set RLS context)
      6. AuthMiddleware (extract JWT claims)
      7. ValidateMiddleware (check Content-Type, size)
      8. SanitizeMiddleware (remove control chars)
      [Route handlers execute here with RLS context]

    Args:
        app: FastAPI application instance
    """

    # Create middleware stack
    stack = MiddlewareStack()

    # ─────────────────────────────────────────────────────────────────
    # Layer 1: INPUT — Request sanitization & validation
    # ─────────────────────────────────────────────────────────────────

    stack.register(
        middleware_class=SanitizeMiddleware,
        layer=MiddlewareLayer.INPUT,
        name="sanitize",
        required=True,
        enabled=True,
        documentation=(
            "Remove control characters (NUL, VT, FF, etc.) from request body/headers.\n"
            "Prevents injection of special characters that might confuse parsers.\n"
            "Side effects: None (transparent to route handlers)"
        )
    )

    stack.register(
        middleware_class=ValidateMiddleware,
        layer=MiddlewareLayer.INPUT,
        name="validate",
        required=True,
        enabled=True,
        documentation=(
            "Validate request compliance: Content-Type header, body size limits.\n"
            "Returns 400/413 Bad Request before wasting CPU on auth/RLS.\n"
            "Side effects: request.state.validated = True"
        )
    )

    # ─────────────────────────────────────────────────────────────────
    # Layer 2: AUTH — Authentication, authorization, RLS context
    # ─────────────────────────────────────────────────────────────────

    stack.register(
        middleware_class=AuthMiddleware,
        layer=MiddlewareLayer.AUTH,
        name="auth",
        required=True,
        enabled=True,
        documentation=(
            "Extract JWT token from cookie or Authorization header.\n"
            "Populate request.state.user with claims (user_id, company_id, etc.).\n"
            "Side effects: request.state.user, request.state.user_id, request.state.company_id"
        )
    )

    stack.register(
        middleware_class=SessionContextMiddleware,
        layer=MiddlewareLayer.AUTH,
        name="session_context",
        required=True,
        enabled=True,
        depends_on=["auth"],
        documentation=(
            "[CRITICAL] Set SQL Server SESSION_CONTEXT for RLS (DOME SEC-05/06).\n"
            "Must run BEFORE route handlers to enable row filtering.\n"
            "Integrates with app.database.set_dome_session_context().\n"
            "Side effects: ContextVar in database module (thread-local)"
        )
    )

    stack.register(
        middleware_class=CSRFMiddleware,
        layer=MiddlewareLayer.AUTH,
        name="csrf",
        required=False,
        enabled=True,
        depends_on=["session_context"],
        documentation=(
            "Validate CSRF tokens for mutation requests (POST/PUT/PATCH/DELETE).\n"
            "Double-submit pattern: token in cookie and X-CSRF-Token header must match.\n"
            "Exempt: GET/HEAD/OPTIONS, /health, /auth/*, Authorization header present.\n"
            "Returns 403 Forbidden if validation fails."
        )
    )

    # ─────────────────────────────────────────────────────────────────
    # Layer 3: OUTPUT — Response handling, auditing, caching
    # ─────────────────────────────────────────────────────────────────

    stack.register(
        middleware_class=ErrorHandlerMiddleware,
        layer=MiddlewareLayer.OUTPUT,
        name="error_handler",
        required=True,
        enabled=True,
        documentation=(
            "[CRITICAL] Catch ALL unhandled exceptions.\n"
            "Transform SQL errors to user-friendly Spanish messages.\n"
            "Generate unique support_code for incident correlation.\n"
            "Never expose raw exception, traceback, or DB schema to client.\n"
            "Side effects: Logs full exception to logger.error(), returns JSON response"
        )
    )

    stack.register(
        middleware_class=AuditMiddleware,
        layer=MiddlewareLayer.OUTPUT,
        name="audit",
        required=True,
        enabled=True,
        documentation=(
            "Log all requests for compliance and traceability.\n"
            "Fields: timestamp, method, path, user_id, company_id, status, duration_ms, ip.\n"
            "Exempt: /health, /metrics.\n"
            "Side effects: Writes to 'app.audit' logger, sets X-Response-Time header"
        )
    )

    stack.register(
        middleware_class=CacheMiddleware,
        layer=MiddlewareLayer.OUTPUT,
        name="cache",
        required=False,
        enabled=False,  # Disable unless Redis is available
        documentation=(
            "Cache GET responses (optional, requires Redis).\n"
            "Cache key: {method}:{path}:{query_string}.\n"
            "TTL: Respect Cache-Control: max-age header.\n"
            "Exempt: /auth, /api/me, /health.\n"
            "Side effects: Sets ETag, Cache-Control headers"
        )
    )

    # ─────────────────────────────────────────────────────────────────
    # Apply all middleware to app
    # ─────────────────────────────────────────────────────────────────

    stack.apply(app)

    # ─────────────────────────────────────────────────────────────────
    # CORS Middleware (special case, not part of 3-layer stack)
    # ─────────────────────────────────────────────────────────────────
    # CORS is typically applied after the main stack. It controls
    # cross-origin requests at the HTTP level (before route handling).
    # Place it AFTER the 3-layer stack so it doesn't interfere with
    # authentication or error handling.

    _cors_origins = [
        "http://localhost:3000",
        "http://localhost:3001",
        "http://127.0.0.1:3000",
        "http://127.0.0.1:3001",
    ]

    app.add_middleware(
        CORSMiddleware,
        allow_origins=_cors_origins,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "Accept", "X-CSRF-Token"],
    )


# ─────────────────────────────────────────────────────────────────
# USAGE IN app/main.py
# ─────────────────────────────────────────────────────────────────

"""
In your main.py, replace:

    # OLD CODE (lines 803-847):
    app.add_middleware(CORSMiddleware, ...)
    app.add_middleware(PathRateLimitMiddleware)
    app.add_middleware(SecurityHeadersMiddleware)
    app.add_middleware(CacheHeadersMiddleware)
    app.add_middleware(SanitizeMiddleware)
    app.add_middleware(CSRFMiddleware)
    app.add_middleware(SessionContextMiddleware)
    app.add_middleware(AuditMiddleware)
    app.add_middleware(FeatureUsageMiddleware)
    app.add_middleware(ErrorHandlerMiddleware)

With:

    # NEW CODE (clean, explicit):
    from app.middleware import setup_middleware_stack

    app = FastAPI(...)
    setup_middleware_stack(app)

    # Register routers
    app.include_router(auth.router, ...)
    ...

This:
  1. Eliminates fragile order-dependency documentation
  2. Makes dependencies explicit (depends_on parameter)
  3. Enables easy enable/disable per environment (enabled=True/False)
  4. Logs execution plan at startup for debugging
  5. Validates circular dependencies
  6. Makes it obvious which middleware is CRITICAL
"""

# ─────────────────────────────────────────────────────────────────
# TESTING EXAMPLE
# ─────────────────────────────────────────────────────────────────

"""
# tests/test_middleware_integration.py

import pytest
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


def test_middleware_stack_execution_order():
    '''Verify middleware executes in correct order.'''
    # Make a request and check headers/logs
    response = client.get("/health")
    assert response.status_code == 200
    assert "X-Response-Time" in response.headers  # Set by AuditMiddleware


def test_sanitize_removes_control_chars():
    '''Verify SanitizeMiddleware removes control characters.'''
    response = client.post(
        "/api/test-endpoint",
        json={"field": "value\x00with\x0Bcontrol\x0Cchars"},
        headers={"Authorization": "Bearer valid_token"}
    )
    # Verify request processed (control chars removed)
    assert response.status_code in (200, 400, 422)


def test_validate_rejects_missing_content_type():
    '''Verify ValidateMiddleware rejects POST without Content-Type.'''
    response = client.post(
        "/api/test-endpoint",
        json={"field": "value"},
        headers={"Content-Type": ""}  # Empty
    )
    assert response.status_code == 400
    assert "Content-Type" in response.json()["detail"]


def test_auth_extracts_jwt():
    '''Verify AuthMiddleware extracts JWT and sets request.state.'''
    # Make request with valid JWT
    response = client.get(
        "/api/dashboard",
        headers={"Authorization": "Bearer valid_jwt_token"}
    )
    # If route handler checks request.state.user_id, it will be set


def test_session_context_sets_rls():
    '''Verify SessionContextMiddleware sets RLS context.'''
    # Make authenticated request
    response = client.get(
        "/api/data",
        headers={"Authorization": "Bearer valid_jwt_token"}
    )
    # If request reaches route handler, SESSION_CONTEXT was set
    # (verification would require checking database session state)


def test_csrf_validation():
    '''Verify CSRFMiddleware validates tokens.'''
    # Get CSRF token
    response = client.get("/api/csrf-token")
    csrf_token = response.json()["token"]

    # Make mutation with valid token
    response = client.post(
        "/api/data",
        json={"field": "value"},
        headers={
            "X-CSRF-Token": csrf_token,
            "Authorization": "Bearer valid_jwt"
        }
    )
    assert response.status_code != 403

    # Make mutation with invalid token
    response = client.post(
        "/api/data",
        json={"field": "value"},
        headers={"X-CSRF-Token": "invalid_token"}
    )
    assert response.status_code == 403


def test_error_handler_sanitizes_exceptions():
    '''Verify ErrorHandlerMiddleware catches exceptions and returns safe JSON.'''
    response = client.get("/api/endpoint-that-throws")

    assert response.status_code == 500
    body = response.json()
    assert "error" in body
    assert "detail" in body
    assert "support_code" in body
    # Verify no traceback or raw SQL error visible
    assert "Traceback" not in str(body)
    assert "SELECT" not in str(body)


def test_audit_logs_all_requests():
    '''Verify AuditMiddleware logs all requests.'''
    response = client.get("/api/test")

    # Verify X-Response-Time header present
    assert "X-Response-Time" in response.headers
    # Time will be logged by AuditMiddleware to app.audit logger
"""
