"""
Tutorials Router - PaverBD
Interactive tutorial system: list, progress, complete.
Any authenticated user (L1+) can access tutorials.
"""
import json
import logging
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from typing import Optional
from app.database import Database, get_db
from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


class TutorialProgressUpdate(BaseModel):
    current_step: int


@router.get("/tutorials")
@catch_api_errors
async def list_tutorials(
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """List all active tutorials with user progress."""
    staff_id = current_user.get("staff_id")

    rows = db.execute_query(
        """SELECT t.id, t.tutorial_key, t.title, t.description,
                  t.target_page, t.target_role, t.steps, t.sort_order,
                  tp.current_step, tp.is_completed, tp.completed_at, tp.started_at
           FROM ai.tutorials t
           LEFT JOIN ai.tutorial_progress tp ON tp.tutorial_id = t.id AND tp.staff_id = ?
           WHERE t.is_active = 1
           ORDER BY t.sort_order""",
        (staff_id,),
    )

    tutorials = []
    for r in rows:
        try:
            steps = json.loads(r["steps"]) if isinstance(r["steps"], str) else r["steps"]
        except (json.JSONDecodeError, TypeError):
            steps = []
        tutorials.append({
            "id": r["id"],
            "tutorial_key": r["tutorial_key"],
            "title": r["title"],
            "description": r["description"],
            "target_page": r["target_page"],
            "target_role": r["target_role"],
            "total_steps": len(steps),
            "steps": steps,
            "current_step": r["current_step"] or 0,
            "is_completed": bool(r["is_completed"]),
            "completed_at": r["completed_at"],
            "started_at": r["started_at"],
        })

    return {"tutorials": tutorials, "count": len(tutorials)}


@router.get("/tutorials/{tutorial_id}")
@catch_api_errors
async def get_tutorial(
    tutorial_id: int,
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Get a single tutorial with full steps."""
    staff_id = current_user.get("staff_id")

    rows = db.execute_query(
        """SELECT t.id, t.tutorial_key, t.title, t.description,
                  t.target_page, t.target_role, t.steps, t.sort_order,
                  tp.current_step, tp.is_completed, tp.completed_at, tp.started_at
           FROM ai.tutorials t
           LEFT JOIN ai.tutorial_progress tp ON tp.tutorial_id = t.id AND tp.staff_id = ?
           WHERE t.id = ? AND t.is_active = 1""",
        (staff_id, tutorial_id),
    )

    if not rows:
        raise HTTPException(status_code=404, detail="Tutorial not found")

    r = rows[0]
    try:
        steps = json.loads(r["steps"]) if isinstance(r["steps"], str) else r["steps"]
    except (json.JSONDecodeError, TypeError):
        steps = []

    return {
        "id": r["id"],
        "tutorial_key": r["tutorial_key"],
        "title": r["title"],
        "description": r["description"],
        "target_page": r["target_page"],
        "target_role": r["target_role"],
        "total_steps": len(steps),
        "steps": steps,
        "current_step": r["current_step"] or 0,
        "is_completed": bool(r["is_completed"]),
        "completed_at": r["completed_at"],
        "started_at": r["started_at"],
    }


@router.put("/tutorials/{tutorial_id}/progress")
@catch_api_errors
async def update_progress(
    tutorial_id: int,
    body: TutorialProgressUpdate,
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Update tutorial progress for current user."""
    staff_id = current_user.get("staff_id")
    if not staff_id:
        raise HTTPException(status_code=403, detail="No staff_id")

    # Verify tutorial exists
    tutorial = db.execute_query(
        "SELECT id, steps FROM ai.tutorials WHERE id = ? AND is_active = 1",
        (tutorial_id,),
    )
    if not tutorial:
        raise HTTPException(status_code=404, detail="Tutorial not found")

    try:
        steps = json.loads(tutorial[0]["steps"]) if isinstance(tutorial[0]["steps"], str) else tutorial[0]["steps"]
    except (json.JSONDecodeError, TypeError):
        steps = []

    total_steps = len(steps)
    is_completed = body.current_step >= total_steps - 1

    # Upsert progress
    existing = db.execute_query(
        "SELECT id FROM ai.tutorial_progress WHERE staff_id = ? AND tutorial_id = ?",
        (staff_id, tutorial_id),
    )

    if existing:
        db.execute_non_query(
            """UPDATE ai.tutorial_progress
               SET current_step = ?, is_completed = ?,
                   completed_at = CASE WHEN ? = 1 THEN SYSUTCDATETIME() ELSE completed_at END
               WHERE staff_id = ? AND tutorial_id = ?""",
            (body.current_step, is_completed, is_completed, staff_id, tutorial_id),
        )
    else:
        db.execute_non_query(
            """INSERT INTO ai.tutorial_progress (staff_id, tutorial_id, current_step, is_completed, completed_at)
               VALUES (?, ?, ?, ?, CASE WHEN ? = 1 THEN SYSUTCDATETIME() ELSE NULL END)""",
            (staff_id, tutorial_id, body.current_step, is_completed, is_completed),
        )

    return {"updated": True, "current_step": body.current_step, "is_completed": is_completed}


@router.post("/tutorials/{tutorial_id}/reset")
@catch_api_errors
async def reset_progress(
    tutorial_id: int,
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Reset tutorial progress for current user."""
    staff_id = current_user.get("staff_id")
    if not staff_id:
        raise HTTPException(status_code=403, detail="No staff_id")

    db.execute_non_query(
        "DELETE FROM ai.tutorial_progress WHERE staff_id = ? AND tutorial_id = ?",
        (staff_id, tutorial_id),
    )
    return {"reset": True}


@router.get("/dashboard/personalized")
@catch_api_errors
async def personalized_dashboard(
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Returns personalized dashboard config based on user role/level."""
    level = current_user.get("security_level", 1)
    department = current_user.get("department_name", "")
    role = current_user.get("role_name", "")

    # Base widgets for everyone
    shortcuts = []
    widgets = []

    if level >= 5:
        # L5 Admin: everything + system
        shortcuts = [
            {"label": "Cupula Cuantica", "to": "/dome", "icon": "shield", "color": "bg-blue-800"},
            {"label": "AEGIS Center", "to": "/security", "icon": "shield-alert", "color": "bg-red-800"},
            {"label": "Usuarios", "to": "/users", "icon": "users", "color": "bg-gray-600"},
            {"label": "Diagnostico", "to": "/diagnostics", "icon": "stethoscope", "color": "bg-gray-500"},
            {"label": "Dashboard Gerencia", "to": "/management-dashboard", "icon": "monitor", "color": "bg-slate-600"},
            {"label": "Monitor Actividad", "to": "/activity-monitor", "icon": "activity", "color": "bg-cyan-700"},
        ]
        widgets = ["system_health", "security_status", "pending_approvals", "oee_summary",
                    "active_alerts", "user_activity", "financial_kpi"]

    elif level >= 4:
        # L4 Jefe: management + costs
        shortcuts = [
            {"label": "Dashboard Gerencia", "to": "/management-dashboard", "icon": "monitor", "color": "bg-slate-600"},
            {"label": "Controller Financiero", "to": "/financial/controller", "icon": "dollar-sign", "color": "bg-emerald-600"},
            {"label": "Dashboard Economico", "to": "/finance-dashboard", "icon": "briefcase", "color": "bg-teal-600"},
            {"label": "RRHH", "to": "/rrhh", "icon": "user-cog", "color": "bg-rose-500"},
            {"label": "Aprobaciones", "to": "/approvals", "icon": "check-circle", "color": "bg-amber-500"},
            {"label": "OEE", "to": "/oee-dashboard", "icon": "activity", "color": "bg-teal-600"},
        ]
        widgets = ["financial_kpi", "oee_summary", "pending_approvals",
                    "cost_overview", "staff_summary", "active_alerts"]

    elif level >= 3:
        # L3 Supervisor: shift OEE + approvals + quality
        shortcuts = [
            {"label": "OEE del Turno", "to": "/oee-dashboard", "icon": "activity", "color": "bg-teal-600"},
            {"label": "Aprobaciones", "to": "/approvals", "icon": "check-circle", "color": "bg-amber-500"},
            {"label": "Calidad", "to": "/quality", "icon": "shield-alert", "color": "bg-red-500"},
            {"label": "Produccion", "to": "/production", "icon": "factory", "color": "bg-emerald-500"},
            {"label": "Kanban Mto.", "to": "/maintenance-kanban", "icon": "wrench", "color": "bg-orange-500"},
            {"label": "No Conformidades", "to": "/quality/ncr", "icon": "alert-octagon", "color": "bg-rose-600"},
        ]
        widgets = ["oee_summary", "pending_approvals", "quality_alerts",
                    "production_status", "maintenance_overdue"]

    elif level >= 2:
        # L2 Tecnico: assigned OTs + spare parts + kanban
        shortcuts = [
            {"label": "Mis OTs", "to": "/work-orders", "icon": "clipboard-list", "color": "bg-amber-500"},
            {"label": "Recambios", "to": "/spare-parts", "icon": "package", "color": "bg-indigo-500"},
            {"label": "Kanban", "to": "/kanban", "icon": "layout-dashboard", "color": "bg-blue-500"},
            {"label": "Control Intervenciones", "to": "/him", "icon": "wrench", "color": "bg-slate-500"},
            {"label": "Produccion", "to": "/production", "icon": "factory", "color": "bg-emerald-500"},
            {"label": "Troqueles", "to": "/dies", "icon": "wrench", "color": "bg-blue-600"},
        ]
        widgets = ["my_work_orders", "spare_parts_alerts", "production_status",
                    "kanban_summary"]

    else:
        # L1 Operario: tasks today + kiosk + suggestions
        shortcuts = [
            {"label": "Mis Tareas", "to": "/task-queue", "icon": "clipboard-list", "color": "bg-amber-500"},
            {"label": "Kiosco Produccion", "to": "/kiosk-production", "icon": "gauge", "color": "bg-emerald-500"},
            {"label": "Kiosk 3 Botones", "to": "/kiosk-3b", "icon": "monitor-check", "color": "bg-blue-500"},
            {"label": "Buzon Sugerencias", "to": "/suggestions", "icon": "lightbulb", "color": "bg-yellow-500"},
            {"label": "Fichar Tiempo", "to": "/time-entry", "icon": "clock", "color": "bg-gray-500"},
            {"label": "Manual Companero", "to": "/manual-companero", "icon": "book-open", "color": "bg-sky-500"},
        ]
        widgets = ["my_tasks_today", "suggestion_box", "kiosk_quick_access"]

    # Count pending approvals if L3+
    pending_approvals = 0
    if level >= 3:
        try:
            row = db.execute_query(
                """SELECT COUNT(*) as cnt FROM approvals.approval_requests
                   WHERE status = 'pending' AND is_active = 1""",
                (),
            )
            pending_approvals = row[0]["cnt"] if row else 0
        except Exception as _e:
            logger.debug("Pending approvals count failed: %s", _e)

    return {
        "security_level": level,
        "role": role,
        "department": department,
        "shortcuts": shortcuts,
        "widgets": widgets,
        "pending_approvals": pending_approvals,
    }
