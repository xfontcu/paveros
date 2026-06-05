"""Rutas API para Kanban Board — PaverBD v27
Integración con calendario laboral (rrhh.work_calendars + rrhh.calendar_days).
Proporciona:
  - GET /kanban/calendar → próximos 30 días con day_type y scheduled_hours
  - GET /kanban/workload-summary → carga por máquina/operario vs horas disponibles reales
  - GET /kanban/operations → tarjetas Kanban (pendiente/asignada/en_progreso)
  - GET /kanban/by-machine → tablero agrupado por máquina con carga
  - GET /kanban/by-operator → tablero agrupado por operador con carga
  - PUT /kanban/reorder → reasignar/reordenar operación (drag-and-drop)
Experto #7 (Resp. Producción): carga real = horas calendario, no suposiciones.
Experto #45 (Controller): disponibilidad real → costeo real.
"""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ══════════════════════════════════════════════════════════════
# GET /kanban/calendar — Próximos 30 días con tipo y horas
# ══════════════════════════════════════════════════════════════

@router.get("/calendar")
@catch_api_errors
def kanban_calendar(
    days: int = Query(30, ge=1, le=90, description="Días a mostrar desde hoy"),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Devuelve los próximos N días del calendario laboral activo.
    El frontend usa esto para pintar qué días son laborables en el timeline Kanban."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "cd.")
    rows = db.execute_query("""
        SELECT
            cd.day_date,
            cd.day_type,
            cd.scheduled_hours,
            cd.shift_info,
            cd.description,
            CASE
                WHEN cd.day_type = 'laborable' THEN 1
                WHEN cd.day_type = 'jornada_reducida' THEN 1
                ELSE 0
            END AS is_working_day
        FROM rrhh.calendar_days cd
        JOIN rrhh.work_calendars wc ON cd.calendar_id = wc.id
        WHERE wc.is_active = 1
          AND cd.day_date >= CAST(GETDATE() AS DATE)
          AND cd.day_date < DATEADD(DAY, ?, CAST(GETDATE() AS DATE))
        AND """ + rls_sql + """
        ORDER BY cd.day_date
    """, (days,))

    # Resumen
    working_days = sum(1 for r in rows if r.get("is_working_day"))
    total_hours = sum(float(r.get("scheduled_hours") or 0) for r in rows)

    return {
        "days": rows,
        "summary": {
            "total_days": len(rows),
            "working_days": working_days,
            "non_working_days": len(rows) - working_days,
            "total_scheduled_hours": total_hours,
        },
    }

# ══════════════════════════════════════════════════════════════
# GET /kanban/workload-summary — Carga real vs disponibilidad
# ══════════════════════════════════════════════════════════════

@router.get("/workload-summary")
@catch_api_errors
def kanban_workload_summary(
    horizon_days: int = Query(5, ge=1, le=30, description="Días laborables hacia adelante"),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "cd.")
    f"""Resumen de carga por máquina y operario.
    available_hours se calcula con las horas reales del calendario (no 960 min/día fijos).
    load_pct = assigned_hours / available_hours * 100."""

    # ── 1. Horas disponibles en los próximos N días laborables ──
    available_hours_sql = """
        SELECT TOP (?) cd.day_date, cd.scheduled_hours
        FROM rrhh.calendar_days cd
        JOIN rrhh.work_calendars wc ON cd.calendar_id = wc.id
        WHERE wc.is_active = 1
          AND cd.day_date >= CAST(GETDATE() AS DATE)
          AND cd.scheduled_hours > 0
        ORDER BY cd.day_date
    """
    cal_rows = db.execute_query(available_hours_sql, (horizon_days,))
    available_hours = sum(float(r.get("scheduled_hours") or 0) for r in cal_rows)
    working_dates = [r["day_date"] for r in cal_rows]

    # ── 2. Próximos días no laborables (para highlight en frontend) ──
    next_non_working = db.execute_query("""
        SELECT TOP 10 cd.day_date, cd.day_type, cd.description
        FROM rrhh.calendar_days cd
        JOIN rrhh.work_calendars wc ON cd.calendar_id = wc.id
        WHERE wc.is_active = 1
          AND cd.day_date >= CAST(GETDATE() AS DATE)
          AND cd.day_date < DATEADD(DAY, 30, CAST(GETDATE() AS DATE))
          AND cd.scheduled_hours = 0
          AND cd.day_type != 'no_laborable'
        AND """ + rls_sql + """
        ORDER BY cd.day_date
    """, rls_params)

    # ── 3. Carga por máquina (vista v_machine_workload) ──
    machines = db.execute_query("""
        SELECT
            machine_id, asset_code, machine_name, machine_category,
            pending_operations,
            total_estimated_minutes,
            total_estimated_hours AS assigned_hours,
            load_status
        FROM maintenance.v_machine_workload
        WHERE pending_operations > 0
        AND """ + rls_sql + """
        ORDER BY total_estimated_minutes DESC
    """, rls_params)
    for m in machines:
        assigned = float(m.get("assigned_hours") or 0)
        m["available_hours"] = available_hours
        m["load_pct"] = round(assigned / available_hours * 100, 1) if available_hours > 0 else 0
        m["load_status_calendar"] = (
            "overloaded" if m["load_pct"] > 100
            else "high" if m["load_pct"] > 70
            else "normal"
        )

    # ── 4. Carga por operario (vista v_operator_workload) ──
    operators = db.execute_query("""
        SELECT
            staff_id, operator_name, employee_code,
            pending_operations,
            total_estimated_minutes,
            total_estimated_hours AS assigned_hours,
            load_status
        FROM maintenance.v_operator_workload
        WHERE pending_operations > 0
        AND """ + rls_sql + """
        ORDER BY total_estimated_minutes DESC
    """, rls_params)
    for op in operators:
        assigned = float(op.get("assigned_hours") or 0)
        op["available_hours"] = available_hours
        op["load_pct"] = round(assigned / available_hours * 100, 1) if available_hours > 0 else 0
        op["load_status_calendar"] = (
            "overloaded" if op["load_pct"] > 100
            else "high" if op["load_pct"] > 70
            else "normal"
        )

    return {
        "horizon": {
            "working_days": len(working_dates),
            "available_hours": available_hours,
            "working_dates": working_dates,
        },
        "next_non_working_days": next_non_working,
        "machines": machines,
        "operators": operators,
    }

# ══════════════════════════════════════════════════════════════
# GET /kanban/operations — Tarjetas Kanban con contexto completo
# ══════════════════════════════════════════════════════════════

@router.get("/operations")
@catch_api_errors
def kanban_operations(
    status_filter: Optional[str] = Query(
        None, description="Filtrar por estado: pendiente, asignada, en_progreso"
    ),
    machine_id: Optional[UUID] = Query(None, description="Filtrar por máquina"),
    operator_id: Optional[UUID] = Query(None, description="Filtrar por operario"),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Tarjetas Kanban: operaciones pendientes/asignadas/en_progreso con contexto."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    filters = []
    params = []

    if status_filter:
        valid = {"pendiente", "asignada", "en_progreso"}
        if status_filter not in valid:
            raise HTTPException(400, f"status_filter debe ser uno de: {valid}")
        filters.append("operation_status = ?")
        params.append(status_filter)

    if machine_id:
        filters.append("machine_id = ?")
        params.append(str(machine_id))

    if operator_id:
        filters.append("assigned_operator_id = ?")
        params.append(str(operator_id))

    where_extra = (" AND " + " AND ".join(filters)) if filters else ""

    rows = db.execute_query("""
        SELECT
            operation_id, work_order_id, wo_number, maintenance_type, priority,
            scheduled_date, sequence_order, operation_name, phase_name, phase_code,
            component_position, component_category,
            estimated_minutes, quantity, operation_status,
            machine_id, machine_code, machine_name,
            assigned_operator_id, operator_name,
            die_number, die_id
        FROM maintenance.v_kanban_operations
        WHERE 1=1 """ + where_extra + """
        AND """ + rls_sql + """
        ORDER BY priority ASC, scheduled_date ASC, sequence_order ASC
    """, tuple(params) if params else None)

    # Agrupar por estado para columnas Kanban
    by_status = {"pendiente": [], "asignada": [], "en_progreso": []}
    for r in rows:
        st = r.get("operation_status", "pendiente")
        if st in by_status:
            by_status[st].append(r)

    return {
        "total": len(rows),
        "columns": by_status,
        "all": rows,
    }

# ══════════════════════════════════════════════════════════════
# GET /kanban/today — Resumen del día con horas reales calendario
# ══════════════════════════════════════════════════════════════

@router.get("/today")
@catch_api_errors
def kanban_today(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Resumen del día actual: horas planificadas según calendario, tipo de día,
    y carga total asignada."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "cd.")

    today = db.execute_query("""
        SELECT
            cd.day_date,
            cd.day_type,
            cd.scheduled_hours,
            cd.shift_info,
            cd.description
        FROM rrhh.calendar_days cd
        JOIN rrhh.work_calendars wc ON cd.calendar_id = wc.id
        WHERE wc.is_active = 1
          AND cd.day_date = CAST(GETDATE() AS DATE)
        AND """ + rls_sql + """
    """, rls_params)

    today_info = today[0] if today else {
        "day_date": None, "day_type": "unknown",
        "scheduled_hours": 0, "shift_info": None, "description": None,
    }

    # Total minutos asignados hoy en operaciones
    load = db.execute_query("""
        SELECT
            COUNT(*) AS active_operations,
            ISNULL(SUM(woo.estimated_minutes * woo.quantity), 0) AS total_assigned_minutes
        FROM maintenance.work_order_operations woo
        JOIN maintenance.work_orders wo ON woo.work_order_id = wo.id
        WHERE woo.status IN ('pendiente', 'asignada', 'en_progreso')
          AND wo.status NOT IN ('completed', 'cancelled')
          AND CAST(wo.scheduled_date AS DATE) = CAST(GETDATE() AS DATE)
        AND """ + rls_sql + """
    """, rls_params)
    load_info = load[0] if load else {"active_operations": 0, "total_assigned_minutes": 0}

    scheduled_h = float(today_info.get("scheduled_hours") or 0)
    assigned_h = float(load_info.get("total_assigned_minutes") or 0) / 60.0

    return {
        "today": today_info,
        "load": {
            "active_operations": load_info.get("active_operations", 0),
            "assigned_hours": round(assigned_h, 2),
            "available_hours": scheduled_h,
            "load_pct": round(assigned_h / scheduled_h * 100, 1) if scheduled_h > 0 else 0,
        },
    }

# ══════════════════════════════════════════════════════════════
# Schemas para reordenamiento Kanban
# ══════════════════════════════════════════════════════════════

class KanbanReorderRequest(BaseModel):
    """Solicitud de reordenamiento/reasignación de una operación en el Kanban."""
    operation_id: UUID
    new_machine_id: Optional[UUID] = None
    new_operator_id: Optional[UUID] = None
    new_sequence: Optional[int] = Field(None, ge=1)

# ══════════════════════════════════════════════════════════════
# GET /kanban/by-machine — Tablero agrupado por máquina
# ══════════════════════════════════════════════════════════════

@catch_api_errors
def _group_operations_by(rows: list, group_key: str, name_key: str, extra_keys: dict = None) -> list:
    """Agrupa filas de v_kanban_operations por un campo dado."""
    groups = {}
    for row in rows:
        gid = row.get(group_key)
        key = str(gid) if gid else "__unassigned__"
        if key not in groups:
            groups[key] = {
                group_key: gid,
                name_key: row.get(name_key),
                "operations": [],
            }
            if extra_keys:
                for k, v in extra_keys.items():
                    groups[key][k] = row.get(v)
        groups[key]["operations"].append(row)
    return list(groups.values())

@router.get("/by-machine")
@catch_api_errors
def kanban_by_machine(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Obtener tablero Kanban agrupado por máquina.

    Cada columna representa una máquina con sus operaciones pendientes/en curso,
    incluyendo estado de carga desde v_machine_workload.
    """
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    operations = db.execute_query("""
        SELECT operation_id, work_order_id, wo_number, maintenance_type,
               priority, scheduled_date, sequence_order, operation_name,
               phase_type_id, phase_name, phase_code,
               component_def_id, component_position, component_category,
               estimated_minutes, quantity, operation_status,
               machine_id, machine_code, machine_name,
               assigned_operator_id, operator_name,
               die_number, die_id
        FROM maintenance.v_kanban_operations
        WHERE """ + rls_sql + """
        ORDER BY machine_id, priority ASC, sequence_order ASC
    """, rls_params)

    workloads = db.execute_query("""
        SELECT machine_id, total_estimated_hours, load_status
        FROM maintenance.v_machine_workload
    """)
    workload_map = {str(w["machine_id"]): w for w in workloads}

    columns = _group_operations_by(
        operations, "machine_id", "machine_name",
        extra_keys={"asset_code": "machine_code"}
    )

    for col in columns:
        mid = str(col.get("machine_id")) if col.get("machine_id") else None
        wl = workload_map.get(mid, {}) if mid else {}
        col["load_status"] = wl.get("load_status", "unknown")
        col["total_hours"] = float(wl.get("total_estimated_hours", 0))

    return {"columns": columns, "total_machines": len(columns)}

# ══════════════════════════════════════════════════════════════
# GET /kanban/by-operator — Tablero agrupado por operador
# ══════════════════════════════════════════════════════════════

@router.get("/by-operator")
@catch_api_errors
def kanban_by_operator(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Obtener tablero Kanban agrupado por operador.

    Cada columna representa un operador con sus operaciones asignadas,
    incluyendo estado de carga desde v_operator_workload.
    """
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    operations = db.execute_query("""
        SELECT operation_id, work_order_id, wo_number, maintenance_type,
               priority, scheduled_date, sequence_order, operation_name,
               phase_type_id, phase_name, phase_code,
               component_def_id, component_position, component_category,
               estimated_minutes, quantity, operation_status,
               machine_id, machine_code, machine_name,
               assigned_operator_id, operator_name,
               die_number, die_id
        FROM maintenance.v_kanban_operations
        WHERE """ + rls_sql + """
        ORDER BY assigned_operator_id, priority ASC, sequence_order ASC
    """, rls_params)

    workloads = db.execute_query("""
        SELECT staff_id, employee_code, total_estimated_hours, load_status
        FROM maintenance.v_operator_workload
    """)
    workload_map = {str(w["staff_id"]): w for w in workloads}

    columns = _group_operations_by(
        operations, "assigned_operator_id", "operator_name"
    )

    for col in columns:
        sid = str(col.get("assigned_operator_id")) if col.get("assigned_operator_id") else None
        wl = workload_map.get(sid, {}) if sid else {}
        col["load_status"] = wl.get("load_status", "unknown")
        col["total_hours"] = float(wl.get("total_estimated_hours", 0))
        col["employee_code"] = wl.get("employee_code")

    return {"columns": columns, "total_operators": len(columns)}

# ══════════════════════════════════════════════════════════════
# PUT /kanban/reorder — Drag-and-drop reasignación
# ══════════════════════════════════════════════════════════════

@router.put("/reorder")
@catch_api_errors
def kanban_reorder(
    data: KanbanReorderRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission("maintenance.write")),
):
    """Reordenar/reasignar una operación en el Kanban.

    Permite cambiar la máquina, el operador y/o el orden de secuencia
    de una operación. Usado por drag-and-drop en el frontend.
    """
    op = db.execute_query("""
        SELECT id, work_order_id, status, machine_id, assigned_operator_id, sequence_order
        FROM maintenance.work_order_operations
        WHERE id = ? AND is_active = 1
          AND status IN ('pendiente', 'asignada', 'en_progreso')
    """, [str(data.operation_id)])
    if not op:
        raise HTTPException(
            status_code=404,
            detail="Operacion no encontrada o en estado terminal"
        )

    updates = []
    params = []

    if data.new_machine_id is not None:
        machine = db.execute_query(
            "SELECT id FROM master.machines WHERE id = ? AND is_active = 1",
            [str(data.new_machine_id)]
        )
        if not machine:
            raise HTTPException(status_code=404, detail="Maquina no encontrada")
        updates.append("machine_id = ?")
        params.append(str(data.new_machine_id))

    if data.new_operator_id is not None:
        staff = db.execute_query(
            "SELECT id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
            [str(data.new_operator_id)]
        )
        if not staff:
            raise HTTPException(status_code=404, detail="Operador no encontrado")
        updates.append("assigned_operator_id = ?")
        params.append(str(data.new_operator_id))

    if data.new_sequence is not None:
        updates.append("sequence_order = ?")
        params.append(data.new_sequence)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin cambios para aplicar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(user["staff_id"])
    params.append(str(data.operation_id))

    sql = f"""
        UPDATE maintenance.work_order_operations
        SET {', '.join(updates)}
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, params)

    logger.info(
        "Kanban reorder: op=%s machine=%s operator=%s seq=%s por %s",
        data.operation_id, data.new_machine_id, data.new_operator_id,
        data.new_sequence, user["staff_id"],
    )
    return {"message": "Operacion reordenada", "operation_id": str(data.operation_id)}
