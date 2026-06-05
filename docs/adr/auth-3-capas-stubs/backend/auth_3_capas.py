"""ADR-043 implementación — Auth 3 capas: clases base, enums, dataclasses.

SKELETON — NO APLICAR. Propuesta para Sprint 2.

Estructura:
- AuthLevel: enum ordinal DEPT < EMPRESA < GRUPO.
- TokenDept / TokenEmpresa / TokenGrupo: dataclasses con claims.
- TokenIssuer: emite (sign ES256 con clave por capa).
- TokenVerifier: verifica firma + cosign chain of trust + cascade chain.
- TokenCascade: orquesta los 3 tokens en cookies httpOnly.

Reutiliza:
- box00_adn.staff (auth.py legacy ya valida email+password+webauthn).
- security.biometric_signatures (INV-017 sign_count rollback check).
- box00_adn.staff_department_assignments (V663 — N:N).
- dome_iam.roles.requires_token_level (V664).
"""
from __future__ import annotations

import logging
import uuid
from dataclasses import dataclass, field, asdict
from datetime import datetime, timedelta, timezone
from enum import IntEnum
from pathlib import Path
from typing import Any, Optional

# NOTA: stub depende de cryptography + PyJWT con soporte ES256.
# Real implementation:
#   from cryptography.hazmat.primitives import serialization
#   import jwt  # PyJWT
#   import cosign  # wrapper sigstore/cosign

logger = logging.getLogger(__name__)


# ──────────────────────────────────────────────────────────────────────────────
# Enums + constants
# ──────────────────────────────────────────────────────────────────────────────


class AuthLevel(IntEnum):
    """Nivel ordinal del token cascade. Mayor número = mayor privilegio."""

    DEPT = 1
    EMPRESA = 2
    GRUPO = 3


# Paths a claves ES256 (Director-only ACL, [[feedback-secrets-solo-director]])
SECRETS_AUTH_KEYS_DIR = Path(r"F:\PaverOS\GrupoPaver\security\.secrets\auth-keys")
DEPT_PRIVATE_KEY = SECRETS_AUTH_KEYS_DIR / "dept.ec.private.pem"
DEPT_PUBLIC_KEY = SECRETS_AUTH_KEYS_DIR / "dept.ec.public.pem"
DEPT_PUBLIC_KEY_SIG = SECRETS_AUTH_KEYS_DIR / "dept.ec.public.pem.sig"  # cosign signature
EMPRESA_PRIVATE_KEY = SECRETS_AUTH_KEYS_DIR / "empresa.ec.private.pem"
EMPRESA_PUBLIC_KEY = SECRETS_AUTH_KEYS_DIR / "empresa.ec.public.pem"
EMPRESA_PUBLIC_KEY_SIG = SECRETS_AUTH_KEYS_DIR / "empresa.ec.public.pem.sig"
GRUPO_PRIVATE_KEY = SECRETS_AUTH_KEYS_DIR / "grupo.ec.private.pem"
GRUPO_PUBLIC_KEY = SECRETS_AUTH_KEYS_DIR / "grupo.ec.public.pem"
GRUPO_PUBLIC_KEY_SIG = SECRETS_AUTH_KEYS_DIR / "grupo.ec.public.pem.sig"
COSIGN_ROOT_PUBLIC_KEY = Path(r"F:\PaverOS\GrupoPaver\security\.secrets\cosign\paveros-root.pub")

TOKEN_TTL_HOURS = 8
REFRESH_TTL_DAYS = 7

JWT_ALGORITHM = "ES256"

# Issuer/audience por capa
ISS_DEPT_TEMPLATE = "paveros://dept/{dept_id}"
ISS_EMPRESA_TEMPLATE = "paveros://empresa/{company_id}"
ISS_GRUPO = "paveros://grupo/paver-relem-fontime"
AUD_PAVEROS_CORE = "paveros-core"

# Companies del Grupo (Paver / Relem / Fontime) — leer de BD en producción
GRUPO_COMPANIES = {"PAVER", "RELEM", "FONTIME"}


# ──────────────────────────────────────────────────────────────────────────────
# Dataclasses de tokens
# ──────────────────────────────────────────────────────────────────────────────


@dataclass
class TokenDept:
    """Capa 1 — token emitido tras login FIDO2 + dept assignment válido."""

    sub: str  # email
    staff_id: str  # UUID
    department_id: str  # UUID
    company_id: str  # UUID (desnormalizado para RLS)
    auth_method: str  # 'password' | 'webauthn' | 'biometric'
    biometric_verified: bool
    sign_count: int  # WebAuthn cloning detection (INV-017)
    cupula_scope_id: Optional[str]
    iat: datetime
    exp: datetime
    jti: str  # UUID único del token (link parent_jti en capa empresa)
    level: str = "DEPT"
    iss: str = ""  # rellenado con ISS_DEPT_TEMPLATE
    aud: str = AUD_PAVEROS_CORE

    def to_payload(self) -> dict[str, Any]:
        d = asdict(self)
        d["iat"] = int(self.iat.timestamp())
        d["exp"] = int(self.exp.timestamp())
        return d


@dataclass
class TokenEmpresa:
    """Capa 2 — emitido tras upgrade-empresa. Cascade desde token-dept válido."""

    sub: str
    staff_id: str
    department_id: str
    company_id: str
    company_role_code: str  # ej ROL24 Director
    security_level: int  # 1-7
    requires_token_level: str  # DEPT|EMPRESA|GRUPO
    cupula_scope_id: Optional[str]
    dept_token_jti: str  # link al token-dept padre (chain verification)
    iat: datetime
    exp: datetime
    jti: str
    level: str = "EMPRESA"
    iss: str = ""
    aud: str = AUD_PAVEROS_CORE
    rls_scope: str = "COMPANY"

    def to_payload(self) -> dict[str, Any]:
        d = asdict(self)
        d["iat"] = int(self.iat.timestamp())
        d["exp"] = int(self.exp.timestamp())
        return d


@dataclass
class TokenGrupo:
    """Capa 3 — emitido tras upgrade-grupo. Cascade desde token-empresa válido.

    Sólo concedido a roles con requires_token_level=GRUPO (Director ROL47,
    Compliance, DPO). Cada emisión escribe audit_ledger severity=CRITICAL.
    """

    sub: str
    staff_id: str
    department_id: str
    company_id: str
    group_role_code: str
    security_level: int
    cross_empresa_companies: list[str] = field(default_factory=list)
    empresa_token_jti: str = ""  # link parent
    cupula_scope_id: Optional[str] = None
    iat: datetime = field(default_factory=lambda: datetime.now(timezone.utc))
    exp: datetime = field(default_factory=lambda: datetime.now(timezone.utc) + timedelta(hours=TOKEN_TTL_HOURS))
    jti: str = field(default_factory=lambda: str(uuid.uuid4()))
    level: str = "GRUPO"
    iss: str = ISS_GRUPO
    aud: str = AUD_PAVEROS_CORE
    rls_scope: str = "GROUP"

    def to_payload(self) -> dict[str, Any]:
        d = asdict(self)
        d["iat"] = int(self.iat.timestamp())
        d["exp"] = int(self.exp.timestamp())
        return d


# ──────────────────────────────────────────────────────────────────────────────
# Issuer (sign ES256)
# ──────────────────────────────────────────────────────────────────────────────


class TokenIssuer:
    """Emite tokens firmados ES256 por capa.

    Implementación real (Sprint 2):
        import jwt
        private_key = serialization.load_pem_private_key(path.read_bytes(), password=None)
        return jwt.encode(payload, private_key, algorithm='ES256')
    """

    @staticmethod
    def issue_dept(
        *,
        sub: str,
        staff_id: str,
        department_id: str,
        company_id: str,
        auth_method: str,
        biometric_verified: bool,
        sign_count: int,
        cupula_scope_id: Optional[str],
    ) -> str:
        """Emite token-dept ES256. Retorna JWT string."""
        now = datetime.now(timezone.utc)
        token = TokenDept(
            sub=sub,
            staff_id=staff_id,
            department_id=department_id,
            company_id=company_id,
            auth_method=auth_method,
            biometric_verified=biometric_verified,
            sign_count=sign_count,
            cupula_scope_id=cupula_scope_id,
            iat=now,
            exp=now + timedelta(hours=TOKEN_TTL_HOURS),
            jti=str(uuid.uuid4()),
            iss=ISS_DEPT_TEMPLATE.format(dept_id=department_id),
        )
        # SPRINT 2: firma real con jwt.encode(payload, DEPT_PRIVATE_KEY, ES256)
        logger.warning("STUB issue_dept — no firma real")
        return f"<JWT-DEPT-STUB-{token.jti}>"

    @staticmethod
    def issue_empresa(*, dept_token: TokenDept, company_role_code: str,
                     security_level: int, requires_token_level: str) -> str:
        """Emite token-empresa con link cascade al token-dept padre."""
        now = datetime.now(timezone.utc)
        token = TokenEmpresa(
            sub=dept_token.sub,
            staff_id=dept_token.staff_id,
            department_id=dept_token.department_id,
            company_id=dept_token.company_id,
            company_role_code=company_role_code,
            security_level=security_level,
            requires_token_level=requires_token_level,
            cupula_scope_id=dept_token.cupula_scope_id,
            dept_token_jti=dept_token.jti,
            iat=now,
            exp=now + timedelta(hours=TOKEN_TTL_HOURS),
            jti=str(uuid.uuid4()),
            iss=ISS_EMPRESA_TEMPLATE.format(company_id=dept_token.company_id),
        )
        logger.warning("STUB issue_empresa — no firma real")
        return f"<JWT-EMPRESA-STUB-{token.jti}>"

    @staticmethod
    def issue_grupo(*, empresa_token: TokenEmpresa, group_role_code: str,
                   cross_empresa_companies: list[str]) -> str:
        """Emite token-grupo. Sólo si rol lo permite. Audit severity=CRITICAL."""
        token = TokenGrupo(
            sub=empresa_token.sub,
            staff_id=empresa_token.staff_id,
            department_id=empresa_token.department_id,
            company_id=empresa_token.company_id,
            group_role_code=group_role_code,
            security_level=empresa_token.security_level,
            cross_empresa_companies=cross_empresa_companies,
            empresa_token_jti=empresa_token.jti,
            cupula_scope_id=empresa_token.cupula_scope_id,
        )
        logger.warning("STUB issue_grupo — no firma real, audit CRITICAL pendiente")
        return f"<JWT-GRUPO-STUB-{token.jti}>"


# ──────────────────────────────────────────────────────────────────────────────
# Verifier (verify ES256 + cascade chain + cosign chain of trust)
# ──────────────────────────────────────────────────────────────────────────────


class TokenVerifier:
    """Verifica tokens cascade. Sprint 2 implementación real con PyJWT + cosign."""

    @staticmethod
    def verify_cosign_chain_at_boot() -> bool:
        """Verifica cosign signatures de las 3 claves públicas al arrancar backend.

        Llamado 1× en startup main.py. Si falla → backend no arranca (fail-closed).

        Implementación Sprint 2:
            subprocess.run(['cosign', 'verify-blob', '--key', COSIGN_ROOT_PUBLIC_KEY,
                            '--signature', DEPT_PUBLIC_KEY_SIG, DEPT_PUBLIC_KEY])
        """
        logger.warning("STUB verify_cosign_chain_at_boot — siempre True")
        return True

    @staticmethod
    def verify_dept(token_jwt: str) -> Optional[TokenDept]:
        """Verifica firma ES256 con DEPT_PUBLIC_KEY. Retorna TokenDept o None."""
        logger.warning("STUB verify_dept — no firma real")
        return None  # SPRINT 2: jwt.decode(token, DEPT_PUBLIC_KEY, algorithms=['ES256'])

    @staticmethod
    def verify_empresa(token_jwt: str, expected_dept_jti: str) -> Optional[TokenEmpresa]:
        """Verifica empresa + chain (empresa.dept_token_jti == expected_dept_jti)."""
        logger.warning("STUB verify_empresa")
        return None

    @staticmethod
    def verify_grupo(token_jwt: str, expected_empresa_jti: str) -> Optional[TokenGrupo]:
        """Verifica grupo + chain (grupo.empresa_token_jti == expected_empresa_jti)."""
        logger.warning("STUB verify_grupo")
        return None

    @staticmethod
    def effective_level(token_dept: Optional[TokenDept],
                       token_empresa: Optional[TokenEmpresa],
                       token_grupo: Optional[TokenGrupo]) -> AuthLevel:
        """Nivel efectivo = el más alto verificado en cascade. Cero si nada."""
        if token_grupo and token_empresa and token_dept:
            return AuthLevel.GRUPO
        if token_empresa and token_dept:
            return AuthLevel.EMPRESA
        if token_dept:
            return AuthLevel.DEPT
        raise ValueError("No hay token válido en cascade")


# ──────────────────────────────────────────────────────────────────────────────
# Decorator @requires_token_level
# ──────────────────────────────────────────────────────────────────────────────


def requires_token_level(level: AuthLevel):
    """Decorator FastAPI: exige nivel mínimo del token cascade.

    Lee request.state.effective_token_level (seteado por middleware).
    Si insuficiente → 403.

    Uso:
        @router.get("/cross-empresa/components")
        @requires_token_level(AuthLevel.GRUPO)
        def list_cross_empresa(...): ...
    """
    from functools import wraps

    def deco(fn):
        @wraps(fn)
        async def wrapper(*args, **kwargs):
            # SPRINT 2: extraer request del kwargs (FastAPI Depends pattern)
            # request: Request = kwargs.get("request") or args[0]
            # effective = getattr(request.state, "effective_token_level", "DEPT")
            # if AuthLevel[effective] < level:
            #     raise HTTPException(403, detail=...)
            return await fn(*args, **kwargs)
        return wrapper
    return deco


__all__ = [
    "AuthLevel",
    "TokenDept",
    "TokenEmpresa",
    "TokenGrupo",
    "TokenIssuer",
    "TokenVerifier",
    "requires_token_level",
    "TOKEN_TTL_HOURS",
    "REFRESH_TTL_DAYS",
    "GRUPO_COMPANIES",
]
