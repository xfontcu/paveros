"""Rutas API para Kanban Mantenimiento — PaverBD v27
Tablero Kanban por secciones de mantenimiento: Troqueles, Prensas, Desengrase, CMM, Mecanizado, General.
Experto #5 (Jefe Mantenimiento): cada seccion tiene sus preventivos, correctivos y predictivos.
Experto #7 (Resp. Produccion): visibilidad total de carga de tecnicos y alertas de programacion.

Endpoints:
  - GET /maintenance-kanban/board → tablero por columnas de estado
  - GET /maintenance-kanban/schedules → programaciones preventivas/predictivas
  - GET /maintenance-kanban/alerts → alertas warning/critical/overdue
  - GET /maintenance-kanban/technician-workload → carga por tecnico
  - GET /maintenance-kanban/task-standards → plantillas estandar por seccion
  - POST /maintenance-kanban/create-from-schedule/{schedule_id} → crear OT desde programacion
  - PUT /maintenance-kanban/reorder → mover OT de columna/estado
"""
import logging
from typing import Optional
from uuid import UUID
from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException, Query
from app.database import Database, get_db
from app.schemas.maintenance import MaintenanceReorderRequest
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

VALID_SECTIONS = {'troqueles', 'prensas', 'desengrase', 'cmm', 'mecanizado', 'general'}
KANBAN_COLUMNS = ['draft', 'pending', 'assigned', 'in_progress', 'on_hold', 'completed']

# ══════════════════════════════════════════════════════════════
# GET /maintenance-kanban/board — Tablero Kanban por estado
# ══════════════════════════════════════════════════════════════

@router.get("/board")
@catch_api_errors
def maintenance_kanban_board(
    section: Optional[str] = Query(None, description="Seccion: troqueles, prensas, desengrase, cmm, mecanizado, general"),
    technician_id: Optional[UUID] = Query(None, description="Filtrar por tecnico"),
    priority: Optional[int] = Query(None, ge=1, le=5, description="Filtrar por prioridad"),
    date_from: Optional[str] = Query(None, description="Fecha inicio YYYY-MM-DD"),
    date_to: Optional[str] = Query(None, description="Fecha fin YYYY-MM-DD"),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Tablero Kanban de mantenimiento agrupado por columnas de estado.
    5 columnas: Pendiente, Programado(assigned), En Ejecucion, Verificacion(on_hold), Completado."""
    # RLS: v_maintenance_kanban does not expose company_id; filter via underlying table.
    security_level = user.get("security_level", 1)
    filters = []
    params = []

    if security_level < 5:  # below SecurityLevel.SOVEREIGN
        filters.append(
            "wo_id IN (SELECT id FROM maintenance.work_orders WHERE company_id = ?)"
        )
        params.append(user["company_id"])

    if section:
        if section not in VALID_SECTIONS:
            raise HTTPException(400, f"Seccion invalida. Opciones: {VALID_SECTIONS}")
        filters.append("maintenance_section = ?")
        params.append(section)

    if technician_id:
        filters.append("technician_id = ?")
        params.append(str(technician_id))

    if priority:
        filters.append("priority = ?")
        params.append(priority)

    if date_from:
        filters.append("CAST(scheduled_date AS DATE) >= ?")
        params.append(date_from)

    if date_to:
        filters.append("CAST(scheduled_date AS DATE) <= ?")
        params.append(date_to)

    where_clause = ("WHERE " + " AND ".join(filters)) if filters else ""

    rows = db.execute_query("""
        SELECT
            wo_id, wo_number, maintenance_section, maintenance_type,
            task_type, status, priority, die_name, machine_name,
            technician_name, technician_id, machine_id, die_id,
            scheduled_date, estimated_minutes, actual_minutes,
            description, created_at
        FROM maintenance.v_maintenance_kanban
        """ + where_clause + """
        ORDER BY priority ASC, scheduled_date ASC
    """, tuple(params) if params else None)

    columns = {
        'pending': [],
        'assigned': [],
        'in_progress': [],
        'on_hold': [],
        'completed': [],
        'draft': [],
    }
    for r in rows:
        st = r.get("status", "pending")
        if st in columns:
            columns[st].append(r)
        else:
            columns["pending"].append(r)

    # Stats por seccion
    section_stats = {}
    for r in rows:
        sec = r.get("maintenance_section", "general")
        if sec not in section_stats:
            section_stats[sec] = {"total": 0, "pending": 0, "in_progress": 0, "completed": 0}
        section_stats[sec]["total"] += 1
        st = r.get("status", "pending")
        if st in section_stats[sec]:
            section_stats[sec][st] += 1

    return {
        "total": len(rows),
        "columns": columns,
        "column_counts": {k: len(v) for k, v in columns.items()},
        "section_stats": section_stats,
    }

# ══════════════════════════════════════════════════════════════
# GET /maintenance-kanban/schedules — Programaciones
# ══════════════════════════════════════════════════════════════

@router.get("/schedules")
@catch_api_errors
def maintenance_kanban_schedules(
    section: Optional[str] = Query(None, description="Filtrar por seccion"),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Devuelve todas las programaciones de mantenimiento con estado de alerta."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    filters = []
    params = []
    if section:
        if section not in VALID_SECTIONS:
            raise HTTPException(400, f"Seccion invalida. Opciones: {VALID_SECTIONS}")
        filters.append("section = ?")
        params.append(section)

    where_extra = (" AND " + " AND ".join(filters)) if filters else ""

    rows = db.execute_query("""
        SELECT
            schedule_id, schedule_code, description, section,
            target_name, frequency_type, frequency_value,
            current_value, pct_used, urgency_level,
            estimated_minutes, priority, task_type,
            last_executed_at, next_due_at
        FROM maintenance.v_maintenance_schedule_alerts
        WHERE 1=1 """ + where_extra + """
        AND """ + rls_sql + """
        ORDER BY
            CASE urgency_level
                WHEN 'overdue' THEN 0
                WHEN 'critical' THEN 1
                WHEN 'warning' THEN 2
                ELSE 3
            END,
            pct_used DESC
    """, tuple(params) if params else None)

    return {"total": len(rows), "schedules": rows}

# ══════════════════════════════════════════════════════════════
# GET /maintenance-kanban/alerts — Solo alertas activas
# ══════════════════════════════════════════════════════════════

@router.get("/alerts")
@catch_api_errors
def maintenance_kanban_alerts(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Devuelve solo las programaciones con urgency_level warning, critical u overdue."""
    rows = db.execute_query("""
        SELECT
            schedule_id, schedule_code, description, section,
            target_name, frequency_type, frequency_value,
            current_value, pct_used, urgency_level,
            estimated_minutes, priority, task_type,
            last_executed_at, next_due_at
        FROM maintenance.v_maintenance_schedule_alerts
        WHERE urgency_level IN ('warning', 'critical', 'overdue')
        AND """ + rls_sql + """
        ORDER BY
            CASE urgency_level
                WHEN 'overdue' THEN 0
                WHEN 'critical' THEN 1
                WHEN 'warning' THEN 2
                ELSE 3
            END,
            pct_used DESC
    """, rls_params)

    return {
        "total": len(rows),
        "overdue": sum(1 for r in rows if r.get("urgency_level") == "overdue"),
        "critical": sum(1 for r in rows if r.get("urgency_level") == "critical"),
        "warning": sum(1 for r in rows if r.get("urgency_level") == "warning"),
        "alerts": rows,
    }

# ══════════════════════════════════════════════════════════════
# GET /maintenance-kanban/technician-workload
# ══════════════════════════════════════════════════════════════

@router.get("/technician-workload")
@catch_api_errors
def maintenance_kanban_technician_workload(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Carga de trabajo por tecnico de mantenimiento."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    rows = db.execute_query("""
        SELECT
            technician_id, technician_name,
            total_tasks, total_estimated_minutes,
            tasks_today, minutes_today
        FROM maintenance.v_technician_workload
        WHERE """ + rls_sql + """
        ORDER BY total_estimated_minutes DESC
    """, rls_params)

    return {"total_technicians": len(rows), "technicians": rows}

# ══════════════════════════════════════════════════════════════
# GET /maintenance-kanban/task-standards — Plantillas estandar
# ══════════════════════════════════════════════════════════════

@router.get("/task-standards")
@catch_api_errors
def maintenance_kanban_task_standards(
    section: Optional[str] = Query(None, description="Filtrar por seccion"),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Devuelve las plantillas/estandares de tareas de mantenimiento."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    filters = []
    params = []
    if section:
        if section not in VALID_SECTIONS:
            raise HTTPException(400, f"Seccion invalida. Opciones: {VALID_SECTIONS}")
        filters.append("maintenance_section = ?")
        params.append(section)

    where_extra = (" AND " + " AND ".join(filters)) if filters else ""

    rows = db.execute_query("""
        SELECT
            id, maintenance_section, task_name, task_type,
            estimated_minutes, description, is_active
        FROM maintenance.maintenance_task_standards
        WHERE is_active = 1 """ + where_extra + """
        AND """ + rls_sql + """
        ORDER BY maintenance_section, task_name
    """, tuple(params) if params else None)

    return {"total": len(rows), "standards": rows}

# ══════════════════════════════════════════════════════════════
# POST /maintenance-kanban/create-from-schedule/{schedule_id}
# ══════════════════════════════════════════════════════════════

@router.post("/create-from-schedule/{schedule_id}")
@catch_api_errors
def create_wo_from_schedule(
    schedule_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission("maintenance.write")),
):
    """Crea una nueva OT a partir de una programacion de mantenimiento."""
    schedule = db.execute_query("""
        SELECT id, schedule_code, description, maintenance_section,
               target_type, target_machine_id, target_die_id,
               estimated_minutes, priority, task_type, assigned_to_default
        FROM maintenance.maintenance_schedules
        WHERE id = ? AND is_active = 1
    """, [str(schedule_id)])

    if not schedule:
        raise HTTPException(404, "Programacion no encontrada")

    s = schedule[0]

    # Generar wo_number
    next_num = db.execute_query("""
        SELECT COUNT(*) + 1 AS next_num
        FROM maintenance.work_orders
        WHERE wo_number LIKE 'OT-M-%'
    """)
    num = next_num[0]["next_num"] if next_num else 1
    wo_number = f"OT-M-{datetime.utcnow().strftime('%y%m')}-{num:03d}"

    # Map task_type to maintenance_type
    type_map = {'preventivo': 'preventive', 'correctivo': 'corrective', 'predictivo': 'predictive'}
    maint_type = type_map.get(s.get("task_type", "preventivo"), "preventive")

    # Die placeholder (required NOT NULL) — use a default if not die-targeted
    die_id = s.get("target_die_id")
    if not die_id:
        default_die = db.execute_query("SELECT TOP 1 id FROM engineering.dies WHERE is_active = 1")
        die_id = default_die[0]["id"] if default_die else None

    if not die_id:
        raise HTTPException(400, "No se encontro troquel para asignar a la OT")

    db.execute_non_query("""
        INSERT INTO maintenance.work_orders
            (company_id, wo_number, die_id, maintenance_type, status, priority,
             assigned_to, scheduled_date, description, estimated_minutes,
             machine_id, maintenance_section, created_by)
        VALUES
            (1, ?, ?, ?, 'pending', ?, ?, SYSUTCDATETIME(), ?, ?, ?, ?, ?)
    """, [
        wo_number,
        str(die_id),
        maint_type,
        s.get("priority", 3),
        str(s["assigned_to_default"]) if s.get("assigned_to_default") else None,
        s.get("description", f"OT generada desde programacion {s['schedule_code']}"),
        s.get("estimated_minutes", 60),
        str(s["target_machine_id"]) if s.get("target_machine_id") else None,
        s.get("maintenance_section", "general"),
        user.get("staff_id"),
    ])

    # Update schedule last_executed_at
    db.execute_non_query("""
        UPDATE maintenance.maintenance_schedules
        SET last_executed_at = SYSUTCDATETIME(),
            accumulated_strokes_since_last = 0
        WHERE id = ?
    """, [str(schedule_id)])

    logger.info("Maint WO %s created from schedule %s by %s", wo_number, s["schedule_code"], user.get("staff_id"))

    return {"message": "OT creada correctamente", "wo_number": wo_number}

# ══════════════════════════════════════════════════════════════
# PUT /maintenance-kanban/reorder — Cambiar estado/columna
# ══════════════════════════════════════════════════════════════

@router.put("/reorder")
@catch_api_errors
def maintenance_kanban_reorder(
    data: MaintenanceReorderRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission("maintenance.write")),
):
    """Mover una OT de mantenimiento a otra columna (cambio de estado)."""
    valid_statuses = {'draft', 'pending', 'assigned', 'in_progress', 'on_hold', 'completed', 'cancelled'}
    if data.new_status not in valid_statuses:
        raise HTTPException(400, f"Estado invalido. Opciones: {valid_statuses}")

    wo = db.execute_query("""
        SELECT id, status FROM maintenance.work_orders
        WHERE id = ? AND is_active = 1
    """, [str(data.wo_id)])

    if not wo:
        raise HTTPException(404, "OT no encontrada")

    updates = ["status = ?", "modified_at = SYSDATETIME()", "modified_by = ?"]
    params = [data.new_status, user.get("staff_id")]

    if data.new_status == 'in_progress' and wo[0].get("status") != 'in_progress':
        updates.append("started_at = SYSUTCDATETIME()")

    if data.new_status == 'completed':
        updates.append("completed_at = SYSUTCDATETIME()")

    if data.new_technician_id:
        updates.append("assigned_to = ?")
        params.append(str(data.new_technician_id))

    if data.new_priority:
        updates.append("priority = ?")
        params.append(data.new_priority)

    params.append(str(data.wo_id))

    db.execute_non_query("""
        UPDATE maintenance.work_orders
        SET """ + ', '.join(updates) + """
        WHERE id = ? AND is_active = 1
    """, params)

    logger.info(
        "Maint Kanban reorder: wo=%s -> %s by %s",
        data.wo_id, data.new_status, user.get("staff_id"),
    )

    return {"message": "OT actualizada", "wo_id": str(data.wo_id), "new_status": data.new_status}
