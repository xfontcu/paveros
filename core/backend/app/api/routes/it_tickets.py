"""
IT Ticketing System API — PaverBD Migration 125
Tickets CRUD, comments, assignment, resolution, SLA tracking.
~10 endpoints for IT helpdesk management.
"""
import logging
from typing import Optional
from uuid import UUID

from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# -- Pydantic Models --------------------------------------------------------

class TicketCreate(BaseModel):
    title: str = Field(..., min_length=2, max_length=300)
    description: Optional[str] = None
    category: str = Field(..., pattern=r'^(hardware|software|red|acceso|bd|impresora|otro)$')
    priority: str = Field(default='media', pattern=r'^(baja|media|alta|critica)$')
    sla_hours: int = Field(default=24, ge=1)

class TicketUpdate(BaseModel):
    title: Optional[str] = None
    description: Optional[str] = None
    category: Optional[str] = None
    priority: Optional[str] = None
    status: Optional[str] = None
    assigned_to: Optional[UUID] = None
    resolution: Optional[str] = None
    sla_hours: Optional[int] = None

class CommentCreate(BaseModel):
    comment: str = Field(..., min_length=1)
    is_internal: bool = False

# -- Dashboard ---------------------------------------------------------------

@router.get("/dashboard")
@handle_api_error
@catch_api_errors
async def ticket_dashboard(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """IT ticket dashboard: KPIs + summary by category."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    kpis = db.execute_query("""
        SELECT
            COUNT(*) AS total,
            SUM(CASE WHEN status IN ('abierto','asignado','en_curso') THEN 1 ELSE 0 END) AS open_count,
            SUM(CASE WHEN status = 'resuelto' THEN 1 ELSE 0 END) AS resolved,
            SUM(CASE WHEN status = 'cerrado' THEN 1 ELSE 0 END) AS closed,
            SUM(CASE WHEN priority = 'critica' AND status NOT IN ('resuelto','cerrado') THEN 1 ELSE 0 END) AS critical_open,
            AVG(CASE WHEN resolved_at IS NOT NULL
                THEN CAST(DATEDIFF(MINUTE, created_at, resolved_at) AS FLOAT) / 60.0
                ELSE NULL END) AS avg_resolution_hours
        FROM it.tickets WHERE is_active = 1
        AND """ + rls_sql + """
    """, rls_params)
    summary = db.execute_query("SELECT * FROM it.v_ticket_summary")
    return {"kpis": kpis[0] if kpis else {}, "by_category": summary or []}

# -- List tickets ------------------------------------------------------------

@router.get("/")
@handle_api_error
@catch_api_errors
async def list_tickets(
    status: Optional[str] = None,
    category: Optional[str] = None,
    priority: Optional[str] = None,
    assigned_to: Optional[UUID] = None,
    search: Optional[str] = None,
    limit: int = Query(default=50, le=200),
    offset: int = Query(default=0, ge=0),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""List IT tickets with filters."""
    q = "SELECT * FROM it.v_ticket_dashboard WHERE 1=1"
    params: list = []
    if status:
        q += " AND status = ?"
        params.append(status)
    if category:
        q += " AND category = ?"
        params.append(category)
    if priority:
        q += " AND priority = ?"
        params.append(priority)
    if assigned_to:
        q += " AND assigned_to = ?"
        params.append(str(assigned_to))
    if search:
        q += " AND (title LIKE ? OR ticket_code LIKE ?)"
        params.extend([f"%{search}%", f"%{search}%"])
    # RLS filter MUST come before ORDER BY / OFFSET / FETCH
    q += f" AND {rls_sql}"
    params.extend(rls_params)
    q += " ORDER BY created_at DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    params.extend([offset, limit])
    rows = db.execute_query(q, params)
    return {"items": rows or [], "offset": offset, "limit": limit}

# -- Get ticket detail -------------------------------------------------------

@router.get("/{ticket_id}")
@handle_api_error
@catch_api_errors
async def get_ticket(
    ticket_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "tc.")
    f"""Get single ticket with comments."""
    ticket = db.execute_query(
        "SELECT * FROM it.v_ticket_dashboard WHERE id = ?",
        [str(ticket_id)]
    )
    if not ticket:
        raise HTTPException(404, "Ticket no encontrado")
    comments = db.execute_query("""
        SELECT tc.*, u.full_name AS author_name
        FROM it.ticket_comments tc
        LEFT JOIN auth.users u ON u.id = tc.author_id
        WHERE tc.ticket_id = ?
        AND """ + rls_sql + """
        ORDER BY tc.created_at ASC
    """, [str(ticket_id)] + rls_params)
    return {"ticket": ticket[0], "comments": comments or []}

# -- Create ticket -----------------------------------------------------------

@router.post("/")
@handle_api_error
@catch_api_errors
async def create_ticket(
    body: TicketCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Create a new IT ticket with auto-generated code."""
    seq = db.execute_query("SELECT NEXT VALUE FOR it.seq_ticket_code AS n")
    code = f"TK-{seq[0]['n']:04d}"
    db.execute_query("""
        INSERT INTO it.tickets (ticket_code, title, description, category, priority, reported_by, sla_hours)
        VALUES (?, ?, ?, ?, ?, ?, ?)
    """, [code, body.title, body.description, body.category, body.priority, user.get("user_id"), body.sla_hours])
    created = db.execute_query("SELECT * FROM it.v_ticket_dashboard WHERE ticket_code = ?", [code])
    return {"item": created[0] if created else {"ticket_code": code}, "message": "Ticket creado"}

# -- Update ticket -----------------------------------------------------------

@router.put("/{ticket_id}")
@handle_api_error
@catch_api_errors
async def update_ticket(
    ticket_id: UUID,
    body: TicketUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update ticket fields, handle status transitions."""
    sets: list[str] = []
    params: list = []
    for field in ["title", "description", "category", "priority", "status", "resolution", "sla_hours"]:
        val = getattr(body, field, None)
        if val is not None:
            sets.append(f"{field} = ?")
            params.append(val)
    if body.assigned_to is not None:
        sets.append("assigned_to = ?")
        params.append(str(body.assigned_to))
    if body.status == "resuelto":
        sets.append("resolved_at = SYSUTCDATETIME()")
    if body.status == "cerrado":
        sets.append("closed_at = SYSUTCDATETIME()")
    if not sets:
        raise HTTPException(400, "Sin campos para actualizar")
    params.append(str(ticket_id))
    db.execute_query("UPDATE it.tickets SET " + ', '.join(sets) + " WHERE id = ?", params)
    updated = db.execute_query("SELECT * FROM it.v_ticket_dashboard WHERE id = ?", [str(ticket_id)])
    return {"item": updated[0] if updated else {}, "message": "Ticket actualizado"}

# -- Delete (soft) -----------------------------------------------------------

@router.delete("/{ticket_id}")
@handle_api_error
@catch_api_errors
async def delete_ticket(
    ticket_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Soft-delete a ticket."""
    db.execute_query("UPDATE it.tickets SET is_active = 0 WHERE id = ?", [str(ticket_id)])
    return {"message": "Ticket eliminado"}

# -- Add comment -------------------------------------------------------------

@router.post("/{ticket_id}/comments")
@handle_api_error
@catch_api_errors
async def add_comment(
    ticket_id: UUID,
    body: CommentCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Add a comment to a ticket."""
    db.execute_query("""
        INSERT INTO it.ticket_comments (ticket_id, author_id, comment, is_internal)
        VALUES (?, ?, ?, ?)
    """, [str(ticket_id), user.get("user_id"), body.comment, body.is_internal])
    return {"message": "Comentario anadido"}

# -- Assign ticket -----------------------------------------------------------

@router.post("/{ticket_id}/assign")
@handle_api_error
@catch_api_errors
async def assign_ticket(
    ticket_id: UUID,
    assigned_to: UUID = Query(...),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Assign ticket to a user."""
    db.execute_query("""
        UPDATE it.tickets SET assigned_to = ?, status = 'asignado' WHERE id = ?
    """, [str(assigned_to), str(ticket_id)])
    return {"message": "Ticket asignado"}

# -- Resolve ticket ----------------------------------------------------------

@router.post("/{ticket_id}/resolve")
@handle_api_error
@catch_api_errors
async def resolve_ticket(
    ticket_id: UUID,
    resolution: str = Query(..., min_length=1),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Mark ticket as resolved with resolution text."""
    db.execute_query("""
        UPDATE it.tickets
        SET status = 'resuelto', resolution = ?, resolved_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [resolution, str(ticket_id)])
    return {"message": "Ticket resuelto"}
