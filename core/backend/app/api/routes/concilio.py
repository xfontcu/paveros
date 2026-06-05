"""
concilio.py -- Pilar 6 Concilio 47 Expertos: endpoints de reviews IA
PaverOS V721 (2026-06-04)

Endpoints:
  GET  /concilio/reviews           -- resumen de todas las reviews (metricas)
  GET  /concilio/reviews/{version} -- detalle de una review por migration_version
  GET  /concilio/experts           -- lista de 47 expertos activos con scores
  GET  /concilio/quorum            -- configuracion de quorum por tipo de decision

Prerequisitos BD:
  - V718: expertos 46/47 insertados, 180 reviews reparadas a status='reviewing'
  - V719: schema concilio.* con quorum_config + votes inmutables
  - V720: sp_get_experts_for_dispatch + concilio.v_active_experts
  - V721: sp_get_reviews_dashboard + v_reviews_summary + v_expert_scores

Compatibilidad hacia atras:
  Si V719/V720/V721 no estan aplicadas, los endpoints devuelven datos
  basicos desde ai.* directamente (fallback graceful).

Seguridad:
  - require_permission('concilio:view_dashboard') para todos los endpoints
  - RLS via company_id del usuario autenticado
"""
import logging
from typing import Optional, List

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# -- Pydantic Models ---------------------------------------------------------

class ReviewSummary(BaseModel):
    total: int
    queued: int
    reviewing: int
    approved: int
    rejected: int
    partial_conditional: int
    avg_score_global: Optional[float] = None
    last_completed_at: Optional[str] = None
    oldest_pending_at: Optional[str] = None


class ExpertScore(BaseModel):
    expert_domain: str
    total_opinions: int
    approvals: int
    rejections: int
    concerns: int
    avg_score: Optional[float] = None
    pending: int


class RecentReview(BaseModel):
    id: str
    migration_version: str
    status: str
    aggregate_verdict: Optional[str] = None
    aggregate_score: Optional[float] = None
    requested_at: Optional[str] = None
    completed_at: Optional[str] = None
    total_opinions: int
    completed_opinions: int


class ReviewsResponse(BaseModel):
    summary: ReviewSummary
    expert_scores: List[ExpertScore]
    recent_reviews: List[RecentReview]
    total_experts_active: int
    quorum_migration: Optional[int] = None
    quorum_experts_total: Optional[int] = None


class ReviewDetail(BaseModel):
    id: str
    migration_version: str
    status: str
    aggregate_verdict: Optional[str] = None
    aggregate_score: Optional[float] = None
    requested_at: Optional[str] = None
    completed_at: Optional[str] = None
    opinions: list


class ExpertInfo(BaseModel):
    expert_id: int
    expert_role: str
    tribunal: str
    obsession: str
    domain_key: str
    pillar_id: int


class QuorumConfig(BaseModel):
    decision_type: str
    quorum_required: int
    experts_total: int
    description: Optional[str] = None


# -- Helper: convert row to dict with str datetimes -------------------------

def _row_to_dict(row: dict) -> dict:
    out = {}
    for k, v in row.items():
        if hasattr(v, "isoformat"):
            out[k] = v.isoformat()
        else:
            out[k] = v
    return out


# -- Endpoints ---------------------------------------------------------------

@router.get("/concilio/reviews", response_model=ReviewsResponse)
@catch_api_errors
async def get_concilio_reviews(
    limit: int = Query(default=20, ge=1, le=100),
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission("concilio:view_dashboard")),
):
    """Resumen de reviews IA del Concilio (GAP-7 fix V721).

    Retorna metricas globales + scores por experto + ultimas N reviews.
    Si V721 no esta aplicada: fallback a consultas directas sobre ai.*.
    """
    company_id = user.get("company_id")

    # Intentar SP V721 primero
    try:
        sp_rows = db.execute_query(
            "EXEC concilio.sp_get_reviews_dashboard @company_id = ?, @limit_recent = ?",
            (company_id, limit),
        )
        # sp devuelve 5 result sets; execute_query devuelve el primero solo
        # Usamos consultas individuales a las vistas para mayor control
    except Exception:
        sp_rows = None

    # --- Resumen global ---
    try:
        summary_rows = db.execute_query(
            "SELECT total, queued, reviewing, approved, rejected, "
            "partial_conditional, avg_score_global, last_completed_at, oldest_pending_at "
            "FROM concilio.v_reviews_summary"
        )
        s = summary_rows[0] if summary_rows else {}
    except Exception:
        # Fallback: calcular desde ai.concilio_review_requests
        s_rows = db.execute_query(
            "SELECT COUNT(*) AS total, "
            "SUM(CASE WHEN status='queued' THEN 1 ELSE 0 END) AS queued, "
            "SUM(CASE WHEN status='reviewing' THEN 1 ELSE 0 END) AS reviewing, "
            "SUM(CASE WHEN status='approved' THEN 1 ELSE 0 END) AS approved, "
            "SUM(CASE WHEN status='rejected' THEN 1 ELSE 0 END) AS rejected, "
            "SUM(CASE WHEN status='partial' THEN 1 ELSE 0 END) AS partial_conditional, "
            "AVG(aggregate_score) AS avg_score_global "
            "FROM ai.concilio_review_requests"
        )
        s = s_rows[0] if s_rows else {}

    summary = ReviewSummary(
        total=int(s.get("total") or 0),
        queued=int(s.get("queued") or 0),
        reviewing=int(s.get("reviewing") or 0),
        approved=int(s.get("approved") or 0),
        rejected=int(s.get("rejected") or 0),
        partial_conditional=int(s.get("partial_conditional") or 0),
        avg_score_global=float(s["avg_score_global"]) if s.get("avg_score_global") is not None else None,
        last_completed_at=s["last_completed_at"].isoformat() if s.get("last_completed_at") and hasattr(s["last_completed_at"], "isoformat") else (str(s["last_completed_at"]) if s.get("last_completed_at") else None),
        oldest_pending_at=s["oldest_pending_at"].isoformat() if s.get("oldest_pending_at") and hasattr(s["oldest_pending_at"], "isoformat") else (str(s["oldest_pending_at"]) if s.get("oldest_pending_at") else None),
    )

    # --- Scores por experto ---
    expert_scores: List[ExpertScore] = []
    try:
        es_rows = db.execute_query(
            "SELECT expert_domain, total_opinions, approvals, rejections, "
            "concerns, avg_score, pending FROM concilio.v_expert_scores "
            "ORDER BY avg_score DESC"
        )
        for row in (es_rows or []):
            expert_scores.append(ExpertScore(
                expert_domain=str(row.get("expert_domain") or ""),
                total_opinions=int(row.get("total_opinions") or 0),
                approvals=int(row.get("approvals") or 0),
                rejections=int(row.get("rejections") or 0),
                concerns=int(row.get("concerns") or 0),
                avg_score=float(row["avg_score"]) if row.get("avg_score") is not None else None,
                pending=int(row.get("pending") or 0),
            ))
    except Exception:
        # Fallback desde ai.concilio_expert_opinions
        es_rows_fb = db.execute_query(
            "SELECT expert_domain, COUNT(*) AS total_opinions, "
            "SUM(CASE WHEN verdict='approve' THEN 1 ELSE 0 END) AS approvals, "
            "SUM(CASE WHEN verdict='reject' THEN 1 ELSE 0 END) AS rejections, "
            "SUM(CASE WHEN verdict IN ('concern','question') THEN 1 ELSE 0 END) AS concerns, "
            "AVG(CASE WHEN score IS NOT NULL THEN score END) AS avg_score, "
            "SUM(CASE WHEN verdict='pending' THEN 1 ELSE 0 END) AS pending "
            "FROM ai.concilio_expert_opinions "
            "GROUP BY expert_domain ORDER BY avg_score DESC"
        )
        for row in (es_rows_fb or []):
            expert_scores.append(ExpertScore(
                expert_domain=str(row.get("expert_domain") or ""),
                total_opinions=int(row.get("total_opinions") or 0),
                approvals=int(row.get("approvals") or 0),
                rejections=int(row.get("rejections") or 0),
                concerns=int(row.get("concerns") or 0),
                avg_score=float(row["avg_score"]) if row.get("avg_score") is not None else None,
                pending=int(row.get("pending") or 0),
            ))

    # --- Reviews recientes ---
    recent_reviews: List[RecentReview] = []
    try:
        rr_rows = db.execute_query(
            "SELECT TOP (?) r.id, r.migration_version, r.status, "
            "r.aggregate_verdict, r.aggregate_score, r.requested_at, r.completed_at, "
            "COUNT(o.id) AS total_opinions, "
            "SUM(CASE WHEN o.verdict != 'pending' THEN 1 ELSE 0 END) AS completed_opinions "
            "FROM ai.concilio_review_requests r "
            "LEFT JOIN ai.concilio_expert_opinions o ON o.review_request_id = r.id "
            "WHERE (? IS NULL OR r.company_id = ?) "
            "GROUP BY r.id, r.migration_version, r.status, r.aggregate_verdict, "
            "r.aggregate_score, r.requested_at, r.completed_at "
            "ORDER BY r.requested_at DESC",
            (limit, company_id, company_id),
        )
        for row in (rr_rows or []):
            req_at = row.get("requested_at")
            comp_at = row.get("completed_at")
            recent_reviews.append(RecentReview(
                id=str(row.get("id") or ""),
                migration_version=str(row.get("migration_version") or ""),
                status=str(row.get("status") or ""),
                aggregate_verdict=row.get("aggregate_verdict"),
                aggregate_score=float(row["aggregate_score"]) if row.get("aggregate_score") is not None else None,
                requested_at=req_at.isoformat() if req_at and hasattr(req_at, "isoformat") else (str(req_at) if req_at else None),
                completed_at=comp_at.isoformat() if comp_at and hasattr(comp_at, "isoformat") else (str(comp_at) if comp_at else None),
                total_opinions=int(row.get("total_opinions") or 0),
                completed_opinions=int(row.get("completed_opinions") or 0),
            ))
    except Exception as exc:
        logger.warning("concilio.reviews: error leyendo recent_reviews: %s", str(exc)[:200])

    # --- Conteo expertos activos ---
    total_experts = 45
    try:
        exp_rows = db.execute_query(
            "SELECT COUNT(*) AS cnt FROM master.pgo_expert_obsessions WHERE is_active=1"
        )
        total_experts = int(exp_rows[0]["cnt"]) if exp_rows else 45
    except Exception:
        pass

    # --- Quorum migration ---
    quorum_req = 9
    quorum_total = 47
    try:
        qrows = db.execute_query(
            "SELECT quorum_required, experts_total FROM concilio.quorum_config "
            "WHERE decision_type='migration'"
        )
        if qrows:
            quorum_req = int(qrows[0].get("quorum_required") or 9)
            quorum_total = int(qrows[0].get("experts_total") or 47)
    except Exception:
        pass

    return ReviewsResponse(
        summary=summary,
        expert_scores=expert_scores,
        recent_reviews=recent_reviews,
        total_experts_active=total_experts,
        quorum_migration=quorum_req,
        quorum_experts_total=quorum_total,
    )


@router.get("/concilio/reviews/{migration_version}", response_model=ReviewDetail)
@catch_api_errors
async def get_concilio_review_detail(
    migration_version: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission("concilio:view_dashboard")),
):
    """Detalle de una review por migration_version con todas las opiniones."""
    rows = db.execute_query(
        "SELECT r.id, r.migration_version, r.status, r.aggregate_verdict, "
        "r.aggregate_score, r.requested_at, r.completed_at "
        "FROM ai.concilio_review_requests r "
        "WHERE r.migration_version = ?",
        (migration_version,),
    )
    if not rows:
        raise HTTPException(status_code=404, detail=f"Review {migration_version} no encontrada")

    r = rows[0]
    req_at = r.get("requested_at")
    comp_at = r.get("completed_at")
    review_id = str(r.get("id") or "")

    opinions_rows = db.execute_query(
        "SELECT expert_domain, expert_model, verdict, score, reasoning, "
        "specific_concerns, reviewed_at, duration_ms "
        "FROM ai.concilio_expert_opinions "
        "WHERE review_request_id = ? ORDER BY expert_domain",
        (review_id,),
    )
    opinions = []
    for op in (opinions_rows or []):
        rev_at = op.get("reviewed_at")
        opinions.append({
            "expert_domain": str(op.get("expert_domain") or ""),
            "expert_model": str(op.get("expert_model") or ""),
            "verdict": str(op.get("verdict") or ""),
            "score": float(op["score"]) if op.get("score") is not None else None,
            "reasoning": op.get("reasoning"),
            "specific_concerns": op.get("specific_concerns"),
            "reviewed_at": rev_at.isoformat() if rev_at and hasattr(rev_at, "isoformat") else (str(rev_at) if rev_at else None),
            "duration_ms": op.get("duration_ms"),
        })

    return ReviewDetail(
        id=review_id,
        migration_version=str(r.get("migration_version") or ""),
        status=str(r.get("status") or ""),
        aggregate_verdict=r.get("aggregate_verdict"),
        aggregate_score=float(r["aggregate_score"]) if r.get("aggregate_score") is not None else None,
        requested_at=req_at.isoformat() if req_at and hasattr(req_at, "isoformat") else (str(req_at) if req_at else None),
        completed_at=comp_at.isoformat() if comp_at and hasattr(comp_at, "isoformat") else (str(comp_at) if comp_at else None),
        opinions=opinions,
    )


@router.get("/concilio/experts")
@catch_api_errors
async def get_concilio_experts(
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission("concilio:view_dashboard")),
):
    """Lista de expertos activos con scores de conformidad (V720+)."""
    try:
        rows = db.execute_query(
            "SELECT e.expert_id, e.expert_role, e.tribunal, e.obsession, "
            "e.pillar_id, e.domain_key "
            "FROM concilio.v_active_experts e ORDER BY e.tribunal, e.expert_id"
        )
    except Exception:
        # Fallback pre-V720
        rows = db.execute_query(
            "SELECT expert_id, expert_role, tribunal, obsession, pillar_id "
            "FROM master.pgo_expert_obsessions WHERE is_active=1 "
            "ORDER BY tribunal, expert_id"
        )

    experts = []
    for row in (rows or []):
        experts.append({
            "expert_id": int(row.get("expert_id") or 0),
            "expert_role": str(row.get("expert_role") or ""),
            "tribunal": str(row.get("tribunal") or ""),
            "obsession": str(row.get("obsession") or ""),
            "pillar_id": int(row.get("pillar_id") or 0),
            "domain_key": str(row.get("domain_key") or ""),
        })

    return {"total": len(experts), "experts": experts}


@router.get("/concilio/quorum")
@catch_api_errors
async def get_concilio_quorum(
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission("concilio:view_dashboard")),
):
    """Configuracion de quorum por tipo de decision (V719+)."""
    try:
        rows = db.execute_query(
            "SELECT decision_type, quorum_required, experts_total, description "
            "FROM concilio.quorum_config ORDER BY quorum_required"
        )
        configs = [
            QuorumConfig(
                decision_type=str(row.get("decision_type") or ""),
                quorum_required=int(row.get("quorum_required") or 9),
                experts_total=int(row.get("experts_total") or 47),
                description=row.get("description"),
            )
            for row in (rows or [])
        ]
    except Exception:
        # Fallback pre-V719: solo el tipo 'migration' hardcoded
        configs = [
            QuorumConfig(
                decision_type="migration",
                quorum_required=9,
                experts_total=47,
                description="Fallback pre-V719: 9 dominios genericos",
            )
        ]

    return {"configs": [c.dict() for c in configs]}
