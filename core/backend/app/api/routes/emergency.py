"""Rutas API para Emergencia Break-the-Glass - PaverBD v27
Sistema Concilio: codigos de emergencia de un solo uso para fallback biometrico.
Protocolo Break-the-Glass con auditoria completa."""
import logging
import secrets
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, status, Depends, Query, Request
from pydantic import BaseModel, Field
import bcrypt
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.middleware.rate_limit import limiter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()


# -- Schemas de request ----------------------------------------------------------

class EmergencyCodeGenerateRequest(BaseModel):
    """Datos para generar un codigo de emergencia Break-the-Glass."""
    authorized_for: UUID = Field(..., description="staff_id del usuario autorizado a usar el codigo")
    reason: str = Field(..., min_length=10, max_length=500, description="Motivo de la generacion del codigo")
    valid_from: Optional[str] = Field(None, description="Inicio de validez (ISO 8601). Default: ahora")
    valid_to: Optional[str] = Field(None, description="Fin de validez (ISO 8601). Default: +24 horas")


class EmergencyCodeUseRequest(BaseModel):
    """Datos para usar un codigo de emergencia Break-the-Glass."""
    code: str = Field(..., min_length=1, max_length=20, description="Codigo de emergencia en texto plano")
    reason: str = Field(..., min_length=10, max_length=500, description="Motivo del uso del codigo")


# -- Endpoints -------------------------------------------------------------------


@router.post("/generate-code", status_code=201)
@catch_api_errors
def generate_emergency_code(
    data: EmergencyCodeGenerateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Generar codigo de emergencia Break-the-Glass.
    Solo Soberano/Arquitecto (nivel 5+). El codigo plano se retorna UNA SOLA VEZ."""
    # Verificar que el staff autorizado existe
    staff = db.execute_query(
        "SELECT id, company_id, CONCAT(first_name, ' ', last_name) AS full_name "
        "FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [str(data.authorized_for)]
    )
    if not staff:
        raise HTTPException(status_code=404, detail="Staff autorizado no encontrado")

    # Generar codigo aleatorio de 8 caracteres alfanumericos
    code = secrets.token_urlsafe(6)[:8].upper()
    code_hash = bcrypt.hashpw(code.encode(), bcrypt.gensalt()).decode()

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.emergency_codes
            (code_hash, authorized_for, authorized_by,
             reason, valid_from, valid_to, is_used, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ISNULL(?, SYSDATETIME()), ISNULL(?, DATEADD(HOUR, 24, SYSDATETIME())), 0, ?)
                SELECT id FROM @tmp;
    """
    params = [
        code_hash,
        str(data.authorized_for), current_user["staff_id"],
        data.reason,
        data.valid_from, data.valid_to,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al generar codigo de emergencia")

    logger.warning(
        "BREAK-THE-GLASS: Codigo de emergencia generado por %s para staff %s. Motivo: %s",
        current_user["email"], data.authorized_for, data.reason
    )

    return {
        "id": result[0]["id"],
        "code": code,
        "authorized_for": str(data.authorized_for),
        "authorized_for_name": staff[0]["full_name"],
        "warning": "Este codigo se muestra UNA SOLA VEZ. No se almacena en texto plano.",
    }


@router.post("/use-code")
@limiter.limit("3/minute")
@catch_api_errors
def use_emergency_code(
    request: Request,
    data: EmergencyCodeUseRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Usar codigo de emergencia Break-the-Glass.
    Valida hash bcrypt, vigencia y uso unico. Cualquier usuario autenticado."""
    # Obtener todos los codigos activos (no usados, no expirados) autorizados para este usuario
    candidates = db.execute_query(
        """
        SELECT id, code_hash, authorized_for, valid_from, valid_to, is_used
        FROM maintenance.emergency_codes
        WHERE authorized_for = ?
          AND is_used = 0
          AND valid_from <= SYSDATETIME()
          AND valid_to >= SYSDATETIME()
        """,
        [current_user["staff_id"]]
    )

    if not candidates:
        raise HTTPException(
            status_code=403,
            detail="No hay codigos de emergencia validos para este usuario"
        )

    # Verificar bcrypt hash contra cada candidato
    matched_code = None
    for candidate in candidates:
        if bcrypt.checkpw(data.code.encode(), candidate["code_hash"].encode()):
            matched_code = candidate
            break

    if not matched_code:
        logger.warning(
            "BREAK-THE-GLASS: Intento fallido de uso de codigo por %s. Motivo declarado: %s",
            current_user["email"], data.reason
        )
        raise HTTPException(status_code=403, detail="Codigo de emergencia invalido")

    # Marcar como usado
    sql = """
        UPDATE maintenance.emergency_codes
        SET is_used = 1, used_at = SYSDATETIME(), used_by = ?,
            reason = ?
        WHERE id = ?
    """
    db.execute_non_query(sql, [
        current_user["staff_id"], data.reason,
        str(matched_code["id"]),
    ])

    logger.warning(
        "BREAK-THE-GLASS: Codigo de emergencia USADO por %s. Motivo: %s",
        current_user["email"], data.reason
    )

    return {
        "message": "Codigo de emergencia validado correctamente",
        "emergency_code_id": str(matched_code["id"]),
        "used_by": current_user["full_name"],
        "elevated_access_granted": True,
    }


@router.get("/audit")
@catch_api_errors
def list_emergency_audit(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Auditoria de codigos de emergencia. Solo Soberano/Arquitecto (nivel 5+).
    Muestra todos los codigos generados (sin revelar el codigo), quien autorizo,
    quien uso y cuando."""
    conditions = ["1=1"]
    params = []

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    count_sql = f"SELECT COUNT(*) FROM maintenance.emergency_codes ec WHERE {where}"
    count_params = list(params)
    total = db.execute_scalar(count_sql, count_params) or 0

    sql = f"""
        SELECT ec.id, ec.authorized_for, ec.authorized_by, ec.reason,
               ec.valid_from, ec.valid_to, ec.is_used, ec.used_at,
               ec.used_by, ec.created_at,
               CONCAT(sf.first_name, ' ', sf.last_name) AS authorized_for_name,
               CONCAT(sb.first_name, ' ', sb.last_name) AS authorized_by_name,
               CONCAT(su.first_name, ' ', su.last_name) AS used_by_name
        FROM maintenance.emergency_codes ec
        LEFT JOIN box00_adn.staff sf ON sf.id = ec.authorized_for
        LEFT JOIN box00_adn.staff sb ON sb.id = ec.authorized_by
        LEFT JOIN box00_adn.staff su ON su.id = ec.used_by
        WHERE {where}
        ORDER BY ec.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    items = db.execute_query(sql, params)

    return {"items": items, "total": total, "page": page, "page_size": page_size}


@router.get("/active")
@catch_api_errors
def list_active_emergency_codes(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Listar codigos de emergencia activos (no usados, no expirados).
    Solo Soberano/Arquitecto (nivel 5+)."""
    conditions = [
        "ec.is_used = 0",
        "ec.valid_from <= SYSDATETIME()",
        "ec.valid_to >= SYSDATETIME()",
    ]
    params = []

    where = " AND ".join(conditions)

    sql = f"""
        SELECT ec.id, ec.authorized_for, ec.authorized_by, ec.reason,
               ec.valid_from, ec.valid_to, ec.created_at,
               CONCAT(sf.first_name, ' ', sf.last_name) AS authorized_for_name,
               CONCAT(sb.first_name, ' ', sb.last_name) AS authorized_by_name
        FROM maintenance.emergency_codes ec
        LEFT JOIN box00_adn.staff sf ON sf.id = ec.authorized_for
        LEFT JOIN box00_adn.staff sb ON sb.id = ec.authorized_by
        WHERE {where}
        ORDER BY ec.valid_to ASC
    """
    items = db.execute_query(sql, params)

    return {"items": items, "total": len(items)}
