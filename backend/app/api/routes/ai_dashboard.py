"""AI Dashboard Router — PaverBD
Vista unificada del estado del layer IA: embedding queue, predictions,
anomalies, zero-typing violations, GDPR proposals, index proposals y
concilio review requests.

Endpoints:
  GET /ai/dashboard/summary          → counts por estado de cada cola
  GET /ai/dashboard/embedding-queue  → top 50 entries con estado
  GET /ai/dashboard/predictions      → counts por modelo
  GET /ai/dashboard/anomalies        → últimas 20 anomalies
  GET /ai/dashboard/proposals        → proposals pendientes (index + gdpr + concilio)
  POST /ai/dashboard/proposals/{type}/{id}/approve → aprobar proposal
  POST /ai/dashboard/proposals/{type}/{id}/reject  → rechazar proposal
"""

import logging
from typing import Literal, Optional
from fastapi import APIRouter, Depends, HTTPException, Path
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

_VALID_PROPOSAL_TYPES = {"index_create", "gdpr", "concilio"}


# ── Schemas ────────────────────────────────────────────────────────────────

class ApproveRejectRequest(BaseModel):
    reason: Optional[str] = Field(None, max_length=2000, description="Razón opcional")


# ── Helper: tabla existe ───────────────────────────────────────────────────

def _table_exists(db: Database, schema: str, table: str) -> bool:
    """Comprueba si una tabla existe en la BD."""
    try:
        rows = db.execute_query(
            "SELECT COUNT(*) AS cnt FROM INFORMATION_SCHEMA.TABLES "
            "WHERE TABLE_SCHEMA = ? AND TABLE_NAME = ?",
            (schema, table),
        )
        return bool(rows) and rows[0].get("cnt", 0) > 0
    except Exception:
        return False


# ══════════════════════════════════════════════════════════════════════════
# GET /ai/dashboard/summary
# ══════════════════════════════════════════════════════════════════════════

@router.get("/dashboard/summary")
@catch_api_errors
def get_ai_dashboard_summary(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Resumen del estado de todas las colas IA — counts por estado."""

    result: dict = {
        "embedding_queue": {},
        "predictions": {},
        "anomalies": {},
        "zero_typing_violations": {},
        "gdpr_proposals": {},
        "index_proposals": {},
        "concilio_reviews": {},
    }

    # 1. Embedding queue counts
    try:
        rows = db.execute_query("""
            SELECT status, COUNT(*) AS cnt
            FROM ai.embedding_queue
            GROUP BY status
        """)
        result["embedding_queue"] = {r["status"]: r["cnt"] for r in rows}
    except Exception as e:
        logger.warning("ai.embedding_queue no disponible: %s", e)

    # 2. Predictions counts por modelo
    try:
        rows = db.execute_query("""
            SELECT model_name, COUNT(*) AS cnt,
                   SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END) AS pending,
                   SUM(CASE WHEN status = 'done' THEN 1 ELSE 0 END) AS done,
                   SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END) AS failed
            FROM ai.predictions
            GROUP BY model_name
        """)
        result["predictions"] = {
            r["model_name"]: {
                "total": r["cnt"],
                "pending": r["pending"],
                "done": r["done"],
                "failed": r["failed"],
            }
            for r in rows
        }
    except Exception as e:
        logger.warning("ai.predictions no disponible: %s", e)

    # 3. Audit anomalies counts por severity
    try:
        rows = db.execute_query("""
            SELECT severity, verdict, COUNT(*) AS cnt
            FROM ai.audit_anomalies
            GROUP BY severity, verdict
        """)
        anom: dict = {}
        for r in rows:
            sev = r.get("severity", "unknown")
            ver = r.get("verdict", "pending")
            anom.setdefault(sev, {})[ver] = r["cnt"]
        result["anomalies"] = anom
    except Exception as e:
        logger.warning("ai.audit_anomalies no disponible: %s", e)

    # 4. Zero typing violations counts
    try:
        rows = db.execute_query("""
            SELECT severity, status, COUNT(*) AS cnt
            FROM ai.zero_typing_violations
            GROUP BY severity, status
        """)
        ztv: dict = {}
        for r in rows:
            sev = r.get("severity", "unknown")
            ztv.setdefault(sev, {})[r.get("status", "open")] = r["cnt"]
        result["zero_typing_violations"] = ztv
    except Exception as e:
        logger.warning("ai.zero_typing_violations no disponible: %s", e)

    # 5. GDPR purge proposals counts
    try:
        rows = db.execute_query("""
            SELECT approval_status, COUNT(*) AS cnt
            FROM ai.gdpr_purge_proposals
            GROUP BY approval_status
        """)
        result["gdpr_proposals"] = {r["approval_status"]: r["cnt"] for r in rows}
    except Exception as e:
        logger.warning("ai.gdpr_purge_proposals no disponible: %s", e)

    # 6. Index create proposals counts
    try:
        rows = db.execute_query("""
            SELECT approval_status, COUNT(*) AS cnt
            FROM ai.index_create_proposals
            GROUP BY approval_status
        """)
        result["index_proposals"] = {r["approval_status"]: r["cnt"] for r in rows}
    except Exception as e:
        logger.warning("ai.index_create_proposals no disponible: %s", e)

    # 7. Concilio review requests counts
    try:
        rows = db.execute_query("""
            SELECT aggregate_verdict, COUNT(*) AS cnt
            FROM ai.concilio_review_requests
            GROUP BY aggregate_verdict
        """)
        result["concilio_reviews"] = {r["aggregate_verdict"]: r["cnt"] for r in rows}
    except Exception as e:
        logger.warning("ai.concilio_review_requests no disponible: %s", e)

    return result


# ══════════════════════════════════════════════════════════════════════════
# GET /ai/dashboard/embedding-queue
# ══════════════════════════════════════════════════════════════════════════

@router.get("/dashboard/embedding-queue")
@catch_api_errors
def get_embedding_queue(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Top 50 entries de la cola de embeddings con estado."""
    try:
        rows = db.execute_query("""
            SELECT TOP 50
                id, entity_type, entity_id, status,
                created_at, processed_at, error_message,
                retry_count
            FROM ai.embedding_queue
            ORDER BY created_at DESC
        """)
        return {"items": rows, "total": len(rows)}
    except Exception as e:
        logger.warning("ai.embedding_queue query failed: %s", e)
        return {"items": [], "total": 0, "error": str(e)}


# ══════════════════════════════════════════════════════════════════════════
# GET /ai/dashboard/predictions
# ══════════════════════════════════════════════════════════════════════════

@router.get("/dashboard/predictions")
@catch_api_errors
def get_predictions(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Counts de predicciones por modelo y estado de la cola."""
    try:
        rows = db.execute_query("""
            SELECT
                model_name,
                status,
                COUNT(*) AS cnt,
                AVG(CAST(confidence AS FLOAT)) AS avg_confidence
            FROM ai.predictions
            GROUP BY model_name, status
            ORDER BY model_name, status
        """)
        return {"items": rows, "total": len(rows)}
    except Exception as e:
        logger.warning("ai.predictions query failed: %s", e)
        return {"items": [], "total": 0, "error": str(e)}


# ══════════════════════════════════════════════════════════════════════════
# GET /ai/dashboard/anomalies
# ══════════════════════════════════════════════════════════════════════════

@router.get("/dashboard/anomalies")
@catch_api_errors
def get_anomalies(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Últimas 20 anomalías con severity y verdict."""
    try:
        rows = db.execute_query("""
            SELECT TOP 20
                id, anomaly_type, severity, verdict,
                detected_at, description, table_name,
                record_id, ai_model, score
            FROM ai.audit_anomalies
            ORDER BY detected_at DESC
        """)
        return {"items": rows, "total": len(rows)}
    except Exception as e:
        logger.warning("ai.audit_anomalies query failed: %s", e)
        return {"items": [], "total": 0, "error": str(e)}


# ══════════════════════════════════════════════════════════════════════════
# GET /ai/dashboard/proposals
# ══════════════════════════════════════════════════════════════════════════

@router.get("/dashboard/proposals")
@catch_api_errors
def get_proposals(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Proposals pendientes: index_create + gdpr + concilio."""

    index_proposals = []
    gdpr_proposals = []
    concilio_reviews = []

    # Index create proposals pendientes
    try:
        index_proposals = db.execute_query("""
            SELECT TOP 30
                id, table_schema, table_name, column_names,
                index_type, estimated_gain_pct, approval_status,
                created_at, rationale
            FROM ai.index_create_proposals
            WHERE approval_status = 'pending'
            ORDER BY estimated_gain_pct DESC
        """)
    except Exception as e:
        logger.warning("ai.index_create_proposals query failed: %s", e)

    # GDPR purge proposals pendientes
    try:
        gdpr_proposals = db.execute_query("""
            SELECT TOP 30
                id, table_schema, table_name, column_name,
                action, rows_affected, approval_status,
                created_at, rationale, legal_basis
            FROM ai.gdpr_purge_proposals
            WHERE approval_status = 'pending'
            ORDER BY created_at DESC
        """)
    except Exception as e:
        logger.warning("ai.gdpr_purge_proposals query failed: %s", e)

    # Concilio reviews pendientes
    try:
        concilio_reviews = db.execute_query("""
            SELECT TOP 20
                id, request_type, entity_type, entity_id,
                aggregate_verdict, score, quorum_reached,
                created_at, resolved_at, summary
            FROM ai.concilio_review_requests
            WHERE aggregate_verdict IS NULL OR aggregate_verdict = 'pending'
            ORDER BY created_at DESC
        """)
    except Exception as e:
        logger.warning("ai.concilio_review_requests query failed: %s", e)

    return {
        "index_proposals": index_proposals,
        "gdpr_proposals": gdpr_proposals,
        "concilio_reviews": concilio_reviews,
    }


# ══════════════════════════════════════════════════════════════════════════
# POST /ai/dashboard/proposals/{type}/{id}/approve
# ══════════════════════════════════════════════════════════════════════════

@router.post("/dashboard/proposals/{proposal_type}/{proposal_id}/approve")
@catch_api_errors
def approve_proposal(
    proposal_type: str = Path(..., description="index_create | gdpr | concilio"),
    proposal_id: int = Path(..., description="ID de la proposal"),
    body: ApproveRejectRequest = ApproveRejectRequest(),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Aprobar una proposal IA. Requiere nivel de seguridad 5 (Director)."""
    if proposal_type not in _VALID_PROPOSAL_TYPES:
        raise HTTPException(status_code=422, detail=f"Tipo inválido: {proposal_type}")

    staff_id = current_user.get("staff_id", "unknown")

    if proposal_type == "index_create":
        db.execute_non_query("""
            UPDATE ai.index_create_proposals
            SET approval_status = 'approved',
                approved_by = ?,
                approved_at = GETUTCDATE(),
                review_notes = ?
            WHERE id = ? AND approval_status = 'pending'
        """, (staff_id, body.reason, proposal_id))
    elif proposal_type == "gdpr":
        db.execute_non_query("""
            UPDATE ai.gdpr_purge_proposals
            SET approval_status = 'approved',
                approved_by = ?,
                approved_at = GETUTCDATE(),
                review_notes = ?
            WHERE id = ? AND approval_status = 'pending'
        """, (staff_id, body.reason, proposal_id))
    elif proposal_type == "concilio":
        db.execute_non_query("""
            UPDATE ai.concilio_review_requests
            SET aggregate_verdict = 'approved',
                resolved_by = ?,
                resolved_at = GETUTCDATE(),
                summary = COALESCE(?, summary)
            WHERE id = ?
        """, (staff_id, body.reason, proposal_id))

    logger.info("Proposal %s/%s aprobada por %s", proposal_type, proposal_id, staff_id)
    return {"ok": True, "proposal_type": proposal_type, "id": proposal_id, "action": "approved"}


# ══════════════════════════════════════════════════════════════════════════
# POST /ai/dashboard/proposals/{type}/{id}/reject
# ══════════════════════════════════════════════════════════════════════════

@router.post("/dashboard/proposals/{proposal_type}/{proposal_id}/reject")
@catch_api_errors
def reject_proposal(
    proposal_type: str = Path(..., description="index_create | gdpr | concilio"),
    proposal_id: int = Path(..., description="ID de la proposal"),
    body: ApproveRejectRequest = ApproveRejectRequest(),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Rechazar una proposal IA. Requiere nivel de seguridad 5 (Director)."""
    if proposal_type not in _VALID_PROPOSAL_TYPES:
        raise HTTPException(status_code=422, detail=f"Tipo inválido: {proposal_type}")

    staff_id = current_user.get("staff_id", "unknown")

    if proposal_type == "index_create":
        db.execute_non_query("""
            UPDATE ai.index_create_proposals
            SET approval_status = 'rejected',
                approved_by = ?,
                approved_at = GETUTCDATE(),
                review_notes = ?
            WHERE id = ? AND approval_status = 'pending'
        """, (staff_id, body.reason, proposal_id))
    elif proposal_type == "gdpr":
        db.execute_non_query("""
            UPDATE ai.gdpr_purge_proposals
            SET approval_status = 'rejected',
                approved_by = ?,
                approved_at = GETUTCDATE(),
                review_notes = ?
            WHERE id = ? AND approval_status = 'pending'
        """, (staff_id, body.reason, proposal_id))
    elif proposal_type == "concilio":
        db.execute_non_query("""
            UPDATE ai.concilio_review_requests
            SET aggregate_verdict = 'rejected',
                resolved_by = ?,
                resolved_at = GETUTCDATE(),
                summary = COALESCE(?, summary)
            WHERE id = ?
        """, (staff_id, body.reason, proposal_id))

    logger.info("Proposal %s/%s rechazada por %s", proposal_type, proposal_id, staff_id)
    return {"ok": True, "proposal_type": proposal_type, "id": proposal_id, "action": "rejected"}
