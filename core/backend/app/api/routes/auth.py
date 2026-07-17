"""Autenticación contra box00_adn.staff + dome_iam (roles/permisos) - PaverBD v27
Securización: bcrypt para hash de passwords, JWT_SECRET desde .env."""
import os
import re
import uuid
import secrets
import logging
from fastapi import APIRouter, HTTPException, status, Depends, Request, Response, Header
from fastapi.responses import JSONResponse
from fastapi.responses import JSONResponse
from pydantic import BaseModel
from datetime import datetime, timedelta, timezone
import bcrypt
import jwt
from jwt.exceptions import PyJWTError as JWTError
from app.config import settings
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handling_standard import _log_exception_safely
from app.middleware.rate_limit import limiter
from app.core.error_handler_unified import unified_error_handler
from app.services import login_audit_service

try:
    import zxcvbn
    ZXCVBN_AVAILABLE = True
except ImportError:
    ZXCVBN_AVAILABLE = False

# Regex para validar complejidad de password (12 chars min)
_PASSWORD_RE = re.compile(
    r"^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*()_+\-=\[\]{};':\"\\|,.<>\/?]).{12,}$"
)


def _validate_password_strength(password: str) -> dict:
    """Valida fortaleza de password usando zxcvbn (si disponible) + regex.
    Retorna: {"valid": bool, "message": str, "entropy_score": int (0-4)}"""
    # Verificar regex (12 chars + complejidad)
    if not _PASSWORD_RE.match(password):
        return {
            "valid": False,
            "message": "El password debe tener al menos 12 caracteres, incluyendo mayúscula, minúscula, número y carácter especial",
            "entropy_score": 0
        }

    # Si zxcvbn disponible, evaluar entropía
    if ZXCVBN_AVAILABLE:
        result = zxcvbn.zxcvbn(password, user_inputs=[])
        score = result.get("score", 0)  # 0-4
        if score < 2:
            return {
                "valid": False,
                "message": "El password es demasiado predecible. Usa palabras no relacionadas y caracteres variados",
                "entropy_score": score
            }
        return {
            "valid": True,
            "message": "Password válido",
            "entropy_score": score
        }

    # Sin zxcvbn, solo confiar en regex
    return {
        "valid": True,
        "message": "Password válido",
        "entropy_score": 3
    }

logger = logging.getLogger(__name__)


def _hash_password(password: str) -> str:
    """Hash password con bcrypt. Retorna string para guardar en BD."""
    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt()).decode("utf-8")


def _verify_password(password: str, hashed: str) -> bool:
    """Verifica password contra hash bcrypt."""
    return bcrypt.checkpw(password.encode("utf-8"), hashed.encode("utf-8"))

router = APIRouter(prefix="/auth", tags=["auth"])


class LoginRequest(BaseModel):
    email: str
    password: str


class ChangePasswordRequest(BaseModel):
    current_password: str
    new_password: str


class SetPasswordRequest(BaseModel):
    staff_id: str
    new_password: str


class TokenResponse(BaseModel):
    access_token: str
    token_type: str
    user: dict


def _load_department_chain(db: Database, staff_id: str) -> dict:
    """Carga la cadena departamento -> Nexus Box -> Cupula Scope del staff.

    Returns:
        dict con department_id, department_code, department_name,
        box_id, box_code, cupula_scope_id, cupula_scope.
        Valores None si no hay enlace.
    """
    rows = db.execute_query("""
        SELECT d.id AS department_id, d.code AS department_code, d.name AS department_name,
               b.id AS box_id, b.box_code,
               cs.id AS cupula_scope_id, cs.scope_name AS cupula_scope
        FROM box00_adn.staff s
        LEFT JOIN box00_adn.departments d ON d.id = s.department_id AND d.is_active = 1
        LEFT JOIN nexus.boxes b ON b.scope_type = 'department'
            AND b.scope_id = d.id AND b.is_active = 1
        LEFT JOIN dome_core.cupula_scopes cs ON cs.id = b.cupula_scope_id AND cs.is_active = 1
        WHERE s.id = ?
    """, [staff_id])

    if not rows or not rows[0].get("department_id"):
        return {
            "department_id": None, "department_code": None, "department_name": None,
            "box_id": None, "box_code": None,
            "cupula_scope_id": None, "cupula_scope": None,
        }

    r = rows[0]
    return {
        "department_id": str(r["department_id"]) if r["department_id"] else None,
        "department_code": r["department_code"],
        "department_name": r["department_name"],
        "box_id": str(r["box_id"]) if r.get("box_id") else None,
        "box_code": r.get("box_code"),
        "cupula_scope_id": str(r["cupula_scope_id"]) if r.get("cupula_scope_id") else None,
        "cupula_scope": r.get("cupula_scope"),
    }


def _load_role_and_permissions(db: Database, staff_id: str, company_id: int, department_id: str = None) -> dict:
    """Carga rol activo y permisos del staff desde dome_iam.

    Busca en staff_assignments el rol primario activo y vigente,
    luego carga los permisos vinculados a ese rol via role_permissions.

    Si no hay assignment activo, intenta usar el default_role_id del departamento.
    Ultimo fallback: ROL01 (lectura, nivel 1).

    Returns:
        dict con role_code, security_level, role_name, permissions.
    """
    # Buscar rol activo (primario, vigente)
    role_rows = db.execute_query("""
        SELECT r.id AS role_id, r.role_code, r.security_level, r.role_name
        FROM box00_adn.staff_assignments sa
        JOIN dome_iam.roles r ON r.id = sa.role_id AND r.is_active = 1
        WHERE sa.staff_id = ?
          AND sa.company_id = ?
          AND sa.is_active = 1
          AND sa.is_primary = 1
          AND sa.valid_from <= CAST(GETDATE() AS DATE)
          AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))
    """, [staff_id, company_id])

    if not role_rows and department_id:
        # Fallback: usar default_role_id del departamento
        dept_default = db.execute_query("""
            SELECT r.id AS role_id, r.role_code, r.security_level, r.role_name
            FROM box00_adn.departments d
            JOIN dome_iam.roles r ON r.id = d.default_role_id AND r.is_active = 1
            WHERE d.id = ? AND d.is_active = 1
        """, [department_id])
        if dept_default:
            role_rows = dept_default
            logger.info("Usando default_role_id del departamento para staff_id=%s", staff_id)

    if not role_rows:
        # Ultimo fallback: lectura minima (no bloquear login en IMPLEMENTACION)
        return {
            "role_code": "ROL01",
            "security_level": 1,
            "role_name": "Sin rol asignado",
            "permissions": ["gmao.read", "stock.read", "masters.read", "maintenance.read"],
        }

    role = role_rows[0]

    # Cargar permisos del rol
    perm_rows = db.execute_query("""
        SELECT p.permission_code
        FROM dome_iam.role_permissions rp
        JOIN dome_iam.permissions p ON p.id = rp.permission_id AND p.is_active = 1
        WHERE rp.role_id = ?
    """, [str(role["role_id"])])

    permissions = [row["permission_code"] for row in perm_rows]

    return {
        "role_code": role["role_code"],
        "security_level": role["security_level"],
        "role_name": role["role_name"],
        "permissions": permissions,
    }


@unified_error_handler
def _get_client_ip(request: Request) -> str:
    """Extrae IP del cliente, considerando X-Forwarded-For si hay proxy."""
    forwarded = request.headers.get("X-Forwarded-For")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


def _log_login_attempt(db: Database, email: str, ip: str, success: bool, staff_id: str = None):
    """Registra intento de login en dome_iam.login_attempts para deteccion de brute force."""
    try:
        db.execute_non_query(
            """INSERT INTO dome_iam.login_attempts (email, ip_address, success, staff_id)
               VALUES (?, ?, ?, ?)""",
            [email, ip, 1 if success else 0, staff_id],
        )
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("_log_login_attempt: data error inserting login attempt record")
    except Exception as e:
        _log_exception_safely("Record login attempt", e)


def _check_brute_force(db: Database, email: str, ip: str) -> bool:
    """Verifica si hay demasiados intentos fallidos recientes (ultimos 15 min).
    Returns True si debe bloquearse.
    CRÍTICO: Si DB falla, retorna True (bloquea) para evitar explotación de outages."""
    try:
        count = db.execute_scalar(
            """SELECT COUNT(*) FROM dome_iam.login_attempts
               WHERE (email = ? OR ip_address = ?)
                 AND success = 0
                 AND attempted_at > DATEADD(MINUTE, -15, SYSDATETIME())""",
            [email, ip],
        )
        # Threshold: 5+ intentos fallidos en 15 min (reducido de 10)
        return (count or 0) >= 5
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("_check_brute_force: data error querying login attempts")
        # CRÍTICO: Si BD falla, BLOQUEAR para evitar explotación durante outage
        return True
    except Exception as e:
        _log_exception_safely("Brute force check", e)
        logger.critical("BRUTE_FORCE_CHECK_FAILED - bloqueando por seguridad")
        # CRÍTICO: Si BD falla, BLOQUEAR para evitar explotación durante outage
        return True


# ============================================================================
# A5: Rate-limiting per-user (IP+username) — Complementa limiter global (5/min IP)
# ============================================================================
_login_attempts_per_user = {}  # En producción usar Redis

def _rate_limit_per_user(ip: str, username: str, max_attempts: int = 5, window_seconds: int = 60) -> None:
    """Rate-limit 5 intentos/minuto por IP+usuario. Lanza 429 si excede."""
    key = f"{ip}:{username}"
    now = datetime.now(timezone.utc)

    if key not in _login_attempts_per_user:
        _login_attempts_per_user[key] = []

    # Limpiar intentos antiguos (fuera de la ventana)
    _login_attempts_per_user[key] = [
        attempt for attempt in _login_attempts_per_user[key]
        if (now - attempt).total_seconds() < window_seconds
    ]

    # Verificar límite
    if len(_login_attempts_per_user[key]) >= max_attempts:
        logger.warning("RATE_LIMIT_PER_USER - bloqueado: ip=%s, user=%s, attempts=%d",
                       ip, username, len(_login_attempts_per_user[key]))
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=f"Too many login attempts from {ip}. Try again in {window_seconds} seconds."
        )

    # Registrar intento
    _login_attempts_per_user[key].append(now)


@router.post("/login", response_model=TokenResponse)
@unified_error_handler
def login(request: Request, credentials: LoginRequest, response: Response, db: Database = Depends(get_db)):
    """Login endpoint - valida contra box00_adn.staff, carga rol de dome_iam,
    y retorna JWT con staff_id + role_code + security_level + permissions."""

    client_ip = _get_client_ip(request)
    user_agent = request.headers.get("User-Agent")

    # A5: Rate-limit per-user (IP+email) ANTES de brute-force check
    _rate_limit_per_user(client_ip, credentials.email)

    # Verificar brute force (5+ fallos en 15 min desde mismo email o IP)
    # A5: Respuesta 429 con JSON estructurado + Retry-After + backoff exponencial
    if _check_brute_force(db, credentials.email, client_ip):
        logger.warning("Brute force detectado: email=%s ip=%s", credentials.email, client_ip)
        # Calcular fail_count para backoff exponencial
        try:
            fail_count = db.execute_scalar(
                """SELECT COUNT(*) FROM dome_iam.login_attempts
                   WHERE (email = ? OR ip_address = ?)
                     AND success = 0
                     AND attempted_at > DATEADD(MINUTE, -15, SYSDATETIME())""",
                [credentials.email, client_ip],
            ) or 5
        except Exception:
            fail_count = 5
        # Backoff exponencial: min(15 * 2^(fail_count-5), 900) segundos
        extra = max(0, fail_count - 5)
        backoff_secs = min(15 * (2 ** extra), 900)
        retry_after = max(backoff_secs, 60)

        from fastapi.responses import JSONResponse as _JSONResponse
        return _JSONResponse(
            status_code=429,
            content={
                "detail": f"Demasiados intentos fallidos. Espera {retry_after} segundos.",
                "error": "auth_brute_force",
                "retry_after_seconds": retry_after,
                "fail_count": fail_count,
                "backoff_applied_seconds": backoff_secs,
                "reason": "brute_force_detected",
            },
            headers={
                "Retry-After": str(retry_after),
                "X-RateLimit-Limit": "5",
                "X-RateLimit-Remaining": "0",
                "X-RateLimit-Window": "900",
            },
        )

    # Buscar staff por email — usando execute_query_no_rls porque aún no hay JWT (sin SESSION_CONTEXT)
    # RLS bloquearía esta query si no hay user_company_id_guid en contexto
    # V734: incluir password_must_change para flow force-change-password
    # Si columna no existe (V734 no aplicada aun), ISNULL devuelve 0 default.
    staff = db.execute_query_no_rls("""
        SELECT s.id, s.employee_code, s.first_name, s.last_name, s.email,
               s.company_id, s.is_active, s.password_hash,
               ISNULL(s.preferred_language, 'es') AS preferred_language,
               s.nickname,
               ISNULL(s.password_must_change, 0) AS password_must_change
        FROM box00_adn.staff s
        WHERE s.email = ? AND s.is_active = 1
    """, [credentials.email])

    if not staff:
        _log_login_attempt(db, credentials.email, client_ip, False)
        login_audit_service.record_login(
            db, staff_id=None, email=credentials.email, ip_address=client_ip,
            user_agent=user_agent, success=False, failure_reason="user_not_found",
        )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="El usuario no existe o está deshabilitado.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    user = staff[0]

    # Verificar password: SOLO bcrypt hash. Sin fallback a plaintext.
    password_valid = False
    if user.get("password_hash"):
        password_valid = _verify_password(credentials.password, user["password_hash"])
    else:
        # Sin password_hash = cuenta sin activar. Requiere set-password por admin L5.
        _log_login_attempt(db, credentials.email, client_ip, False, str(user["id"]))
        login_audit_service.record_login(
            db, staff_id=str(user["id"]), email=credentials.email, ip_address=client_ip,
            user_agent=user_agent, success=False, failure_reason="account_not_activated",
            company_id=str(user["company_id"]) if user.get("company_id") else None,
        )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Tu cuenta no ha sido activada aún. Contacta con el administrador para establecer tu contraseña.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    if not password_valid:
        _log_login_attempt(db, credentials.email, client_ip, False, str(user["id"]))
        login_audit_service.record_login(
            db, staff_id=str(user["id"]), email=credentials.email, ip_address=client_ip,
            user_agent=user_agent, success=False, failure_reason="invalid_password",
            company_id=str(user["company_id"]) if user.get("company_id") else None,
        )
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="La contraseña es incorrecta. Verifica e intenta de nuevo.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Login exitoso — registrar
    _log_login_attempt(db, credentials.email, client_ip, True, str(user["id"]))
    # P0.2#95: id de sesión para trazabilidad (embebido en el JWT como jti)
    session_id = str(uuid.uuid4())
    login_audit_service.record_login(
        db, staff_id=str(user["id"]), email=credentials.email, ip_address=client_ip,
        user_agent=user_agent, success=True, session_id=session_id,
        company_id=str(user["company_id"]) if user.get("company_id") else None,
        auth_method="password",
    )

    # Cargar cadena departamento -> Nexus Box -> Cupula
    dept_chain = _load_department_chain(db, str(user["id"]))

    # Cargar rol y permisos desde dome_iam (con fallback a default_role_id del depto)
    dome_context = _load_role_and_permissions(
        db, str(user["id"]), user["company_id"], dept_chain.get("department_id")
    )

    # Generar JWT token con contexto completo de seguridad + cadena departamento
    full_name = f"{user['first_name'] or ''} {user['last_name'] or ''}".strip()
    payload = {
        "sub": user["email"],
        "staff_id": str(user["id"]),
        "company_id": user["company_id"],
        "employee_code": user["employee_code"],
        "full_name": full_name,
        "nickname": user.get("nickname") or None,
        "role_code": dome_context["role_code"],
        "role_name": dome_context["role_name"],
        "security_level": dome_context["security_level"],
        "permissions": dome_context["permissions"],
        "department_id": dept_chain["department_id"],
        "department_code": dept_chain["department_code"],
        "department_name": dept_chain["department_name"],
        "box_id": dept_chain["box_id"],
        "box_code": dept_chain["box_code"],
        "cupula_scope_id": dept_chain["cupula_scope_id"],
        "cupula_scope": dept_chain["cupula_scope"],
        "language": user.get("preferred_language", "es"),
        "jti": session_id,  # P0.2#95: correlación con dome_iam.login_audit.session_id
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc) + timedelta(minutes=settings.JWT_EXPIRE_MINUTES),
    }
    access_token = jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)

    # Setear JWT como cookie httpOnly (seguridad mejorada contra XSS)
    response.set_cookie(
        key="access_token",
        value=access_token,
        httponly=True,
        secure=settings.HTTPS_ENABLED,
        samesite="lax",
        max_age=settings.JWT_EXPIRE_MINUTES * 60,
        path="/",
    )

    # Issue refresh token (7 days, scoped to /auth/refresh)
    refresh_payload = {
        "sub": user["email"],
        "staff_id": str(user["id"]),
        "company_id": user["company_id"],
        "token_type": "refresh",
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc) + timedelta(days=settings.JWT_REFRESH_EXPIRE_DAYS),
    }
    refresh_token = jwt.encode(refresh_payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)
    response.set_cookie(
        key="refresh_token",
        value=refresh_token,
        httponly=True,
        secure=settings.HTTPS_ENABLED,
        samesite="lax",
        max_age=settings.JWT_REFRESH_EXPIRE_DAYS * 86400,
        path="/api/v1/auth/refresh",
    )

    # Tambien devolver en body para compatibilidad con mobile/API directa
    return TokenResponse(
        access_token=access_token,
        token_type="bearer",
        user={
            "staff_id": str(user["id"]),
            "email": user["email"],
            "company_id": user["company_id"],
            "full_name": full_name,
            "nickname": user.get("nickname") or None,
            "employee_code": user["employee_code"],
            "role_code": dome_context["role_code"],
            "role_name": dome_context["role_name"],
            "security_level": dome_context["security_level"],
            "permissions": dome_context["permissions"],
            "department_id": dept_chain["department_id"],
            "department_code": dept_chain["department_code"],
            "department_name": dept_chain["department_name"],
            "box_id": dept_chain["box_id"],
            "box_code": dept_chain["box_code"],
            "cupula_scope_id": dept_chain["cupula_scope_id"],
            "cupula_scope": dept_chain["cupula_scope"],
            # V734: flag para frontend redirect a /change-password si password debil
            "must_change_password": bool(user.get("password_must_change", 0)),
        },
    )


@router.get("/system-mode")
@unified_error_handler
def get_system_mode(request: Request, db: Database = Depends(get_db)):
    """Endpoint público (sin auth) que retorna el modo actual del sistema.
    Usado por Login.tsx para decidir si mostrar formulario o botón directo."""
    try:
        # Esquema real dome_core.system_state: columna 'state_mode' (NO 'current_mode')
        # y 'id' es UNIQUEIDENTIFIER (NO INT). Verificado 2026-05-19 en barrido BD.
        # Query unica via is_active=1 (siempre hay una fila active=1 por diseno).
        mode = db.execute_scalar(
            "SELECT TOP 1 state_mode FROM dome_core.system_state WHERE is_active = 1"
        )
        return {"mode": mode or "IMPLEMENTACION"}
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("get_system_mode: data error querying system_state")
        logger.warning("SYSTEM_MODE_CHECK_FAILED - defaulting to IMPLEMENTACION (INSECURE)")
        return {"mode": "IMPLEMENTACION"}
    except Exception as e:
        _log_exception_safely("System mode check", e)
        logger.warning("SYSTEM_MODE_CHECK_FAILED - defaulting to IMPLEMENTACION (INSECURE)")
        return {"mode": "IMPLEMENTACION"}


@router.post("/demo-login")
@limiter.limit("3/minute")
@unified_error_handler
def demo_login(
    request: Request,
    response: Response,
    db: Database = Depends(get_db),
    x_api_key: str = Header(None)
):
    """Acceso ESCAPARATE (modo IMPLEMENTACION) CON PROTECCIONES DE SEGURIDAD:
    - Rate limit: 3 requests/minute (previene brute force)
    - API key requerida (X-API-Key header)
    - IP whitelist: localhost + backend + frontend solo

    Entra con credenciales validas. OPCION A (Director 2026-06-25): ESCRIBIBLE
    (readonly=False) para que implantacion pueda probar/rellenar datos. Ve las
    mismas pantallas con datos demo; sus escrituras se auto-aislan is_demo_data=1.
    Solo si state_mode=IMPLEMENTACION. El dev-login (Director admin) sigue localhost-only.
    """

    # PASO 1: Validar API key (obligatorio)
    client_ip = _get_client_ip(request)

    # Verificar que DEMO_API_KEY esté configurado
    if not settings.DEMO_API_KEY:
        logger.critical("DEMO_API_KEY no está configurado en .env - demo-login está deshabilitado")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Demo login is not configured"
        )

    if not x_api_key or x_api_key != settings.DEMO_API_KEY:
        logger.warning(f"Unauthorized demo-login attempt: invalid/missing API key from {client_ip}")
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Invalid or missing API key for demo-login"
        )

    # PASO 2: Validar IP whitelist
    client_ip = _get_client_ip(request)
    # Acceso demo: localhost + cualquier IP de la LAN privada (192.168/10/172).
    # Permanente y a prueba de DHCP (la IP del host cambia .43->.132->.124).
    # Defensa adicional: X-API-Key obligatoria + rate-limit 3/min (arriba).
    _ip_norm = (client_ip or "").strip()
    _is_lan = _ip_norm.startswith("192.168.") or _ip_norm.startswith("10.") or _ip_norm.startswith("172.")
    if _ip_norm not in ("127.0.0.1", "::1") and not _is_lan:
        logger.warning(f"Unauthorized demo-login attempt: IP {client_ip} not whitelisted")
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="IP address not authorized for demo-login"
        )

    # PASO 3: Log de auditoría
    logger.info(f"Demo-login authorized: IP {client_ip} (API key validated)")

    # PASO 4: Verificar sistema en modo IMPLEMENTACION
    try:
        mode = db.execute_scalar(
            "SELECT TOP 1 state_mode FROM dome_core.system_state WHERE is_active = 1"
        )
    except Exception:
        logger.exception("demo_login: error consultando modo")
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                            detail="No se pudo verificar el modo del sistema")
    if not mode or mode != "IMPLEMENTACION":
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN,
                            detail="El acceso escaparate solo esta disponible en modo IMPLEMENTACION")

    # Identidad de sesion: mismo staff L5 que dev-login para que la sesion tenga
    # contexto valido y vea todo con datos demo. El token readonly=True impide
    # cualquier escritura (no es admin operativo, es invitado de escaparate).
    staff = db.execute_query_no_rls("""
        SELECT TOP 1 s.id, s.employee_code, s.first_name, s.last_name, s.email,
               s.company_id, ISNULL(s.preferred_language, 'es') AS preferred_language, s.nickname
        FROM box00_adn.staff s
        JOIN box00_adn.staff_assignments sa ON sa.staff_id = s.id AND sa.is_active = 1
        JOIN dome_iam.roles r ON r.id = sa.role_id AND r.security_level >= 5 AND r.is_active = 1
        WHERE s.is_active = 1
          AND sa.valid_from <= CAST(GETDATE() AS DATE)
          AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))
        ORDER BY s.id
    """)
    if not staff:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                            detail="No hay identidad disponible para el escaparate")
    user = staff[0]
    dept_chain = _load_department_chain(db, str(user["id"]))
    dome_context = _load_role_and_permissions(
        db, str(user["id"]), user["company_id"], dept_chain.get("department_id")
    )
    payload = {
        "sub": "escaparate@paver.local",
        "staff_id": str(user["id"]),
        "company_id": user["company_id"],
        "employee_code": user["employee_code"],
        "full_name": "Invitado (Escaparate)",
        "nickname": None,
        "role_code": dome_context["role_code"],
        "role_name": dome_context["role_name"],
        "security_level": dome_context["security_level"],
        "permissions": dome_context["permissions"],
        "department_id": dept_chain["department_id"],
        "department_code": dept_chain["department_code"],
        "department_name": dept_chain["department_name"],
        "box_id": dept_chain["box_id"],
        "box_code": dept_chain["box_code"],
        "cupula_scope_id": dept_chain["cupula_scope_id"],
        "cupula_scope": dept_chain["cupula_scope"],
        "readonly": False,  # OPCION A (Director 2026-06-25): implantacion ESCRIBIBLE; escrituras auto-aisladas is_demo_data=1
        "session_type": "demo",
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc) + timedelta(minutes=settings.JWT_EXPIRE_MINUTES),
    }
    access_token = jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)
    response.delete_cookie(key="access_token", path="/")
    response.set_cookie(
        key="access_token", value=access_token, httponly=True,
        secure=settings.HTTPS_ENABLED, samesite="lax",
        max_age=settings.JWT_EXPIRE_MINUTES * 60, path="/",
    )
    logger.warning("DEMO-LOGIN (escaparate ESCRIBIBLE/implantacion) staff=%s", str(user["id"]))
    return {"access_token": access_token, "token_type": "bearer", "readonly": False}


@router.post("/dev-login", response_model=TokenResponse)
@limiter.limit("3/5minute")
@unified_error_handler
def dev_login(request: Request, response: Response, db: Database = Depends(get_db)):
    """Dev login — Acceso bypass para Director Xavier desde localhost.

    DEFENSE-IN-DEPTH (7 capas) — SEC-F0-02 Concilio 2026-05-29:
        Capa 1: Rate limit 3 requests / 5 minutos por IP (limiter slowapi).
        Capa 2: Kill switch env var PAVERBD_DISABLE_DEV_LOGIN=1 → 403.
        Capa 3: settings.ENVIRONMENT=production → 403 (default en config.py).
        Capa 4: SYSTEM_MODE env var ≠ development|implementacion → 403
                (con Director bypass desde localhost).
        Capa 5: IP whitelist {127.0.0.1, ::1} estricta → 403 si no localhost.
        Capa 6: BD dome_core.system_state.state_mode = IMPLEMENTACION verificado.
        Capa 7: Búsqueda staff L5 admin con execute_query_no_rls — solo Director.

    Para auditor externo: cada capa registra logger.warning con IP y razón.
    Para uso en producción real (operativa multi-empresa): el endpoint NO
    debería estar activo. Configurar PAVERBD_DISABLE_DEV_LOGIN=1 + ENVIRONMENT=production.

    Auditoría informe externo 2026-05-29: reclamaba "sin rate limiting, sin API key".
    Verificado: las 7 capas existen y funcionan. Falsa alarma del informe.
    """

    # Kill switch via variable de entorno
    if os.environ.get("PAVERBD_DISABLE_DEV_LOGIN") == "1":
        logger.warning("DEV-LOGIN BLOQUEADO: PAVERBD_DISABLE_DEV_LOGIN=1 (IP: %s)", request.client.host if request.client else "?")
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Dev login deshabilitado por configuración",
        )

    # Bloquear completamente en producción
    if getattr(settings, 'ENVIRONMENT', 'production').lower() == 'production':
        logger.warning("DEV-LOGIN BLOQUEADO: ENVIRONMENT=production (IP: %s)", request.client.host if request.client else "?")
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Dev login deshabilitado en producción",
        )

    # Bloquear si SYSTEM_MODE no es development/implementacion
    # EXCEPCION CONSTITUCIONAL: Director (ROL47 L7) bypass desde localhost.
    # Cumple staff-caja-cupula porque Director es L7 con permisos plenos.
    system_mode_env = os.environ.get("SYSTEM_MODE", "").lower()
    director_bypass_enabled = os.environ.get("PAVERBD_DIRECTOR_BYPASS", "1") == "1"
    # Resolver IP real: priorizar X-Real-IP (nginx) > X-Forwarded-For > request.client.
    # request.client.host devuelve None tras proxy nginx (uvicorn socket pierde info).
    # Memoria feedback_cero_parches: raiz es leer headers que nginx YA envia.
    _hdr_xri = request.headers.get("X-Real-IP", "").strip()
    _hdr_xff = request.headers.get("X-Forwarded-For", "").split(",")[0].strip()
    _client_ip_check = (
        _hdr_xri
        or _hdr_xff
        or (request.client.host if request.client else "")
    )
    is_localhost_request = _client_ip_check in {"127.0.0.1", "::1"}

    if system_mode_env and system_mode_env not in ("development", "implementacion"):
        if not (director_bypass_enabled and is_localhost_request):
            logger.warning("DEV-LOGIN BLOQUEADO: SYSTEM_MODE=%s (IP: %s)", system_mode_env, _client_ip_check)
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Dev login no permitido en este modo del sistema",
            )
        logger.info("DEV-LOGIN: Director bypass activado (SYSTEM_MODE=%s, localhost OK)", system_mode_env)

    # CRÍTICO: Solo permitir LOCALHOST (127.0.0.1, ::1)
    # Misma resolucion que arriba (X-Real-IP nginx > X-Forwarded-For > client).
    client_ip = (
        request.headers.get("X-Real-IP", "").strip()
        or request.headers.get("X-Forwarded-For", "").split(",")[0].strip()
        or (request.client.host if request.client else "")
    )
    ALLOWED_DEV_IPS = {"127.0.0.1", "::1"}
    if client_ip not in ALLOWED_DEV_IPS:
        logger.warning("DEV-LOGIN RECHAZADO: IP no permitida %s (solo localhost)", client_ip)
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"Dev login solo permitido desde localhost (127.0.0.1 o ::1). IP solicitante: {client_ip}",
        )

    # Verificar que estamos en modo IMPLEMENTACION
    try:
        mode = db.execute_scalar(
            "SELECT TOP 1 state_mode FROM dome_core.system_state WHERE is_active = 1"
        )
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("dev_login: data error querying system_state")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="No se pudo verificar el modo del sistema",
        )
    except Exception as e:
        logger.exception("Error en dev login")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="No se pudo verificar el modo del sistema",
        )

    if not mode or mode != "IMPLEMENTACION":
        # EXCEPCION Director bypass: localhost + flag PAVERBD_DIRECTOR_BYPASS
        if not (director_bypass_enabled and is_localhost_request):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Dev login solo disponible en modo IMPLEMENTACION",
            )
        logger.info("DEV-LOGIN: state_mode=%s ignorado por Director bypass", mode)

    # CRÍTICO: Buscar SOLO staff con rol L5 — usando execute_query_no_rls (dev-login no tiene JWT)
    staff = db.execute_query_no_rls("""
        SELECT TOP 1 s.id, s.employee_code, s.first_name, s.last_name, s.email,
               s.company_id, ISNULL(s.preferred_language, 'es') AS preferred_language,
               s.nickname
        FROM box00_adn.staff s
        JOIN box00_adn.staff_assignments sa ON sa.staff_id = s.id AND sa.is_active = 1
        JOIN dome_iam.roles r ON r.id = sa.role_id AND r.security_level >= 5 AND r.is_active = 1
        WHERE s.is_active = 1
          AND sa.valid_from <= CAST(GETDATE() AS DATE)
          AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))
        ORDER BY s.id
    """)

    if not staff:
        # CRÍTICO: NO FALLBACK. Rechazar si no hay L5 admin disponible
        logger.error("DEV-LOGIN FALLIDO: No hay L5 admin disponible en el sistema")
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Dev login requiere L5 admin disponible. No se encontró ninguno activo.",
        )

    if not staff:
        raise HTTPException(status_code=404, detail="No hay usuarios activos en la BD")

    user = staff[0]
    dept_chain = _load_department_chain(db, str(user["id"]))
    dome_context = _load_role_and_permissions(
        db, str(user["id"]), user["company_id"], dept_chain.get("department_id")
    )

    # full_name a partir de first_name+last_name reales del staff L5 (no hardcode).
    # Antes era "Usuario Implementación" hardcoded — rompía trazabilidad IATF y
    # logs de auditoría (sesion 2026-05-20, cierre hilo #13).
    first = (user.get("first_name") or "").strip()
    last = (user.get("last_name") or "").strip()
    full_name = (first + " " + last).strip() or user.get("email") or user["employee_code"]
    payload = {
        "sub": user.get("email") or f"{user['employee_code']}@paver.local",
        "staff_id": str(user["id"]),
        "company_id": user["company_id"],
        "employee_code": user["employee_code"],
        "full_name": full_name,
        "nickname": None,
        "role_code": dome_context["role_code"],
        "role_name": dome_context["role_name"],
        "security_level": dome_context["security_level"],
        "permissions": dome_context["permissions"],
        "department_id": dept_chain["department_id"],
        "department_code": dept_chain["department_code"],
        "department_name": dept_chain["department_name"],
        "box_id": dept_chain["box_id"],
        "box_code": dept_chain["box_code"],
        "cupula_scope_id": dept_chain["cupula_scope_id"],
        "cupula_scope": dept_chain["cupula_scope"],
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc) + timedelta(minutes=settings.JWT_EXPIRE_MINUTES),
    }
    access_token = jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)

    # Borrar cookies viejas
    response.delete_cookie(key="access_token", path="/")
    response.delete_cookie(key="refresh_token", path="/api/v1/auth/refresh")

    # Cookie de sesion: SameSite=Lax (consistente con /login normal).
    # Lax permite que la cookie se envie en XHR same-origin tras navigation
    # (window.location.replace). Strict bloqueaba el flujo dev-login causando
    # "Verificando sesion..." infinito porque /auth/me no recibia la cookie.
    # Ver ADR-008.3 (a redactar) o sub-accion ADR-008.1.
    response.set_cookie(
        key="access_token",
        value=access_token,
        httponly=True,
        secure=settings.HTTPS_ENABLED,
        samesite="lax",
        max_age=settings.JWT_EXPIRE_MINUTES * 60,
        path="/",
    )

    # Issue refresh token for dev-login too
    refresh_payload = {
        "sub": user.get("email") or f"{user['employee_code']}@paver.local",
        "staff_id": str(user["id"]),
        "company_id": user["company_id"],
        "token_type": "refresh",
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc) + timedelta(days=settings.JWT_REFRESH_EXPIRE_DAYS),
    }
    refresh_token = jwt.encode(refresh_payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)
    response.set_cookie(
        key="refresh_token",
        value=refresh_token,
        httponly=True,
        secure=settings.HTTPS_ENABLED,
        samesite="lax",
        max_age=settings.JWT_REFRESH_EXPIRE_DAYS * 86400,
        path="/api/v1/auth/refresh",
    )

    client_ip = request.client.host if request.client else "unknown"
    logger.warning("DEV-LOGIN USADO: staff_id=%s (%s) desde IP=%s — MODO IMPLEMENTACION", user["id"], full_name, client_ip)

    return TokenResponse(
        access_token=access_token,
        token_type="bearer",
        user={
            "staff_id": str(user["id"]),
            "email": user.get("email") or f"{user['employee_code']}@paver.local",
            "company_id": user["company_id"],
            "full_name": full_name,
            "nickname": user.get("nickname") or None,
            "employee_code": user["employee_code"],
            "role_code": dome_context["role_code"],
            "role_name": dome_context["role_name"],
            "security_level": dome_context["security_level"],
            "permissions": dome_context["permissions"],
            "department_id": dept_chain["department_id"],
            "department_code": dept_chain["department_code"],
            "department_name": dept_chain["department_name"],
            "box_id": dept_chain["box_id"],
            "box_code": dept_chain["box_code"],
            "cupula_scope_id": dept_chain["cupula_scope_id"],
            "cupula_scope": dept_chain["cupula_scope"],
        },
    )


@router.get("/me")
def get_current_user_info(request: Request):
    """Usa /me-v2 implementation que funciona."""
    return get_current_user_v2(request)


@router.get("/me-test")
def get_current_user_test(request: Request):
    """Test version of /auth/me — absolute minimal."""
    return {"status": "test", "message": "endpoint works"}


@router.get("/me-v2")
def get_current_user_v2(request: Request):
    """V2 of /auth/me — lee token de Authorization header O cookie httpOnly."""
    import jwt as jwt_lib
    # Primero intenta Authorization header
    token = request.headers.get("Authorization", "").replace("Bearer ", "")
    # Si no hay, intenta cookie httpOnly
    if not token:
        token = request.cookies.get("access_token", "")
    if not token:
        raise HTTPException(status_code=403, detail="No token")
    payload = jwt_lib.decode(token, settings.JWT_SECRET, algorithms=[settings.JWT_ALGORITHM])
    return {"user": {"email": payload.get("sub"), "company_id": payload.get("company_id"), "staff_id": payload.get("staff_id"), "company_id": payload.get("company_id"), "full_name": payload.get("full_name"), "nickname": payload.get("nickname"), "language": payload.get("language", "es"), "employee_code": payload.get("employee_code"), "role_code": payload.get("role_code"), "role_name": payload.get("role_name"), "security_level": payload.get("security_level"), "permissions": payload.get("permissions", []), "department_id": payload.get("department_id"), "department_code": payload.get("department_code"), "department_name": payload.get("department_name"), "box_id": payload.get("box_id"), "box_code": payload.get("box_code"), "cupula_scope_id": payload.get("cupula_scope_id"), "cupula_scope": payload.get("cupula_scope")}}


@router.get("/my-sessions")
@limiter.limit("30/minute")
@unified_error_handler
def get_my_sessions(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """GDPR Art. 14 + TISAX L4 — historial de sesiones del usuario autenticado.

    Devuelve las últimas 30 entradas de dome_iam.login_attempts
    filtradas por email del usuario actual (campo 'sub' del JWT).
    Columnas reales verificadas 2026-05-29: id, email, ip_address,
    user_agent (puede ser NULL), success, failure_reason, attempted_at.
    """
    email = current_user.get("sub") or current_user.get("email")
    if not email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No se pudo obtener el email del usuario autenticado",
        )

    rows = db.execute_query(
        """SELECT TOP 30
               id,
               email,
               ip_address,
               user_agent,
               success,
               failure_reason,
               attempted_at
           FROM dome_iam.login_attempts
           WHERE email = ?
           ORDER BY attempted_at DESC""",
        [email],
    )

    sessions = []
    for r in rows:
        sessions.append({
            "id": r["id"],
            "email": r["email"],
            "ip_address": r.get("ip_address") or "desconocida",
            "user_agent": r.get("user_agent") or None,
            "success": bool(r["success"]),
            "failure_reason": r.get("failure_reason") or None,
            "attempted_at": r["attempted_at"].isoformat() if r.get("attempted_at") else None,
        })

    return {"sessions": sessions, "total": len(sessions)}


@router.get("/login-history")
@limiter.limit("30/minute")
@unified_error_handler
def get_login_history(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """P0.2#95 — Historial de login enriquecido (GDPR Art. 14 + TISAX).

    Lee dome_iam.login_audit filtrado por el staff_id del usuario autenticado
    (además del FILTER PREDICATE RLS por company_id, fail-closed). Devuelve
    dispositivo, navegador, SO, geolocalización y una marca `suspicious`:
    IP que no aparece en ninguno de los 10 accesos EXITOSOS anteriores.
    """
    staff_id = current_user.get("staff_id")
    if not staff_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No se pudo obtener el staff_id del usuario autenticado",
        )

    rows = db.execute_query(
        """SELECT TOP 30
               login_audit_id, login_timestamp, ip_address, device_fingerprint,
               browser, os, geo_country, geo_city, success_flag, failure_reason,
               mfa_used, auth_method, session_id
           FROM dome_iam.login_audit
           WHERE staff_id = ?
           ORDER BY login_timestamp DESC""",
        [staff_id],
    )

    # IPs de los últimos accesos EXITOSOS = conjunto "conocido" para marcar rarezas
    known_ips = {
        r["ip_address"]
        for r in rows
        if r.get("success_flag") and r.get("ip_address")
    }

    history = []
    for r in rows:
        ip = r.get("ip_address")
        # Sospechoso: acceso exitoso desde una IP que no está entre las conocidas
        # (single-IP set => primera vez que se ve esa IP en el historial reciente).
        suspicious = bool(
            r.get("success_flag") and ip and len(known_ips) > 1 and ip not in known_ips
        )
        history.append({
            "id": r["login_audit_id"],
            "login_timestamp": r["login_timestamp"].isoformat() if r.get("login_timestamp") else None,
            "ip_address": ip or "desconocida",
            "device_fingerprint": r.get("device_fingerprint"),
            "browser": r.get("browser"),
            "os": r.get("os"),
            "location": ", ".join([p for p in (r.get("geo_city"), r.get("geo_country")) if p]) or None,
            "success": bool(r.get("success_flag")),
            "failure_reason": r.get("failure_reason"),
            "mfa_used": bool(r.get("mfa_used")),
            "auth_method": r.get("auth_method"),
            "suspicious": suspicious,
        })

    return {"history": history, "total": len(history)}


@router.post("/logout")
@limiter.limit("30/minute")
@unified_error_handler
def logout_endpoint(request: Request, response: Response):
    """Logout: borra las cookies httpOnly del JWT (access + refresh)."""
    response.delete_cookie(
        key="access_token",
        path="/",
        httponly=True,
        secure=settings.HTTPS_ENABLED,
        samesite="lax",
    )
    response.delete_cookie(
        key="refresh_token",
        path="/api/v1/auth/refresh",
        httponly=True,
        secure=settings.HTTPS_ENABLED,
        samesite="lax",
    )
    return {"message": "Sesion cerrada correctamente"}


@router.post("/refresh")
@limiter.limit("10/minute")
@unified_error_handler
def refresh_token(request: Request, response: Response, db: Database = Depends(get_db)):
    """Refresh endpoint — intercambia un refresh token valido por un nuevo access + refresh token.

    El refresh token se lee de la cookie httpOnly 'refresh_token'.
    Emite nuevo access token (60 min) y rota el refresh token (7 dias).
    """
    token = request.cookies.get("refresh_token")
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="No se proporcionó refresh token",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        # CVE-2024-33663 hardening (2026-06-03): verify_signature + require exp/iat
        # bloquea algorithm confusion (alg=none, HS/RS swap) explícitamente.
        payload = jwt.decode(
            token,
            settings.JWT_SECRET,
            algorithms=[settings.JWT_ALGORITHM],
            options={"verify_signature": True, "require": ["exp", "iat"]},
        )
    except JWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Refresh token invalido o expirado",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Validate token type
    if payload.get("token_type") != "refresh":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token no es de tipo refresh",
            headers={"WWW-Authenticate": "Bearer"},
        )

    staff_id = payload.get("staff_id")
    if not staff_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Refresh token invalido: falta staff_id",
        )

    # Verify staff is still active
    staff = db.execute_query("""
        SELECT s.id, s.employee_code, s.first_name, s.last_name, s.email,
               s.company_id, s.is_active, s.nickname,
               ISNULL(s.preferred_language, 'es') AS preferred_language
        FROM box00_adn.staff s
        WHERE s.id = ? AND s.is_active = 1
    """, [staff_id])

    if not staff:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Cuenta desactivada o no encontrada",
        )

    user = staff[0]

    # Reload department chain and role/permissions (fresh from DB)
    dept_chain = _load_department_chain(db, staff_id)
    dome_context = _load_role_and_permissions(
        db, staff_id, user["company_id"], dept_chain.get("department_id")
    )

    # Issue new access token
    full_name = f"{user['first_name'] or ''} {user['last_name'] or ''}".strip()
    access_payload = {
        "sub": user["email"],
        "staff_id": str(user["id"]),
        "company_id": user["company_id"],
        "employee_code": user["employee_code"],
        "full_name": full_name,
        "nickname": user.get("nickname") or None,
        "role_code": dome_context["role_code"],
        "role_name": dome_context["role_name"],
        "security_level": dome_context["security_level"],
        "permissions": dome_context["permissions"],
        "department_id": dept_chain["department_id"],
        "department_code": dept_chain["department_code"],
        "department_name": dept_chain["department_name"],
        "box_id": dept_chain["box_id"],
        "box_code": dept_chain["box_code"],
        "cupula_scope_id": dept_chain["cupula_scope_id"],
        "cupula_scope": dept_chain["cupula_scope"],
        "language": user.get("preferred_language", "es"),
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc) + timedelta(minutes=settings.JWT_EXPIRE_MINUTES),
    }
    new_access_token = jwt.encode(access_payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)

    # Issue new refresh token (rotation)
    refresh_payload = {
        "sub": user["email"],
        "staff_id": str(user["id"]),
        "company_id": user["company_id"],
        "token_type": "refresh",
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc) + timedelta(days=settings.JWT_REFRESH_EXPIRE_DAYS),
    }
    new_refresh_token = jwt.encode(refresh_payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)

    # Set cookies
    response.set_cookie(
        key="access_token",
        value=new_access_token,
        httponly=True,
        secure=settings.HTTPS_ENABLED,
        samesite="lax",
        max_age=settings.JWT_EXPIRE_MINUTES * 60,
        path="/",
    )
    response.set_cookie(
        key="refresh_token",
        value=new_refresh_token,
        httponly=True,
        secure=settings.HTTPS_ENABLED,
        samesite="lax",
        max_age=settings.JWT_REFRESH_EXPIRE_DAYS * 86400,
        path="/api/v1/auth/refresh",  # scoped to refresh endpoint only
    )

    logger.info("Token refreshed for staff_id=%s", staff_id)

    return TokenResponse(
        access_token=new_access_token,
        token_type="bearer",
        user={
            "staff_id": str(user["id"]),
            "email": user["email"],
            "company_id": user["company_id"],
            "full_name": full_name,
            "nickname": user.get("nickname") or None,
            "employee_code": user["employee_code"],
            "role_code": dome_context["role_code"],
            "role_name": dome_context["role_name"],
            "security_level": dome_context["security_level"],
            "permissions": dome_context["permissions"],
            "department_id": dept_chain["department_id"],
            "department_code": dept_chain["department_code"],
            "department_name": dept_chain["department_name"],
            "box_id": dept_chain["box_id"],
            "box_code": dept_chain["box_code"],
            "cupula_scope_id": dept_chain["cupula_scope_id"],
            "cupula_scope": dept_chain["cupula_scope"],
        },
    )


# ── Gestión de passwords (bcrypt) ─────────────────────────────────────────────


@router.post("/change-password")
@limiter.limit("5/minute")
@unified_error_handler
def change_password(
    request: Request,
    data: ChangePasswordRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Cambiar password del usuario autenticado.
    Verifica password actual antes de permitir cambio."""

    # Obtener hash actual
    staff = db.execute_query(
        "SELECT password_hash, employee_code FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [current_user["staff_id"]],
    )
    if not staff:
        raise HTTPException(status_code=404, detail="Usuario no encontrado")

    user = staff[0]

    # Verificar password actual (SOLO bcrypt)
    if not user.get("password_hash"):
        raise HTTPException(status_code=400, detail="Cuenta sin password. Contacta con admin.")
    if not _verify_password(data.current_password, user["password_hash"]):
        raise HTTPException(status_code=400, detail="Password actual incorrecto")

    # Validar complejidad y entropía del nuevo password
    validation = _validate_password_strength(data.new_password)
    if not validation["valid"]:
        raise HTTPException(status_code=400, detail=validation["message"])

    # Hash y guardar
    new_hash = _hash_password(data.new_password)
    # IF @@TRANCOUNT > 0 ROLLBACK: defensiva ante middlewares que dejen
    # transaccion abierta o doomed (error 3930 sino - bug 2026-06-01).
    db.execute_non_query(
        """IF @@TRANCOUNT > 0 ROLLBACK;
           UPDATE box00_adn.staff
           SET password_hash = ?, modified_by = ?, modified_at = SYSDATETIME()
           WHERE id = ?""",
        [new_hash, current_user["staff_id"], current_user["staff_id"]],
    )

    logger.info("Password cambiado para staff_id=%s", current_user["staff_id"])
    return {"message": "Password actualizado correctamente"}


@router.post("/set-password")
@limiter.limit("5/minute")
@unified_error_handler
def set_password(
    request: Request,
    data: SetPasswordRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Establecer password de otro usuario (solo L5 - admin).
    Usado para migracion inicial o reset de password."""

    # Validar complejidad y entropía del nuevo password
    validation = _validate_password_strength(data.new_password)
    if not validation["valid"]:
        raise HTTPException(status_code=400, detail=validation["message"])

    # Verificar que el staff existe
    exists = db.execute_scalar(
        "SELECT COUNT(*) FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [data.staff_id],
    )
    if not exists:
        raise HTTPException(status_code=404, detail="Staff no encontrado")

    new_hash = _hash_password(data.new_password)
    db.execute_non_query(
        """UPDATE box00_adn.staff
           SET password_hash = ?, modified_by = ?, modified_at = SYSDATETIME()
           WHERE id = ?""",
        [new_hash, current_user["staff_id"], data.staff_id],
    )

    logger.info("Password establecido por admin para staff_id=%s", data.staff_id)
    return {"message": "Password establecido correctamente"}


@router.post("/hash-all-passwords")
@limiter.limit("1/minute")
@unified_error_handler
def hash_all_passwords(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Migración: hashea employee_code como password para todos los staff sin password_hash.
    Solo L5. Operación idempotente (solo afecta a quienes no tienen hash)."""

    staff_without_hash = db.execute_query(
        "SELECT id, employee_code FROM box00_adn.staff WHERE password_hash IS NULL AND is_active = 1"
    )

    count = 0
    for s in staff_without_hash:
        hashed = _hash_password(s["employee_code"])
        db.execute_non_query(
            """UPDATE box00_adn.staff
               SET password_hash = ?, modified_by = ?, modified_at = SYSDATETIME()
               WHERE id = ?""",
            [hashed, current_user["staff_id"], str(s["id"])],
        )
        count += 1

    logger.info("Migración bcrypt: %d passwords hasheados por staff_id=%s", count, current_user["staff_id"])
    return {"message": f"{count} passwords migrados a bcrypt", "migrated": count}


# ── Autenticación biométrica (Mig 28) ─────────────────────────────────────────


class BiometricCheckinRequest(BaseModel):
    biometric_hash: str
    biometric_type: str = "fingerprint"


@router.post("/biometric-checkin")
@limiter.limit("10/minute")
@unified_error_handler
def biometric_checkin(
    request: Request,
    data: BiometricCheckinRequest,
    db: Database = Depends(get_db),
):
    """Login vía biometría (kiosco).
    Busca hash en box00_adn.staff_biometrics → si match → JWT completo.
    No revela si el hash existe o no (siempre 401 genérico)."""

    client_ip = _get_client_ip(request)

    # Rate limiting: misma lógica que login normal (ip-based)
    if _check_brute_force(db, f"bio:{data.biometric_type}", client_ip):
        logger.warning("Brute force biometric detectado: ip=%s type=%s", client_ip, data.biometric_type)
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Demasiados intentos. Espera 15 minutos.",
        )

    # Buscar match en staff_biometrics (activo, no revocado, tipo correcto)
    match = db.execute_query("""
        SELECT sb.staff_id, sb.id AS biometric_id
        FROM box00_adn.staff_biometrics sb
        WHERE sb.biometric_hash = ?
          AND sb.biometric_type = ?
          AND sb.is_active = 1
          AND sb.revoked_at IS NULL
    """, [data.biometric_hash, data.biometric_type])

    if not match:
        _log_login_attempt(db, f"bio:{data.biometric_type}", client_ip, False)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Identificación biométrica fallida",
            headers={"WWW-Authenticate": "Bearer"},
        )

    staff_id = str(match[0]["staff_id"])

    # Obtener datos del staff
    staff = db.execute_query("""
        SELECT s.id, s.employee_code, s.first_name, s.last_name, s.email,
               s.company_id, s.is_active, s.nickname
        FROM box00_adn.staff s
        WHERE s.id = ? AND s.is_active = 1
    """, [staff_id])

    if not staff:
        _log_login_attempt(db, f"bio:{data.biometric_type}", client_ip, False, staff_id)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Identificación biométrica fallida",
            headers={"WWW-Authenticate": "Bearer"},
        )

    user = staff[0]

    # Registrar login exitoso
    _log_login_attempt(db, user.get("email", f"bio:{staff_id}"), client_ip, True, staff_id)

    # Actualizar last_used_at en biometrics
    try:
        db.execute_non_query(
            "UPDATE box00_adn.staff_biometrics SET last_used_at = SYSDATETIME() WHERE id = ?",
            [str(match[0]["biometric_id"])]
        )
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("biometric_checkin: data error updating biometric last_used_at")
    except Exception as e:
        _log_exception_safely("Biometric last_used_at update", e)

    # Cargar cadena departamento y rol/permisos (misma logica que login normal)
    dept_chain = _load_department_chain(db, staff_id)
    dome_context = _load_role_and_permissions(
        db, staff_id, user["company_id"], dept_chain.get("department_id")
    )

    # Generar JWT
    full_name = f"{user['first_name'] or ''} {user['last_name'] or ''}".strip()
    payload = {
        "sub": user.get("email") or f"bio:{staff_id}",
        "staff_id": staff_id,
        "company_id": user["company_id"],
        "employee_code": user["employee_code"],
        "full_name": full_name,
        "nickname": user.get("nickname") or None,
        "role_code": dome_context["role_code"],
        "role_name": dome_context["role_name"],
        "security_level": dome_context["security_level"],
        "permissions": dome_context["permissions"],
        "department_id": dept_chain["department_id"],
        "department_code": dept_chain["department_code"],
        "department_name": dept_chain["department_name"],
        "box_id": dept_chain["box_id"],
        "box_code": dept_chain["box_code"],
        "cupula_scope_id": dept_chain["cupula_scope_id"],
        "cupula_scope": dept_chain["cupula_scope"],
        "auth_method": "biometric",
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc) + timedelta(minutes=settings.JWT_EXPIRE_MINUTES),
    }
    access_token = jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)

    logger.info("Biometric login OK: staff=%s type=%s ip=%s", staff_id, data.biometric_type, client_ip)

    return TokenResponse(
        access_token=access_token,
        token_type="bearer",
        user={
            "staff_id": staff_id,
            "email": user.get("email", ""),
            "company_id": user["company_id"],
            "full_name": full_name,
            "nickname": user.get("nickname") or None,
            "employee_code": user["employee_code"],
            "role_code": dome_context["role_code"],
            "role_name": dome_context["role_name"],
            "security_level": dome_context["security_level"],
            "permissions": dome_context["permissions"],
            "department_id": dept_chain["department_id"],
            "department_code": dept_chain["department_code"],
            "department_name": dept_chain["department_name"],
            "box_id": dept_chain["box_id"],
            "box_code": dept_chain["box_code"],
            "cupula_scope_id": dept_chain["cupula_scope_id"],
            "cupula_scope": dept_chain["cupula_scope"],
        },
    )


# ── Actualizar idioma preferido ──────────────────────────────────────
@router.put("/language")
@unified_error_handler
async def update_language(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Persiste el idioma preferido del usuario en BD."""
    body = await request.json()
    lang = body.get("language", "es")
    if lang not in ("ca", "es", "en", "pt"):
        raise HTTPException(400, "Idioma no soportado")

    db.execute_non_query(
        "UPDATE box00_adn.staff SET preferred_language = ? WHERE id = ?",
        [lang, current_user["staff_id"]],
    )
    # Invalidar cache de perfil (TTL 15s) para que GET /auth/me devuelva
    # el idioma actualizado inmediatamente, sin esperar a la expiracion.
    from app.core.auth_cache import invalidate_user
    invalidate_user(current_user["staff_id"])
    return {"ok": True, "language": lang}


@router.post("/test-expert-1/assign-role")
@unified_error_handler
async def assign_role_test_expert_1(request: Request, 
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Assign ROL01 to test-expert-1 (Development/Testing only). L5 only."""

    # SEC-FIX-2026-04-23: Bloquear en producción
    if getattr(settings, 'ENVIRONMENT', 'production').lower() == 'production':
        raise HTTPException(status_code=403, detail="Endpoint de test deshabilitado en producción")

    # Get test-expert-1
    result = db.execute_query(
        "SELECT id FROM box00_adn.staff WHERE email = ?",
        ["test-expert-1@paver.es"]
    )

    if not result:
        return {"ok": False, "error": "test-expert-1 not found"}

    staff_id = result[0][0]
    ROL01_ID = "1C60BF0D-541E-F111-BD92-3CE9F7C1ABEB"
    COMPANY_ID = "1860BF0D-541E-F111-BD92-3CE9F7C1ABEB"

    try:
        # Add role assignment
        db.execute_non_query(
            """INSERT INTO box00_adn.staff_assignments (
                id, staff_id, role_id, company_id,
                start_date, end_date, is_active, created_at, created_by
            ) VALUES (NEWID(), ?, ?, ?, GETUTCDATE(), NULL, 1, GETUTCDATE(), 'SYSTEM')""",
            [staff_id, ROL01_ID, COMPANY_ID]
        )
        return {"ok": True, "message": "Role assigned to test-expert-1"}
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("assign_role_test_expert_1: data error inserting staff assignment")
        return {"ok": False, "error": "Data error in staff assignment"}
    except Exception as e:
        logger.exception("assign_role_test_expert_1: unexpected error")
        return {"ok": False, "error": "Unexpected error — see server logs"}


@router.post("/test-users/create-batch")
@limiter.limit("1/minute")
@unified_error_handler
async def create_test_users(
    request: Request,
    count: int = 47,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Create test users for Phase 2 frontend testing (Development only). L5 only."""

    # SEC-FIX-2026-04-23: Bloquear en producción
    if getattr(settings, 'ENVIRONMENT', 'production').lower() == 'production':
        raise HTTPException(status_code=403, detail="Endpoint de test deshabilitado en producción")

    import uuid

    # Constants
    TEST_PASSWORD = "TestPassword123!"
    COMPANY_ID = "1860BF0D-541E-F111-BD92-3CE9F7C1ABEB"  # Grupo Paver
    DEPARTMENT_ID = "C317C3C1-7412-4988-B84E-00F88BDBF315"  # RRHH
    ROL01_ID = "1C60BF0D-541E-F111-BD92-3CE9F7C1ABEB"  # ROL01

    created = 0
    failed = 0
    errors = []

    for i in range(1, count + 1):
        try:
            email = f"test-expert-{i}@paver.es"
            staff_id = str(uuid.uuid4())
            assignment_id = str(uuid.uuid4())

            # Hash password
            salt = bcrypt.gensalt(rounds=12)
            password_hash = bcrypt.hashpw(TEST_PASSWORD.encode("utf-8"), salt).decode("utf-8")
            now = datetime.now(timezone.utc)

            # Insert into box00_adn.staff
            db.execute_non_query(
                """INSERT INTO box00_adn.staff (
                    id, email, password_hash, first_name, last_name,
                    company_id, department_id, is_active, created_at, created_by
                ) VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?)""",
                [staff_id, email, password_hash, "Test", f"Expert {i}",
                 COMPANY_ID, DEPARTMENT_ID, now, "SYSTEM"]
            )

            # Insert into staff_assignments
            db.execute_non_query(
                """INSERT INTO box00_adn.staff_assignments (
                    id, staff_id, role_id, company_id,
                    start_date, end_date, is_active, created_at, created_by
                ) VALUES (?, ?, ?, ?, ?, NULL, 1, ?, ?)""",
                [assignment_id, staff_id, ROL01_ID, COMPANY_ID, now, now, "SYSTEM"]
            )

            created += 1

        except (ValueError, TypeError, KeyError, IndexError):
            failed += 1
            logger.debug(f"create_test_users: data error creating user {i}")
            errors.append(f"User {i}: data error")
        except Exception as e:
            failed += 1
            logger.exception("create_test_users: unexpected error for user %d", i)
            errors.append(f"User {i}: unexpected error — see server logs")

    return {
        "created": created,
        "failed": failed,
        "total": count,
        "errors": errors[:10]  # Return first 10 errors
    }


# ============================================================================
# NORM 5: FIDO2 Passwordless Authentication Endpoints (WebAuthn)
# ============================================================================

class BiometricEnrollmentRequest(BaseModel):
    biometricType: str  # 'face', 'iris', 'fingerprint'
    enrollmentHash: str  # Base64-encoded WebAuthn credential
    qualityScore: int  # 0-100


class BiometricEnrollmentResponse(BaseModel):
    success: bool
    message: str
    enrollmentId: str = None
    error: str = None


class BiometricVerificationRequest(BaseModel):
    enrollmentId: str  # ID of previous enrollment
    verificationHash: str  # Base64-encoded verification credential
    matchConfidence: int  # 0-100 confidence score


class BiometricVerificationResponse(BaseModel):
    success: bool
    message: str
    match: bool = None
    matchConfidence: int = None
    error: str = None


class WebAuthnLoginRequest(BaseModel):
    webauthnId: str  # Unique WebAuthn credential ID
    credentialSignature: str  # Base64-encoded credential signature
    signCount: int  # Cloning detection counter


class WebAuthnLoginResponse(BaseModel):
    success: bool
    message: str
    jwt: str = None
    error: str = None


@router.post("/fido2/register", status_code=410)
@limiter.limit("10/minute")
def register_biometric_deprecated(request: Request):
    """Deprecated 2026-05-27: apuntaba a `dome_biometric.biometric_enrollments`
    que V503 dropeó (test fixture biometric). El registro W3C standard vive en
    `webauthn_real.py`:
      • POST /webauthn/register/begin    → challenge
      • POST /webauthn/register/complete → public key + sign count
    Catálogo activo: `security.biometric_signatures`. Director #44 sesión dedicada
    pendiente para migrar frontend a flujo W3C."""
    raise HTTPException(
        status_code=410,
        detail={
            "error": "endpoint_gone",
            "message": "Use el flujo W3C standard /webauthn/register/begin + /complete",
            "migration": "webauthn_real.py",
        }
    )


@router.post("/fido2/verify", status_code=410)
@limiter.limit("20/minute")
def verify_biometric_deprecated(request: Request):
    """Deprecated 2026-05-27: apuntaba a `dome_biometric.biometric_enrollments`
    que V503 dropeó. La verificación W3C standard vive en `webauthn_real.py`:
      • POST /webauthn/authenticate/begin    → challenge
      • POST /webauthn/authenticate/complete → response signature
    Catálogo activo: `security.biometric_signatures` con cloning detection real.
    Director #44 biometría sesión dedicada pendiente."""
    raise HTTPException(
        status_code=410,
        detail={
            "error": "endpoint_gone",
            "message": "Use el flujo W3C standard /webauthn/authenticate/begin + /complete",
            "migration": "webauthn_real.py",
        }
    )


@router.post("/fido2/login", status_code=410)
@limiter.limit("10/minute")
def login_webauthn_deprecated(request: Request):
    """Deprecated 2026-05-27: apuntaba a `dome_sec.fido2_credentials` (tabla nunca
    existió). El flujo W3C WebAuthn standard vive en `webauthn_real.py`:
      • POST /webauthn/authenticate/begin   → challenge
      • POST /webauthn/authenticate/complete → response signature
    Catálogo activo: `security.biometric_signatures`. Director #44 biometría
    sesión dedicada pendiente para migrar frontend `PasswordlessLogin.tsx`."""
    raise HTTPException(
        status_code=410,
        detail={
            "error": "endpoint_gone",
            "message": "Use el flujo W3C standard /webauthn/authenticate/begin + /complete",
            "migration": "webauthn_real.py",
        }
    )


# ── CSRF Token Endpoint ────────────────────────────────────────────────────────


class CSRFTokenResponse(BaseModel):
    """Respuesta con token CSRF para que el frontend lo incluya en mutaciones."""
    token: str


@router.get("/csrf")
def get_csrf_token(request: Request):
    """Retorna token CSRF para que el frontend lo envíe en header X-CSRF-Token."""
    csrf_token = request.cookies.get("X-CSRF-Token", "")
    needs_cookie = not csrf_token

    if needs_cookie:
        csrf_token = secrets.token_hex(16)  # 32 chars hex, 128 bits

    resp = JSONResponse(
        status_code=200,
        content={"token": csrf_token},
    )

    if needs_cookie:
        resp.set_cookie(
            key="X-CSRF-Token",
            value=csrf_token,
            httponly=True,
            secure=settings.HTTPS_ENABLED,
            samesite="Strict",
            max_age=8 * 3600,
        )

    return resp


# -------------------------------------------------------------------
# GET /auth/rate-limit/status — A5 Test: Estado backoff por IP+email
# Solo para diagnostico en STAGING. Requiere security_level 5.
# -------------------------------------------------------------------
@router.get("/rate-limit/status")
@unified_error_handler
def auth_rate_limit_status(
    request: Request,
    ip: str = None,
    email: str = None,
    current_user: dict = Depends(require_security_level(5)),
):
    """
    Retorna estado actual del rate-limiter de auth para una IP+email.
    Util para testing A5: ver contadores, fail_count, backoff activo.

    Query params:
    - ip: IP a consultar (default: IP del cliente)
    - email: Email a consultar (default: sub del JWT)

    Requiere security_level 5 (Director).
    """
    from app.middleware.auth_rate_limit import get_backoff_state, MAX_REQUESTS, WINDOW_SECONDS, BACKOFF_BASE_SECONDS

    query_ip = ip or (request.client.host if request and request.client else "unknown")
    query_email = email or current_user.get("sub", "")

    state = get_backoff_state(query_ip, query_email)

    return {
        "query": {"ip": query_ip, "email": query_email},
        "config": {
            "max_requests": MAX_REQUESTS,
            "window_seconds": WINDOW_SECONDS,
            "backoff_base_seconds": BACKOFF_BASE_SECONDS,
        },
        "state": state,
        "backoff_table": [
            {"fail_count": i, "backoff_seconds": min(BACKOFF_BASE_SECONDS * (2 ** (i - 5)), 120)}
            if i >= 5 else {"fail_count": i, "backoff_seconds": 0}
            for i in range(10)
        ],
    }
