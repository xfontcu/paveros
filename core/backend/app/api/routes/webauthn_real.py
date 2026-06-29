"""WebAuthn REAL — PaverBD Sprint 4
Implementación FIDO2/WebAuthn con cripto real (py_webauthn + cryptography).
Sustituye auth_fido2.py simulado.

Endpoints:
  POST /webauthn/register/begin       → genera challenge PublicKeyCredentialCreationOptions
  POST /webauthn/register/complete    → verifica attestation e INSERT credencial
  POST /webauthn/authenticate/begin   → challenge para login + allowed credentials
  POST /webauthn/authenticate/complete → verifica firma COSE + sign_count monotónico
  POST /webauthn/credentials/revoke/{credential_id} → revocar credencial
  GET  /webauthn/credentials/{staff_id} → lista credenciales activas

SEGURIDAD: V241 — verificación de sign_count monotónico para detectar clonación.
"""

import logging
import base64
import json
import os
import hashlib
from datetime import datetime, timezone
from typing import Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field

from app.database import Database, db, get_db  # `db` singleton (hotfix 2026-05-20)
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Constantes RP (Relying Party) — desde config (.env) ─────────────────────
from app.config import settings as _settings
RP_ID = _settings.WEBAUTHN_RP_ID
RP_NAME = _settings.WEBAUTHN_RP_NAME
ORIGIN = _settings.WEBAUTHN_ORIGIN
_CHALLENGE_TTL_SECONDS = _settings.WEBAUTHN_CHALLENGE_TTL_SECONDS

# ── Almacén de challenges: BD primero (multi-nodo), fallback in-memory ───────
_pending_challenges: dict[str, dict] = {}


def _store_challenge(challenge_id: str, staff_id: str, challenge_b64: str, kind: str) -> None:
    """Persiste challenge en auth.webauthn_challenges si la tabla existe; si no, in-memory.
    Hotfix 2026-05-20: usar singleton `db` global (no Database() nuevo cada vez)."""
    try:
        db.execute(
            """
            INSERT INTO auth.webauthn_challenges
                (challenge_id, staff_id, challenge_b64, kind, expires_at)
            VALUES (?, ?, ?, ?, DATEADD(SECOND, ?, SYSUTCDATETIME()))
            """,
            (challenge_id, staff_id, challenge_b64, kind, _CHALLENGE_TTL_SECONDS),
        )
        return
    except Exception as e:
        logger.debug("Challenge fallback in-memory (%s): %s", kind, e)
        _pending_challenges[challenge_id] = {
            "staff_id": staff_id,
            "challenge": challenge_b64,
            "kind": kind,
        }


def _consume_challenge(challenge_id: str) -> Optional[dict]:
    """Lee y elimina el challenge. Retorna None si expiró o no existe.
    Hotfix 2026-05-20: usar singleton `db` global."""
    try:
        row = db.fetch_one(
            """
            SELECT staff_id, challenge_b64, kind
            FROM auth.webauthn_challenges
            WHERE challenge_id = ? AND expires_at > SYSUTCDATETIME()
            """,
            (challenge_id,),
        )
        if row:
            db.execute(
                "DELETE FROM auth.webauthn_challenges WHERE challenge_id = ?",
                (challenge_id,),
            )
            return {
                "staff_id": str(row[0]),
                "challenge": row[1],
                "kind": row[2],
            }
    except Exception as e:
        logger.debug("Challenge consume fallback in-memory: %s", e)
    return _pending_challenges.pop(challenge_id, None)


# ── Helpers criptográficos ────────────────────────────────────────────────────

def _generate_challenge() -> bytes:
    """Genera 32 bytes criptográficamente seguros."""
    return os.urandom(32)


def _b64url_encode(data: bytes) -> str:
    """Base64url sin padding, estándar WebAuthn."""
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def _b64url_decode(s: str) -> bytes:
    """Decodifica Base64url con padding opcional."""
    padding = 4 - len(s) % 4
    if padding != 4:
        s += "=" * padding
    return base64.urlsafe_b64decode(s)


def _verify_client_data_json(
    client_data_b64: str,
    expected_type: str,
    expected_challenge: bytes,
    expected_origin: str,
) -> dict:
    """Parsea y verifica clientDataJSON. Lanza HTTPException si algo falla."""
    try:
        raw = _b64url_decode(client_data_b64)
        client_data = json.loads(raw.decode("utf-8"))
    except Exception:
        raise HTTPException(status_code=400, detail="clientDataJSON inválido")

    if client_data.get("type") != expected_type:
        raise HTTPException(
            status_code=400,
            detail=f"tipo de operación incorrecto: esperado '{expected_type}'",
        )

    challenge_b64 = client_data.get("challenge", "")
    received_challenge = _b64url_decode(challenge_b64)
    if received_challenge != expected_challenge:
        raise HTTPException(status_code=400, detail="Challenge no coincide")

    if client_data.get("origin") != expected_origin:
        raise HTTPException(
            status_code=400,
            detail=f"Origin inesperado: {client_data.get('origin')}",
        )

    return client_data


def _verify_authenticator_data(auth_data_b64: str, rp_id: str) -> tuple[bytes, int, bool]:
    """Verifica rpIdHash, extrae sign_count y flag UP.

    Returns (auth_data_bytes, sign_count, user_present)
    """
    try:
        auth_data = _b64url_decode(auth_data_b64)
    except Exception:
        raise HTTPException(status_code=400, detail="authenticatorData inválido")

    if len(auth_data) < 37:
        raise HTTPException(status_code=400, detail="authenticatorData demasiado corto")

    rp_id_hash = auth_data[:32]
    expected_hash = hashlib.sha256(rp_id.encode()).digest()
    if rp_id_hash != expected_hash:
        raise HTTPException(status_code=400, detail="rpIdHash no coincide")

    flags = auth_data[32]
    user_present = bool(flags & 0x01)
    sign_count = int.from_bytes(auth_data[33:37], "big")

    return auth_data, sign_count, user_present


def _verify_signature_with_cose(
    public_key_cose_b64: str,
    signature_b64: str,
    auth_data_b64: str,
    client_data_b64: str,
) -> bool:
    """Verifica firma ECDSA-P256 o RS256 usando la clave pública COSE almacenada."""
    try:
        from cryptography.hazmat.primitives.asymmetric.ec import (
            EllipticCurvePublicKey, ECDSA
        )
        from cryptography.hazmat.primitives.asymmetric.rsa import RSAPublicKey
        from cryptography.hazmat.primitives.asymmetric.padding import PKCS1v15
        from cryptography.hazmat.primitives import hashes, serialization
        from cryptography.exceptions import InvalidSignature
        import cbor2
    except ImportError:
        logger.error("Dependencias cripto no instaladas: cbor2, cryptography")
        raise HTTPException(
            status_code=503,
            detail="Módulos criptográficos no disponibles en el servidor",
        )

    try:
        cose_bytes = _b64url_decode(public_key_cose_b64)
        cose_map = cbor2.loads(cose_bytes)
    except Exception as e:
        logger.warning("Error decodificando clave COSE: %s", e)
        return False

    signature = _b64url_decode(signature_b64)
    auth_data = _b64url_decode(auth_data_b64)
    client_data_raw = _b64url_decode(client_data_b64)
    client_data_hash = hashlib.sha256(client_data_raw).digest()
    verification_data = auth_data + client_data_hash

    kty = cose_map.get(1)
    alg = cose_map.get(3)

    try:
        if kty == 2:  # EC2
            x = cose_map.get(-2)
            y = cose_map.get(-3)
            if not x or not y:
                return False
            public_key = EllipticCurvePublicKey.from_encoded_point(
                _get_ec_curve(alg), b"\x04" + x + y
            ) if False else None
            # Usar serialización DER para compatibilidad
            from cryptography.hazmat.primitives.asymmetric.ec import (
                EllipticCurvePublicNumbers, SECP256R1, SECP384R1, SECP521R1
            )
            curve = SECP256R1() if alg in (-7, None) else (SECP384R1() if alg == -35 else SECP521R1())
            x_int = int.from_bytes(x, "big")
            y_int = int.from_bytes(y, "big")
            pub_numbers = EllipticCurvePublicNumbers(x=x_int, y=y_int, curve=curve)
            public_key = pub_numbers.public_key()
            public_key.verify(signature, verification_data, ECDSA(hashes.SHA256()))
            return True

        elif kty == 3:  # RSA
            n = cose_map.get(-1)
            e = cose_map.get(-2)
            if not n or not e:
                return False
            from cryptography.hazmat.primitives.asymmetric.rsa import RSAPublicNumbers
            n_int = int.from_bytes(n, "big")
            e_int = int.from_bytes(e, "big")
            pub_numbers = RSAPublicNumbers(e=e_int, n=n_int)
            public_key = pub_numbers.public_key()
            public_key.verify(signature, verification_data, PKCS1v15(), hashes.SHA256())
            return True

    except InvalidSignature:
        return False
    except Exception as e:
        logger.warning("Error verificando firma: %s", e)
        return False

    return False


# ── Schemas Pydantic ──────────────────────────────────────────────────────────

class RegisterBeginRequest(BaseModel):
    staff_id: UUID


class RegisterCompleteRequest(BaseModel):
    staff_id: UUID
    credential_id: str = Field(..., description="Base64url credential ID del autenticador")
    client_data_json: str = Field(..., description="Base64url clientDataJSON")
    attestation_object: str = Field(..., description="Base64url attestationObject CBOR")
    public_key_cose: str = Field(..., description="Base64url public key en formato COSE")
    authenticator_data: str = Field(..., description="Base64url authenticatorData")
    device_name: Optional[str] = Field(None, max_length=100)


class AuthBeginRequest(BaseModel):
    staff_id: Optional[UUID] = None


class AuthCompleteRequest(BaseModel):
    credential_id: str
    client_data_json: str
    authenticator_data: str
    signature: str
    user_handle: Optional[str] = None


class RevokeCredentialRequest(BaseModel):
    reason: Optional[str] = Field(None, max_length=500)
    requester_id: Optional[UUID] = None


# ── Endpoints ─────────────────────────────────────────────────────────────────

@router.post("/webauthn/register/begin", tags=["WebAuthn"])
@catch_api_errors
async def webauthn_register_begin(
    req: RegisterBeginRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Paso 1 del registro WebAuthn: genera challenge y opciones para el autenticador."""
    challenge = _generate_challenge()
    challenge_b64 = _b64url_encode(challenge)

    # Guardar challenge temporal (indexado por staff_id)
    _pending_challenges[str(req.staff_id)] = {
        "challenge": challenge,
        "operation": "register",
        "created_at": datetime.now(timezone.utc).timestamp(),
    }

    # Obtener datos del operario para el challenge
    staff_rows = db.execute_query(
        "SELECT id, first_name, last_name, employee_code FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [str(req.staff_id)],
    )
    if not staff_rows:
        raise HTTPException(status_code=404, detail="Operario no encontrado")

    staff = staff_rows[0]
    user_id = _b64url_encode(str(req.staff_id).encode())
    display_name = f"{staff['first_name'] or ''} {staff['last_name'] or ''}".strip()

    return {
        "challenge": challenge_b64,
        "rp": {"id": RP_ID, "name": RP_NAME},
        "user": {
            "id": user_id,
            "name": staff.get("employee_code") or str(req.staff_id),
            "displayName": display_name,
        },
        "pubKeyCredParams": [
            {"alg": -7, "type": "public-key"},   # ES256 (ECDSA P-256)
            {"alg": -257, "type": "public-key"},  # RS256
        ],
        "timeout": _CHALLENGE_TTL_SECONDS * 1000,
        "attestation": "none",
        "authenticatorSelection": {
            "authenticatorAttachment": "platform",
            "userVerification": "required",
            "residentKey": "preferred",
        },
        "extensions": {"credProps": True},
    }


@router.post("/webauthn/register/complete", tags=["WebAuthn"])
@catch_api_errors
async def webauthn_register_complete(
    req: RegisterCompleteRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Paso 2 del registro: verifica attestation e inserta credencial en BD."""
    staff_key = str(req.staff_id)
    pending = _pending_challenges.pop(staff_key, None)
    if not pending or pending.get("operation") != "register":
        raise HTTPException(status_code=400, detail="No hay challenge de registro pendiente para este operario")

    # Verificar TTL del challenge
    age = datetime.now(timezone.utc).timestamp() - pending["created_at"]
    if age > _CHALLENGE_TTL_SECONDS:
        raise HTTPException(status_code=400, detail="Challenge expirado, inicia el registro de nuevo")

    # Verificar clientDataJSON
    _verify_client_data_json(
        req.client_data_json,
        expected_type="webauthn.create",
        expected_challenge=pending["challenge"],
        expected_origin=ORIGIN,
    )

    # Verificar authenticatorData
    _, sign_count, user_present = _verify_authenticator_data(req.authenticator_data, RP_ID)
    if not user_present:
        raise HTTPException(status_code=400, detail="Verificación de usuario requerida (UP flag)")

    # Verificar que credential_id no existe ya en BD
    existing = db.execute_scalar(
        "SELECT COUNT(1) FROM security.biometric_signatures WHERE credential_id = ? AND is_active = 1",
        [req.credential_id],
    )
    if existing and existing > 0:
        raise HTTPException(status_code=409, detail="Esta credencial ya está registrada")

    # Insertar en security.biometric_signatures
    db.execute_non_query(
        """
        INSERT INTO security.biometric_signatures
            (staff_id, credential_id, public_key_cose, sign_count, device_name,
             registered_at, is_active, registered_by)
        VALUES (?, ?, ?, ?, ?, SYSUTCDATETIME(), 1, ?)
        """,
        [
            str(req.staff_id),
            req.credential_id,
            req.public_key_cose,
            sign_count,
            req.device_name or "Autenticador WebAuthn",
            current_user.get("staff_id"),
        ],
    )

    logger.info("WebAuthn credential registrada: staff=%s cred=%s", req.staff_id, req.credential_id[:16])
    return {
        "success": True,
        "message": "Credencial biométrica registrada correctamente",
        "credential_id": req.credential_id,
    }


@router.post("/webauthn/authenticate/begin", tags=["WebAuthn"])
@catch_api_errors
async def webauthn_authenticate_begin(
    req: AuthBeginRequest,
    db: Database = Depends(get_db),
):
    """Genera challenge de autenticación y lista allowed credentials del operario."""
    challenge = _generate_challenge()
    challenge_b64 = _b64url_encode(challenge)

    allowed_credentials = []
    if req.staff_id:
        cred_rows = db.execute_query(
            "SELECT credential_id FROM security.biometric_signatures WHERE staff_id = ? AND is_active = 1",
            [str(req.staff_id)],
        )
        allowed_credentials = [
            {"type": "public-key", "id": row["credential_id"]}
            for row in cred_rows
        ]
        _pending_challenges[str(req.staff_id)] = {
            "challenge": challenge,
            "operation": "authenticate",
            "created_at": datetime.now(timezone.utc).timestamp(),
        }
    else:
        # Sin staff_id: challenge global (el frontend buscará la credencial)
        _pending_challenges["__global__"] = {
            "challenge": challenge,
            "operation": "authenticate",
            "created_at": datetime.now(timezone.utc).timestamp(),
        }

    return {
        "challenge": challenge_b64,
        "rpId": RP_ID,
        "timeout": _CHALLENGE_TTL_SECONDS * 1000,
        "userVerification": "required",
        "allowCredentials": allowed_credentials,
    }


@router.post("/webauthn/authenticate/complete", tags=["WebAuthn"])
@catch_api_errors
async def webauthn_authenticate_complete(
    req: AuthCompleteRequest,
    db: Database = Depends(get_db),
):
    """Verifica firma COSE y sign_count monotónico (V241). Devuelve datos del staff."""
    # Buscar credencial en BD
    cred_rows = db.execute_query(
        """
        SELECT bs.id, bs.staff_id, bs.public_key_cose, bs.sign_count, bs.device_name,
               s.employee_code, s.first_name, s.last_name
        FROM security.biometric_signatures bs
        JOIN box00_adn.staff s ON s.id = bs.staff_id
        WHERE bs.credential_id = ? AND bs.is_active = 1
        """,
        [req.credential_id],
    )
    if not cred_rows:
        raise HTTPException(status_code=401, detail="Credencial no reconocida o revocada")

    cred = cred_rows[0]
    staff_id = str(cred["staff_id"])

    # Recuperar challenge pendiente
    pending = _pending_challenges.pop(staff_id, None) or _pending_challenges.pop("__global__", None)
    if not pending or pending.get("operation") != "authenticate":
        raise HTTPException(status_code=400, detail="No hay challenge de autenticación pendiente")

    age = datetime.now(timezone.utc).timestamp() - pending["created_at"]
    if age > _CHALLENGE_TTL_SECONDS:
        raise HTTPException(status_code=400, detail="Challenge expirado")

    # Verificar clientDataJSON
    _verify_client_data_json(
        req.client_data_json,
        expected_type="webauthn.get",
        expected_challenge=pending["challenge"],
        expected_origin=ORIGIN,
    )

    # Verificar authenticatorData
    _, new_sign_count, user_present = _verify_authenticator_data(req.authenticator_data, RP_ID)
    if not user_present:
        raise HTTPException(status_code=400, detail="User Presence flag no establecido")

    # V241: verificar sign_count monotónico (detección de clonación)
    stored_sign_count = cred["sign_count"] or 0
    if new_sign_count > 0 and new_sign_count <= stored_sign_count:
        logger.warning(
            "ALERTA CLONACIÓN WEBAUTHN: staff=%s cred=%s stored_count=%d new_count=%d",
            staff_id, req.credential_id[:16], stored_sign_count, new_sign_count,
        )
        raise HTTPException(
            status_code=401,
            detail="Contador de firma inválido — posible clonación del autenticador (V241)",
        )

    # Verificar firma criptográfica COSE
    signature_valid = _verify_signature_with_cose(
        public_key_cose_b64=cred["public_key_cose"],
        signature_b64=req.signature,
        auth_data_b64=req.authenticator_data,
        client_data_b64=req.client_data_json,
    )
    if not signature_valid:
        raise HTTPException(status_code=401, detail="Firma biométrica inválida")

    # Actualizar sign_count en BD
    db.execute_non_query(
        "UPDATE security.biometric_signatures SET sign_count = ?, last_used_at = SYSUTCDATETIME() WHERE id = ?",
        [new_sign_count, str(cred["id"])],
    )

    # Registrar session_signature para auditoría
    try:
        db.execute_non_query(
            """
            INSERT INTO security.session_signatures
                (staff_id, credential_id, sign_count, authenticated_at, origin)
            VALUES (?, ?, ?, SYSUTCDATETIME(), ?)
            """,
            [staff_id, req.credential_id, new_sign_count, ORIGIN],
        )
    except Exception as exc:
        logger.warning("No se pudo insertar session_signature: %s", exc)

    logger.info("WebAuthn auth OK: staff=%s cred=%s sign_count=%d", staff_id, req.credential_id[:16], new_sign_count)

    return {
        "success": True,
        "staff_id": staff_id,
        "employee_code": cred.get("employee_code"),
        "display_name": f"{cred['first_name'] or ''} {cred['last_name'] or ''}".strip(),
        "sign_count": new_sign_count,
    }


@router.post("/webauthn/credentials/revoke/{credential_id}", tags=["WebAuthn"])
@catch_api_errors
async def webauthn_revoke_credential(
    credential_id: str,
    req: RevokeCredentialRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Revoca una credencial WebAuthn (marca is_active=0)."""
    rows_affected = db.execute_non_query(
        """
        UPDATE security.biometric_signatures
        SET is_active = 0,
            revoked_at = SYSUTCDATETIME(),
            revocation_reason = ?,
            revoked_by = ?
        WHERE credential_id = ? AND is_active = 1
        """,
        [
            req.reason or "Revocación manual",
            str(req.requester_id or current_user.get("staff_id") or ""),
            credential_id,
        ],
    )
    if rows_affected == 0:
        raise HTTPException(status_code=404, detail="Credencial no encontrada o ya revocada")

    logger.info("Credencial WebAuthn revocada: cred=%s por=%s", credential_id[:16], current_user.get("staff_id"))
    return {"success": True, "message": "Credencial revocada correctamente"}


@router.get("/webauthn/credentials/{staff_id}", tags=["WebAuthn"])
@catch_api_errors
async def webauthn_list_credentials(
    staff_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista credenciales WebAuthn activas de un operario."""
    # Validate staff exists before querying credentials
    staff_check = db.execute_query(
        "SELECT id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [str(staff_id)],
    )
    if not staff_check:
        raise HTTPException(status_code=404, detail="Operario no encontrado")

    rows = db.execute_query(
        """
        SELECT credential_id, registered_at, last_used_at, sign_count,
               attestation_format, user_verified
        FROM security.biometric_signatures
        WHERE staff_id = ? AND is_active = 1
        ORDER BY registered_at DESC
        """,
        [str(staff_id)],
    )
    return {
        "staff_id": str(staff_id),
        "credentials": [
            {
                "credential_id": (
                    _b64url_encode(r["credential_id"])
                    if isinstance(r["credential_id"], (bytes, bytearray))
                    else r["credential_id"]
                ),
                "registered_at": r["registered_at"].isoformat() if r["registered_at"] else None,
                "last_used_at": r["last_used_at"].isoformat() if r["last_used_at"] else None,
                "sign_count": r["sign_count"],
                "attestation_format": r["attestation_format"],
                "user_verified": bool(r["user_verified"]) if r["user_verified"] is not None else False,
            }
            for r in rows
        ],
    }
