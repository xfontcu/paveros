"""Tipificación de Tiempo — PaverBD Sprint 4 (V247)
Cambio de categoría de tiempo en sesiones de producción y desglose por categoría.

Endpoints:
  PUT /sessions/{session_id}/time-category    → sp_kiosk_change_time_category
  GET /sessions/{session_id}/time-segments    → v_time_breakdown_by_category
"""

import logging
from typing import Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

_VALID_CATEGORIES = {
    "PRODUCTIVE",        # Tiempo productivo en maquinaria
    "PLANNED_STOP",      # Parada planificada (cambio de herramienta, mantenimiento)
    "UNPLANNED_STOP",    # Parada no planificada (avería)
    "QUALITY_CONTROL",   # Control de calidad / inspección
    "SETUP",             # Preparación / setup de máquina
}


class TimeCategoryChangeRequest(BaseModel):
    operator_id: UUID
    new_category: str = Field(
        ...,
        description="PRODUCTIVE | PLANNED_STOP | UNPLANNED_STOP | QUALITY_CONTROL | SETUP",
    )
    notes: Optional[str] = Field(None, max_length=1000)


@router.put("/sessions/{session_id}/time-category", tags=["Tipificación Tiempo V247"])
@catch_api_errors
async def change_time_category(
    session_id: UUID,
    req: TimeCategoryChangeRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Cambia la categoría de tiempo de la sesión activa.

    Llama al stored procedure sp_kiosk_change_time_category (V247).
    """
    category = req.new_category.upper()
    if category not in _VALID_CATEGORIES:
        raise HTTPException(
            status_code=400,
            detail=f"Categoría inválida. Válidas: {', '.join(sorted(_VALID_CATEGORIES))}",
        )

    try:
        db.execute_non_query(
            "EXEC sp_kiosk_change_time_category @session_id=?, @operator_id=?, @new_category=?, @notes=?",
            [str(session_id), str(req.operator_id), category, req.notes],
        )
    except Exception as exc:
        err = str(exc)
        # Fallback si SP no existe: UPDATE directo (degradación grácil)
        if "sp_kiosk_change_time_category" in err and "no se encontró" in err.lower():
            logger.warning("SP sp_kiosk_change_time_category no disponible, usando UPDATE directo")
            db.execute_non_query(
                """
                UPDATE production.kiosk_sessions
                SET time_category = ?, updated_at = SYSUTCDATETIME(), updated_by = ?
                WHERE id = ?
                """,
                [category, str(req.operator_id), str(session_id)],
            )
        else:
            raise HTTPException(status_code=500, detail=f"Error al cambiar categoría: {err}")

    logger.info("Categoría tiempo: session=%s nueva_cat=%s op=%s", session_id, category, req.operator_id)
    return {
        "success": True,
        "session_id": str(session_id),
        "new_category": category,
        "message": f"Categoría de tiempo cambiada a '{category}'",
    }


@router.get("/sessions/{session_id}/time-segments", tags=["Tipificación Tiempo V247"])
@catch_api_errors
async def get_time_segments(
    session_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Desglose de tiempo por categoría de la sesión (vista v_time_breakdown_by_category)."""
    try:
        rows = db.execute_query(
            "SELECT * FROM v_time_breakdown_by_category WHERE session_id = ? ORDER BY category_order",
            [str(session_id)],
        )
    except Exception as exc:
        # Fallback si la vista no existe
        logger.warning("Vista v_time_breakdown_by_category no disponible: %s", exc)
        rows = db.execute_query(
            """
            SELECT time_category AS category,
                   SUM(DATEDIFF(SECOND, segment_start, ISNULL(segment_end, SYSUTCDATETIME()))) AS duration_seconds,
                   COUNT(*) AS segment_count
            FROM production.kiosk_time_segments
            WHERE session_id = ?
            GROUP BY time_category
            ORDER BY time_category
            """,
            [str(session_id)],
        )

    total_seconds = sum(r.get("duration_seconds", 0) or 0 for r in rows)

    return {
        "session_id": str(session_id),
        "total_seconds": total_seconds,
        "segments": [
            {
                "category": r.get("category") or r.get("time_category"),
                "duration_seconds": r.get("duration_seconds", 0),
                "segment_count": r.get("segment_count", 1),
                "pct": round((r.get("duration_seconds", 0) / total_seconds * 100), 1) if total_seconds > 0 else 0,
            }
            for r in rows
        ],
    }
