"""Rutas UI Matrix - PaverBD ADR-015
Endpoints para sidebar extendido, reglas de validacion, perfiles de dispositivo,
widgets IA y login por badge/QR.
"""
import logging
from typing import Optional
from uuid import UUID
from datetime import datetime, timedelta, timezone

import jwt
from fastapi import APIRouter, HTTPException, Query, Depends, Request, Response, status
from pydantic import BaseModel

from app.config import settings
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()


# ===========================================================================
# Modelos Pydantic de respuesta
# ===========================================================================

class SidebarExtendedItem(BaseModel):
    id: str
    parent_id: Optional[str] = None
    label_i18n_key: str
    default_label_es: str
    icon: Optional[str] = None
    route: Optional[str] = None
    order_index: int
    min_security_level: int
    required_permission: Optional[str] = None
    company_id: Optional[str] = None
    badge_type: Optional[str] = None
    readonly_for_other_companies: bool
    required_device_profile: Optional[str] = None
    feature_flag: Optional[str] = None
    access_mode: str       # 'editable' | 'readonly' | 'hidden'
    device_match: int      # 1 = coincide, 0 = no coincide

    class Config:
        from_attributes = True


class ValidationRule(BaseModel):
    id: str
    target_schema: str
    target_table: str
    field_name: str
    rule_type: str
    rule_payload: Optional[str] = None   # JSON raw — frontend hace JSON.parse
    error_message_i18n_key: Optional[str] = None
    severity: str
    is_active: bool

    class Config:
        from_attributes = True


class DeviceProfile(BaseModel):
    id: str
    profile_code: str
    display_name: str
    min_font_pt: int
    high_contrast: bool
    touch_target_px_min: int
    audio_alerts: bool
    layout_density: str
    notes_i18n_key: Optional[str] = None

    class Config:
        from_attributes = True


class AiWidget(BaseModel):
    id: str
    role_key: str
    widget_type: str
    data_source: Optional[str] = None
    refresh_seconds: Optional[int] = None
    color_threshold_amber: Optional[str] = None
    color_threshold_red: Optional[str] = None
    title_i18n_key: Optional[str] = None
    sort_order: int

    class Config:
        from_attributes = True


class BadgeLoginRequest(BaseModel):
    badge_rfid: Optional[str] = None
    qr_token: Optional[str] = None


class TokenResponse(BaseModel):
    access_token: str
    token_type: str
    user: dict


# ===========================================================================
# Funciones auxiliares
# ===========================================================================

def _str_or_none(val) -> Optional[str]:
    """Convierte UUID o None a string."""
    if val is None:
        return None
    return str(val)


def _bool_from_bit(val) -> bool:
    """pyodbc devuelve BIT como bool o int; normalizar siempre a bool."""
    if val is None:
        return False
    return bool(val)


# ===========================================================================
# 1. GET /ui/sidebar-extended
# ===========================================================================

@router.get("/ui/sidebar-extended")
@catch_api_errors
def get_sidebar_extended(
    current_company_id: Optional[str] = Query(None, description="UUID de empresa; por defecto company_id del usuario"),
    device_profile: Optional[str] = Query(None, description="Codigo perfil dispositivo para filtrar"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Sidebar extendido con access_mode y device_match calculados.

    Frontend usa access_mode='hidden' y device_match=0 para decidir qué ocultar.
    Backend devuelve todos los items activos que cumplen nivel de seguridad minimo.
    El filtrado visual es responsabilidad del frontend.
    """
    company_id_efectivo = current_company_id or str(current_user.get("company_id") or "")
    security_level = current_user.get("security_level", 1)

    # device_profile puede ser None — se pasa como ? dos veces en el CASE
    # Si es None, el CASE devuelve 1 (no hay filtro de dispositivo)
    sql = """
        SELECT
            CAST(s.id AS VARCHAR(36)) AS id,
            CAST(s.parent_id AS VARCHAR(36)) AS parent_id,
            s.label_i18n_key,
            s.default_label_es,
            s.icon,
            s.route,
            s.order_index,
            s.min_security_level,
            s.required_permission,
            CAST(s.company_id AS VARCHAR(36)) AS company_id,
            s.badge_type,
            s.readonly_for_other_companies,
            s.required_device_profile,
            s.feature_flag,
            CASE
                WHEN s.company_id IS NULL THEN 'editable'
                WHEN CAST(s.company_id AS VARCHAR(36)) = ? THEN 'editable'
                WHEN s.readonly_for_other_companies = 1 THEN 'readonly'
                ELSE 'hidden'
            END AS access_mode,
            CASE
                WHEN s.required_device_profile IS NULL THEN 1
                WHEN ? IS NOT NULL AND s.required_device_profile = ? THEN 1
                ELSE 0
            END AS device_match
        FROM nexus.sidebar_items s
        WHERE s.is_active = 1
          AND s.min_security_level <= ?
        ORDER BY s.order_index
    """
    # Params: company_id_efectivo, device_profile (para IS NOT NULL check), device_profile, security_level
    rows = db.execute_query(sql, [
        company_id_efectivo,
        device_profile,
        device_profile,
        security_level,
    ])

    if not rows:
        return {"items": [], "total": 0}

    items = []
    for r in rows:
        items.append({
            "id": _str_or_none(r.get("id")),
            "parent_id": _str_or_none(r.get("parent_id")),
            "label_i18n_key": r.get("label_i18n_key"),
            "default_label_es": r.get("default_label_es"),
            "icon": r.get("icon"),
            "route": r.get("route"),
            "order_index": r.get("order_index"),
            "min_security_level": r.get("min_security_level"),
            "required_permission": r.get("required_permission"),
            "company_id": _str_or_none(r.get("company_id")),
            "badge_type": r.get("badge_type"),
            "readonly_for_other_companies": _bool_from_bit(r.get("readonly_for_other_companies")),
            "required_device_profile": r.get("required_device_profile"),
            "feature_flag": r.get("feature_flag"),
            "access_mode": r.get("access_mode", "editable"),
            "device_match": r.get("device_match", 1),
        })

    return {"items": items, "total": len(items)}


# ===========================================================================
# 2. GET /ui/validation-rules
# ===========================================================================

@router.get("/ui/validation-rules")
@catch_api_errors
def get_validation_rules(
    target_schema: Optional[str] = Query(None),
    target_table: Optional[str] = Query(None),
    field_name: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Reglas de validacion frontend por campo.

    Scoped por company_id del usuario (incluye reglas globales con company_id IS NULL).
    rule_payload se devuelve como string JSON — el frontend hace JSON.parse.
    """
    company_id = str(current_user.get("company_id") or "")

    sql = """
        SELECT
            CAST(id AS VARCHAR(36)) AS id,
            target_schema,
            target_table,
            field_name,
            rule_type,
            rule_payload,
            error_message_i18n_key,
            severity,
            is_active
        FROM ui.validation_rules
        WHERE is_active = 1
          AND (company_id IS NULL OR CAST(company_id AS VARCHAR(36)) = ?)
          AND (? IS NULL OR target_schema = ?)
          AND (? IS NULL OR target_table = ?)
          AND (? IS NULL OR field_name = ?)
        ORDER BY target_schema, target_table, field_name
    """
    rows = db.execute_query(sql, [
        company_id,
        target_schema, target_schema,
        target_table, target_table,
        field_name, field_name,
    ]) or []

    return {"items": rows, "total": len(rows)}


# ===========================================================================
# 3. GET /ui/device-profiles
# ===========================================================================

@router.get("/ui/device-profiles")
@catch_api_errors
def get_device_profiles(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Catalogo global de perfiles de dispositivo (requiere auth).

    Perfiles: DESKTOP, TABLET, KIOSK, MOBILE. Usados para adaptar la UI.
    """
    rows = db.execute_query("""
        SELECT
            CAST(id AS VARCHAR(36)) AS id,
            profile_code,
            display_name,
            min_font_pt,
            high_contrast,
            touch_target_px_min,
            audio_alerts,
            layout_density,
            notes_i18n_key
        FROM ui.device_profiles
        WHERE is_active = 1
        ORDER BY profile_code
    """) or []

    return {"items": rows, "total": len(rows)}


# ===========================================================================
# 4. GET /ui/ai-widgets
# ===========================================================================

@router.get("/ui/ai-widgets")
@catch_api_errors
def get_ai_widgets(
    role_key: str = Query(..., description="Clave del rol (ej: ROL24, ROL01)"),
    company_id: Optional[str] = Query(None, description="UUID empresa; por defecto company_id del usuario"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Widgets IA contextuales para un rol especifico.

    Devuelve configuracion de widgets (tipo, fuente datos, umbrales color) para
    el rol indicado. Scoped por company_id.
    """
    company_id_efectivo = company_id or str(current_user.get("company_id") or "")

    rows = db.execute_query("""
        SELECT
            CAST(id AS VARCHAR(36)) AS id,
            role_key,
            widget_type,
            data_source,
            refresh_seconds,
            color_threshold_amber,
            color_threshold_red,
            title_i18n_key,
            sort_order
        FROM ui.ai_widget_contexts
        WHERE is_active = 1
          AND role_key = ?
          AND (company_id IS NULL OR CAST(company_id AS VARCHAR(36)) = ?)
        ORDER BY sort_order
    """, [role_key, company_id_efectivo]) or []

    return {"items": rows, "total": len(rows)}


# ===========================================================================
# 5. POST /auth/badge-login
# ===========================================================================

def _get_client_ip(request: Request) -> str:
    """Extrae IP del cliente, considerando X-Forwarded-For si hay proxy."""
    forwarded = request.headers.get("X-Forwarded-For")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


def _log_badge_login_attempt(db: Database, identifier: str, ip: str, success: bool, staff_id: str = None):
    """Registra intento de badge-login en dome_iam.login_attempts para auditoria."""
    try:
        db.execute_non_query(
            """INSERT INTO dome_iam.login_attempts (email, ip_address, success, staff_id)
               VALUES (?, ?, ?, ?)""",
            [identifier, ip, 1 if success else 0, staff_id],
        )
    except Exception as e:
        logger.debug("_log_badge_login_attempt: no se pudo registrar intento: %s", e)


@router.post("/auth/badge-login", response_model=TokenResponse)
@catch_api_errors
def badge_login(
    request: Request,
    body: BadgeLoginRequest,
    response: Response,
    db: Database = Depends(get_db),
):
    """Login alternativo via badge RFID o token QR.

    Canal alternativo al login por password. Requiere badge_rfid O qr_token.
    Genera JWT completo identico al login normal (mismo payload, mismas cookies).
    Registra audit trail en dome_iam.login_attempts.
    No hace bypass de seguridad: el staff debe estar activo (is_active=1).
    """
    client_ip = _get_client_ip(request)

    if not body.badge_rfid and not body.qr_token:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="badge_rfid o qr_token requerido",
        )

    # Buscar staff por badge_rfid o qr_token — sin RLS (pre-auth igual que /auth/login)
    if body.badge_rfid:
        identifier = f"badge:{body.badge_rfid}"
        staff_rows = db.execute_query_no_rls("""
            SELECT s.id, s.employee_code, s.first_name, s.last_name, s.email,
                   s.company_id, s.is_active,
                   ISNULL(s.preferred_language, 'es') AS preferred_language,
                   s.nickname
            FROM box00_adn.staff s
            WHERE s.badge_rfid = ? AND s.is_active = 1
        """, [body.badge_rfid])
    else:
        identifier = f"qr:{body.qr_token}"
        staff_rows = db.execute_query_no_rls("""
            SELECT s.id, s.employee_code, s.first_name, s.last_name, s.email,
                   s.company_id, s.is_active,
                   ISNULL(s.preferred_language, 'es') AS preferred_language,
                   s.nickname
            FROM box00_adn.staff s
            WHERE s.qr_token = ? AND s.is_active = 1
        """, [body.qr_token])

    if not staff_rows:
        _log_badge_login_attempt(db, identifier, client_ip, False)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token no reconocido",
            headers={"WWW-Authenticate": "Bearer"},
        )

    user = staff_rows[0]
    staff_id = str(user["id"])

    # Login exitoso — registrar audit trail
    _log_badge_login_attempt(db, user.get("email", identifier), client_ip, True, staff_id)

    # Cargar cadena departamento y rol/permisos (misma logica que /auth/login normal)
    # Importar funciones de auth para reutilizar logica sin duplicar
    from app.api.routes.auth import _load_department_chain, _load_role_and_permissions

    dept_chain = _load_department_chain(db, staff_id)
    dome_context = _load_role_and_permissions(
        db, staff_id, user["company_id"], dept_chain.get("department_id")
    )

    # Generar JWT con contexto completo (identico a login normal + auth_method badge)
    first = (user.get("first_name") or "").strip()
    last = (user.get("last_name") or "").strip()
    full_name = (first + " " + last).strip() or user.get("email") or user["employee_code"]

    payload = {
        "sub": user.get("email") or f"{user['employee_code']}@paver.local",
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
        "language": user.get("preferred_language", "es"),
        "auth_method": "badge",
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc) + timedelta(minutes=settings.JWT_EXPIRE_MINUTES),
    }
    access_token = jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)

    # Refresh token (misma estructura que /auth/login normal)
    refresh_payload = {
        "sub": user.get("email") or f"{user['employee_code']}@paver.local",
        "staff_id": staff_id,
        "company_id": user["company_id"],
        "token_type": "refresh",
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc) + timedelta(days=settings.JWT_REFRESH_EXPIRE_DAYS),
    }
    refresh_token = jwt.encode(refresh_payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)

    # Cookies httpOnly (identicas a /auth/login normal)
    response.set_cookie(
        key="access_token",
        value=access_token,
        httponly=True,
        secure=settings.HTTPS_ENABLED,
        samesite="lax",
        max_age=settings.JWT_EXPIRE_MINUTES * 60,
        path="/",
    )
    response.set_cookie(
        key="refresh_token",
        value=refresh_token,
        httponly=True,
        secure=settings.HTTPS_ENABLED,
        samesite="lax",
        max_age=settings.JWT_REFRESH_EXPIRE_DAYS * 86400,
        path="/api/v1/auth/refresh",
    )

    logger.info(
        "Badge login OK: staff_id=%s employee=%s auth_method=%s ip=%s",
        staff_id, user["employee_code"],
        "badge_rfid" if body.badge_rfid else "qr_token",
        client_ip,
    )

    return TokenResponse(
        access_token=access_token,
        token_type="bearer",
        user={
            "staff_id": staff_id,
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
