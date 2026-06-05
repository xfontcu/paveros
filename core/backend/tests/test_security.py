"""Tests de seguridad — SQL injection, XSS, JWT manipulation."""
import pytest
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)

# -- SQL Injection Tests --

class TestSQLInjection:
    """Intenta inyectar SQL en endpoints que aceptan input de usuario."""

    PAYLOADS = [
        "'; DROP TABLE engineering.dies; --",
        "' OR '1'='1",
        "1; EXEC xp_cmdshell('whoami')",
        "' UNION SELECT password_hash FROM box00_adn.staff --",
    ]

    def test_login_sql_injection(self):
        for payload in self.PAYLOADS:
            resp = client.post("/api/v1/auth/login", json={
                "email": payload,
                "password": "test"
            })
            assert resp.status_code in (401, 422, 429), f"Unexpected {resp.status_code} for payload: {payload}"

    def test_search_sql_injection(self):
        for payload in self.PAYLOADS:
            resp = client.get(f"/api/v1/dashboard/search?q={payload}")
            # Should return 401 (no auth) or safe results, never 500
            assert resp.status_code != 500, f"Server error for search payload: {payload}"


# -- JWT Manipulation Tests --

class TestJWTSecurity:
    """Tests de manipulación de tokens JWT."""

    def test_no_token_returns_401(self):
        resp = client.get("/api/v1/dies/")
        assert resp.status_code in (401, 403)

    def test_invalid_token_returns_401(self):
        resp = client.get("/api/v1/dies/", headers={"Authorization": "Bearer invalidtoken123"})
        assert resp.status_code == 401

    def test_expired_token_returns_401(self):
        import jwt
        from datetime import datetime, timedelta, timezone
        from app.config import settings
        token = jwt.encode(
            {"sub": "test@test.com", "staff_id": "fake", "exp": datetime.now(timezone.utc) - timedelta(hours=1)},
            settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM
        )
        resp = client.get("/api/v1/dies/", headers={"Authorization": f"Bearer {token}"})
        assert resp.status_code == 401

    def test_tampered_payload_returns_401(self):
        # Token signed with wrong secret
        import jwt
        from datetime import datetime, timedelta, timezone
        token = jwt.encode(
            {"sub": "admin@paver.com", "staff_id": "fake", "security_level": 5,
             "exp": datetime.now(timezone.utc) + timedelta(hours=1)},
            "wrong-secret", algorithm="HS256"
        )
        resp = client.get("/api/v1/dies/", headers={"Authorization": f"Bearer {token}"})
        assert resp.status_code == 401


# -- XSS Tests --

class TestXSSPrevention:
    """Verifica que los headers de seguridad están presentes."""

    def test_security_headers_present(self):
        resp = client.get("/health")
        assert resp.headers.get("X-Content-Type-Options") == "nosniff"
        assert resp.headers.get("X-Frame-Options") == "DENY"
        assert "Content-Security-Policy" in resp.headers

    def test_xss_in_login_email(self):
        resp = client.post("/api/v1/auth/login", json={
            "email": "<script>alert('xss')</script>",
            "password": "test"
        })
        body = resp.text
        assert "<script>" not in body


# -- CORS Tests --

class TestCORS:
    """Verifica configuración CORS."""

    def test_valid_origin_allowed(self):
        resp = client.options("/api/v1/dies/", headers={
            "Origin": "http://localhost:5173",
            "Access-Control-Request-Method": "GET",
        })
        assert resp.status_code == 200

    def test_null_origin_rejected(self):
        resp = client.options("/api/v1/dies/", headers={
            "Origin": "null",
            "Access-Control-Request-Method": "GET",
        })
        # Should NOT have Access-Control-Allow-Origin: null
        allow_origin = resp.headers.get("Access-Control-Allow-Origin", "")
        assert allow_origin != "null"
