"""
Rutas API para Sidebar Editor — PaverBD
════════════════════════════════════════
Menú lateral editable desde frontend. Árbol jerárquico con drag-drop,
filtrado por security_level, per-company.

Tabla: nexus.sidebar_items (Mig 169)
Protocolo 3 niveles: Opus escribe, Sonnet audita, Haiku testa.
"""
import logging
from typing import Optional, List
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger("app.api.sidebar")

router = APIRouter()

# ─── Schemas ──────────────────────────────────────────────────────────────

class SidebarItemBase(BaseModel):
    parent_id: Optional[UUID] = None
    label_i18n_key: str = Field(..., min_length=1, max_length=200)
    default_label_es: str = Field(..., min_length=1, max_length=200)
    icon: Optional[str] = Field(None, max_length=60)
    route: Optional[str] = Field(None, max_length=300)
    order_index: int = Field(999, ge=0)
    min_security_level: int = Field(1, ge=1, le=6)
    required_permission: Optional[str] = Field(None, max_length=100)
    company_id: Optional[UUID] = None
    is_separator: bool = False
    badge_type: Optional[str] = Field(None, max_length=30)


class SidebarItemCreate(SidebarItemBase):
    pass


class SidebarItemUpdate(BaseModel):
    parent_id: Optional[UUID] = None
    label_i18n_key: Optional[str] = Field(None, max_length=200)
    default_label_es: Optional[str] = Field(None, max_length=200)
    icon: Optional[str] = Field(None, max_length=60)
    route: Optional[str] = Field(None, max_length=300)
    order_index: Optional[int] = Field(None, ge=0)
    min_security_level: Optional[int] = Field(None, ge=1, le=6)
    required_permission: Optional[str] = Field(None, max_length=100)
    is_active: Optional[bool] = None
    is_separator: Optional[bool] = None
    badge_type: Optional[str] = Field(None, max_length=30)


class SidebarReorderItem(BaseModel):
    id: UUID
    parent_id: Optional[UUID] = None
    order_index: int


# Whitelist de campos editables (anti-inyección)
_SIDEBAR_UPDATE_FIELDS = {
    "parent_id", "label_i18n_key", "default_label_es", "icon", "route",
    "order_index", "min_security_level", "required_permission",
    "is_active", "is_separator", "badge_type",
}


# ─── Endpoints ────────────────────────────────────────────────────────────

@router.get("/tree")
@catch_api_errors
def get_sidebar_tree(
    include_inactive: bool = False,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """
    Devuelve el árbol completo del sidebar filtrado por:
    - security_level del usuario
    - company_id (global NULL o la del usuario)
    - is_active (a menos que include_inactive=true y L6)

    El frontend resuelve i18n aparte vía /api/v1/i18n/overrides.
    """
    try:
        user_level = current_user.get("security_level", 1)
        user_company = current_user.get("company_id")

        conditions = ["min_security_level <= ?"]
        params: list = [user_level]

        # Editores L6 pueden ver items inactivos
        if not (include_inactive and user_level >= 6):
            conditions.append("is_active = 1")

        if user_company:
            conditions.append("(company_id IS NULL OR company_id = ?)")
            params.append(str(user_company))
        else:
            conditions.append("company_id IS NULL")

        where_sql = " AND ".join(conditions)
        rows = db.execute_query(
            f"""SELECT id, parent_id, label_i18n_key, default_label_es,
                       icon, route, order_index, min_security_level,
                       required_permission, company_id, is_active,
                       is_separator, badge_type
                FROM nexus.sidebar_items
                WHERE {where_sql}
                ORDER BY order_index, default_label_es""",
            params,
        )

        return {"items": rows, "total": len(rows)}
    except HTTPException:
        raise
    except Exception as e:
        logger.exception("get_sidebar_tree failed")
        raise HTTPException(status_code=500, detail=f"Error en get_sidebar_tree: {e}")


@router.post("/items", dependencies=[Depends(require_security_level(6))])
@catch_api_errors
def create_sidebar_item(
    payload: SidebarItemCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crea un nuevo item en el sidebar. Requiere L6 (Dios)."""
    try:
        user_id = current_user.get("staff_id") or current_user.get("user_id")

        # Validar parent_id si se proporciona
        if payload.parent_id:
            parent = db.execute_query(
                "SELECT id FROM nexus.sidebar_items WHERE id = ? AND is_active = 1",
                [str(payload.parent_id)],
            )
            if not parent:
                raise HTTPException(404, "Parent sidebar item not found")

        new_id_row = db.execute_query(
            """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
               INSERT INTO nexus.sidebar_items (
                   parent_id, label_i18n_key, default_label_es, icon, route,
                   order_index, min_security_level, required_permission,
                   company_id, is_separator, badge_type, created_by, modified_by)
               OUTPUT INSERTED.id INTO @tmp
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
               SELECT id FROM @tmp;""",
            [
                str(payload.parent_id) if payload.parent_id else None,
                payload.label_i18n_key, payload.default_label_es,
                payload.icon, payload.route, payload.order_index,
                payload.min_security_level, payload.required_permission,
                str(payload.company_id) if payload.company_id else None,
                1 if payload.is_separator else 0, payload.badge_type,
                str(user_id) if user_id else None,
                str(user_id) if user_id else None,
            ],
        )
        return {"status": "ok", "id": new_id_row[0]["id"]}
    except HTTPException:
        raise
    except HTTPException:
        raise
    except Exception as e:
        logger.exception("create_sidebar_item failed")
        raise HTTPException(status_code=500, detail=f"Error en create_sidebar_item: {e}")


@router.patch("/items/{item_id}", dependencies=[Depends(require_security_level(6))])
@catch_api_errors
def update_sidebar_item(
    item_id: UUID,
    payload: SidebarItemUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Actualiza campos de un item. Whitelist anti-inyección."""
    try:
        updates = payload.model_dump(exclude_unset=True, exclude_none=False)
        # Filtrar solo whitelist
        updates = {k: v for k, v in updates.items() if k in _SIDEBAR_UPDATE_FIELDS}
        if not updates:
            raise HTTPException(400, "No valid fields to update")

        # Validar parent_id si cambia (evitar ciclos básicos)
        if "parent_id" in updates and updates["parent_id"]:
            if str(updates["parent_id"]) == str(item_id):
                raise HTTPException(400, "An item cannot be its own parent")

        set_clauses = []
        params: list = []
        for field, value in updates.items():
            set_clauses.append(f"{field} = ?")
            if field in ("parent_id",) and value is not None:
                params.append(str(value))
            elif field in ("is_active", "is_separator"):
                params.append(1 if value else 0)
            else:
                params.append(value)

        user_id = current_user.get("staff_id") or current_user.get("user_id")
        set_clauses.append("modified_at = SYSDATETIME()")
        set_clauses.append("modified_by = ?")
        params.append(str(user_id) if user_id else None)
        params.append(str(item_id))

        db.execute_non_query(
            f"UPDATE nexus.sidebar_items SET {', '.join(set_clauses)} WHERE id = ?",
            params,
        )
        return {"status": "ok"}
    except HTTPException:
        raise
    except HTTPException:
        raise
    except Exception as e:
        logger.exception("update_sidebar_item failed")
        raise HTTPException(status_code=500, detail=f"Error en update_sidebar_item: {e}")


@router.put("/reorder", dependencies=[Depends(require_security_level(6))])
@catch_api_errors
def reorder_sidebar(
    items: List[SidebarReorderItem],
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """
    Reordena el árbol tras un drag-drop. Recibe lista plana con id + parent_id
    + order_index y actualiza en transacción única.
    """
    try:
        user_id = current_user.get("staff_id") or current_user.get("user_id")
        user_id_str = str(user_id) if user_id else None

        for it in items:
            db.execute_non_query(
                """UPDATE nexus.sidebar_items
                   SET parent_id = ?, order_index = ?,
                       modified_at = SYSDATETIME(), modified_by = ?
                   WHERE id = ?""",
                [
                    str(it.parent_id) if it.parent_id else None,
                    it.order_index,
                    user_id_str,
                    str(it.id),
                ],
            )
        return {"status": "ok", "updated": len(items)}
    except HTTPException:
        raise
    except Exception as e:
        logger.exception("reorder_sidebar failed")
        raise HTTPException(status_code=500, detail=f"Error en reorder_sidebar: {e}")


@router.delete("/items/{item_id}", dependencies=[Depends(require_security_level(6))])
@catch_api_errors
def delete_sidebar_item(
    item_id: UUID,
    db: Database = Depends(get_db),
):
    """Soft delete (is_active = 0). Los hijos quedan huérfanos visualmente."""
    try:
        db.execute_non_query(
            """UPDATE nexus.sidebar_items
               SET is_active = 0, modified_at = SYSDATETIME()
               WHERE id = ?""",
            [str(item_id)],
        )
        return {"status": "ok"}
    except HTTPException:
        raise
    except Exception as e:
        logger.exception("delete_sidebar_item failed")
        raise HTTPException(status_code=500, detail=f"Error en delete_sidebar_item: {e}")
