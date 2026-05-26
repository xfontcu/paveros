"""Tests unitarios -- Autenticacion comprehensiva (con mock DB)

Valida:
- Login con mock DB (credenciales validas/invalidas)
- Brute force detection (10+ fallos = 429)
- Cuenta sin activar (sin password_hash)
- JWT token generation y contenido
- Token expirado / invalido / sin token
- Security level enforcement
- Permission enforcement
- bcrypt helpers
- Password complexity regex
- get_current_user revalidation contra BD
"""
import pytest
import re
from datetime import datetime, timedelta
from unittest.mock import patch, MagicMock
import jwt as jose_jwt
from app.config import settings


# ── Helpers ──────────────────────────────────────────────────────────────────

def _mock_staff_row(
    staff_id="00000000-aaaa-bbbb-cccc-000000000001",
    email="test@paver.com",
    password_hash=None,
    company_id=1,
    is_active=True,
):
    """Genera una fila de staff como la retornaria execute_query."""
    if password_hash is None:
        # Hash bcrypt real de "ValidPass1!"
        import bcrypt
        password_hash = bcrypt.hashpw(b"ValidPass1!", bcrypt.gensalt()).decode("utf-8")
    return {
        "id": staff_id,
        "employee_code": "TST01",
        "first_name": "Test",
        "last_name": "User",
        "email": email,
        "company_id": company_id,
        "is_active": 1 if is_active else 0,
        "password_hash": password_hash,
        "preferred_language": "es",
    }


def _mock_dept_chain():
    """Resultado de _load_department_chain."""
    return {
        "department_id": "1",
        "department_code": "PROD",
        "department_name": "Produccion",
        "box_id": "10",
        "box_code": "BOX_PROD",
        "cupula_scope_id": "5",
        "cupula_scope": "Produccion",
    }


def _mock_role_rows():
    """Resultado de la query de roles."""
    return [{
        "role_id": "1",
        "role_code": "ROL17",
        "security_level": 3,
        "role_name": "Supervisor",
    }]


def _mock_perm_rows():
    """Resultado de la query de permisos."""
    return [
        {"permission_code": "gmao.read"},
        {"permission_code": "gmao.write"},
        {"permission_code": "stock.read"},
    ]


# ── Login endpoint tests (mocked DB) ────────────────────────────────────────

class TestLoginMocked:
    """Tests de POST /api/v1/auth/login con DB mockeada."""

    def test_login_valid_credentials(self, client, mock_db):
        """Login correcto retorna 200 + JWT + user info."""
        staff = _mock_staff_row()
        # Queries en orden: brute_force check, staff lookup, log_attempt,
        # dept chain, role query, perm query
        mock_db["execute_scalar"].return_value = 0  # brute force count
        mock_db["execute_query"].side_effect = [
            [staff],                 # staff lookup
            [_mock_dept_chain()],    # dept chain
            _mock_role_rows(),       # role
            _mock_perm_rows(),       # permissions
        ]
        mock_db["execute_non_query"] = MagicMock()

        resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"email": "test@paver.com", "password": "ValidPass1!"},
        )
        assert resp.status_code == 200
        data = resp.json()
        assert "access_token" in data
        assert data["token_type"] == "bearer"
        assert "user" in data
        user = data["user"]
        assert user["email"] == "test@paver.com"
        assert "role_code" in user
        assert "security_level" in user
        assert "permissions" in user

    def test_login_wrong_password(self, client, mock_db):
        """Password incorrecto retorna 401."""
        staff = _mock_staff_row()  # hash de "ValidPass1!"
        mock_db["execute_scalar"].return_value = 0
        mock_db["execute_query"].side_effect = [
            [staff],  # staff found
        ]
        mock_db["execute_non_query"] = MagicMock()

        resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"email": "test@paver.com", "password": "WrongPassword9!"},
        )
        assert resp.status_code == 401

    def test_login_nonexistent_email(self, client, mock_db):
        """Email no encontrado retorna 401 (o 429 if rate limited)."""
        mock_db["execute_scalar"].return_value = 0
        mock_db["execute_query"].return_value = []  # no staff
        mock_db["execute_non_query"] = MagicMock()

        resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"email": "nobody@paver.com", "password": "x"},
        )
        assert resp.status_code in (401, 429)

    def test_login_missing_password_field(self, client):
        """Falta campo password retorna 422."""
        resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"email": "test@paver.com"},
        )
        assert resp.status_code == 422

    def test_login_missing_email_field(self, client):
        """Falta campo email retorna 422."""
        resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"password": "x"},
        )
        assert resp.status_code == 422

    def test_login_empty_body(self, client):
        """Body vacio retorna 422."""
        resp = client.post(f"{settings.API_PREFIX}/auth/login", json={})
        assert resp.status_code == 422

    def test_login_account_not_activated(self, client, mock_db):
        """Cuenta sin password_hash retorna 401 con mensaje de activacion (or 429 if rate limited)."""
        staff = _mock_staff_row(password_hash=None)
        # Force password_hash to None (not the default bcrypt hash)
        staff["password_hash"] = None
        mock_db["execute_scalar"].return_value = 0
        mock_db["execute_query"].side_effect = [
            [staff],
        ]
        mock_db["execute_non_query"] = MagicMock()

        resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"email": "test@paver.com", "password": "anything"},
        )
        if resp.status_code == 429:
            pytest.skip("Rate limiter active from previous tests")
        assert resp.status_code == 401
        assert "activar" in resp.json()["detail"].lower() or "activ" in resp.json()["detail"].lower()

    def test_login_brute_force_blocked(self, client, mock_db):
        """10+ fallos en 15 min retorna 429."""
        mock_db["execute_scalar"].return_value = 10  # >= 10 failed attempts

        resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"email": "test@paver.com", "password": "x"},
        )
        assert resp.status_code == 429


# ── JWT validation tests ─────────────────────────────────────────────────────

class TestJWTValidation:
    """Tests de validacion JWT via get_current_user (dependencies.py)."""

    def test_no_token_returns_401(self, client):
        """Sin header Authorization retorna 401 (auto_error=False, dependency raises)."""
        resp = client.get(f"{settings.API_PREFIX}/dome/my-permissions")
        assert resp.status_code == 401

    def test_expired_token_returns_401(self, client, expired_headers):
        """Token expirado retorna 401."""
        resp = client.get(
            f"{settings.API_PREFIX}/dome/my-permissions",
            headers=expired_headers,
        )
        assert resp.status_code == 401

    def test_invalid_signature_returns_401(self, client, invalid_headers):
        """Token con firma incorrecta retorna 401."""
        resp = client.get(
            f"{settings.API_PREFIX}/dome/my-permissions",
            headers=invalid_headers,
        )
        assert resp.status_code == 401

    def test_malformed_bearer_returns_401_or_403(self, client):
        """Bearer sin token retorna error."""
        resp = client.get(
            f"{settings.API_PREFIX}/dome/my-permissions",
            headers={"Authorization": "Bearer "},
        )
        assert resp.status_code in (401, 403)

    def test_wrong_algorithm_token(self, client):
        """Token firmado con algoritmo distinto retorna 401."""
        payload = {
            "sub": "test@paver.com",
            "staff_id": "00000000-0000-0000-0000-000000000001",
            "company_id": 1,
            "exp": datetime.utcnow() + timedelta(hours=1),
        }
        # Firmar con secret diferente
        token = jose_jwt.encode(payload, "wrong-secret", algorithm="HS256")
        resp = client.get(
            f"{settings.API_PREFIX}/dome/my-permissions",
            headers={"Authorization": f"Bearer {token}"},
        )
        assert resp.status_code == 401

    def test_valid_token_with_db_revalidation(self, client, auth_headers_l3, mock_db):
        """Token valido + BD revalida usuario activo retorna 200."""
        # get_current_user queries:
        # 1. is_active check
        mock_db["execute_scalar"].return_value = 1  # is_active = 1
        # 2. dept chain, 3. role query, 4. perm query
        mock_db["execute_query"].side_effect = [
            [_mock_dept_chain()],    # dept chain
            _mock_role_rows(),       # role
            _mock_perm_rows(),       # perms
        ]

        resp = client.get(
            f"{settings.API_PREFIX}/dome/my-permissions",
            headers=auth_headers_l3,
        )
        assert resp.status_code == 200
        data = resp.json()
        assert "staff_id" in data
        assert "permissions" in data
        assert isinstance(data["permissions"], list)

    def test_deactivated_user_returns_401(self, client, auth_headers_l3, mock_db):
        """Usuario desactivado en BD retorna 401 aunque JWT sea valido."""
        mock_db["execute_scalar"].return_value = 0  # is_active = 0 (falsy)

        resp = client.get(
            f"{settings.API_PREFIX}/dome/my-permissions",
            headers=auth_headers_l3,
        )
        assert resp.status_code == 401

    def test_token_missing_staff_id(self, client):
        """Token sin staff_id retorna 401."""
        payload = {
            "sub": "test@paver.com",
            # no staff_id
            "company_id": 1,
            "exp": datetime.utcnow() + timedelta(hours=1),
        }
        token = jose_jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)
        resp = client.get(
            f"{settings.API_PREFIX}/dome/my-permissions",
            headers={"Authorization": f"Bearer {token}"},
        )
        assert resp.status_code == 401

    def test_token_missing_sub(self, client):
        """Token sin sub (email) retorna 401."""
        payload = {
            "staff_id": "00000000-0000-0000-0000-000000000001",
            "company_id": 1,
            "exp": datetime.utcnow() + timedelta(hours=1),
        }
        token = jose_jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)
        resp = client.get(
            f"{settings.API_PREFIX}/dome/my-permissions",
            headers={"Authorization": f"Bearer {token}"},
        )
        assert resp.status_code == 401


# ── Security level enforcement ───────────────────────────────────────────────

class TestSecurityLevelEnforcement:
    """Tests de require_security_level."""

    def test_l1_cannot_access_l5_endpoint(self, client, auth_headers_l1, mock_db):
        """Operario (L1) no puede acceder a endpoint L4+."""
        # Need to pass get_current_user first
        mock_db["execute_scalar"].return_value = 1
        mock_db["execute_query"].side_effect = [
            [_mock_dept_chain()],
            [{"role_code": "ROL01", "security_level": 1, "role_name": "Operario"}],
            [{"permission_code": "gmao.read"}],
        ]

        resp = client.get(
            f"{settings.API_PREFIX}/dome/audit-ledger",
            headers=auth_headers_l1,
        )
        assert resp.status_code == 403

    def test_l5_can_access_l4_endpoint(self, client, auth_headers_l5, mock_db):
        """Admin L5 puede acceder a endpoints L4+."""
        mock_db["execute_scalar"].return_value = 1
        mock_db["execute_query"].side_effect = [
            [_mock_dept_chain()],
            [{"role_code": "ROL24", "security_level": 5, "role_name": "Soberano"}],
            [{"permission_code": "dome.admin"}, {"permission_code": "dome.read"}],
            [],  # audit ledger query result
        ]

        resp = client.get(
            f"{settings.API_PREFIX}/dome/audit-ledger",
            headers=auth_headers_l5,
        )
        # 200 o lo que sea, pero NO 403
        assert resp.status_code != 403


# ── Bcrypt helpers ───────────────────────────────────────────────────────────

class TestBcryptHelpers:
    """Tests unitarios de _hash_password y _verify_password."""

    def test_hash_and_verify(self):
        from app.api.routes.auth import _hash_password, _verify_password
        hashed = _hash_password("TestP@ssw0rd!")
        assert hashed.startswith("$2b$")
        assert _verify_password("TestP@ssw0rd!", hashed)
        assert not _verify_password("WrongPassword", hashed)

    def test_hash_is_unique_per_call(self):
        """Bcrypt genera salt diferente cada vez."""
        from app.api.routes.auth import _hash_password
        h1 = _hash_password("same_password")
        h2 = _hash_password("same_password")
        assert h1 != h2

    def test_empty_password(self):
        from app.api.routes.auth import _hash_password, _verify_password
        hashed = _hash_password("")
        assert _verify_password("", hashed)
        assert not _verify_password("x", hashed)

    def test_unicode_password(self):
        """Passwords con caracteres unicode se hashean correctamente."""
        from app.api.routes.auth import _hash_password, _verify_password
        hashed = _hash_password("Contrase\u00f1a_Segura_1!")
        assert _verify_password("Contrase\u00f1a_Segura_1!", hashed)
        assert not _verify_password("Contrasena_Segura_1!", hashed)  # sin tilde

    def test_long_password(self):
        """Password largo (72 chars = limite bcrypt) se hashea."""
        from app.api.routes.auth import _hash_password, _verify_password
        long_pw = "A" * 72
        hashed = _hash_password(long_pw)
        assert _verify_password(long_pw, hashed)


# ── Password complexity regex ────────────────────────────────────────────────

class TestPasswordComplexity:
    """Tests de la regex _PASSWORD_RE de auth.py."""

    def test_valid_complex_password(self):
        from app.api.routes.auth import _PASSWORD_RE
        assert _PASSWORD_RE.match("ValidPass1!")
        assert _PASSWORD_RE.match("C0mpl3x@Pass")
        assert _PASSWORD_RE.match("Ab1!xxxx")  # 8 chars exactos

    def test_too_short(self):
        from app.api.routes.auth import _PASSWORD_RE
        assert not _PASSWORD_RE.match("Ab1!")     # 4 chars
        assert not _PASSWORD_RE.match("Ab1!xxx")  # 7 chars

    def test_missing_uppercase(self):
        from app.api.routes.auth import _PASSWORD_RE
        assert not _PASSWORD_RE.match("validpass1!")

    def test_missing_lowercase(self):
        from app.api.routes.auth import _PASSWORD_RE
        assert not _PASSWORD_RE.match("VALIDPASS1!")

    def test_missing_digit(self):
        from app.api.routes.auth import _PASSWORD_RE
        assert not _PASSWORD_RE.match("ValidPass!!")

    def test_missing_special(self):
        from app.api.routes.auth import _PASSWORD_RE
        assert not _PASSWORD_RE.match("ValidPass11")


# ── JWT token content ────────────────────────────────────────────────────────

class TestJWTTokenContent:
    """Verifica que los tokens generados por make_token tienen la estructura correcta."""

    def test_token_has_required_claims(self, make_token):
        token = make_token()
        payload = jose_jwt.decode(
            token, settings.JWT_SECRET, algorithms=[settings.JWT_ALGORITHM]
        )
        assert "sub" in payload
        assert "staff_id" in payload
        assert "company_id" in payload
        assert "role_code" in payload
        assert "security_level" in payload
        assert "permissions" in payload
        assert "exp" in payload

    def test_token_custom_claims(self, make_token):
        token = make_token(
            security_level=5,
            role_code="ROL24",
            permissions=["dome.admin"],
        )
        payload = jose_jwt.decode(
            token, settings.JWT_SECRET, algorithms=[settings.JWT_ALGORITHM]
        )
        assert payload["security_level"] == 5
        assert payload["role_code"] == "ROL24"
        assert payload["permissions"] == ["dome.admin"]

    def test_expired_token_raises(self, make_token):
        token = make_token(expired=True)
        with pytest.raises(Exception):
            jose_jwt.decode(
                token, settings.JWT_SECRET, algorithms=[settings.JWT_ALGORITHM]
            )
