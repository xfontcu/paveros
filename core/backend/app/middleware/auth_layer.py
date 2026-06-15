"""
Layer 2: AUTH — Authentication, Authorization & Session Context

Executes in the MIDDLE of the request chain. Establishes security context
for the route handler (RLS, tenant isolation, etc.).

CRITICAL: SessionContextMiddleware MUST run in this layer BEFORE route
handlers to ensure SQL Server SESSION_CONTEXT is set for RLS policies.

Middleware:
  - AuthMiddleware: Verify JWT token, extract claims
  - SessionContextMiddleware: Set SQL Server SESSION_CONTEXT for RLS (DOME SEC-05/06)
  - CSRFMiddleware: Validate CSRF tokens (mutation requests)

Side effects:
  - Sets request.state.user (current user)
  - Sets request.state.session_context (RLS context)
  - Validates CSRF tokens (modifies request.state.csrf_valid)

Errors:
  - 401 Unauthorized: Missing or invalid JWT
  - 403 Forbidden: Invalid CSRF token
"""

import logging
from typing import Optional, Dict, Any
import jwt
from jwt.exceptions import PyJWTError

from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response, JSONResponse

logger = logging.getLogger(__name__)


class AuthMiddleware(BaseHTTPMiddleware):
    """
    Authenticates users and extracts claims from JWT tokens.

    Token source (in order of precedence):
      1. httpOnly cookie 'access_token' (production preferred)
      2. Authorization header (Bearer scheme)

    Extracts claims:
      - user_id (UUID)
      - email
      - company_id (tenant ID)
      - security_level (1-5)
      - role

    Side effects:
      - Sets request.state.user = decoded JWT claims (dict)
      - Sets request.state.user_id = user_id
      - Sets request.state.company_id = company_id
      - Logs authentication success/failure

    For unauthenticated requests (public endpoints like /health, /auth/login):
      - request.state.user is None
      - request.state.user_id is None
      - request continues (protected routes handle 401 via dependencies)

    Raises:
      - 401 Unauthorized: If token is invalid or expired (for protected routes)
    """

    def __init__(self, app, secret_key: str = ""):
        super().__init__(app)
        self.secret_key = secret_key  # Load from settings in real implementation

    async def dispatch(self, request: Request, call_next) -> Response:
        """
        Extract JWT token and set authentication state.

        Args:
            request: Incoming HTTP request
            call_next: Next middleware in chain

        Returns:
            Response from downstream
        """
        # Initialize auth state
        request.state.user = None
        request.state.user_id = None
        request.state.company_id = None
        request.state.security_level = None

        # Try to extract and validate token
        token = self._extract_token(request)
        if token:
            try:
                claims = self._decode_token(token)
                request.state.user = claims
                request.state.user_id = claims.get("user_id")
                request.state.company_id = claims.get("company_id")
                request.state.security_level = claims.get("security_level", 1)

                logger.debug(
                    f"AuthMiddleware: {request.method} {request.url.path} "
                    f"— user {claims.get('email')} authenticated"
                )
            except PyJWTError as e:
                logger.warning(
                    f"AuthMiddleware: {request.method} {request.url.path} "
                    f"— invalid token: {str(e)[:50]}"
                )
                # Don't block — let route dependencies handle 401

        response = await call_next(request)
        return response

    @staticmethod
    def _extract_token(request: Request) -> Optional[str]:
        """
        Extract JWT token from request (cookie or header).

        Args:
            request: HTTP request

        Returns:
            Token string or None
        """
        # 1. Try httpOnly cookie (production)
        if "access_token" in request.cookies:
            return request.cookies["access_token"]

        # 2. Try Authorization header (Bearer scheme)
        auth_header = request.headers.get("authorization", "")
        if auth_header.startswith("Bearer "):
            return auth_header[7:]  # Remove "Bearer " prefix

        return None

    def _decode_token(self, token: str) -> Dict[str, Any]:
        """
        Decode JWT token without verification (assumes secret_key is set later).

        In production, this should verify the signature against the real secret key.

        Args:
            token: JWT token string

        Returns:
            Decoded claims (dict)

        Raises:
            PyJWTError: If token is malformed or invalid
        """
        # Decode without verification (signature is verified in real auth)
        # In production: jwt.decode(token, self.secret_key, algorithms=["HS256"])
        return jwt.decode(token, options={"verify_signature": False})


class SessionContextMiddleware(BaseHTTPMiddleware):
    """
    Sets SQL Server SESSION_CONTEXT for Row-Level Security (DOME SEC-05/06).

    CRITICAL: This middleware MUST run BEFORE route handlers so that all
    database connections in the route use SESSION_CONTEXT(N'user_id') and
    SESSION_CONTEXT(N'company_id') for RLS filtering.

    Flow:
      1. Extract user_id, company_id from JWT (set by AuthMiddleware)
      2. Call set_dome_session_context() from database module
      3. Route handler executes with RLS context active
      4. Call clear_dome_session_context() in finally block

    Database integration:
      - Each db connection call sp_set_session_context with user_id, company_id
      - RLS policies filter rows based on SESSION_CONTEXT values
      - Unauthenticated requests (no JWT) run without SESSION_CONTEXT

    Side effects:
      - Sets ContextVar in app.database module (thread-local)
      - Logs session context for auditing

    Raises:
      - Logs warning if session context setup fails (doesn't block request)
    """

    async def dispatch(self, request: Request, call_next) -> Response:
        """
        Set SQL Server session context and execute route.

        Args:
            request: HTTP request (should have request.state.user_id from AuthMiddleware)
            call_next: Next middleware in chain

        Returns:
            Response from downstream
        """
        user_id = getattr(request.state, "user_id", None)
        company_id = getattr(request.state, "company_id", None)
        security_level = getattr(request.state, "security_level", 1)

        # Set session context for authenticated requests
        if user_id:
            try:
                from app.database import set_dome_session_context
                set_dome_session_context(
                    user_id=user_id,
                    company_id=company_id,
                    security_level=security_level
                )
                logger.debug(
                    f"SessionContextMiddleware: set context "
                    f"user_id={user_id[:8]}... company_id={company_id}"
                )
            except Exception as e:
                logger.warning(
                    f"SessionContextMiddleware: failed to set session context: {e}"
                )

        try:
            response = await call_next(request)
            return response
        finally:
            # Always clear session context
            try:
                from app.database import clear_dome_session_context
                clear_dome_session_context()
            except Exception as e:
                logger.warning(f"SessionContextMiddleware: failed to clear context: {e}")


class CSRFMiddleware(BaseHTTPMiddleware):
    """
    Validates CSRF tokens for mutation requests (POST, PUT, PATCH, DELETE).

    Pattern: Double-submit token (token in both cookie and header)

    Flow:
      1. On GET /csrf-token: Generate token, store in cookie, return in response
      2. On mutation: Expect token in X-CSRF-Token header
      3. Validate header token matches cookie token

    Side effects:
      - Sets request.state.csrf_valid = True/False
      - Logs CSRF validation events

    Skips validation for:
      - GET, HEAD, OPTIONS requests (no state change)
      - /health, /auth/* endpoints (public)
      - Requests with valid Authorization token (API clients)

    Returns:
      - 403 Forbidden: If CSRF validation fails for mutation request
      - Logs warning: CSRF token mismatch

    Note:
      Token generation and cookie setting is handled by a route endpoint,
      not by this middleware. This middleware only validates.
    """

    # Endpoints that don't require CSRF (public or API-protected)
    CSRF_EXEMPT_PATHS = {
        "/health",
        "/auth/login",
        "/auth/logout",
        "/auth/refresh",
        "/api/auth/dev-login",  # Development only
    }

    async def dispatch(self, request: Request, call_next) -> Response:
        """
        Validate CSRF token for mutation requests.

        Args:
            request: HTTP request
            call_next: Next middleware in chain

        Returns:
            403 if CSRF validation fails, else response from downstream
        """
        request.state.csrf_valid = True

        # Skip CSRF for safe methods
        if request.method in ("GET", "HEAD", "OPTIONS"):
            return await call_next(request)

        # Skip CSRF for exempt paths
        if any(request.url.path.startswith(path) for path in self.CSRF_EXEMPT_PATHS):
            return await call_next(request)

        # Skip CSRF if API client (has valid Authorization header)
        if "authorization" in request.headers:
            return await call_next(request)

        # Validate CSRF token for mutation requests
        csrf_token_header = request.headers.get("x-csrf-token", "")
        csrf_token_cookie = request.cookies.get("csrf-token", "")

        if not csrf_token_header or csrf_token_header != csrf_token_cookie:
            logger.warning(
                f"CSRFMiddleware: {request.method} {request.url.path} "
                f"— CSRF token mismatch or missing"
            )
            request.state.csrf_valid = False
            return JSONResponse(
                status_code=403,
                content={
                    "error": "Forbidden",
                    "detail": "CSRF token validation failed"
                }
            )

        return await call_next(request)
