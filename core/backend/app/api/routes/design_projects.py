"""
Design Project Management API — PaverBD Migration 120
Oficina Tecnica: Projects, Tasks, Time entries, Designer assignment, Reviews.
~15 endpoints for the complete design project workflow.
"""
import logging
from typing import Any, Optional
from uuid import UUID
from datetime import date, datetime

from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Pydantic Models ──────────────────────────────────────────────────

class ProjectCreate(BaseModel):
    company_id: Optional[Any] = None
    title: str = Field(..., min_length=3, max_length=300)
    description: Optional[str] = None
    customer_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    product_id: Optional[UUID] = None
    project_type: str = "troquel_nuevo"
    priority: int = 3
    lead_designer_id: Optional[UUID] = None
    estimated_hours: Optional[float] = None
    deadline: Optional[date] = None
    budget_id: Optional[UUID] = None
    feasibility_id: Optional[UUID] = None

class ProjectUpdate(BaseModel):
    title: Optional[str] = None
    description: Optional[str] = None
    customer_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    product_id: Optional[UUID] = None
    project_type: Optional[str] = None
    status: Optional[str] = None
    priority: Optional[int] = None
    lead_designer_id: Optional[UUID] = None
    estimated_hours: Optional[float] = None
    deadline: Optional[date] = None
    budget_id: Optional[UUID] = None
    feasibility_id: Optional[UUID] = None

class TaskCreate(BaseModel):
    task_name: str = Field(..., min_length=2, max_length=200)
    task_type: str = "diseno_3d"
    task_order: int = 1
    assigned_to: Optional[UUID] = None
    estimated_hours: Optional[float] = None
    deadline: Optional[date] = None
    notes: Optional[str] = None

class TaskUpdate(BaseModel):
    task_name: Optional[str] = None
    task_type: Optional[str] = None
    task_order: Optional[int] = None
    assigned_to: Optional[UUID] = None
    status: Optional[str] = None
    estimated_hours: Optional[float] = None
    actual_hours: Optional[float] = None
    deadline: Optional[date] = None
    notes: Optional[str] = None

class TaskReview(BaseModel):
    review_result: str  # aprobado, rechazado, con_cambios
    review_notes: Optional[str] = None

class TimeEntryCreate(BaseModel):
    task_id: UUID
    date: date
    hours: float = Field(..., gt=0, le=24)
    description: Optional[str] = None

# ── Projects ─────────────────────────────────────────────────────────

@router.get("/projects")
@handle_api_error
@catch_api_errors
async def list_projects(
    status: Optional[str] = None,
    project_type: Optional[str] = None,
    lead_designer_id: Optional[UUID] = None,
    search: Optional[str] = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List design projects with optional filters."""
    # RLS: build company_id subquery against base table (view omits company_id)
    rls_sql, rls_params = rls_company_filter(user, "p.")
    q = (
        "SELECT v.* FROM engineering.v_design_project_summary v"
        " JOIN engineering.design_projects p ON p.id = v.id"
        " WHERE 1=1"
    )
    params: list = []
    if status:
        q += " AND v.status = ?"
        params.append(status)
    if project_type:
        q += " AND v.project_type = ?"
        params.append(project_type)
    if lead_designer_id:
        q += " AND p.lead_designer_id = ?"
        params.append(str(lead_designer_id))
    if search:
        q += " AND (v.project_code LIKE ? OR v.title LIKE ?)"
        params.extend([f"%{search}%", f"%{search}%"])
    q += f" AND {rls_sql}"  # RLS BEFORE ORDER BY
    params.extend(rls_params)
    q += " ORDER BY v.priority ASC, v.created_at DESC"
    rows = db.execute_query(q, params)
    return {"items": rows or [], "total": len(rows or [])}

@router.get("/projects/{project_id}")
@handle_api_error
@catch_api_errors
async def get_project(
    project_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "t.")
    f"""Get design project detail with tasks."""
    rows = db.execute_query(
        "SELECT * FROM engineering.v_design_project_summary WHERE id = ?",
        [str(project_id)],
    )
    if not rows:
        raise HTTPException(404, "Proyecto no encontrado")
    project = rows[0]
    tasks = db.execute_query(
        """SELECT t.*, s.first_name + ' ' + s.last_name AS assigned_name,
                  r.first_name + ' ' + r.last_name AS reviewer_name
           FROM engineering.design_tasks t
           LEFT JOIN box00_adn.staff s ON s.id = t.assigned_to
           LEFT JOIN box00_adn.staff r ON r.id = t.review_by
           WHERE t.project_id = ? AND t.is_active = 1
           AND {rls_sql}
           ORDER BY t.task_order""",
        [str(project_id)],
    )
    project["tasks"] = tasks or []
    return project

@router.post("/projects")
@handle_api_error
@catch_api_errors
async def create_project(
    body: ProjectCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Create a new design project."""
    # Generate project code
    count_rows = db.execute_query(
        "SELECT COUNT(*) AS cnt FROM engineering.design_projects"
    )
    seq = (count_rows[0]["cnt"] if count_rows else 0) + 1
    code = f"DP-{seq:04d}"

    db.execute_query(
        """INSERT INTO engineering.design_projects
           (company_id, project_code, title, description, customer_id, die_id, product_id,
            project_type, priority, lead_designer_id, estimated_hours, deadline,
            budget_id, feasibility_id, created_by)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
        [
            user.get("company_id"), code, body.title, body.description,
            str(body.customer_id) if body.customer_id else None,
            str(body.die_id) if body.die_id else None,
            str(body.product_id) if body.product_id else None,
            body.project_type, body.priority,
            str(body.lead_designer_id) if body.lead_designer_id else None,
            body.estimated_hours, str(body.deadline) if body.deadline else None,
            str(body.budget_id) if body.budget_id else None,
            str(body.feasibility_id) if body.feasibility_id else None,
            user.get("staff_id"),
        ],
    )
    return {"project_code": code, "message": "Proyecto creado"}

@router.put("/projects/{project_id}")
@handle_api_error
@catch_api_errors
async def update_project(
    project_id: UUID,
    body: ProjectUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update a design project."""
    sets = []
    params: list = []
    for field, val in body.dict(exclude_unset=True).items():
        sets.append(f"{field} = ?")
        params.append(str(val) if isinstance(val, UUID) else val)
    if not sets:
        raise HTTPException(400, "No hay campos para actualizar")
    sets.append("modified_at = SYSUTCDATETIME()")
    params.append(str(project_id))
    db.execute_query(
        f"UPDATE engineering.design_projects SET {', '.join(sets)} WHERE id = ?",
        params,
    )
    return {"message": "Proyecto actualizado"}

@router.delete("/projects/{project_id}")
@handle_api_error
@catch_api_errors
async def deactivate_project(
    project_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Soft-delete a design project."""
    db.execute_query(
        "UPDATE engineering.design_projects SET is_active = 0, modified_at = SYSUTCDATETIME() WHERE id = ?",
        [str(project_id)],
    )
    return {"message": "Proyecto desactivado"}

# ── Tasks ────────────────────────────────────────────────────────────

@router.post("/projects/{project_id}/tasks")
@handle_api_error
@catch_api_errors
async def create_task(
    project_id: UUID,
    body: TaskCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Add a task to a design project."""
    db.execute_query(
        """INSERT INTO engineering.design_tasks
           (project_id, task_order, task_name, task_type, assigned_to, estimated_hours, deadline, notes)
           VALUES (?,?,?,?,?,?,?,?)""",
        [
            str(project_id), body.task_order, body.task_name, body.task_type,
            str(body.assigned_to) if body.assigned_to else None,
            body.estimated_hours,
            str(body.deadline) if body.deadline else None,
            body.notes,
        ],
    )
    return {"message": "Tarea creada"}

@router.put("/projects/{project_id}/tasks/{task_id}")
@handle_api_error
@catch_api_errors
async def update_task(
    project_id: UUID,
    task_id: UUID,
    body: TaskUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update a design task."""
    sets = []
    params: list = []
    for field, val in body.dict(exclude_unset=True).items():
        sets.append(f"{field} = ?")
        params.append(str(val) if isinstance(val, UUID) else val)
    if not sets:
        raise HTTPException(400, "No hay campos para actualizar")
    # Auto-set started_at when moving to en_curso
    if body.status == "en_curso":
        sets.append("started_at = ISNULL(started_at, SYSUTCDATETIME())")
    elif body.status == "completada":
        sets.append("completed_at = SYSUTCDATETIME()")
    params.extend([str(task_id), str(project_id)])
    db.execute_query(
        f"UPDATE engineering.design_tasks SET {', '.join(sets)} WHERE id = ? AND project_id = ?",
        params,
    )
    return {"message": "Tarea actualizada"}

@router.delete("/projects/{project_id}/tasks/{task_id}")
@handle_api_error
@catch_api_errors
async def deactivate_task(
    project_id: UUID,
    task_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Soft-delete a design task."""
    db.execute_query(
        "UPDATE engineering.design_tasks SET is_active = 0 WHERE id = ? AND project_id = ?",
        [str(task_id), str(project_id)],
    )
    return {"message": "Tarea desactivada"}

@router.post("/projects/{project_id}/tasks/{task_id}/review")
@handle_api_error
@catch_api_errors
async def review_task(
    project_id: UUID,
    task_id: UUID,
    body: TaskReview,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Review a design task."""
    new_status = "completada" if body.review_result == "aprobado" else "en_curso"
    db.execute_query(
        """UPDATE engineering.design_tasks
           SET review_by = ?, review_result = ?, review_notes = ?,
               review_at = SYSUTCDATETIME(), status = ?
           WHERE id = ? AND project_id = ?""",
        [
            user.get("staff_id"), body.review_result, body.review_notes,
            new_status, str(task_id), str(project_id),
        ],
    )
    return {"message": "Revision registrada"}

# ── Time Entries ─────────────────────────────────────────────────────

@router.get("/projects/{project_id}/time-entries")
@handle_api_error
@catch_api_errors
async def list_time_entries(
    project_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List time entries for a project's tasks."""
    # Verify project exists (returns 404 for missing project_id)
    exists = db.execute_query(
        "SELECT id FROM engineering.design_projects WHERE id = ? AND is_active = 1",
        [str(project_id)],
    )
    if not exists:
        raise HTTPException(status_code=404, detail="Proyecto no encontrado")

    # RLS: company_id filter on time entries
    rls_sql, rls_params = rls_company_filter(user, "te.")
    rows = db.execute_query(
        "SELECT te.id, te.task_id, te.designer_id, te.date AS entry_date,"
        " te.hours, te.description, te.created_at, te.created_by,"
        " te.modified_at, te.modified_by, te.company_id, te.is_active,"
        " te.is_demo_data, t.task_name,"
        " s.first_name + ' ' + s.last_name AS designer_name"
        " FROM engineering.design_time_entries te"
        " JOIN engineering.design_tasks t ON t.id = te.task_id"
        " LEFT JOIN box00_adn.staff s ON s.id = te.designer_id"
        " WHERE t.project_id = ? AND t.is_active = 1"
        " AND " + rls_sql +
        " ORDER BY te.date DESC, te.created_at DESC",
        [str(project_id)] + rls_params,
    )
    return {"items": rows or []}

@router.post("/projects/{project_id}/time-entries")
@handle_api_error
@catch_api_errors
async def add_time_entry(
    project_id: UUID,
    body: TimeEntryCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Add a time entry for a design task."""
    designer_id = user.get("staff_id")
    db.execute_query(
        """INSERT INTO engineering.design_time_entries (task_id, designer_id, date, hours, description)
           VALUES (?,?,?,?,?)""",
        [str(body.task_id), designer_id, str(body.date), body.hours, body.description],
    )
    # Update actual_hours on the task
    db.execute_query(
        """UPDATE engineering.design_tasks
           SET actual_hours = ISNULL((SELECT SUM(hours) FROM engineering.design_time_entries WHERE task_id = ?), 0)
           WHERE id = ?""",
        [str(body.task_id), str(body.task_id)],
    )
    # Update project actual_hours
    db.execute_query(
        """UPDATE engineering.design_projects
           SET actual_hours = ISNULL((
               SELECT SUM(te.hours) FROM engineering.design_time_entries te
               JOIN engineering.design_tasks t ON t.id = te.task_id
               WHERE t.project_id = ?
           ), 0)
           WHERE id = ?""",
        [str(project_id), str(project_id)],
    )
    return {"message": "Tiempo registrado"}

# ── Dashboard ────────────────────────────────────────────────────────

@router.get("/projects/dashboard/stats")
@handle_api_error
@catch_api_errors
async def project_dashboard_stats(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Design project dashboard KPIs."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    sql_design_stats = (
        "SELECT"
        " COUNT(*) AS total_projects,"
        " SUM(CASE WHEN status = 'pendiente' THEN 1 ELSE 0 END) AS pending,"
        " SUM(CASE WHEN status = 'en_diseno' THEN 1 ELSE 0 END) AS in_design,"
        " SUM(CASE WHEN status = 'revision' THEN 1 ELSE 0 END) AS in_review,"
        " SUM(CASE WHEN status = 'aprobado' THEN 1 ELSE 0 END) AS approved,"
        " SUM(CASE WHEN status = 'en_fabricacion' THEN 1 ELSE 0 END) AS in_production,"
        " SUM(CASE WHEN status = 'completado' THEN 1 ELSE 0 END) AS completed,"
        " SUM(ISNULL(estimated_hours, 0)) AS total_estimated_hours,"
        " SUM(ISNULL(actual_hours, 0)) AS total_actual_hours,"
        " SUM(CASE WHEN deadline < CAST(GETDATE() AS DATE) AND status NOT IN ('completado','cancelado') THEN 1 ELSE 0 END) AS overdue"
        " FROM engineering.design_projects"
        " WHERE is_active = 1"
        " AND " + rls_sql
    )
    rows = db.execute_query(sql_design_stats, rls_params)
    return rows[0] if rows else {}
