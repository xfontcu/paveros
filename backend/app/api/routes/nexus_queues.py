"""
Nexus Queues Router — PaverBD Sprint 3
Colas fractal 3 niveles: Departamento (N1) | Empresa (N2) | Holding (N3)
Expone sp_enqueue_task, sp_get_next_task, sp_detect_bottleneck_and_balance,
sp_consolidate_holding_demand, sp_orchestrate_global y vistas v_queue_health.
"""
import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from typing import Optional
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors
from app.api.schemas.nexus import NexusEnqueueRequest, NexusConsolidateRequest

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Helpers de seguridad ────────────────────────────────────────────────────

def _require_supervisor(user: dict = Depends(get_current_user)) -> dict:
    """Nivel 3+ (supervisor) para operaciones Nexus de empresa/holding."""
    if user.get("security_level", 0) < 3:
        raise HTTPException(403, "Acceso restringido a nivel 3+")
    return user


def _require_director(user: dict = Depends(get_current_user)) -> dict:
    """Nivel 4+ (director) para operaciones holding."""
    if user.get("security_level", 0) < 4:
        raise HTTPException(403, "Acceso restringido a nivel 4+")
    return user


# ══════════════════════════════════════════════════════════════════════════════
# NIVEL 1 — DEPARTAMENTO
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/department/enqueue", status_code=201)
@catch_api_errors
def enqueue_task(
    data: NexusEnqueueRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Encola una tarea en el departamento mediante sp_enqueue_task.

    Cualquier usuario autenticado puede encolar tareas en su departamento.
    Nivel 3+ puede encolar en cualquier departamento de su empresa.
    """
    result = db.execute_query(
        "EXEC nexus.sp_enqueue_task @department_id=?, @task_type=?, @priority=?, "
        "@payload_json=?, @assigned_to=?, @machine_id=?, @created_by=?",
        [
            data.department_id,
            data.task_type,
            data.priority,
            str(data.payload_json) if data.payload_json else None,
            data.assigned_to,
            data.machine_id,
            user["staff_id"],
        ],
    )
    task_id = result[0].get("task_id") if result else None
    logger.info(
        "Tarea encolada dept=%s tipo=%s prioridad=%d por %s",
        data.department_id, data.task_type, data.priority, user["email"],
    )
    return {"task_id": task_id, "enqueued": True}


@router.post("/department/get-next/{department_id}")
@catch_api_errors
def get_next_task(
    department_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Obtiene y reserva la siguiente tarea pendiente de un departamento (FIFO ponderado por prioridad)."""
    result = db.execute_query(
        "EXEC nexus.sp_get_next_task @department_id=?, @worker_id=?",
        [department_id, user["staff_id"]],
    )
    if not result:
        return {"task": None, "message": "Cola vacía"}
    return {"task": result[0]}


@router.get("/department/{department_id}/queue")
@catch_api_errors
def get_department_queue(
    department_id: str,
    limit: int = Query(50, ge=1, le=500),
    status: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Tareas pendientes de un departamento con filtro opcional por status."""
    params: list = [department_id]
    status_filter = ""
    if status:
        status_filter = " AND t.status = ?"
        params.append(status)

    rows = db.execute_query(
        f"""
        SELECT TOP (?) t.id, t.task_type, t.priority, t.status,
               t.assigned_to, t.machine_id, t.created_at,
               DATEDIFF(MINUTE, t.created_at, SYSDATETIME()) AS age_minutes,
               t.payload_json
        FROM nexus.task_queue t
        WHERE t.department_id = ?{status_filter}
          AND t.is_active = 1
        ORDER BY t.priority DESC, t.created_at ASC
        """,
        [limit] + params,
    )
    return rows


# ══════════════════════════════════════════════════════════════════════════════
# NIVEL 2 — EMPRESA
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/company/detect-bottleneck/{company_id}")
@catch_api_errors
def detect_bottleneck(
    company_id: str,
    threshold: int = Query(20, ge=1, le=1000),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_supervisor),
):
    """Detecta cuellos de botella y redistribuye carga entre departamentos de la empresa.

    Llama sp_detect_bottleneck_and_balance con el umbral de tareas indicado.
    """
    result = db.execute_query(
        "EXEC nexus.sp_detect_bottleneck_and_balance @company_id=?, @threshold=?, @triggered_by=?",
        [company_id, threshold, user["staff_id"]],
    )
    logger.info(
        "Bottleneck detect empresa=%s threshold=%d por %s",
        company_id, threshold, user["email"],
    )
    return {"balancing_actions": result or []}


@router.get("/company/{company_id}/queue")
@catch_api_errors
def get_company_queue(
    company_id: str,
    limit: int = Query(100, ge=1, le=500),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_supervisor),
):
    """Vista de cuellos de botella y carga de cola por departamento dentro de la empresa."""
    rows = db.execute_query(
        """
        SELECT d.id AS department_id, d.name AS department_name,
               COUNT(t.id) AS pending_tasks,
               AVG(CAST(t.priority AS FLOAT)) AS avg_priority,
               MAX(DATEDIFF(MINUTE, t.created_at, SYSDATETIME())) AS max_age_minutes,
               SUM(CASE WHEN t.status = 'overdue' THEN 1 ELSE 0 END) AS overdue_count
        FROM box00_adn.departments d
        LEFT JOIN nexus.task_queue t
               ON t.department_id = d.id
              AND t.status IN ('pending','assigned')
              AND t.is_active = 1
        WHERE d.company_id = ? AND d.is_active = 1
        GROUP BY d.id, d.name
        ORDER BY pending_tasks DESC
        """,
        [company_id],
    )
    return rows[:limit]


# ══════════════════════════════════════════════════════════════════════════════
# NIVEL 3 — HOLDING
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/holding/consolidate")
@catch_api_errors
def consolidate_holding(
    data: NexusConsolidateRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_director),
):
    """Consolida demanda de cola a nivel holding mediante sp_consolidate_holding_demand."""
    result = db.execute_query(
        "EXEC nexus.sp_consolidate_holding_demand @company_id=?, @triggered_by=?",
        [data.company_id, user["staff_id"]],
    )
    logger.info("Holding consolidate triggered por %s", user["email"])
    return {"consolidation_result": result or []}


@router.post("/holding/orchestrate")
@catch_api_errors
def orchestrate_global(
    db: Database = Depends(get_db),
    user: dict = Depends(_require_director),
):
    """Orquestación global cross-empresa mediante sp_orchestrate_global."""
    result = db.execute_query(
        "EXEC nexus.sp_orchestrate_global @triggered_by=?",
        [user["staff_id"]],
    )
    logger.info("Holding orchestrate global triggered por %s", user["email"])
    return {"orchestration_result": result or []}


@router.get("/holding/queue")
@catch_api_errors
def get_holding_queue(
    limit: int = Query(200, ge=1, le=1000),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_director),
):
    """Cola priorizada de tareas a nivel holding (cross-empresa)."""
    rows = db.execute_query(
        """
        SELECT TOP (?) t.id, t.task_type, t.priority, t.status,
               t.department_id, d.name AS department_name,
               d.company_id, c.name AS company_name,
               DATEDIFF(MINUTE, t.created_at, SYSDATETIME()) AS age_minutes,
               t.created_at
        FROM nexus.task_queue t
        JOIN box00_adn.departments d ON d.id = t.department_id
        JOIN box00_adn.companies c ON c.id = d.company_id
        WHERE t.status IN ('pending','assigned')
          AND t.is_active = 1
        ORDER BY t.priority DESC, t.created_at ASC
        """,
        [limit],
    )
    return rows


# ══════════════════════════════════════════════════════════════════════════════
# SALUD DE COLAS — v_queue_health
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/queue-health")
@catch_api_errors
def queue_health(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Vista global de salud de las colas Nexus (v_queue_health)."""
    return db.execute_query("SELECT * FROM nexus.v_queue_health")
