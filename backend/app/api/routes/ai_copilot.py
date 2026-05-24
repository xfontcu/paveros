"""
AI Copilot Router — PaverBD
Secure ONE-WAY integration with Microsoft Copilot / Azure OpenAI.

SECURITY MODEL:
  - Local AI -> CAN ask Copilot generic questions
  - Copilot -> CANNOT access PaverBD database, tables, users, costs, or ANY internal data
  - All data is anonymized/sanitized before sending
  - Every interaction is logged in ai.copilot_audit_log

Endpoints:
  GET  /copilot/status     — Is Copilot configured? Sanitization mode?
  POST /copilot/ask        — Ask Copilot a question (L3+, sanitized)
  GET  /copilot/audit-log  — View what was sent to Copilot (L5 only)
"""

import logging
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field

from app.api.dependencies import get_current_user, require_security_level
from app.security.rls_decorator import rls_required
from app.api.pagination import PaginationParams, get_pagination, paginate_query, paginated_response
from app.database import db
from app.services.copilot_gateway import copilot_gateway
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()


# ── Schemas ──────────────────────────────────────────────────────────────────

class CopilotAskRequest(BaseModel):
    question: str = Field(..., min_length=5, max_length=5000, description="Pregunta para Copilot")
    context: str = Field(
        default="general",
        pattern="^(sql|python|frontend|general)$",
        description="Contexto: sql, python, frontend, general",
    )


class CopilotAskResponse(BaseModel):
    answer: str
    sanitized_question: str
    blocked_items: list
    was_blocked: bool
    block_reason: Optional[str] = None
    latency_ms: int
    disclaimer: str


# ── GET /copilot/status ──────────────────────────────────────────────────────

@router.get("/copilot/status")
@catch_api_errors
async def copilot_status(current_user: dict = Depends(get_current_user)):
    """Returns Copilot integration status. No secrets exposed."""
    return copilot_gateway.get_status()


# ── POST /copilot/ask ────────────────────────────────────────────────────────

@router.post("/copilot/ask", response_model=CopilotAskResponse)
@catch_api_errors
async def copilot_ask(
    body: CopilotAskRequest,
    current_user: dict = Depends(require_security_level(3)),
):
    """Ask Copilot a question. L3+ required.

    The question is sanitized through the CopilotGateway firewall:
    - All PaverBD table names, schemas, columns are replaced with generic names
    - All UUIDs, emails, costs, IPs, file paths are stripped
    - All staff names are removed
    - Company-specific terms are replaced

    If strict sanitization detects residual sensitive data, the request is BLOCKED.
    """
    staff_id = str(current_user.get("staff_id", ""))

    result = await copilot_gateway.ask_copilot(
        question=body.question,
        context=body.context,
        staff_id=staff_id,
    )

    return CopilotAskResponse(**result)


# ── GET /copilot/audit-log ───────────────────────────────────────────────────

@router.get("/copilot/audit-log")
@rls_required("ai.copilot_audit_log")
@catch_api_errors
async def copilot_audit_log(
    pagination: PaginationParams = Depends(get_pagination),
    was_blocked: Optional[bool] = Query(None, description="Filtrar solo bloqueados"),
    context_type: Optional[str] = Query(None, description="Filtrar por contexto"),
    current_user: dict = Depends(require_security_level(5)),
):
    """View Copilot audit log. L5 (Soberano) only — security audit trail.

    Shows what was sent to Copilot, what was sanitized, what was blocked.
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    # Build WHERE clause using SafeQuery + WhereBuilder (prevents SQL injection)
    builder = WhereBuilder("1=1")

    if was_blocked is not None:
        builder.add("was_blocked = :was_blocked", was_blocked=1 if was_blocked else 0)

    if context_type:
        builder.add("context_type = :context_type", context_type=context_type)

    # COUNT query
    count_query = SafeQuery(
        f"SELECT COUNT(*) FROM ai.copilot_audit_log WHERE {builder}",
        **builder.params
    )
    total = db.execute_scalar(str(count_query), count_query.params_tuple)

    # SELECT query
    select_query = SafeQuery(
        f"""
        SELECT
            cal.id,
            s.first_name + ' ' + s.last_name AS staff_name,
            cal.original_question,
            cal.sanitized_question,
            cal.blocked_items,
            cal.copilot_response,
            cal.context_type,
            cal.latency_ms,
            cal.was_blocked,
            cal.block_reason,
            FORMAT(cal.created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at
        FROM ai.copilot_audit_log cal
        LEFT JOIN rrhh.staff s ON s.id = cal.staff_id
        WHERE {builder}
        ORDER BY cal.created_at DESC
    """,
        **builder.params
    )

    rows = db.execute_query(
        paginate_query(str(select_query), pagination),
        select_query.params_tuple,
    )

    return paginated_response(rows, total or 0, pagination)
