"""MFA TOTP (RFC 6238) para PaverOS.

- HOTP/TOTP con HMAC-SHA1, 6 dígitos, paso de 30 s (compatible con Google Authenticator,
  Microsoft Authenticator, Authy, etc.).
- El secreto se guarda CIFRADO en reposo (Fernet, clave MFA_ENCRYPTION_KEY en .env).
  Sin clave configurada, el enrolamiento se rechaza (fail-closed).
- Protección contra reutilización: un código ya aceptado no vuelve a valer
  (last_counter), y cada código se acepta una sola vez por ventana.
- Tokens intermedios de MFA (token_type="mfa", caducidad 5 min) con scope explícito:
  "verify" (completar login) o "enroll" (registrar TOTP por primera vez).
  Nunca sirven como sesión: get_current_user los rechaza.
"""
from __future__ import annotations

import base64
import hashlib
import hmac
import secrets
import struct
import time
from datetime import datetime, timedelta, timezone
from typing import Any, Optional
from urllib.parse import quote

import jwt
from cryptography.fernet import Fernet

from app.config import settings

DIGITS = 6
STEP_SECONDS = 30
WINDOW_STEPS = 1  # tolerancia de +/-1 paso (deriva de reloj)
MFA_TOKEN_TTL_MINUTES = 5
MFA_TOKEN_TYPE = "mfa"
SCOPE_VERIFY = "verify"
SCOPE_ENROLL = "enroll"


# ---------------------------------------------------------------------------
# RFC 6238 / RFC 4226
# ---------------------------------------------------------------------------

def generate_secret() -> str:
    """Secreto aleatorio de 160 bits en base32 (sin padding)."""
    return base64.b32encode(secrets.token_bytes(20)).decode("ascii").rstrip("=")


def _secret_bytes(secret_b32: str) -> bytes:
    cleaned = secret_b32.strip().replace(" ", "").upper()
    padding = "=" * (-len(cleaned) % 8)
    return base64.b32decode(cleaned + padding)


def hotp(secret_b32: str, counter: int, digits: int = DIGITS) -> str:
    """Código HOTP (RFC 4226) para un contador dado."""
    digest = hmac.new(_secret_bytes(secret_b32), struct.pack(">Q", counter), hashlib.sha1).digest()
    offset = digest[-1] & 0x0F
    value = struct.unpack(">I", digest[offset:offset + 4])[0] & 0x7FFFFFFF
    return str(value % (10 ** digits)).zfill(digits)


def current_counter(now: Optional[float] = None) -> int:
    ts = time.time() if now is None else now
    return int(ts // STEP_SECONDS)


def verify_code(
    secret_b32: str,
    code: str,
    last_counter: Optional[int] = None,
    now: Optional[float] = None,
    window: int = WINDOW_STEPS,
) -> Optional[int]:
    """Valida un código TOTP.

    Devuelve el contador aceptado (para persistir como last_counter) o None.
    Rechaza cualquier contador <= last_counter (anti-replay).
    """
    if not code or len(code) != DIGITS or not code.isdigit():
        return None
    base = current_counter(now)
    accepted: Optional[int] = None
    for delta in range(-window, window + 1):
        counter = base + delta
        if counter < 0:
            continue
        if last_counter is not None and counter <= last_counter:
            continue
        if hmac.compare_digest(hotp(secret_b32, counter), code) and accepted is None:
            accepted = counter
    return accepted


def otpauth_uri(secret_b32: str, account: str, issuer: str = "PaverOS") -> str:
    """URI otpauth:// para generar el QR en la app del usuario."""
    label = quote(f"{issuer}:{account}")
    return (
        f"otpauth://totp/{label}?secret={secret_b32}"
        f"&issuer={quote(issuer)}&algorithm=SHA1&digits={DIGITS}&period={STEP_SECONDS}"
    )


# ---------------------------------------------------------------------------
# Cifrado del secreto en reposo
# ---------------------------------------------------------------------------

def _fernet() -> Fernet:
    key = getattr(settings, "MFA_ENCRYPTION_KEY", "") or ""
    if not key:
        raise RuntimeError("MFA_ENCRYPTION_KEY no configurada: enrolamiento MFA rechazado (fail-closed)")
    return Fernet(key.encode("ascii"))


def encrypt_secret(secret_b32: str) -> str:
    return _fernet().encrypt(secret_b32.encode("ascii")).decode("ascii")


def decrypt_secret(token: str) -> str:
    return _fernet().decrypt(token.encode("ascii")).decode("ascii")


# ---------------------------------------------------------------------------
# Tokens intermedios de MFA
# ---------------------------------------------------------------------------

def issue_mfa_token(staff_id: str, scope: str) -> str:
    if scope not in (SCOPE_VERIFY, SCOPE_ENROLL):
        raise ValueError(f"scope MFA no válido: {scope}")
    now = datetime.now(timezone.utc)
    payload = {
        "sub": staff_id,
        "staff_id": staff_id,
        "token_type": MFA_TOKEN_TYPE,
        "scope": scope,
        "iat": now,
        "exp": now + timedelta(minutes=MFA_TOKEN_TTL_MINUTES),
    }
    return jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)


def decode_mfa_token(token: str, expected_scope: str) -> dict[str, Any]:
    """Decodifica y valida un token MFA. Lanza jwt.PyJWTError si no es válido."""
    payload = jwt.decode(token, settings.JWT_SECRET, algorithms=[settings.JWT_ALGORITHM])
    if payload.get("token_type") != MFA_TOKEN_TYPE or payload.get("scope") != expected_scope:
        raise jwt.InvalidTokenError("token MFA de tipo o scope incorrecto")
    return payload


# ---------------------------------------------------------------------------
# Acceso a BD (recibe el objeto Database para poder probarse con dobles)
# ---------------------------------------------------------------------------

def get_active_enrollment(db: Any, staff_id: str) -> Optional[dict]:
    rows = db.execute_query_no_rls(
        """SELECT id, secret_encrypted, last_counter, failed_attempts, locked_until
           FROM dome_iam.mfa_totp_enrollments
           WHERE staff_id = ? AND status = 'active'""",
        [staff_id],
    )
    return rows[0] if rows else None
