"""
Claude Session Sync Router - PaverBD
Captures what Claude does each session for IA learning.

Endpoints:
  POST /ai/sync-session      — Log a Claude session (called after each session)
  GET  /ai/session-history    — List past sessions for IAs to learn from
  GET  /ai/session-history/{id} — Detail of a specific session
"""
import logging
import uuid
from typing import Optional, List

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter(tags=["claude-sync"])


# ── Schemas ──────────────────────────────────────────────────────────────────

class SessionLogCreate(BaseModel):
    session_date: str  # YYYY-MM-DD
    session_summary: str
    changes_made: Optional[str] = None
    reasoning: Optional[str] = None
    tables_created: int = 0
    endpoints_created: int = 0
    pages_created: int = 0
    migrations_executed: Optional[str] = None
    key_decisions: Optional[str] = None  # JSON array as string


class SessionLogResponse(BaseModel):
    id: str
    session_date: str
    session_summary: str
    changes_made: Optional[str] = None
    reasoning: Optional[str] = None
    tables_created: int = 0
    endpoints_created: int = 0
    pages_created: int = 0
    migrations_executed: Optional[str] = None
    key_decisions: Optional[str] = None
    created_at: Optional[str] = None


# ── Endpoints ────────────────────────────────────────────────────────────────

@router.post("/sync-session")
@catch_api_errors
def sync_session(
    data: SessionLogCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Log a Claude session — called after each Claude coding session.

    Records what was done, why, and what changed in the BD.
    This data is used by local IAs (7B/32B) to understand the system evolution.
    """
    new_id = str(uuid.uuid4())

    db.execute_non_query("""
        INSERT INTO ai.claude_session_log
            (id, session_date, session_summary, changes_made, reasoning,
             tables_created, endpoints_created, pages_created,
             migrations_executed, key_decisions, created_by)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, [
        new_id, data.session_date, data.session_summary,
        data.changes_made, data.reasoning,
        data.tables_created, data.endpoints_created, data.pages_created,
        data.migrations_executed, data.key_decisions,
        current_user.get("full_name", "claude"),
    ])

    logger.info("Claude session logged: %s — %s", data.session_date, data.session_summary[:80])

    return {
        "id": new_id,
        "session_date": data.session_date,
        "message": "Session logged successfully",
    }


@router.get("/session-history")
@catch_api_errors
def get_session_history(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
):
    """List past Claude sessions for IAs to learn from.

    Returns sessions ordered by date descending.
    This is the primary knowledge source for local IAs understanding the BD evolution.
    """
    rows = db.execute_query("""
        SELECT id, session_date, session_summary, changes_made, reasoning,
               tables_created, endpoints_created, pages_created,
               migrations_executed, key_decisions, created_at
        FROM ai.claude_session_log
        WHERE is_active = 1
        ORDER BY session_date DESC, created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """, [offset, limit])

    total = db.execute_scalar(
        "SELECT COUNT(*) FROM ai.claude_session_log WHERE is_active = 1"
    )

    # Summary stats
    stats = db.execute_query("""
        SELECT COUNT(*) AS total_sessions,
               SUM(tables_created) AS total_tables_created,
               SUM(endpoints_created) AS total_endpoints_created,
               SUM(pages_created) AS total_pages_created,
               MIN(session_date) AS first_session,
               MAX(session_date) AS last_session
        FROM ai.claude_session_log
        WHERE is_active = 1
    """)

    return {
        "sessions": rows,
        "total": total or 0,
        "stats": stats[0] if stats else {},
    }


@router.get("/session-history/{session_id}")
@catch_api_errors
def get_session_detail(
    session_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Detail of a specific Claude session."""
    row = db.execute_query("""
        SELECT id, session_date, session_summary, changes_made, reasoning,
               tables_created, endpoints_created, pages_created,
               migrations_executed, key_decisions, created_at, created_by
        FROM ai.claude_session_log
        WHERE id = ? AND is_active = 1
    """, [session_id])

    if not row:
        raise HTTPException(status_code=404, detail="Session not found")

    return {"session": row[0]}
