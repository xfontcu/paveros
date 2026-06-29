"""
Rutas API para i18n Overrides — PaverBD
════════════════════════════════════════
Permite al usuario sobreescribir cualquier label/título en el idioma activo
sin tocar los JSON del frontend. Respeta el idioma del usuario (ca/es/en/...).

Tabla: nexus.i18n_overrides (Mig 169)
Protocolo 3 niveles: Opus escribe, Sonnet audita, Haiku testa.
"""
from typing import Optional
from uuid import UUID
import logging
from fastapi import APIRouter, Depends, HTTPException, Query

logger = logging.getLogger("app.api.i18n")
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()

# ─── Schemas ──────────────────────────────────────────────────────────────

class I18nOverrideBase(BaseModel):
    entity_type: str = Field(..., min_length=1, max_length=80,
                              description="ej: 'crud.suppliers.column', 'sidebar.item'")
    field_key: str = Field(..., min_length=1, max_length=200,
                            description="ej: 'name', 'payment_terms_days'")
    language_code: str = Field(..., min_length=2, max_length=10,
                                description="ISO 639-1: 'es','ca','en','de','fr'")
    custom_label: str = Field(..., min_length=1, max_length=500)
    company_id: Optional[UUID] = Field(None, description="NULL = global")


class I18nOverrideCreate(I18nOverrideBase):
    pass


class I18nOverrideResponse(I18nOverrideBase):
    id: UUID
    is_active: bool


# ─── Endpoints ────────────────────────────────────────────────────────────

@router.get("/overrides")
@catch_api_errors
def list_overrides(
    language_code: str = Query(..., min_length=2, max_length=10),
    entity_type: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """
    Lista todos los overrides activos para un idioma.
    Filtro opcional por entity_type (ej: 'crud.suppliers.column').
    Devuelve overrides globales (company_id NULL) + per-company del usuario.
    """
    try:
        conditions = ["is_active = 1", "language_code = ?"]
        params: list = [language_code]

        if entity_type:
            conditions.append("entity_type = ?")
            params.append(entity_type)

        # Incluir global (NULL) + per-company del usuario
        user_company = current_user.get("company_id")
        if user_company:
            conditions.append("(company_id IS NULL OR company_id = ?)")
            params.append(str(user_company))
        else:
            conditions.append("company_id IS NULL")

        where_sql = " AND ".join(conditions)
        rows = db.execute_query(
            f"""SELECT id, entity_type, field_key, language_code,
                       custom_label, company_id, is_active
                FROM nexus.i18n_overrides
                WHERE {where_sql}
                ORDER BY entity_type, field_key""",
            params,
        )
        return {"items": rows, "total": len(rows)}
    except Exception as e:
        logger.exception("list_overrides failed")
        raise HTTPException(status_code=500, detail=f"Error listando overrides: {e}")


@router.put("/overrides", dependencies=[Depends(require_security_level(5))])
@catch_api_errors
def upsert_override(
    payload: I18nOverrideCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """
    Crea o actualiza un override (upsert por clave compuesta).
    Requiere L5+. Trigger audit persiste el cambio en nexus.change_log.
    """
    try:
        user_id = current_user.get("staff_id") or current_user.get("user_id")
        company_param = str(payload.company_id) if payload.company_id else None

        # Upsert: buscar existente por clave compuesta
        existing = db.execute_query(
            """SELECT id FROM nexus.i18n_overrides
               WHERE entity_type = ? AND field_key = ? AND language_code = ?
                 AND ((company_id IS NULL AND ? IS NULL) OR company_id = ?)
                 AND is_active = 1""",
            [
                payload.entity_type, payload.field_key, payload.language_code,
                company_param, company_param,
            ],
        )

        if existing:
            override_id = existing[0]["id"]
            db.execute_non_query(
                """UPDATE nexus.i18n_overrides
                   SET custom_label = ?, modified_at = SYSDATETIME(), modified_by = ?
                   WHERE id = ?""",
                [payload.custom_label, str(user_id) if user_id else None, str(override_id)],
            )
        else:
            db.execute_non_query(
                """INSERT INTO nexus.i18n_overrides (
                       entity_type, field_key, language_code, custom_label,
                       company_id, created_by, modified_by)
                   VALUES (?, ?, ?, ?, ?, ?, ?)""",
                [
                    payload.entity_type, payload.field_key, payload.language_code,
                    payload.custom_label, company_param,
                    str(user_id) if user_id else None,
                    str(user_id) if user_id else None,
                ],
            )

        return {"status": "ok", "message": "Override guardado"}
    except HTTPException:
        raise
    except Exception as e:
        logger.exception("upsert_override failed")
        raise HTTPException(status_code=500, detail=f"Error guardando override: {e}")


@router.delete("/overrides/{override_id}", dependencies=[Depends(require_security_level(5))])
@catch_api_errors
def delete_override(
    override_id: UUID,
    db: Database = Depends(get_db),
):
    """
    Soft delete (is_active = 0). Trigger audit registra la baja.
    """
    try:
        db.execute_non_query(
            """UPDATE nexus.i18n_overrides
               SET is_active = 0, modified_at = SYSDATETIME()
               WHERE id = ?""",
            [str(override_id)],
        )
        return {"status": "ok"}
    except Exception as e:
        logger.exception("delete_override failed")
        raise HTTPException(status_code=500, detail=f"Error eliminando override: {e}")
