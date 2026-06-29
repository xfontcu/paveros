"""
Audit Routes - Endpoints para auditoría general
Endpoints para acceso a trail de auditoría del usuario.
"""
import logging
from fastapi import APIRouter, Depends, Query
from app.api.dependencies import get_current_user, require_security_level
from app.database import db

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/trail", dependencies=[Depends(require_security_level(1))])
async def get_audit_trail(
    limit: int = Query(50, ge=1, le=500, description="Máximo de registros a devolver"),
    current_user: dict = Depends(get_current_user),
):
    """Obtiene el trail de auditoría (CHECK 6).

    Devuelve los registros más recientes de dome_audit.audit_log.
    Requiere autenticación con security_level >= 1 (lectura/operario).
    """
    try:
        rows = db.execute_query(
            """
            SELECT TOP (?)
                   id,
                   table_name,
                   operation,
                   user_id,
                   audit_user,
                   affected_row_count,
                   CONVERT(varchar(33), operation_timestamp, 126) AS operation_timestamp
            FROM dome_audit.audit_log
            ORDER BY id DESC
            """,
            (limit,),
        )
        return {"trail": rows or [], "count": len(rows or []), "status": "ok"}
    except Exception as e:
        logger.error("Audit trail error: %s", e)
        return {"trail": [], "count": 0, "status": "error", "message": str(e)}
