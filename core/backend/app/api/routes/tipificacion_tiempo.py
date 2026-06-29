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
    """Desglose de tiempo por categoría de la sesión (vista production.v_time_breakdown_by_category)."""
    # Verify the session exists first
    exists = db.execute_scalar(
        "SELECT COUNT(1) FROM production.operator_machine_sessions WHERE id = ?",
        [str(session_id)],
    )
    if not exists:
        raise HTTPException(status_code=404, detail=f"Sesión {session_id} no encontrada.")

    try:
        rows = db.execute_query(
            "SELECT * FROM production.v_time_breakdown_by_category WHERE session_id = ? ORDER BY time_category",
            [str(session_id)],
        )
    except Exception as exc:
        # Fallback si la vista no está disponible: query directa a la tabla base
        logger.warning("Vista production.v_time_breakdown_by_category no disponible: %s", exc)
        rows = db.execute_query(
            """
            SELECT time_category,
                   SUM(DATEDIFF(SECOND, segment_started_at, ISNULL(segment_ended_at, SYSUTCDATETIME()))) AS total_segundos,
                   COUNT(*) AS num_segmentos
            FROM production.session_time_segments
            WHERE session_id = ?
            GROUP BY time_category
            ORDER BY time_category
            """,
            [str(session_id)],
        )

    # View columns: session_id, operario, maquina, time_category, total_segundos, num_segmentos
    total_seconds = sum(r.get("total_segundos", 0) or 0 for r in rows)

    return {
        "session_id": str(session_id),
        "total_seconds": total_seconds,
        "segments": [
            {
                "category": r.get("time_category"),
                "duration_seconds": r.get("total_segundos", 0),
                "segment_count": r.get("num_segmentos", 0),
                "pct": round((r.get("total_segundos", 0) / total_seconds * 100), 1) if total_seconds > 0 else 0,
            }
            for r in rows
        ],
    }
