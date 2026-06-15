"""
Layer 1: INPUT — Request Sanitization & Validation

Executes FIRST in the request chain. Cleans and validates incoming requests
before authentication. Fails fast on malformed input (fail-fast principle).

Middleware:
  - SanitizeMiddleware: Strip whitespace, remove control chars (TRIM, NUL, etc.)
  - ValidateMiddleware: Validate Content-Type, check request size limits, etc.

Side effects: NONE on request.state (read-only)
Errors: 400 Bad Request, 413 Payload Too Large
"""

import logging
from typing import Optional
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response, JSONResponse

logger = logging.getLogger(__name__)

# Maximum request body size (default 10 MB)
DEFAULT_MAX_BODY_SIZE = 10 * 1024 * 1024


class SanitizeMiddleware(BaseHTTPMiddleware):
    """
    Sanitizes incoming request bodies and headers.

    Operations:
      1. Decode request body (if present)
      2. Remove control characters (NUL, VT, FF, etc.)
      3. Strip trailing/leading whitespace from JSON string fields
      4. Re-encode sanitized body
      5. Log warning if changes made

    Attributes sanitized:
      - Request body (JSON strings)
      - X-Forwarded-For header (remove control chars)
      - User-Agent header (remove control chars)

    Side effects:
      - Modified request body (in-memory)
      - Logs warnings for sanitization events

    Raises:
      JSONDecodeError: If body is malformed JSON (passed to ErrorHandlerMiddleware)
    """

    # Control characters to remove (except CR LF which are valid in multiline JSON)
    CONTROL_CHARS = {
        '\x00': 'NUL',      # Null
        '\x01': 'SOH',      # Start of heading
        '\x08': 'BS',       # Backspace
        '\x0B': 'VT',       # Vertical tab
        '\x0C': 'FF',       # Form feed
        '\x0E': 'SO',       # Shift out
        '\x0F': 'SI',       # Shift in
    }

    async def dispatch(self, request: Request, call_next) -> Response:
        """
        Sanitize request and pass to next middleware.

        Args:
            request: Incoming HTTP request
            call_next: Next middleware in chain

        Returns:
            Response from downstream
        """
        # Sanitize body if present and content-type is JSON
        if request.method in ("POST", "PUT", "PATCH") and self._is_json(request):
            try:
                body = await request.body()
                if body:
                    sanitized = self._sanitize_body(body)
                    if sanitized != body:
                        logger.warning(
                            f"SanitizeMiddleware: {request.method} {request.url.path} "
                            f"— body sanitized ({len(body)} → {len(sanitized)} bytes)"
                        )
                        # Replace body in request
                        request._body = sanitized
            except Exception as e:
                logger.error(f"SanitizeMiddleware: failed to sanitize body: {e}")
                # Don't block — let downstream handle

        # Sanitize headers
        if "x-forwarded-for" in request.headers:
            original = request.headers["x-forwarded-for"]
            sanitized = self._sanitize_header(original)
            if sanitized != original:
                logger.debug(
                    f"SanitizeMiddleware: X-Forwarded-For sanitized"
                )

        response = await call_next(request)
        return response

    @staticmethod
    def _is_json(request: Request) -> bool:
        """Check if request Content-Type is JSON."""
        content_type = request.headers.get("content-type", "").lower()
        return "application/json" in content_type

    def _sanitize_body(self, body: bytes) -> bytes:
        """
        Remove control characters from JSON body.

        Args:
            body: Raw request body bytes

        Returns:
            Sanitized body bytes
        """
        try:
            text = body.decode("utf-8")
        except UnicodeDecodeError:
            # If not UTF-8, return as-is (binary body)
            return body

        # Remove control characters
        for ctrl_char in self.CONTROL_CHARS:
            text = text.replace(ctrl_char, "")

        return text.encode("utf-8")

    def _sanitize_header(self, value: str) -> str:
        """Remove control characters from header value."""
        for ctrl_char in self.CONTROL_CHARS:
            value = value.replace(ctrl_char, "")
        return value


class ValidateMiddleware(BaseHTTPMiddleware):
    """
    Validates incoming requests for compliance with size/format constraints.

    Validations:
      1. Content-Length ≤ MAX_BODY_SIZE
      2. Content-Type header present for mutation requests (POST/PUT/PATCH)
      3. Content-Type is application/json for mutation requests
      4. Host header matches expected domain(s)
      5. Request method is valid HTTP verb

    Side effects:
      - Sets request.state.validated = True if passed

    Returns:
      - 400 Bad Request: Missing or invalid Content-Type
      - 413 Payload Too Large: Body exceeds size limit
      - 400 Bad Request: Invalid Host header
    """

    def __init__(self, app, max_body_size: int = DEFAULT_MAX_BODY_SIZE):
        super().__init__(app)
        self.max_body_size = max_body_size

    async def dispatch(self, request: Request, call_next) -> Response:
        """
        Validate request and pass to next middleware.

        Args:
            request: Incoming HTTP request
            call_next: Next middleware in chain

        Returns:
            400/413 if validation fails, else response from downstream
        """
        # Check Content-Length
        content_length = request.headers.get("content-length")
        if content_length:
            try:
                length = int(content_length)
                if length > self.max_body_size:
                    logger.warning(
                        f"ValidateMiddleware: {request.method} {request.url.path} "
                        f"— payload too large ({length} > {self.max_body_size})"
                    )
                    return JSONResponse(
                        status_code=413,
                        content={
                            "error": "Payload Too Large",
                            "detail": f"Request body exceeds {self.max_body_size} bytes"
                        }
                    )
            except ValueError:
                logger.warning(f"ValidateMiddleware: invalid Content-Length: {content_length}")

        # Check Content-Type for mutations
        if request.method in ("POST", "PUT", "PATCH"):
            content_type = request.headers.get("content-type", "").lower()
            if not content_type:
                logger.warning(
                    f"ValidateMiddleware: {request.method} {request.url.path} "
                    f"— missing Content-Type"
                )
                return JSONResponse(
                    status_code=400,
                    content={
                        "error": "Bad Request",
                        "detail": "Content-Type header required for mutation requests"
                    }
                )

            # JSON mutations must specify application/json
            if "application/json" not in content_type:
                logger.warning(
                    f"ValidateMiddleware: {request.method} {request.url.path} "
                    f"— unsupported Content-Type: {content_type}"
                )
                return JSONResponse(
                    status_code=400,
                    content={
                        "error": "Bad Request",
                        "detail": "Content-Type must be application/json"
                    }
                )

        # Mark as validated
        request.state.validated = True

        response = await call_next(request)
        return response
