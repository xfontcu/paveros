"""Tests MFA TOTP (Fase 1). Sin BD: usan dobles de Database.

Cubre:
- Vectores oficiales RFC 6238 (SHA1, 8 dígitos).
- Ventana de tolerancia, anti-replay, formato de código.
- Cifrado del secreto fail-closed.
- Tokens intermedios MFA: scope y tipo.
- Gate de login (challenge / enrolamiento obligatorio / sin MFA).
"""
import sys
import time
import types

import jwt
import pytest
from cryptography.fernet import Fernet

try:
    import pyodbc  # noqa: F401
except ImportError:
    # Solo entornos de desarrollo sin driver ODBC: el módulo se importa pero no se conecta a nada.
    _stub = types.ModuleType("pyodbc")
    _stub.Connection = type("Connection", (), {})  # database.py usa pyodbc.Connection en anotaciones
    _stub.Error = Exception
    sys.modules["pyodbc"] = _stub

from app.config import settings
from app.core import mfa_totp as mt

# Secreto de prueba del RFC 6238: ASCII "12345678901234567890" en base32.
RFC_SECRET_B32 = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"


class FakeDb:
    """Doble mínimo: solo execute_query_no_rls (lo que usa get_active_enrollment)."""

    def __init__(self, enrollment_rows=None):
        self.enrollment_rows = enrollment_rows or []

    def execute_query_no_rls(self, sql, params=None):
        return list(self.enrollment_rows)


# ---------------------------------------------------------------------------
# RFC 6238
# ---------------------------------------------------------------------------

@pytest.mark.parametrize(
    "unix_time, expected_8_digits",
    [
        (59, "94287082"),
        (1111111109, "07081804"),
        (1111111111, "14050471"),
        (1234567890, "89005924"),
        (2000000000, "69279037"),
        (20000000000, "65353130"),
    ],
)
def test_rfc6238_sha1_test_vectors(unix_time, expected_8_digits):
    counter = unix_time // mt.STEP_SECONDS
    assert mt.hotp(RFC_SECRET_B32, counter, digits=8) == expected_8_digits


def test_generate_secret_is_160_bits_base32():
    secret = mt.generate_secret()
    assert len(mt._secret_bytes(secret)) == 20
    assert "=" not in secret


def test_otpauth_uri_contains_parameters():
    uri = mt.otpauth_uri(RFC_SECRET_B32, "persona@ejemplo.test")
    assert uri.startswith("otpauth://totp/")
    assert f"secret={RFC_SECRET_B32}" in uri
    assert "digits=6" in uri and "period=30" in uri and "algorithm=SHA1" in uri


# ---------------------------------------------------------------------------
# Verificación
# ---------------------------------------------------------------------------

def _code_at(unix_time: float) -> str:
    return mt.hotp(RFC_SECRET_B32, mt.current_counter(unix_time))


def test_verify_accepts_current_code():
    now = 1_700_000_000.0
    assert mt.verify_code(RFC_SECRET_B32, _code_at(now), now=now) == mt.current_counter(now)


def test_verify_accepts_one_step_drift_either_direction():
    now = 1_700_000_000.0
    assert mt.verify_code(RFC_SECRET_B32, _code_at(now - 30), now=now) is not None
    assert mt.verify_code(RFC_SECRET_B32, _code_at(now + 30), now=now) is not None


def test_verify_rejects_code_outside_window():
    now = 1_700_000_000.0
    assert mt.verify_code(RFC_SECRET_B32, _code_at(now - 90), now=now) is None


def test_verify_rejects_replay_of_same_counter():
    now = 1_700_000_000.0
    code = _code_at(now)
    counter = mt.verify_code(RFC_SECRET_B32, code, now=now)
    assert mt.verify_code(RFC_SECRET_B32, code, last_counter=counter, now=now) is None


@pytest.mark.parametrize("bad", ["", "12345", "1234567", "abcdef", "12 456", None])
def test_verify_rejects_malformed_codes(bad):
    assert mt.verify_code(RFC_SECRET_B32, bad, now=1_700_000_000.0) is None


def test_wall_clock_path_works():
    # Sin "now" explícito se usa el reloj real; el código actual debe validar.
    code = mt.hotp(RFC_SECRET_B32, mt.current_counter(time.time()))
    assert mt.verify_code(RFC_SECRET_B32, code) is not None


# ---------------------------------------------------------------------------
# Cifrado fail-closed
# ---------------------------------------------------------------------------

def test_encryption_roundtrip(monkeypatch):
    monkeypatch.setattr(settings, "MFA_ENCRYPTION_KEY", Fernet.generate_key().decode())
    enc = mt.encrypt_secret(RFC_SECRET_B32)
    assert RFC_SECRET_B32 not in enc
    assert mt.decrypt_secret(enc) == RFC_SECRET_B32


def test_encryption_refuses_without_key(monkeypatch):
    monkeypatch.setattr(settings, "MFA_ENCRYPTION_KEY", "")
    with pytest.raises(RuntimeError, match="fail-closed"):
        mt.encrypt_secret(RFC_SECRET_B32)


# ---------------------------------------------------------------------------
# Tokens intermedios
# ---------------------------------------------------------------------------

def test_mfa_token_scope_is_enforced():
    token = mt.issue_mfa_token("staff-1", mt.SCOPE_VERIFY)
    assert mt.decode_mfa_token(token, mt.SCOPE_VERIFY)["staff_id"] == "staff-1"
    with pytest.raises(jwt.InvalidTokenError):
        mt.decode_mfa_token(token, mt.SCOPE_ENROLL)


def test_mfa_token_cannot_be_used_as_access_token_claims():
    """El token MFA lleva token_type=mfa: get_current_user lo rechaza (ver dependencies.py)."""
    token = mt.issue_mfa_token("staff-1", mt.SCOPE_VERIFY)
    claims = jwt.decode(token, settings.JWT_SECRET, algorithms=[settings.JWT_ALGORITHM])
    assert claims["token_type"] == mt.MFA_TOKEN_TYPE
    assert claims["token_type"] not in (None, "access")


def test_mfa_token_expires_quickly():
    token = mt.issue_mfa_token("staff-1", mt.SCOPE_VERIFY)
    claims = jwt.decode(token, settings.JWT_SECRET, algorithms=[settings.JWT_ALGORITHM])
    assert claims["exp"] - claims["iat"] == mt.MFA_TOKEN_TTL_MINUTES * 60


def test_issue_rejects_unknown_scope():
    with pytest.raises(ValueError):
        mt.issue_mfa_token("staff-1", "login")


# ---------------------------------------------------------------------------
# Gate de login
# ---------------------------------------------------------------------------

def _gate(db, level, monkeypatch, enabled=True):
    from app.api.routes import auth as auth_routes

    monkeypatch.setattr(settings, "MFA_REQUIRED_MIN_SECURITY_LEVEL", 5)
    monkeypatch.setattr(settings, "MFA_ENABLED", enabled)
    return auth_routes._mfa_gate(db, {"id": "staff-1"}, {"security_level": level})


def test_gate_challenges_user_with_active_enrollment(monkeypatch):
    import json

    db = FakeDb(enrollment_rows=[{"id": "e1", "secret_encrypted": "x", "last_counter": None,
                                  "failed_attempts": 0, "locked_until": None}])
    resp = _gate(db, 1, monkeypatch)
    body = json.loads(resp.body)
    assert resp.status_code == 200
    assert body["mfa_required"] is True
    assert mt.decode_mfa_token(body["mfa_token"], mt.SCOPE_VERIFY)["staff_id"] == "staff-1"


def test_gate_forces_enrollment_for_privileged_role(monkeypatch):
    import json

    resp = _gate(FakeDb(), 5, monkeypatch)
    body = json.loads(resp.body)
    assert resp.status_code == 403
    assert body["code"] == "mfa_enrollment_required"
    assert mt.decode_mfa_token(body["enroll_token"], mt.SCOPE_ENROLL)["staff_id"] == "staff-1"


def test_gate_lets_ordinary_user_through(monkeypatch):
    assert _gate(FakeDb(), 2, monkeypatch) is None


def test_mfa_is_disabled_by_default():
    """Sin MFA_ENABLED en .env el login no cambia: el default de la clase debe ser False."""
    from app.config import Settings

    assert Settings.model_fields["MFA_ENABLED"].default is False
    assert Settings.model_fields["MFA_REQUIRED_MIN_SECURITY_LEVEL"].default == 5
