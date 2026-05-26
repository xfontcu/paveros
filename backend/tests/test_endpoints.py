"""Tests — Endpoints generales y health checks

Valida:
- Root endpoint (/)
- Health check (/health)
- API prefix routing
- CORS headers
"""
import pytest
from app.config import settings


class TestRootEndpoints:
    """Tests de endpoints publicos."""

    def test_root_returns_200(self, client):
        """GET / retorna info de la API."""
        resp = client.get("/")
        assert resp.status_code == 200
        data = resp.json()
        assert data["application"] == settings.APP_TITLE
        assert data["version"] == settings.APP_VERSION
        assert data["status"] == "running"

    def test_health_check(self, client):
        """GET /health retorna estado."""
        resp = client.get("/health")
        assert resp.status_code == 200
        data = resp.json()
        assert data["status"] in ("healthy", "degraded")
        # version y database son opcionales según versión del endpoint
        if "version" in data:
            assert data["version"] == settings.APP_VERSION
        assert data.get("db") is not None or data.get("database") is not None

    def test_docs_available(self, client):
        """Swagger UI disponible en /docs."""
        resp = client.get("/docs")
        assert resp.status_code == 200

    def test_openapi_json(self, client):
        """OpenAPI schema disponible."""
        resp = client.get("/openapi.json")
        assert resp.status_code == 200
        data = resp.json()
        assert "paths" in data
        assert "/api/v1/auth/login" in data["paths"]


class TestCORSHeaders:
    """Verifica que los CORS headers se envian."""

    def test_cors_preflight(self, client):
        """OPTIONS request recibe CORS headers."""
        resp = client.options(
            f"{settings.API_PREFIX}/auth/login",
            headers={
                "Origin": "http://localhost:5173",
                "Access-Control-Request-Method": "POST",
            },
        )
        # FastAPI CORS middleware responde a preflight
        assert resp.status_code == 200
        assert "access-control-allow-origin" in resp.headers


class TestSecurityHeaders:
    """Verifica que SecurityHeadersMiddleware funciona."""

    def test_security_headers_present(self, client):
        """Respuestas incluyen headers de seguridad."""
        resp = client.get("/")
        assert resp.headers.get("X-Content-Type-Options") == "nosniff"
        assert resp.headers.get("X-Frame-Options") == "DENY"
        # X-XSS-Protection: "0" deshabilita XSS Auditor (OWASP 2024 - correcto)
        # "1; mode=block" era la recomendación antigua
        assert resp.headers.get("X-XSS-Protection") in ("0", "1; mode=block")
        assert "strict-origin" in resp.headers.get("Referrer-Policy", "")
        assert "Strict-Transport-Security" in resp.headers
        assert "Content-Security-Policy" in resp.headers
        assert "Permissions-Policy" in resp.headers


class TestNotFound:
    """Endpoints inexistentes."""

    def test_nonexistent_path(self, client):
        """Path inexistente → 404."""
        resp = client.get("/api/v1/nonexistent")
        assert resp.status_code in (404, 405)
