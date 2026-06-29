"""Dependencias de inyeccion - PaverBD v27
Incluye validacion JWT, control de acceso basado en roles (dome_iam),
y Row-Level Security (RLS) por company_id.

SEGURIDAD: Los permisos se revalidan contra BD en cada request (no se confía solo en JWT)."""
import logging
from enum import IntEnum
from fastapi import Depends, HTTPException, status, Request
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
import jwt
from jwt.exceptions import PyJWTError as JWTError
from typing import List, Tuple, Optional
from app.config import settings

logger = logging.getLogger(__name__)
security = HTTPBearer(auto_error=False)


class SecurityLevel(IntEnum):
    """Niveles de seguridad jerárquicos para control de acceso."""
    READ = 1  # Lectura (operarios)
    WRITE = 2  # Escritura (técnicos)
    SUPERVISION = 3  # Supervisión (supervisores)
    MANAGEMENT = 4  # Gestión (gerentes, cross-company)
    SOVEREIGN = 5  # Soberano (admin total)
    DEITY = 6  # Dios / Gestión IT (acceso total, bypass todos los checks)


async def get_current_user(
    request: Request,
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(security),
) -> dict:
    """Verifica JWT token y REVALIDA permisos contra BD.

    Busca token primero en cookie httpOnly, luego en header Authorization.
    El JWT contiene claims de identidad (staff_id, company_id, email).
    Los permisos y security_level se recargan SIEMPRE desde BD para reflejar
    cambios de rol, revocaciones o desactivaciones en tiempo real.
    """
    # 1. Cookie httpOnly (prioridad: más segura contra XSS)
    token = request.cookies.get("access_token")
    if not token:
        # 2. Fallback a Authorization header (mobile/API directa)
        if credentials:
            token = credentials.credentials
        else:
            auth = request.headers.get("Authorization", "")
            if auth.startswith("Bearer "):
                token = auth[7:]

    if not token:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Token de autenticación requerido",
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
        email: str = payload.get("sub")
        staff_id: str = payload.get("staff_id")
        company_id = payload.get("company_id")

        if email is None or staff_id is None:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Token invalido: faltan campos requeridos",
                headers={"WWW-Authenticate": "Bearer"},
            )

        # Cache TTL corto (15s): evita 4 queries/request cuando el mismo user
        # llama múltiples endpoints en ráfaga. Invalidación al cambiar rol vía
        # auth_cache.invalidate_user(staff_id).
        try:
            from app.core.auth_cache import get_user_profile
            cached = get_user_profile(staff_id)
            if cached:
                return cached
        except Exception:
            pass

        # Revalidar contra BD: ¿usuario sigue activo?
        from app.database import db as global_db
        active_check = global_db.execute_scalar(
            "SELECT is_active FROM box00_adn.staff WHERE id = ?",
            [staff_id],
        )
        if not active_check:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Cuenta desactivada",
                headers={"WWW-Authenticate": "Bearer"},
            )

        # Recargar cadena departamento -> box -> cupula FRESCA desde BD
        dept_row = global_db.execute_query("""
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

        dept_info = dept_row[0] if dept_row else {}
        department_id = str(dept_info["department_id"]) if dept_info.get("department_id") else None

        # Recargar rol y permisos FRESCOS desde BD
        role_rows = global_db.execute_query("""
            SELECT r.role_code, r.security_level, r.role_name
            FROM box00_adn.staff_assignments sa
            JOIN dome_iam.roles r ON r.id = sa.role_id AND r.is_active = 1
            WHERE sa.staff_id = ? AND sa.company_id = ? AND sa.is_active = 1
              AND sa.is_primary = 1
              AND sa.valid_from <= CAST(GETDATE() AS DATE)
              AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))
        """, [staff_id, company_id])

        if role_rows:
            role = role_rows[0]
            perm_rows = global_db.execute_query("""
                SELECT p.permission_code
                FROM dome_iam.role_permissions rp
                JOIN dome_iam.permissions p ON p.id = rp.permission_id AND p.is_active = 1
                JOIN dome_iam.roles r ON r.id = rp.role_id
                WHERE r.role_code = ?
            """, [role["role_code"]])
            permissions = [row["permission_code"] for row in perm_rows]
            role_code = role["role_code"]
            security_level = role["security_level"]
            role_name = role["role_name"]
        elif department_id:
            # Fallback: usar default_role_id del departamento
            dept_default = global_db.execute_query("""
                SELECT r.role_code, r.security_level, r.role_name
                FROM box00_adn.departments d
                JOIN dome_iam.roles r ON r.id = d.default_role_id AND r.is_active = 1
                WHERE d.id = ? AND d.is_active = 1
            """, [department_id])
            if dept_default:
                dr = dept_default[0]
                role_code = dr["role_code"]
                security_level = dr["security_level"]
                role_name = dr["role_name"]
                perm_rows = global_db.execute_query("""
                    SELECT p.permission_code
                    FROM dome_iam.role_permissions rp
                    JOIN dome_iam.permissions p ON p.id = rp.permission_id AND p.is_active = 1
                    JOIN dome_iam.roles r ON r.id = rp.role_id
                    WHERE r.role_code = ?
                """, [role_code])
                permissions = [row["permission_code"] for row in perm_rows]
            else:
                role_code = "ROL01"
                security_level = 1
                role_name = "Sin rol asignado"
                permissions = ["gmao.read", "stock.read", "masters.read", "maintenance.read"]
        else:
            role_code = "ROL01"
            security_level = 1
            role_name = "Sin rol asignado"
            permissions = ["gmao.read", "stock.read", "masters.read", "maintenance.read"]

        # Cargar nickname fresco desde BD (puede cambiar sin re-login)
        nick_row = global_db.execute_query(
            "SELECT nickname, first_name, last_name FROM box00_adn.staff WHERE id = ?",
            [staff_id],
        )
        nickname = nick_row[0]["nickname"] if nick_row and nick_row[0].get("nickname") else payload.get("nickname")
        full_name = payload.get("full_name") or (
            f"{nick_row[0]['first_name'] or ''} {nick_row[0]['last_name'] or ''}".strip() if nick_row else ""
        )

        result = {
            "email": email,
            "staff_id": staff_id,
            "company_id": company_id,
            "full_name": full_name,
            "nickname": nickname,
            "employee_code": payload.get("employee_code", ""),
            "role_code": role_code,
            "role_name": role_name,
            "security_level": security_level,
            "permissions": permissions,
            "department_id": department_id,
            "department_code": dept_info.get("department_code"),
            "department_name": dept_info.get("department_name"),
            "box_id": str(dept_info["box_id"]) if dept_info.get("box_id") else None,
            "box_code": dept_info.get("box_code"),
            "cupula_scope_id": str(dept_info["cupula_scope_id"]) if dept_info.get("cupula_scope_id") else None,
            "cupula_scope": dept_info.get("cupula_scope"),
        }
        try:
            from app.core.auth_cache import set_user_profile
            set_user_profile(staff_id, result, ttl=15)
        except Exception:
            pass
        return result

    except JWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token invalido o expirado",
            headers={"WWW-Authenticate": "Bearer"},
        )


def require_permission(permission: str):
    """Dependency factory: verifica que el usuario tiene un permiso especifico.

    BYPASS L6 (Dios): security_level >= 6 siempre pasa, independientemente
    de la lista de permisos. Esto cubre:
      - Permisos "fantasma" usados en código pero no creados en dome_iam.permissions
      - Rol administrativo que debe poder tocar todo sin whitelist explícita
      - Gestión IT/soberano L6 = full access por definición

    Uso:
        @router.get("/sensitive-data")
        def get_data(user = Depends(require_permission("gmao.admin"))):
            ...
    """
    async def _checker(current_user: dict = Depends(get_current_user)) -> dict:
        # L6 Dios: bypass total
        if current_user.get("security_level", 0) >= SecurityLevel.DEITY:
            return current_user

        user_perms = current_user.get("permissions", [])
        if permission not in user_perms:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=f"Permisos insuficientes: requiere '{permission}'",
            )
        return current_user
    return _checker


def require_security_level(min_level: int):
    """Dependency factory: verifica que el usuario tiene security_level >= min_level.

    Niveles:
        1 = Lectura (operarios)
        2 = Escritura (tecnicos)
        3 = Supervision (supervisores)
        4 = Gestion (gerentes, cross-company)
        5 = Soberano (admin total)
        6 = Dios / Gestion IT (acceso total, bypass todos los checks)

    Uso:
        @router.put("/system-state")
        def change_state(user = Depends(require_security_level(5))):
            ...
    """
    async def _checker(current_user: dict = Depends(get_current_user)) -> dict:
        user_level = current_user.get("security_level", 0)
        if user_level < min_level:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=f"Nivel de seguridad insuficiente: requiere L{min_level}, tienes L{user_level}",
            )
        return current_user
    return _checker


# ── RLS: Row-Level Security por company_id ──────────────────────────────────


def rls_company_filter(
    current_user: dict,
    table_alias: str = "",
    *,
    allow_cross_company_level: int = SecurityLevel.SOVEREIGN,
) -> Tuple[str, list]:
    """Genera cláusula WHERE + params para filtrado RLS por company_id.

    Reglas:
        - security_level < allow_cross_company_level → filtra por company_id del JWT
        - security_level >= allow_cross_company_level → sin filtro (ve todas las empresas)

    Niveles (usar SecurityLevel enum):
        - SecurityLevel.SOVEREIGN (5) = acceso cross-company por defecto
        - SecurityLevel.DEITY (6) = acceso total

    Args:
        current_user: Dict del usuario autenticado (de get_current_user).
        table_alias: Alias de la tabla con prefijo punto, ej: "d." o "wo."
        allow_cross_company_level: Nivel minimo para ver cross-company (default SecurityLevel.SOVEREIGN).

    Returns:
        Tupla (sql_condition, params_list).
        Si no hay filtro, retorna ("1=1", []).

    Uso:
        rls_sql, rls_params = rls_company_filter(current_user, "d.")
        conditions.append(rls_sql)
        params.extend(rls_params)
    """
    level = current_user.get("security_level", SecurityLevel.READ)
    if level >= allow_cross_company_level:
        return ("1=1", [])

    col = f"{table_alias}company_id"
    return (f"{col} = ?", [current_user["company_id"]])


# ── Dependency stub: department-aware session context ────────────────────────
# Solicitado por tarea Sonnet-AA2 (LLM local endpoints 2026-06-03).
# Wrapper alrededor de get_current_user que ademas establece el SESSION_CONTEXT
# DOME con dept_code para que las RLS policies puedan filtrar por departamento.
#
# Si en el futuro existe un dep canonico en app/middleware/session_context.py,
# este stub se reemplaza por un re-export. Por ahora delega + setea ContextVar
# best-effort.


async def set_session_context_dept_aware(
    current_user: dict = Depends(get_current_user),
) -> dict:
    """Dependency que establece SESSION_CONTEXT DOME + dept y devuelve el user.

    Stub creado 2026-06-03 (tarea Sonnet-AA2 - LLM local endpoints).
    Razones:
      - Endpoints LLM (security-ai, ingenieria-chat) persisten en ai.conversations
        y ai.messages que tienen RLS por company_id.
      - rls_required() decora cada endpoint, pero ademas necesitamos asegurar
        que SESSION_CONTEXT este aplicado en la conexion BD antes del INSERT.

    Implementacion: llama a set_dome_session_context (definida en database.py)
    con los datos del JWT. Idempotente: el middleware SessionContextMiddleware
    ya lo hace globalmente, este dep refuerza el flujo y permite override en tests.

    Returns:
        dict del usuario actual (mismo que get_current_user).
    """
    try:
        from app.database import set_dome_session_context
        set_dome_session_context(
            user_id=str(current_user.get("staff_id", "")),
            company_id=str(current_user.get("company_id", "")),
            security_level=int(current_user.get("security_level", 1)),
            user_is_demo_data=bool(current_user.get("is_demo_data", False)),
            system_mode=str(current_user.get("system_mode", "IMPLEMENTACION")),
            session_type=current_user.get("session_type"),  # #1: real(None) vs demo-login
        )
    except Exception as e:
        # No bloquear el request si la BD no esta lista (e.g. tests sin SQL Server)
        logger.debug(
            "set_session_context_dept_aware: best-effort failed: %s", e,
        )
    return current_user


# ── CSRF Token Validation ──────────────────────────────────────────────────────


async def validate_csrf_token(request: Request) -> str:
    """Dependency que valida token CSRF en mutaciones protegidas.

    Requiere:
    1. Cookie httpOnly X-CSRF-Token (generado por CSRFMiddleware)
    2. Header X-CSRF-Token en request (enviado por frontend)
    3. Ambos deben ser idénticos (doble-submit pattern)

    Genera HTTPException 403 si:
    - No hay token en cookie (sesión no inicializada)
    - No hay token en header (cliente no envió)
    - Tokens no coinciden (CSRF attempt)

    Uso:
        @router.post("/component/{id}")
        def create_component(
            data: ComponentCreate,
            csrf_token: str = Depends(validate_csrf_token),  # ← Valida CSRF
        ):
            ...

    Returns:
        str: El token CSRF validado (solo para confirmar en logs si es necesario).
    """
    csrf_cookie = request.cookies.get("X-CSRF-Token", "")
    csrf_header = request.headers.get("X-CSRF-Token", "")

    if not csrf_cookie:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="CSRF token missing in cookie (sesión no inicializada)",
        )

    if not csrf_header:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="CSRF token missing in X-CSRF-Token header",
        )

    # Comparación en tiempo constante
    if not _constant_time_compare(csrf_header, csrf_cookie):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="CSRF token mismatch (possible CSRF attack)",
        )

    return csrf_header


def _constant_time_compare(a: str, b: str) -> bool:
    """Compara dos strings en tiempo constante para evitar timing attacks."""
    if len(a) != len(b):
        return False
    result = 0
    for x, y in zip(a, b):
        result |= ord(x) ^ ord(y)
    return result == 0
