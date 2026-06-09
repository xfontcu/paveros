"""IA HITL (Human-in-the-Loop) — PaverBD Sprint 4 (V247)
Workflow de revisión humana de sugerencias generadas por IA.

Endpoints:
  POST /ai/suggestions/create                    → sp_create_suggestion
  GET  /ai/suggestions/pending                   → lista sugerencias pendientes
  POST /ai/suggestions/{id}/review               → sp_review_suggestion
"""

import logging
from datetime import datetime, timezone
from typing import Any, Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

_VALID_ACTIONS = {"approved", "rejected", "edited", "escalated"}
_VALID_SUGGESTION_TYPES = {
    "MAINTENANCE_SCHEDULE",
    "STOCK_REORDER",
    "QUALITY_ALERT",
    "PRODUCTION_OPTIMIZATION",
    "STAFF_ASSIGNMENT",
    "ANOMALY_DETECTION",
    "COST_REDUCTION",
}
_VALID_ENTITY_TYPES = {
    "die", "machine", "work_order", "staff", "stock_item",
    "production_order", "component", "supplier",
}


# ── Schemas ────────────────────────────────────────────────────────────────────

class CreateSuggestionRequest(BaseModel):
    suggestion_type: str = Field(..., description="Tipo de sugerencia IA")
    target_entity_type: str = Field(..., description="Tipo de entidad objetivo")
    target_entity_id: Optional[str] = Field(None, max_length=100)
    ai_model: str = Field(..., max_length=100, description="Identificador del modelo IA")
    confidence: float = Field(..., ge=0.0, le=1.0, description="Confianza 0.0–1.0")
    payload: dict = Field(..., description="Payload JSON de la sugerencia")
    rationale: Optional[str] = Field(None, max_length=5000, description="Justificación del modelo")
    ttl_hours: Optional[int] = Field(48, ge=1, le=720, description="Tiempo de vida en horas")
    company_id: Optional[str] = None


class ReviewSuggestionRequest(BaseModel):
    reviewer_id: UUID
    action: str = Field(..., description="approved | rejected | edited | escalated")
    reason: Optional[str] = Field(None, max_length=2000)
    edited_payload: Optional[dict] = Field(None, description="Payload editado (solo si action=edited)")


# ── Endpoints ──────────────────────────────────────────────────────────────────

@router.post("/ai/suggestions/create", tags=["IA HITL V247"])
@catch_api_errors
async def ai_create_suggestion(
    req: CreateSuggestionRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Crea una sugerencia IA pendiente de revisión humana.

    Llama al SP sp_create_suggestion o INSERT directo como fallback.
    """
    import json as json_mod

    suggestion_type = req.suggestion_type.upper()
    entity_type = req.target_entity_type.lower()

    company_id = req.company_id or current_user.get("company_id")

    try:
        db.execute_non_query(
            """
            EXEC sp_create_suggestion
                @suggestion_type=?, @target_entity_type=?, @target_entity_id=?,
                @ai_model=?, @confidence=?, @payload=?, @rationale=?,
                @ttl_hours=?, @company_id=?, @created_by=?
            """,
            [
                suggestion_type, entity_type, req.target_entity_id,
                req.ai_model, req.confidence,
                json_mod.dumps(req.payload, ensure_ascii=False),
                req.rationale, req.ttl_hours, company_id,
                current_user.get("staff_id"),
            ],
        )
        suggestion_id = None  # SP devuelve nada por ahora
    except Exception as exc:
        err = str(exc)
        if "sp_create_suggestion" in err:
            logger.warning("SP sp_create_suggestion no disponible, INSERT directo")
            suggestion_id = db.execute_insert_returning_id(
                """
                INSERT INTO ai.suggestions
                    (suggestion_type, target_entity_type, target_entity_id,
                     ai_model, confidence, payload, rationale, ttl_hours,
                     status, created_at, company_id, created_by)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'pending', SYSUTCDATETIME(), ?, ?)
                """,
                [
                    suggestion_type, entity_type, req.target_entity_id,
                    req.ai_model, req.confidence,
                    json_mod.dumps(req.payload, ensure_ascii=False),
                    req.rationale, req.ttl_hours, company_id,
                    current_user.get("staff_id"),
                ],
            )
        else:
            raise HTTPException(status_code=500, detail=f"Error al crear sugerencia: {err}")

    return {
        "success": True,
        "suggestion_id": suggestion_id,
        "status": "pending",
        "message": "Sugerencia IA creada y pendiente de revisión humana",
    }


@router.get("/ai/suggestions/pending", tags=["IA HITL V247"])
@catch_api_errors
async def ai_get_pending_suggestions(
    company_id: Optional[str] = Query(None),
    suggestion_type: Optional[str] = Query(None),
    limit: int = Query(50, ge=1, le=200),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista sugerencias IA pendientes de revisión humana."""
    import json as json_mod

    filter_company = company_id or current_user.get("company_id")
    conditions = ["s.status = 'pending'"]
    params: list = []

    if filter_company and current_user.get("security_level", 0) < 5:
        conditions.append("s.company_id = ?")
        params.append(filter_company)

    if suggestion_type:
        conditions.append("s.suggestion_type = ?")
        params.append(suggestion_type.upper())

    # Excluir sugerencias expiradas
    conditions.append("(s.expires_at IS NULL OR s.expires_at > SYSUTCDATETIME())")

    where = " AND ".join(conditions)
    rows = db.execute_query(
        f"""
        SELECT TOP ({limit})
            s.id, s.suggestion_type, s.target_entity_type, s.target_entity_id,
            s.ai_model, s.ai_confidence_pct, s.proposal_payload_json, s.rationale_text,
            s.created_at, s.expires_at, s.company_id
        FROM ai.suggestions s
        WHERE {where}
        ORDER BY s.ai_confidence_pct DESC, s.created_at ASC
        """,
        params or None,
    )

    result = []
    for r in rows:
        payload_parsed = r["proposal_payload_json"]
        if isinstance(payload_parsed, str):
            try:
                payload_parsed = json_mod.loads(payload_parsed)
            except Exception:
                pass
        result.append({
            "id": r["id"],
            "suggestion_type": r["suggestion_type"],
            "target_entity_type": r["target_entity_type"],
            "target_entity_id": r["target_entity_id"],
            "ai_model": r["ai_model"],
            "confidence": float(r["ai_confidence_pct"]) if r["ai_confidence_pct"] is not None else None,
            "payload": payload_parsed,
            "rationale": r["rationale_text"],
            "created_at": r["created_at"].isoformat() if r["created_at"] else None,
            "expires_at": r["expires_at"].isoformat() if r["expires_at"] else None,
        })

    return {
        "total": len(result),
        "suggestions": result,
    }


@router.post("/ai/suggestions/{suggestion_id}/review", tags=["IA HITL V247"])
@catch_api_errors
async def ai_review_suggestion(
    suggestion_id: int,
    req: ReviewSuggestionRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Revisa una sugerencia IA (aprueba/rechaza/edita/escala).

    Llama al SP sp_review_suggestion.
    action: approved | rejected | edited | escalated
    """
    import json as json_mod

    action = req.action.lower()
    if action not in _VALID_ACTIONS:
        raise HTTPException(
            status_code=400,
            detail=f"Acción inválida. Válidas: {', '.join(sorted(_VALID_ACTIONS))}",
        )

    if action == "edited" and req.edited_payload is None:
        raise HTTPException(
            status_code=400,
            detail="Se requiere edited_payload cuando la acción es 'edited'",
        )

    edited_payload_json = json_mod.dumps(req.edited_payload, ensure_ascii=False) if req.edited_payload else None

    try:
        db.execute_non_query(
            "EXEC sp_review_suggestion @id=?, @reviewer_id=?, @action=?, @reason=?, @edited_payload=?",
            [suggestion_id, str(req.reviewer_id), action, req.reason, edited_payload_json],
        )
    except Exception as exc:
        err = str(exc)
        if "sp_review_suggestion" in err:
            logger.warning("SP sp_review_suggestion no disponible, UPDATE directo")
            db.execute_non_query(
                """
                UPDATE ai.suggestions
                SET status = ?,
                    reviewed_at = SYSUTCDATETIME(),
                    reviewed_by = ?,
                    review_reason = ?,
                    edited_payload = ISNULL(?, payload)
                WHERE id = ? AND status = 'pending'
                """,
                [action, str(req.reviewer_id), req.reason, edited_payload_json, suggestion_id],
            )
        else:
            raise HTTPException(status_code=500, detail=f"Error al revisar sugerencia: {err}")

    logger.info("HITL review: id=%s acción=%s por=%s", suggestion_id, action, req.reviewer_id)
    return {
        "success": True,
        "suggestion_id": suggestion_id,
        "action": action,
        "message": f"Sugerencia {action} correctamente",
    }
