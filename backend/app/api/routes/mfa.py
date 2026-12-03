"""Endpoints MFA TOTP (Fase 1 del plan de excelencia auditable). Ver ADR-040.

Flujo de login con MFA (cuando MFA_ENABLED=true):
  1. POST /auth/login -> si el usuario tiene TOTP activo: {"mfa_required": true, "mfa_token": ...}
     (sin cookies ni sesión). Si su rol exige MFA y no lo tiene: 403 code=mfa_enrollment_required
     con "enroll_token".
  2. POST /auth/mfa/verify {mfa_token, code} -> emite la sesión (cookies + TokenResponse).
  3. POST /auth/mfa/enroll/start + /auth/mfa/enroll/confirm -> registro del TOTP.
     Acepta sesión activa o enroll_token (caso de enrolamiento obligatorio).

Todos los endpoints de escritura devuelven 503 si MFA_ENABLED=false, salvo /status y /disable
(para poder retirar un factor si el flag se apaga).
"""
import logging
from datetime import datetime, timedelta, timezone
from typing import Any, Optional

import jwt
from fastapi import APIRouter, Depends, HTTPException, Request, Response, status
from pydantic import BaseModel, Field

from app.api.dependencies import get_current_user
from app.api.routes.auth import _issue_session
from app.config import settings
from app.core import mfa_totp as mt
from app.database import Database, get_db

logger = logging.getLogger(__name__)
router = APIRouter()

_CODE_PATTERN = r"^\d{6}$"


class EnrollStartBody(BaseModel):
    mfa_token: Optional[str] = Field(default=None, description="enroll_token del login (enrolamiento obligatorio)")


class EnrollConfirmBody(BaseModel):
    code: str = Field(pattern=_CODE_PATTERN)
    mfa_token: Optional[str] = None


class VerifyBody(BaseModel):
    mfa_token: str
    code: str = Field(pattern=_CODE_PATTERN)


class DisableBody(BaseModel):
    code: str = Field(pattern=_CODE_PATTERN)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _now_naive() -> datetime:
    """DATETIME2 de SQL Server se devuelve naive y en UTC."""
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _require_enabled() -> None:
    if not settings.MFA_ENABLED:
        raise HTTPException(status_code=503, detail="MFA no habilitado en esta instalación")


def _require_encryption_key() -> None:
    if not settings.MFA_ENCRYPTION_KEY:
        raise HTTPException(status_code=503, detail="MFA no configurado: falta la clave de cifrado")


async def _identity_for_enrollment(request: Request, mfa_token: Optional[str]) -> dict:
    """Identidad para enrolar: enroll_token (sin sesión) o sesión activa."""
    if mfa_token:
        try:
            payload = mt.decode_mfa_token(mfa_token, mt.SCOPE_ENROLL)
        except jwt.PyJWTError:
            raise HTTPException(status_code=401, detail="Token de enrolamiento no válido o caducado")
        return {"staff_id": str(payload["staff_id"]), "security_level": None}
    user = await get_current_user(request, None)
    return {"staff_id": str(user["staff_id"]), "security_level": user.get("security_level", 0)}


def _staff_row(db: Database, staff_id: str) -> dict:
    rows = db.execute_query_no_rls(
        """SELECT id, email, employee_code, first_name, last_name, nickname,
                  company_id, ISNULL(preferred_language, 'es') AS preferred_language
           FROM box00_adn.staff
           WHERE id = ? AND is_active = 1""",
        [staff_id],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Usuario no encontrado o inactivo")
    return rows[0]


def _check_not_locked(enrollment: dict) -> None:
    locked_until = enrollment.get("locked_until")
    if locked_until and locked_until > _now_naive():
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Demasiados códigos incorrectos. Espera antes de reintentar.",
        )


def _register_failure(db: Database, enrollment: dict) -> None:
    attempts = int(enrollment.get("failed_attempts") or 0) + 1
    if attempts >= settings.MFA_MAX_FAILED_ATTEMPTS:
        locked_until = _now_naive() + timedelta(minutes=settings.MFA_LOCKOUT_MINUTES)
        db.execute_non_query(
            "UPDATE dome_iam.mfa_totp_enrollments SET failed_attempts = 0, locked_until = ? WHERE id = ?",
            [locked_until, enrollment["id"]],
        )
        logger.warning("MFA bloqueado tras %d intentos (enrollment=%s)", attempts, enrollment["id"])
    else:
        db.execute_non_query(
            "UPDATE dome_iam.mfa_totp_enrollments SET failed_attempts = ? WHERE id = ?",
            [attempts, enrollment["id"]],
        )


def _decrypt_or_503(enc: str) -> str:
    try:
        return mt.decrypt_secret(enc)
    except Exception:
        logger.error("MFA: no se pudo descifrar el secreto TOTP (¿clave MFA_ENCRYPTION_KEY cambiada?)")
        raise HTTPException(status_code=503, detail="MFA no disponible: error de configuración")


# ---------------------------------------------------------------------------
# Estado
# ---------------------------------------------------------------------------

@router.get("/auth/mfa/status")
async def mfa_status(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> dict:
    enrollment = mt.get_active_enrollment(db, str(current_user["staff_id"]))
    rows = db.execute_query_no_rls(
        """SELECT enrolled_at, last_verified_at FROM dome_iam.mfa_totp_enrollments
           WHERE staff_id = ? AND status = 'active'""",
        [str(current_user["staff_id"])],
    )
    row = rows[0] if rows else {}
    security_level = int(current_user.get("security_level", 0) or 0)
    return {
        "enabled": enrollment is not None,
        "method": "totp" if enrollment else None,
        "enrolled_at": row.get("enrolled_at"),
        "last_verified_at": row.get("last_verified_at"),
        "mfa_globally_enabled": settings.MFA_ENABLED,
        "required_for_role": security_level >= settings.MFA_REQUIRED_MIN_SECURITY_LEVEL,
    }


# ---------------------------------------------------------------------------
# Enrolamiento
# ---------------------------------------------------------------------------

@router.post("/auth/mfa/enroll/start")
async def enroll_start(
    body: EnrollStartBody,
    request: Request,
    db: Database = Depends(get_db),
) -> dict:
    _require_enabled()
    _require_encryption_key()
    identity = await _identity_for_enrollment(request, body.mfa_token)
    staff_id = identity["staff_id"]
    staff = _staff_row(db, staff_id)

    if mt.get_active_enrollment(db, staff_id):
        raise HTTPException(status_code=409, detail="MFA ya está activo para tu cuenta")

    secret = mt.generate_secret()
    encrypted = mt.encrypt_secret(secret)
    # Un solo enrolamiento pendiente a la vez: el anterior queda revocado.
    db.execute_non_query(
        """UPDATE dome_iam.mfa_totp_enrollments
           SET status = 'revoked', revoked_at = SYSUTCDATETIME()
           WHERE staff_id = ? AND status = 'pending'""",
        [staff_id],
    )
    db.execute_non_query(
        """INSERT INTO dome_iam.mfa_totp_enrollments (staff_id, method, secret_encrypted, status)
           VALUES (?, 'totp', ?, 'pending')""",
        [staff_id, encrypted],
    )
    return {
        "secret": secret,
        "otpauth_uri": mt.otpauth_uri(secret, staff["email"]),
        "digits": mt.DIGITS,
        "period": mt.STEP_SECONDS,
    }


@router.post("/auth/mfa/enroll/confirm")
async def enroll_confirm(
    body: EnrollConfirmBody,
    request: Request,
    db: Database = Depends(get_db),
) -> dict:
    _require_enabled()
    _require_encryption_key()
    identity = await _identity_for_enrollment(request, body.mfa_token)
    staff_id = identity["staff_id"]

    pending = db.execute_query_no_rls(
        """SELECT id, secret_encrypted, failed_attempts, locked_until
           FROM dome_iam.mfa_totp_enrollments WHERE staff_id = ? AND status = 'pending'""",
        [staff_id],
    )
    if not pending:
        raise HTTPException(status_code=404, detail="No hay enrolamiento pendiente. Inicia de nuevo.")
    enrollment = pending[0]
    _check_not_locked(enrollment)

    secret = _decrypt_or_503(enrollment["secret_encrypted"])
    counter = mt.verify_code(secret, body.code)
    if counter is None:
        _register_failure(db, enrollment)
        raise HTTPException(status_code=401, detail="Código no válido")

    db.execute_non_query(
        """UPDATE dome_iam.mfa_totp_enrollments
           SET status = 'revoked', revoked_at = SYSUTCDATETIME()
           WHERE staff_id = ? AND status = 'active'""",
        [staff_id],
    )
    db.execute_non_query(
        """UPDATE dome_iam.mfa_totp_enrollments
           SET status = 'active', enrolled_at = SYSUTCDATETIME(), last_verified_at = SYSUTCDATETIME(),
               last_counter = ?, failed_attempts = 0, locked_until = NULL
           WHERE id = ?""",
        [counter, enrollment["id"]],
    )
    logger.info("MFA TOTP activado para staff_id=%s", staff_id)
    # Con enroll_token no hay sesión: el usuario debe iniciar sesión de nuevo (ahora con MFA).
    return {"enabled": True, "method": "totp", "next": "login" if body.mfa_token else None}


# ---------------------------------------------------------------------------
# Verificación en login
# ---------------------------------------------------------------------------

@router.post("/auth/mfa/verify")
async def mfa_verify(
    body: VerifyBody,
    response: Response,
    db: Database = Depends(get_db),
):
    _require_enabled()
    try:
        payload = mt.decode_mfa_token(body.mfa_token, mt.SCOPE_VERIFY)
    except jwt.PyJWTError:
        raise HTTPException(status_code=401, detail="Token MFA no válido o caducado")
    staff_id = str(payload["staff_id"])

    enrollment = mt.get_active_enrollment(db, staff_id)
    if not enrollment:
        raise HTTPException(status_code=401, detail="MFA no activo para esta cuenta")
    _check_not_locked(enrollment)

    secret = _decrypt_or_503(enrollment["secret_encrypted"])
    counter = mt.verify_code(secret, body.code, last_counter=enrollment.get("last_counter"))
    if counter is None:
        _register_failure(db, enrollment)
        raise HTTPException(status_code=401, detail="Código no válido")

    # Guarda anti-carrera: solo gana quien avance last_counter; el resto recibe replay.
    updated = db.execute_non_query(
        """UPDATE dome_iam.mfa_totp_enrollments
           SET last_counter = ?, failed_attempts = 0, locked_until = NULL, last_verified_at = SYSUTCDATETIME()
           WHERE id = ? AND status = 'active' AND (last_counter IS NULL OR last_counter < ?)""",
        [counter, enrollment["id"], counter],
    )
    if updated != 1:
        raise HTTPException(status_code=401, detail="Código no válido")

    user = _staff_row(db, staff_id)
    return _issue_session(db, user, response, mfa_verified=True)


# ---------------------------------------------------------------------------
# Desactivación (sesión activa + código actual)
# ---------------------------------------------------------------------------

@router.post("/auth/mfa/disable")
async def mfa_disable(
    body: DisableBody,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> dict:
    staff_id = str(current_user["staff_id"])
    security_level = int(current_user.get("security_level", 0) or 0)
    if security_level >= settings.MFA_REQUIRED_MIN_SECURITY_LEVEL:
        raise HTTPException(status_code=403, detail="MFA obligatorio para tu rol: no se puede desactivar")

    enrollment = mt.get_active_enrollment(db, staff_id)
    if not enrollment:
        raise HTTPException(status_code=404, detail="MFA no está activo")
    _check_not_locked(enrollment)

    secret = _decrypt_or_503(enrollment["secret_encrypted"])
    counter = mt.verify_code(secret, body.code, last_counter=enrollment.get("last_counter"))
    if counter is None:
        _register_failure(db, enrollment)
        raise HTTPException(status_code=401, detail="Código no válido")

    db.execute_non_query(
        """UPDATE dome_iam.mfa_totp_enrollments
           SET status = 'revoked', revoked_at = SYSUTCDATETIME()
           WHERE id = ? AND status = 'active'""",
        [enrollment["id"]],
    )
    logger.info("MFA TOTP desactivado para staff_id=%s", staff_id)
    return {"enabled": False}
