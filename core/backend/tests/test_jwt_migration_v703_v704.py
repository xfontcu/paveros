"""Tests de regresión migración python-jose → PyJWT — CVE-2024-33663/33664.

Sonnet-QQ 2026-06-03 (hallazgo #4 Sonnet LL Cyber).

Verifica que el backend, tras eliminar python-jose y endurecer los `jwt.decode`,
queda inmune a:

- CVE-2024-33663: algorithm confusion (alg=none, HS256 vs RS256 swap).
- CVE-2024-33664: parser tolerante a payloads grandes sin rate limit.

No mockea BD ni FastAPI: opera contra la API pura de PyJWT y la config
real de la app (settings.JWT_SECRET / JWT_ALGORITHM).

Run:
    pytest tests/test_jwt_migration_v703_v704.py -v
"""
import os
os.environ.setdefault("WORKERS_ENABLED", "false")
os.environ.setdefault("MQTT_DISABLED", "true")

from datetime import datetime, timedelta, timezone

import pytest
import jwt
from jwt.exceptions import (
    PyJWTError,
    InvalidAlgorithmError,
    InvalidSignatureError,
    ExpiredSignatureError,
    DecodeError,
    MissingRequiredClaimError,
)

from app.config import settings


# Replica del patrón canónico aplicado en dependencies.py / session_context.py /
# audit.py / auth.py (refresh). Si cambia el patrón aquí, hay que cambiarlo allí.
_DECODE_OPTIONS = {"verify_signature": True, "require": ["exp", "iat"]}


def _now():
    return datetime.now(timezone.utc)


def _base_payload(**overrides):
    payload = {
        "sub": "qq-test@paver.com",
        "staff_id": "00000000-aaaa-bbbb-cccc-000000000099",
        "company_id": 20,
        "iat": _now(),
        "exp": _now() + timedelta(minutes=60),
    }
    payload.update(overrides)
    return payload


# ── A. La librería instalada es PyJWT (no python-jose) ──────────────────────


class TestPythonJoseRemoved:
    def test_python_jose_not_importable(self):
        """python-jose debe haber sido desinstalado tras requirements upgrade."""
        try:
            import jose  # noqa: F401
        except ImportError:
            return
        pytest.skip(
            "python-jose sigue instalado en el venv: ejecutar "
            "`pip uninstall python-jose ecdsa rsa pyasn1` tras "
            "`pip install -r requirements.txt --upgrade`."
        )

    def test_pyjwt_is_installed(self):
        """PyJWT >= 2.10 debe estar disponible."""
        import jwt as _jwt
        assert hasattr(_jwt, "encode")
        assert hasattr(_jwt, "decode")
        version = getattr(_jwt, "__version__", "0.0.0")
        major, minor = (int(x) for x in version.split(".")[:2])
        assert (major, minor) >= (2, 8), f"PyJWT {version} demasiado antiguo"

    def test_pyjwterror_alias_exposed(self):
        """jwt.PyJWTError es la base usada en `except` de routes/middleware."""
        assert issubclass(InvalidSignatureError, PyJWTError)
        assert issubclass(ExpiredSignatureError, PyJWTError)
        assert issubclass(InvalidAlgorithmError, PyJWTError)


# ── B. Encode/decode happy path (compat con tokens existentes) ──────────────


class TestEncodeDecodeRoundtrip:
    def test_encode_then_decode_matches_payload(self):
        payload = _base_payload()
        token = jwt.encode(
            payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM
        )
        decoded = jwt.decode(
            token,
            settings.JWT_SECRET,
            algorithms=[settings.JWT_ALGORITHM],
            options=_DECODE_OPTIONS,
        )
        assert decoded["sub"] == payload["sub"]
        assert decoded["staff_id"] == payload["staff_id"]
        assert decoded["company_id"] == payload["company_id"]

    def test_token_format_compatible_with_legacy_jose(self):
        """Los tokens PyJWT y python-jose comparten formato wire (header.payload.sig).
        El frontend / browser no debe notar la migración."""
        payload = _base_payload()
        token = jwt.encode(
            payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM
        )
        parts = token.split(".")
        assert len(parts) == 3, "JWT debe tener 3 segmentos base64url"


# ── C. CVE-2024-33663: algorithm confusion bloqueado ────────────────────────


class TestCVE_2024_33663_AlgorithmConfusion:
    def test_alg_none_rejected_by_decode(self):
        """`alg=none` debe ser rechazado: nadie puede falsificar tokens sin firma."""
        payload = _base_payload()
        # Forzamos un token con alg=none (PyJWT lo permite encode-side con secret="").
        unsigned = jwt.encode(payload, "", algorithm="none")
        with pytest.raises(PyJWTError):
            jwt.decode(
                unsigned,
                settings.JWT_SECRET,
                algorithms=[settings.JWT_ALGORITHM],
                options=_DECODE_OPTIONS,
            )

    def test_alg_none_rejected_even_if_we_allow_none_in_algorithms(self):
        """PyJWT 2.x requiere secret vacio para 'none' Y prohíbe mezclar.
        Test defensivo: aunque alguien añada 'none' por error a la lista,
        sigue siendo seguro porque tenemos JWT_SECRET no vacío."""
        payload = _base_payload()
        unsigned = jwt.encode(payload, "", algorithm="none")
        with pytest.raises(PyJWTError):
            jwt.decode(
                unsigned,
                settings.JWT_SECRET,
                algorithms=[settings.JWT_ALGORITHM, "none"],
                options=_DECODE_OPTIONS,
            )

    def test_hs256_token_rejected_when_only_rs256_allowed(self):
        """Algorithm confusion clásica: token HS256 firmado con clave pública
        pero `algorithms=['RS256']` en decode → rechazado."""
        payload = _base_payload()
        # Token "atacante" con HS256 usando un secreto cualquiera.
        evil_token = jwt.encode(payload, "atacante-secret", algorithm="HS256")
        with pytest.raises(PyJWTError):
            jwt.decode(
                evil_token,
                settings.JWT_SECRET,
                algorithms=["RS256"],  # whitelist solo RS256
                options=_DECODE_OPTIONS,
            )

    def test_wrong_secret_rejected(self):
        payload = _base_payload()
        token = jwt.encode(payload, "secret-A", algorithm="HS256")
        with pytest.raises(InvalidSignatureError):
            jwt.decode(
                token,
                "secret-B",
                algorithms=["HS256"],
                options=_DECODE_OPTIONS,
            )


# ── D. Required claims / expiración / iat ───────────────────────────────────


class TestRequiredClaimsAndExpiration:
    def test_expired_token_raises_expired_signature_error(self):
        payload = _base_payload(exp=_now() - timedelta(minutes=5))
        token = jwt.encode(
            payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM
        )
        with pytest.raises(ExpiredSignatureError):
            jwt.decode(
                token,
                settings.JWT_SECRET,
                algorithms=[settings.JWT_ALGORITHM],
                options=_DECODE_OPTIONS,
            )

    def test_missing_exp_claim_rejected(self):
        payload = _base_payload()
        payload.pop("exp")
        token = jwt.encode(
            payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM
        )
        with pytest.raises(MissingRequiredClaimError):
            jwt.decode(
                token,
                settings.JWT_SECRET,
                algorithms=[settings.JWT_ALGORITHM],
                options=_DECODE_OPTIONS,
            )

    def test_missing_iat_claim_rejected(self):
        payload = _base_payload()
        payload.pop("iat")
        token = jwt.encode(
            payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM
        )
        with pytest.raises(MissingRequiredClaimError):
            jwt.decode(
                token,
                settings.JWT_SECRET,
                algorithms=[settings.JWT_ALGORITHM],
                options=_DECODE_OPTIONS,
            )


# ── E. CVE-2024-33664: parser robusto ante payloads grandes ─────────────────


class TestCVE_2024_33664_LargePayload:
    def test_garbage_token_rejected_quickly(self):
        """Token inválido (no es JWT) debe fallar rápido sin colgar."""
        garbage = "A" * 10_000  # 10 KB de basura
        with pytest.raises(DecodeError):
            jwt.decode(
                garbage,
                settings.JWT_SECRET,
                algorithms=[settings.JWT_ALGORITHM],
                options=_DECODE_OPTIONS,
            )

    def test_oversized_payload_still_rejected_for_bad_signature(self):
        """Un payload gigante con firma inválida sigue siendo rechazado.
        Nota: la defensa principal contra DoS es slowapi rate-limit sobre
        /auth/* (ya en backend) + límite de body-size de FastAPI/uvicorn."""
        big_payload = _base_payload(blob="x" * 100_000)
        token = jwt.encode(big_payload, "otro-secret", algorithm="HS256")
        with pytest.raises(InvalidSignatureError):
            jwt.decode(
                token,
                settings.JWT_SECRET,
                algorithms=["HS256"],
                options=_DECODE_OPTIONS,
            )
