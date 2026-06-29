"""
paveros/categories.py — Categorias de item PaverOS (master.item_categories).

Endpoint de solo lectura: las 4 categorias son constantes definidas por
el Director en la Decision 2 del ADR-004 y se cargan en bootstrap.
No se permite alta via API (cambios requieren migracion + firma Director).

Endpoints:
  GET /paveros/categories
"""
import logging
from typing import List

from fastapi import APIRouter, Depends

from app.api.dependencies import get_current_user
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import ItemCategoryResponse

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/categories",
    response_model=List[ItemCategoryResponse],
    summary="Listar categorias de item PaverOS",
    description=(
        "Devuelve las 4 categorias formales de inventario de PaverOS: "
        "recambio, consumible, herramienta, utillaje_control. "
        "Son constantes de bootstrap; no se modifican via API (ADR-004 Decision 2)."
    ),
)
@handle_api_error
@catch_api_errors
def list_item_categories(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista las 4 categorias canonicas de item PaverOS desde master.item_categories."""
    return db.execute_query(
        """SELECT item_category_id AS id, LOWER(code) AS code,
               name_es AS label_es, name_es AS label_en, description AS description_es,
               requires_quality_hold_default AS has_quality_hold,
               CAST(CASE WHEN lifecycle_states_count > 0 THEN 1 ELSE 0 END AS bit) AS has_lifecycle_log,
               created_at
           FROM master.item_categories
           ORDER BY code ASC"""
    )
