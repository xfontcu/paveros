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
        """SELECT id, code, label_es, label_en, description_es,
               has_quality_hold, has_lifecycle_log, created_at
           FROM master.item_categories
           WHERE is_active = 1
           ORDER BY sort_order ASC, code ASC"""
    )
