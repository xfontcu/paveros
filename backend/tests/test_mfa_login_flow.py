"""Flujo de login con MFA usando dobles de BD (sin SQL Server).

Verifica el refactor de login -> _issue_session y el gate MFA:
- Con MFA_ENABLED=false el login emite sesión exactamente como antes (cookies + TokenResponse).
- Con MFA_ENABLED=true y TOTP activo: challenge sin cookies, sin sesión.
- Con MFA_ENABLED=true, rol privilegiado sin TOTP: 403 mfa_enrollment_required.
- El token intermedio MFA no es aceptado como sesión por get_current_user.
"""
import inspect
import json
import sys
import types

import pytest

try:
    import pyodbc  # noqa: F401
except ImportError:  # entorno de desarrollo sin driver ODBC (ver test_mfa_totp.py)
    _stub = types.ModuleType("pyodbc")
    _stub.Connection = type("Connection", (), {})
    _stub.Error = Exception
    sys.modules["pyodbc"] = _stub

from fastapi import HTTPException
from starlette.requests import Request

from app.api.routes import auth as auth_routes
from app.config import settings
from app.core import mfa_totp as mt

PASSWORD = "clave-de-prueba-123"
STAFF_ID = "11111111-2222-3333-4444-555555555555"


class FakeDb:
    def __init__(self, enrollment=None):
        self.enrollment = enrollment
        self.writes = []

    def execute_query_no_rls(self, sql, params=None):
        if "box00_adn.staff" in sql:
            return [{
                "id": STAFF_ID,
                "employee_code": "E001",
                "first_name": "Ana",
                "last_name": "Prueba",
                "email": "ana@ejemplo.test",
                "company_id": 10,
                "is_active": 1,
                "password_hash": auth_routes._hash_password(PASSWORD),
                "preferred_language": "es",
                "nickname": None,
            }]
        if "mfa_totp_enrollments" in sql:
            return [self.enrollment] if self.enrollment else []
        return []

    def execute_query(self, sql, params=None):
        return []

    def execute_non_query(self, sql, params=None):
        self.writes.append((sql, params))
        return 1


def _request():
    return Request({"type": "http", "headers": [], "client": ("127.0.0.1", 5000)})


def _login(db, response):
    # Desenvolvemos el decorador de rate limit para llamar a la lógica directamente.
    fn = inspect.unwrap(auth_routes.login)
    creds = auth_routes.LoginRequest(email="ana@ejemplo.test", password=PASSWORD)
    return fn(_request(), creds, response, db)


@pytest.fixture
def patched_auth(monkeypatch):
    """Evita las consultas de rol/departamento y el brute-force: no son objeto de este test."""
    monkeypatch.setattr(auth_routes, "_check_brute_force", lambda *a, **k: False)
    monkeypatch.setattr(auth_routes, "_log_login_attempt", lambda *a, **k: None)
    monkeypatch.setattr(auth_routes, "_load_department_chain", lambda *a, **k: {
        "department_id": None, "department_code": None, "department_name": None,
        "box_id": None, "box_code": None, "cupula_scope_id": None, "cupula_scope": None,
    })
    monkeypatch.setattr(auth_routes, "_load_role_and_permissions", lambda *a, **k: {
        "role_code": "ROL01", "role_name": "Lectura", "security_level": 2, "permissions": [],
    })
    return monkeypatch


class _Resp:
    """Doble de Response: registra cookies."""

    def __init__(self):
        self.cookies = {}

    def set_cookie(self, key, value, **kwargs):
        self.cookies[key] = value


def test_login_without_mfa_issues_session_unchanged(patched_auth):
    patched_auth.setattr(settings, "MFA_ENABLED", False)
    resp = _Resp()
    result = _login(FakeDb(), resp)
    assert "access_token" in resp.cookies and "refresh_token" in resp.cookies
    assert result.access_token and result.token_type == "bearer"
    assert result.user["email"] == "ana@ejemplo.test"


def test_login_with_active_totp_returns_challenge_without_session(patched_auth, monkeypatch):
    monkeypatch.setattr(settings, "MFA_ENABLED", True)
    patched_auth.setattr(settings, "MFA_ENABLED", True)
    resp = _Resp()
    db = FakeDb(enrollment={"id": "e1", "secret_encrypted": "x", "last_counter": None,
                            "failed_attempts": 0, "locked_until": None})
    out = _login(db, resp)
    assert resp.cookies == {}, "no debe emitirse sesión antes del segundo factor"
    assert out.status_code == 200
    body = json.loads(out.body)
    assert body["mfa_required"] is True
    assert mt.decode_mfa_token(body["mfa_token"], mt.SCOPE_VERIFY)["staff_id"] == STAFF_ID


def test_privileged_role_without_totp_must_enroll(patched_auth, monkeypatch):
    monkeypatch.setattr(settings, "MFA_ENABLED", True)
    patched_auth.setattr(settings, "MFA_ENABLED", True)
    patched_auth.setattr(auth_routes, "_load_role_and_permissions", lambda *a, **k: {
        "role_code": "ROL24", "role_name": "Admin", "security_level": 5, "permissions": [],
    })
    resp = _Resp()
    out = _login(FakeDb(enrollment=None), resp)
    assert resp.cookies == {}
    assert out.status_code == 403
    body = json.loads(out.body)
    assert body["code"] == "mfa_enrollment_required"
    assert mt.decode_mfa_token(body["enroll_token"], mt.SCOPE_ENROLL)["staff_id"] == STAFF_ID


def test_mfa_token_is_rejected_as_session(monkeypatch):
    """get_current_user debe rechazar un token con token_type=mfa aunque tenga sub y staff_id."""
    import asyncio

    import jwt
    from app.api import dependencies as deps

    token = mt.issue_mfa_token(STAFF_ID, mt.SCOPE_VERIFY)
    req = Request({"type": "http", "headers": [(b"authorization", f"Bearer {token}".encode())],
                   "client": ("127.0.0.1", 5000)})
    with pytest.raises(HTTPException) as exc:
        asyncio.run(deps.get_current_user(req, None))
    assert exc.value.status_code == 401
    assert "sesión" in exc.value.detail


def test_refresh_token_is_rejected_as_session():
    """Antes del cambio, un refresh token (con sub y staff_id) valía como access token."""
    import asyncio
    from datetime import datetime, timedelta, timezone

    import jwt
    from app.api import dependencies as deps

    refresh = jwt.encode({
        "sub": "ana@ejemplo.test", "staff_id": STAFF_ID, "company_id": 10,
        "token_type": "refresh", "exp": datetime.now(timezone.utc) + timedelta(minutes=5),
    }, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)
    req = Request({"type": "http", "headers": [(b"authorization", f"Bearer {refresh}".encode())],
                   "client": ("127.0.0.1", 5000)})
    with pytest.raises(HTTPException) as exc:
        asyncio.run(deps.get_current_user(req, None))
    assert exc.value.status_code == 401
