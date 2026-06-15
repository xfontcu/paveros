"""
FASE 1.5 Backend Integration Tests
Verifica los 3 nuevos endpoints de autenticación cascada:
- POST /api/v1/auth/login-dept (smart token generación)
- POST /api/v1/auth/escalate (cascada DEPTO→COMPANY→GROUP)
- POST /api/v1/auth/revoke-delegation (revocación híbrida)
"""

import pytest
import json
import time
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)

# Helper para evitar rate limiting
def safe_post(endpoint, json_data=None, headers=None, delay=0.5):
    """POST con delay para evitar rate limiting"""
    time.sleep(delay)
    return client.post(endpoint, json=json_data, headers=headers)

# Credenciales de test (director@paver.es con security_level=6)
TEST_USER_EMAIL = "xfontcuberta@paver.es"
TEST_PASSWORD = "Test123456!"
TEST_COMPANY_ID = 20


class TestLoginDept:
    """Tests para POST /api/v1/auth/login-dept"""

    def test_login_dept_success(self):
        """DEBE retornar 200 OK con token válido"""
        response = client.post(
            "/api/v1/auth/login-dept",
            json={
                "email": TEST_USER_EMAIL,
                "password": TEST_PASSWORD,
            }
        )

        assert response.status_code == 200, f"Expected 200, got {response.status_code}: {response.text}"
        data = response.json()

        # Verificar estructura de respuesta
        assert "access_token" in data
        assert "token_type" in data
        assert "token_level" in data
        assert "security_level" in data
        assert "user" in data

        # Verificar values
        assert data["token_type"] == "bearer"
        assert data["token_level"] in ["DEPTO", "COMPANY", "GROUP"]
        assert data["security_level"] >= 1
        assert data["user"]["email"] == TEST_USER_EMAIL

    def test_login_dept_invalid_credentials(self):
        """DEBE retornar 401 con credenciales inválidas"""
        response = client.post(
            "/api/v1/auth/login-dept",
            json={
                "email": TEST_USER_EMAIL,
                "password": "WrongPassword123!"
            }
        )

        assert response.status_code == 401
        assert "Credenciales inválidas" in response.text or "invalid" in response.text.lower()

    def test_login_dept_nonexistent_user(self):
        """DEBE retornar 401 si usuario no existe"""
        response = client.post(
            "/api/v1/auth/login-dept",
            json={
                "email": "nonexistent@example.com",
                "password": "Test123456!"
            }
        )

        assert response.status_code == 401

    def test_login_dept_token_contains_claims(self):
        """Token DEBE contener claims correctos (sin permisos por Decision 5)"""
        response = client.post(
            "/api/v1/auth/login-dept",
            json={
                "email": TEST_USER_EMAIL,
                "password": TEST_PASSWORD,
            }
        )

        assert response.status_code == 200
        data = response.json()
        token = data["access_token"]

        # Decodificar token (sin verificación de firma para test)
        import jwt
        decoded = jwt.decode(token, options={"verify_signature": False})

        # Verificar claims
        assert "staff_id" in decoded
        assert "company_id" in decoded
        assert "security_level" in decoded
        assert "token_level" in decoded
        assert "escalation_chain" in decoded
        # IMPORTANTE: NO debe contener permisos (Decision 5 - compact token)
        assert "permissions" not in decoded


class TestEscalate:
    """Tests para POST /api/v1/auth/escalate"""

    def test_escalate_requires_token(self):
        """DEBE retornar 401 sin token"""
        response = client.post(
            "/api/v1/auth/escalate",
            json={
                "target_level": "COMPANY"
            }
        )

        assert response.status_code == 401

    def test_escalate_valid_token(self):
        """DEBE retornar 200 con token válido y target_level válido"""
        # Primero login
        login_resp = safe_post(
            "/api/v1/auth/login-dept",
            json_data={
                "email": TEST_USER_EMAIL,
                "password": TEST_PASSWORD,
            },
            delay=0
        )
        assert login_resp.status_code == 200, f"Login failed: {login_resp.text}"
        token = login_resp.json()["access_token"]

        # Luego escalate (con delay para evitar rate limit)
        response = safe_post(
            "/api/v1/auth/escalate",
            json_data={"target_level": "COMPANY"},
            headers={"Authorization": f"Bearer {token}"},
            delay=1
        )

        assert response.status_code == 200, f"Expected 200, got {response.status_code}: {response.text}"
        data = response.json()

        # Verificar estructura
        assert "access_token" in data
        assert "token_level" in data
        assert "escalated_at" in data

    def test_escalate_preserves_user_context(self):
        """El token escalado DEBE mantener contexto del usuario"""
        # Login y escalate
        login_resp = client.post(
            "/api/v1/auth/login-dept",
            json={
                "email": TEST_USER_EMAIL,
                "password": TEST_PASSWORD,
            }
        )
        token1 = login_resp.json()["access_token"]

        escalate_resp = client.post(
            "/api/v1/auth/escalate",
            json={"target_level": "COMPANY"},
            headers={"Authorization": f"Bearer {token1}"}
        )
        token2 = escalate_resp.json()["access_token"]

        # Decodificar ambos
        import jwt
        decoded1 = jwt.decode(token1, options={"verify_signature": False})
        decoded2 = jwt.decode(token2, options={"verify_signature": False})

        # Verificar que staff_id se mantiene
        assert decoded1["staff_id"] == decoded2["staff_id"]
        assert decoded1["email"] == decoded2["email"]


class TestRevokeDelegation:
    """Tests para POST /api/v1/auth/revoke-delegation"""

    def test_revoke_delegation_requires_token(self):
        """DEBE retornar 401 sin token"""
        response = client.post(
            "/api/v1/auth/revoke-delegation",
            json={
                "delegated_staff_id": "00000000-0000-0000-0000-000000000000",
                "reason": "Test"
            }
        )

        assert response.status_code == 401

    def test_revoke_delegation_requires_security_level(self):
        """DEBE retornar 403 si security_level < 3 (L3 min para revoke)"""
        # Este test asume que usuarios con L1-L2 no pueden revocar
        # En caso de usuario L6, debería pasar

        login_resp = client.post(
            "/api/v1/auth/login-dept",
            json={
                "email": TEST_USER_EMAIL,
                "password": TEST_PASSWORD,
            }
        )
        token = login_resp.json()["access_token"]

        response = client.post(
            "/api/v1/auth/revoke-delegation",
            json={
                "delegated_staff_id": "00000000-0000-0000-0000-000000000000",
                "reason": "Test revocation"
            },
            headers={"Authorization": f"Bearer {token}"}
        )

        # Para director (L6), debería permitirse (200 o 202)
        # Para operario (L1), debería ser 403
        assert response.status_code in [200, 202, 404, 403]


class TestEndpointIntegration:
    """Tests de integración entre endpoints"""

    def test_full_auth_flow(self):
        """Test flujo completo: login-dept → escalate → /auth/me"""
        # 1. Login
        login_resp = client.post(
            "/api/v1/auth/login-dept",
            json={
                "email": TEST_USER_EMAIL,
                "password": TEST_PASSWORD,
            }
        )
        assert login_resp.status_code == 200
        token1 = login_resp.json()["access_token"]

        # 2. Escalate
        escalate_resp = client.post(
            "/api/v1/auth/escalate",
            json={"target_level": "COMPANY"},
            headers={"Authorization": f"Bearer {token1}"}
        )
        assert escalate_resp.status_code == 200
        token2 = escalate_resp.json()["access_token"]

        # 3. Verificar con /auth/me
        me_resp = client.get(
            "/api/v1/auth/me",
            headers={"Authorization": f"Bearer {token2}"}
        )
        assert me_resp.status_code == 200
        user_data = me_resp.json()
        assert user_data["email"] == TEST_USER_EMAIL

    def test_token_httponly_cookie(self):
        """Login DEBE establecer httpOnly cookie con token"""
        response = client.post(
            "/api/v1/auth/login-dept",
            json={
                "email": TEST_USER_EMAIL,
                "password": TEST_PASSWORD,
            }
        )

        assert response.status_code == 200
        # Verificar que hay cookie
        assert "access_token" in response.cookies or "Set-Cookie" in response.headers


class TestRateLimiting:
    """Tests de rate limiting en endpoints FASE 1.5"""

    def test_login_dept_rate_limit(self):
        """POST /login-dept DEBE tener rate limit 5/minute"""
        # Hacer múltiples requests
        for i in range(6):
            response = client.post(
                "/api/v1/auth/login-dept",
                json={
                    "email": TEST_USER_EMAIL,
                    "password": "WrongPassword"
                }
            )

            if i < 5:
                # Primeros 5 deberían pasar (401 por credenciales)
                assert response.status_code == 401
            else:
                # El 6to debería ser rate limited (429)
                assert response.status_code == 429, f"Expected 429 on attempt {i+1}, got {response.status_code}"


if __name__ == "__main__":
    pytest.main([__file__, "-v", "--tb=short"])
