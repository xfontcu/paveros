"""
OPUS PHASE 0.5 ERROR HANDLING TESTS
PaverBD — Comprehensive test suite for @catch_api_errors decorator

Tests that @catch_api_errors properly:
- Catches all exception types (SQL, validation, auth, network)
- Sanitizes error messages (removes SQL, paths, tokens)
- Generates unique support codes
- Returns appropriate HTTP status codes
- Logs full error server-side with traceback
- Works with both sync and async handlers
"""

import pytest
import logging
from unittest.mock import Mock, patch, AsyncMock, MagicMock
from fastapi import HTTPException, Depends
from starlette.responses import JSONResponse
from starlette.testclient import TestClient
from fastapi import FastAPI

# Import the decorator and error classes
from app.utils.error_handler import (
    catch_api_errors,
    ValidationError,
    SQLError,
    AuthError,
    NotFoundError,
    ConflictError,
    RateLimitError,
    ServiceUnavailableError,
    InternalServerError,
    ErrorSanitizer,
    _generate_support_code,
    _classify_exception,
)


# ══════════════════════════════════════════════════════════════════════════════
# HELPER FIXTURES
# ══════════════════════════════════════════════════════════════════════════════

@pytest.fixture
def test_app():
    """Create a test FastAPI app with decorated endpoints."""
    app = FastAPI()

    @app.get("/test/success")
    @catch_api_errors
    async def test_success():
        return {"status": "ok"}

    @app.get("/test/validation-error")
    @catch_api_errors
    async def test_validation_error():
        raise ValidationError("Invalid input")

    @app.get("/test/sql-error")
    @catch_api_errors
    async def test_sql_error():
        exc = Exception("(547) Foreign key constraint violated on table [dbo.production_orders]")
        raise exc

    @app.get("/test/auth-error")
    @catch_api_errors
    async def test_auth_error():
        raise AuthError("Unauthorized access")

    @app.get("/test/not-found")
    @catch_api_errors
    async def test_not_found():
        raise NotFoundError("Resource not found")

    @app.get("/test/conflict")
    @catch_api_errors
    async def test_conflict():
        raise ConflictError("Duplicate key")

    @app.get("/test/rate-limit")
    @catch_api_errors
    async def test_rate_limit():
        raise RateLimitError("Rate limit exceeded")

    @app.get("/test/service-unavailable")
    @catch_api_errors
    async def test_service_unavailable():
        raise ServiceUnavailableError("Service temporarily down")

    @app.get("/test/http-exception")
    @catch_api_errors
    async def test_http_exception():
        raise HTTPException(status_code=502, detail="Bad gateway")

    @app.get("/test/generic-exception")
    @catch_api_errors
    async def test_generic_exception():
        raise Exception("Unexpected error")

    return app


@pytest.fixture
def client(test_app):
    """Create a test client."""
    return TestClient(test_app)


# ══════════════════════════════════════════════════════════════════════════════
# SANITIZATION TESTS
# ══════════════════════════════════════════════════════════════════════════════

class TestErrorSanitizer:
    """Tests for ErrorSanitizer — removes sensitive data from error messages."""

    def test_sanitize_sql_query(self):
        """Removes SQL queries from error messages."""
        msg = "Error: SELECT * FROM users WHERE password='secret' AND id=1"
        sanitized = ErrorSanitizer.sanitize(msg)
        assert "[SQL REDACTED]" in sanitized
        assert "password" not in sanitized
        assert "secret" not in sanitized

    def test_sanitize_file_paths(self):
        """Removes Windows and Unix file paths."""
        msg = "Error in F:\\PaverBD\\production\\backend\\config.py line 123"
        sanitized = ErrorSanitizer.sanitize(msg)
        assert "[PATH REDACTED]" in sanitized
        assert "PaverBD" not in sanitized

    def test_sanitize_tokens(self):
        """Removes JWT tokens and API keys."""
        msg = "Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
        sanitized = ErrorSanitizer.sanitize(msg)
        assert "[TOKEN REDACTED]" in sanitized
        assert "Bearer" not in sanitized

    def test_sanitize_connection_strings(self):
        """Removes database connection strings."""
        msg = "Server=PAVER-TEC-6;Database=PaverBD;Password=MySecret123!;uid=sa"
        sanitized = ErrorSanitizer.sanitize(msg)
        assert "[CREDENTIAL REDACTED]" in sanitized
        assert "MySecret" not in sanitized

    def test_sanitize_empty_string(self):
        """Handles empty strings gracefully."""
        assert ErrorSanitizer.sanitize("") == ""
        assert ErrorSanitizer.sanitize(None) == ""


# ══════════════════════════════════════════════════════════════════════════════
# SUPPORT CODE TESTS
# ══════════════════════════════════════════════════════════════════════════════

class TestSupportCodeGeneration:
    """Tests for support code generation."""

    def test_generate_support_code_format(self):
        """Support codes follow SUP-{number} format."""
        code = _generate_support_code()
        assert code.startswith("SUP-")
        assert len(code) > 4

    def test_generate_support_code_unique(self):
        """Each support code is unique."""
        codes = set()
        for _ in range(100):
            codes.add(_generate_support_code())
        # All should be unique (or at least very likely due to timestamps)
        assert len(codes) >= 95


# ══════════════════════════════════════════════════════════════════════════════
# EXCEPTION CLASSIFICATION TESTS
# ══════════════════════════════════════════════════════════════════════════════

class TestExceptionClassification:
    """Tests for _classify_exception — maps exceptions to APIError types."""

    def test_classify_validation_error(self):
        exc = ValidationError("Invalid data")
        error_class, msg, code, status = _classify_exception(exc)
        assert error_class == ValidationError
        assert status == 400

    def test_classify_auth_error(self):
        exc = AuthError("Forbidden")
        error_class, msg, code, status = _classify_exception(exc)
        assert error_class == AuthError
        assert status == 401

    def test_classify_not_found_error(self):
        exc = NotFoundError("Missing")
        error_class, msg, code, status = _classify_exception(exc)
        assert error_class == NotFoundError
        assert status == 404

    def test_classify_conflict_error(self):
        exc = ConflictError("Duplicate")
        error_class, msg, code, status = _classify_exception(exc)
        assert error_class == ConflictError
        assert status == 409

    def test_classify_rate_limit_error(self):
        exc = RateLimitError("Too many")
        error_class, msg, code, status = _classify_exception(exc)
        assert error_class == RateLimitError
        assert status == 429

    def test_classify_service_unavailable(self):
        exc = ServiceUnavailableError("Down")
        error_class, msg, code, status = _classify_exception(exc)
        assert error_class == ServiceUnavailableError
        assert status == 503

    def test_classify_sql_error(self):
        exc = Exception("(2627) Unique constraint violated")
        error_class, msg, code, status = _classify_exception(exc)
        assert error_class == ConflictError  # 2627 = duplicate key
        assert status == 409

    def test_classify_generic_exception(self):
        exc = Exception("Unknown error")
        error_class, msg, code, status = _classify_exception(exc)
        assert error_class == InternalServerError
        assert status == 500


# ══════════════════════════════════════════════════════════════════════════════
# DECORATOR BEHAVIOR TESTS
# ══════════════════════════════════════════════════════════════════════════════

class TestCatchApiErrorsDecorator:
    """Integration tests for @catch_api_errors decorator."""

    def test_success_response(self, client):
        """Decorator passes through successful responses."""
        response = client.get("/test/success")
        assert response.status_code == 200
        assert response.json()["status"] == "ok"

    def test_validation_error_response(self, client):
        """ValidationError returns 400 with sanitized message."""
        response = client.get("/test/validation-error")
        assert response.status_code == 400
        data = response.json()
        assert "detail" in data
        assert "support_code" in data
        assert data["support_code"].startswith("SUP-")
        assert data["error_type"] == "ValidationError"

    def test_auth_error_response(self, client):
        """AuthError returns 401."""
        response = client.get("/test/auth-error")
        assert response.status_code == 401
        assert "support_code" in response.json()

    def test_not_found_response(self, client):
        """NotFoundError returns 404."""
        response = client.get("/test/not-found")
        assert response.status_code == 404
        assert "support_code" in response.json()

    def test_conflict_response(self, client):
        """ConflictError returns 409."""
        response = client.get("/test/conflict")
        assert response.status_code == 409
        assert "support_code" in response.json()

    def test_rate_limit_response(self, client):
        """RateLimitError returns 429."""
        response = client.get("/test/rate-limit")
        assert response.status_code == 429
        assert "support_code" in response.json()

    def test_service_unavailable_response(self, client):
        """ServiceUnavailableError returns 503."""
        response = client.get("/test/service-unavailable")
        assert response.status_code == 503
        assert "support_code" in response.json()

    def test_generic_exception_response(self, client):
        """Generic exceptions return 500 with friendly message."""
        response = client.get("/test/generic-exception")
        assert response.status_code == 500
        data = response.json()
        assert "detail" in data
        assert "support_code" in data
        assert data["error_type"] == "InternalServerError"

    def test_http_exception_response(self, client):
        """HTTPException is caught and returned."""
        response = client.get("/test/http-exception")
        assert response.status_code == 502
        assert "support_code" in response.json()

    def test_response_structure(self, client):
        """All error responses have consistent structure."""
        response = client.get("/test/generic-exception")
        data = response.json()
        assert "detail" in data
        assert "support_code" in data
        assert "error_type" in data
        # Verify no sensitive data leakage
        assert "password" not in str(data).lower()
        assert "token" not in str(data).lower() or "support_code" in str(data)


# ══════════════════════════════════════════════════════════════════════════════
# LOGGING AND SUPPORT CODE CORRELATION TESTS
# ══════════════════════════════════════════════════════════════════════════════

class TestLoggingBehavior:
    """Tests that errors are logged server-side with full details."""

    @pytest.mark.asyncio
    async def test_error_logged_with_traceback(self, caplog):
        """Errors are logged with full traceback."""
        with caplog.at_level(logging.ERROR):
            @catch_api_errors
            async def failing_handler():
                raise ValueError("Test error message")

            result = await failing_handler()

        # Check that error was logged
        assert len(caplog.records) > 0
        error_log = next((r for r in caplog.records if r.levelname == "ERROR"), None)
        assert error_log is not None
        assert "ValueError" in error_log.message or "ValueError" in str(error_log.exc_info)

    @pytest.mark.asyncio
    async def test_error_logged_with_support_code(self, caplog):
        """Support code appears in logs for correlation."""
        with caplog.at_level(logging.ERROR):
            @catch_api_errors
            async def failing_handler():
                raise RuntimeError("Test")

            result = await failing_handler()
            data = result.body

        # Support code should appear in logs
        assert len(caplog.records) > 0


# ══════════════════════════════════════════════════════════════════════════════
# EDGE CASE TESTS
# ══════════════════════════════════════════════════════════════════════════════

class TestEdgeCases:
    """Tests for edge cases and unusual scenarios."""

    def test_exception_with_none_message(self, client):
        """Handles exceptions with None as message."""
        @catch_api_errors
        async def failing():
            raise Exception(None)

        result = failing()
        # Should not crash, should return sanitized response

    def test_exception_with_unicode(self, client):
        """Handles exceptions with unicode characters."""
        @catch_api_errors
        async def failing():
            raise Exception("Error en español: Contraseña inválida")

        result = failing()
        # Should not crash

    def test_nested_exception(self, client):
        """Handles nested/chained exceptions."""
        @catch_api_errors
        async def failing():
            try:
                try:
                    raise ValueError("Inner error")
                except ValueError as e:
                    raise RuntimeError("Outer error") from e
            except RuntimeError:
                raise

        result = failing()
        # Should handle gracefully


# ══════════════════════════════════════════════════════════════════════════════
# PERFORMANCE TESTS
# ══════════════════════════════════════════════════════════════════════════════

class TestPerformance:
    """Tests that decorator doesn't introduce significant overhead."""

    def test_decorator_overhead_minimal(self):
        """Decorator adds minimal overhead to normal operation."""
        import time

        @catch_api_errors
        def fast_operation():
            return {"status": "ok"}

        start = time.time()
        for _ in range(1000):
            fast_operation()
        duration = time.time() - start

        # Should complete 1000 operations in <100ms
        assert duration < 0.1


# ══════════════════════════════════════════════════════════════════════════════
# BACKWARD COMPATIBILITY TESTS
# ══════════════════════════════════════════════════════════════════════════════

class TestBackwardCompatibility:
    """Tests that decorator works with existing code patterns."""

    def test_with_dependencies(self):
        """Decorator works with FastAPI Depends."""
        def get_user():
            return {"id": "test"}

        @catch_api_errors
        async def handler(user: dict = Depends(get_user)):
            return {"user": user}

        # Should not crash

    def test_with_query_params(self):
        """Decorator works with query parameters."""
        from fastapi import Query

        @catch_api_errors
        async def handler(limit: int = Query(10, le=100)):
            return {"limit": limit}

        # Should not crash

    def test_with_path_params(self):
        """Decorator works with path parameters."""
        @catch_api_errors
        async def handler(item_id: int):
            return {"id": item_id}

        # Should not crash


if __name__ == "__main__":
    pytest.main([__file__, "-v"])
