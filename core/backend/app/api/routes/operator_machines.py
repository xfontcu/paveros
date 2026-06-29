"""Rutas API para Multi-Machine Operator Control — PaverBD Migration 109

Tracks when one operator manages 2+ machines simultaneously.
Roles: primary (active work), monitoring (CNC autonomous), secondary (helping).
Capacity rules per machine category prevent overloading.

Experto #7  (Resp. Produccion): seguimiento operarios multi-maquina.
Experto #20 (Prensista Senior): control de asignaciones en planta.

Endpoints:
  - GET  /operator-machines/current                   → All current assignments
  - GET  /operator-machines/operator/{operator_id}     → Assignments for one operator
  - GET  /operator-machines/machine/{machine_id}       → Who is on this machine
  - POST /operator-machines/assign                     → Assign operator (calls SP)
  - POST /operator-machines/end                        → End assignment (calls SP)
  - GET  /operator-machines/capacity-rules             → List capacity rules
  - PUT  /operator-machines/capacity-rules/{rule_id}   → Update capacity rule
  - GET  /operator-machines/history                    → Past sessions with filters
  - GET  /operator-machines/cost-report                → Labor cost allocation report
"""
import logging
from datetime import datetime
from typing import Any, List, Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Pydantic Schemas ──────────────────────────────────────────────

class AssignOperatorRequest(BaseModel):
    operator_id: UUID
    machine_id: UUID
    role: str = Field(default='primary', pattern='^(primary|monitoring|secondary)$')
    wo_id: Optional[UUID] = None
    of_id: Optional[UUID] = None
    run_id: Optional[UUID] = None
    company_id: Optional[Any] = None

class EndSessionRequest(BaseModel):
    session_id: Optional[UUID] = None
    operator_id: Optional[UUID] = None
    machine_id: Optional[UUID] = None

class UpdateCapacityRuleRequest(BaseModel):
    max_machines_per_operator: Optional[int] = Field(None, ge=1, le=10)
    allows_monitoring: Optional[bool] = None
    default_monitoring_allocation_pct: Optional[float] = Field(None, ge=0, le=100)
    default_primary_allocation_pct: Optional[float] = Field(None, ge=0, le=100)
    notes: Optional[str] = None
    is_active: Optional[bool] = None

# ── Helpers ───────────────────────────────────────────────────────

@catch_api_errors
def _serialize_rows(rows: list) -> list:
    """Convert UUID/datetime objects to strings for JSON serialization."""
    result = []
    for row in rows:
        r = {}
        for k, v in row.items():
            if isinstance(v, datetime):
                r[k] = v.isoformat()
            elif hasattr(v, 'hex'):  # UUID
                r[k] = str(v)
            else:
                r[k] = v
        result.append(r)
    return result

# ── GET /operator-machines/current ────────────────────────────────

@router.get("/current")
@catch_api_errors
async def get_current_assignments(
    db: Database = Depends(get_db),
    _user: dict = Depends(get_current_user),
):
    """All current operator-machine assignments (real-time view)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(_user, "")
    rows = db.execute_query(
        f"SELECT * FROM production.v_operator_current_assignments WHERE {rls_sql} ORDER BY operator_name", rls_params
    )
    return _serialize_rows(rows)

# ── GET /operator-machines/operator/{operator_id} ─────────────────

@router.get("/operator/{operator_id}")
@catch_api_errors
async def get_operator_assignments(
    operator_id: UUID,
    db: Database = Depends(get_db),
    _user: dict = Depends(get_current_user),
):
    """Current active sessions for a specific operator."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(_user, "oms.")
    # Leading comment prevents execute_query from prepending "SET NOCOUNT ON; " as a
    # separate batch statement — pyodbc SQLPrepare fails on batches referencing
    # temporal tables (master.machines has sys_start_time/sys_end_time).
    # With the comment, the SQL is passed as-is (single pure-SELECT statement).
    rows = db.execute_query(
        f"""-- SET NOCOUNT ON (pure-select, no batch wrapper needed)
SELECT oms.id, oms.operator_id, oms.machine_id, oms.role,
               oms.wo_id, oms.of_id, oms.run_id,
               oms.started_at, oms.ended_at, oms.duration_minutes,
               oms.cost_allocation_pct, oms.is_active,
               oms.created_at, oms.company_id,
               m.name AS machine_name, m.machine_category
           FROM production.operator_machine_sessions oms
           INNER JOIN master.machines m ON m.id = oms.machine_id
           WHERE oms.operator_id = ? AND oms.is_active = 1
           AND {rls_sql}
           ORDER BY oms.role, oms.started_at""",
        (str(operator_id), *rls_params)
    )
    return _serialize_rows(rows)

# ── GET /operator-machines/machine/{machine_id} ───────────────────

@router.get("/machine/{machine_id}")
@catch_api_errors
async def get_machine_operators(
    machine_id: UUID,
    db: Database = Depends(get_db),
    _user: dict = Depends(get_current_user),
):
    """Who is currently assigned to this machine."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(_user, "")
    # Leading comment prevents execute_query from prepending "SET NOCOUNT ON; " as a
    # separate batch statement — pyodbc SQLPrepare fails on batches referencing
    # temporal tables (v_machine_operator_status joins master.machines temporal table).
    # With the comment, the SQL is passed as-is (single pure-SELECT statement).
    rows = db.execute_query(
        f"""-- SET NOCOUNT ON (pure-select, no batch wrapper needed)
SELECT machine_id, company_id, machine_name, machine_category,
               operator_id, operator_name, role, occupancy_status
           FROM production.v_machine_operator_status
           WHERE machine_id = ?
           AND {rls_sql}
           ORDER BY role""",
        (str(machine_id), *rls_params)
    )
    return _serialize_rows(rows)

# ── POST /operator-machines/assign ────────────────────────────────

@router.post("/assign")
@handle_api_error
@catch_api_errors
async def assign_operator_to_machine(
    req: AssignOperatorRequest,
    db: Database = Depends(get_db),
    _user: dict = Depends(require_security_level(2)),
):
    """Assign an operator to a machine via stored procedure."""
    rows = db.execute_query(
        """DECLARE @new_id UNIQUEIDENTIFIER;
           EXEC production.sp_assign_operator_to_machine
               @operator_id = ?,
               @machine_id = ?,
               @role = ?,
               @wo_id = ?,
               @of_id = ?,
               @run_id = ?,
               @company_id = ?,
               @new_session_id = @new_id OUTPUT;
           SELECT @new_id AS session_id;""",
        (
            str(req.operator_id),
            str(req.machine_id),
            req.role,
            str(req.wo_id) if req.wo_id else None,
            str(req.of_id) if req.of_id else None,
            str(req.run_id) if req.run_id else None,
            req.company_id,
        )
    )
    if rows:
        session_id = rows[0].get('session_id')
        # Fetch full session record
        session = db.execute_query(
            """SELECT oms.*, m.name AS machine_name, m.machine_category
               FROM production.operator_machine_sessions oms
               INNER JOIN master.machines m ON m.id = oms.machine_id
               WHERE oms.id = ?""",
            (str(session_id),)
        )
        return {"ok": True, "session": _serialize_rows(session)[0] if session else None}
    return {"ok": True, "session": None}

# ── POST /operator-machines/end ───────────────────────────────────

@router.post("/end")
@handle_api_error
@catch_api_errors
async def end_operator_session(
    req: EndSessionRequest,
    db: Database = Depends(get_db),
    _user: dict = Depends(require_security_level(2)),
):
    """End an operator-machine assignment via stored procedure."""
    if not req.session_id and not (req.operator_id and req.machine_id):
        raise HTTPException(
            status_code=400,
            detail="Provide session_id or both operator_id and machine_id"
        )
    rows = db.execute_query(
        """EXEC production.sp_end_operator_session
               @session_id = ?,
               @operator_id = ?,
               @machine_id = ?""",
        (
            str(req.session_id) if req.session_id else None,
            str(req.operator_id) if req.operator_id else None,
            str(req.machine_id) if req.machine_id else None,
        )
    )
    return {"ok": True, "remaining_sessions": _serialize_rows(rows)}

# ── GET /operator-machines/capacity-rules ─────────────────────────

@router.get("/capacity-rules")
@catch_api_errors
async def get_capacity_rules(
    db: Database = Depends(get_db),
    _user: dict = Depends(get_current_user),
):
    """List all capacity rules."""
    rows = db.execute_query(
        """SELECT id, machine_category, max_machines_per_operator, allows_monitoring,
               default_monitoring_allocation_pct, default_primary_allocation_pct, notes,
               is_active, created_at
           FROM production.operator_capacity_rules
           WHERE is_active = 1
           ORDER BY machine_category"""
    )
    return _serialize_rows(rows)

# ── PUT /operator-machines/capacity-rules/{rule_id} ───────────────

@router.put("/capacity-rules/{rule_id}")
@catch_api_errors
async def update_capacity_rule(
    rule_id: UUID,
    req: UpdateCapacityRuleRequest,
    db: Database = Depends(get_db),
    _user: dict = Depends(require_security_level(4)),
):
    """Update a capacity rule (requires level 4+)."""
    sets = []
    params = []

    if req.max_machines_per_operator is not None:
        sets.append("max_machines_per_operator = ?")
        params.append(req.max_machines_per_operator)
    if req.allows_monitoring is not None:
        sets.append("allows_monitoring = ?")
        params.append(1 if req.allows_monitoring else 0)
    if req.default_monitoring_allocation_pct is not None:
        sets.append("default_monitoring_allocation_pct = ?")
        params.append(req.default_monitoring_allocation_pct)
    if req.default_primary_allocation_pct is not None:
        sets.append("default_primary_allocation_pct = ?")
        params.append(req.default_primary_allocation_pct)
    if req.notes is not None:
        sets.append("notes = ?")
        params.append(req.notes)
    if req.is_active is not None:
        sets.append("is_active = ?")
        params.append(1 if req.is_active else 0)

    if not sets:
        raise HTTPException(status_code=400, detail="No fields to update")

    sets.append("updated_at = SYSUTCDATETIME()")
    params.append(str(rule_id))

    affected = db.execute_non_query(
        f"UPDATE production.operator_capacity_rules SET {', '.join(sets)} WHERE id = ?",
        tuple(params)
    )
    if affected == 0:
        raise HTTPException(status_code=404, detail="Capacity rule not found")

    row = db.execute_query(
        """SELECT id, machine_category, max_machines_per_operator, allows_monitoring,
               default_monitoring_allocation_pct, default_primary_allocation_pct, notes,
               is_active, created_at
        FROM production.operator_capacity_rules WHERE id = ?""",
        (str(rule_id),)
    )
    return _serialize_rows(row)[0] if row else {"ok": True}

# ── GET /operator-machines/history ────────────────────────────────

@router.get("/history")
@catch_api_errors
async def get_session_history(
    operator_id: Optional[UUID] = None,
    machine_id: Optional[UUID] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    limit: int = Query(default=100, ge=1, le=1000),
    offset: int = Query(default=0, ge=0),
    db: Database = Depends(get_db),
    _user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(_user, "oms.")
    f"""Past sessions with filters (operator, machine, date range)."""
    where = ["1=1"]
    params: list = []

    if operator_id:
        where.append("oms.operator_id = ?")
        params.append(str(operator_id))
    if machine_id:
        where.append("oms.machine_id = ?")
        params.append(str(machine_id))
    if date_from:
        where.append("oms.started_at >= ?")
        params.append(date_from)
    if date_to:
        where.append("oms.started_at <= ?")
        params.append(date_to)

    sql = f"""
        SELECT oms.*,
               s.first_name + ' ' + s.last_name AS operator_name,
               m.name AS machine_name,
               m.machine_category
        FROM production.operator_machine_sessions oms
        INNER JOIN box00_adn.staff s ON s.id = oms.operator_id
        INNER JOIN master.machines m ON m.id = oms.machine_id
        WHERE {' AND '.join(where)}
        AND {rls_sql}
        ORDER BY oms.started_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, limit])

    rows = db.execute_query(sql, tuple(params))

    # Total count
    count_sql = f"""
        SELECT COUNT(*) FROM production.operator_machine_sessions oms
        WHERE {' AND '.join(where)}
    """
    total = db.execute_scalar(count_sql, tuple(params[:-2] + rls_params)) or 0

    return {
        "items": _serialize_rows(rows),
        "total": total,
        "limit": limit,
        "offset": offset,
    }

# ── GET /operator-machines/cost-report ────────────────────────────

@router.get("/cost-report")
@catch_api_errors
async def get_cost_report(
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    operator_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    _user: dict = Depends(require_security_level(3)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(_user, "oms.")
    f"""Labor cost allocation report — time split across machines."""
    where = ["oms.ended_at IS NOT NULL"]
    params: list = []

    if date_from:
        where.append("oms.started_at >= ?")
        params.append(date_from)
    if date_to:
        where.append("oms.started_at <= ?")
        params.append(date_to)
    if operator_id:
        where.append("oms.operator_id = ?")
        params.append(str(operator_id))

    sql = f"""
        SELECT
            oms.operator_id,
            s.first_name + ' ' + s.last_name AS operator_name,
            oms.machine_id,
            m.name AS machine_name,
            m.machine_category,
            oms.role,
            COUNT(*) AS sessions,
            SUM(oms.duration_minutes) AS total_minutes,
            AVG(oms.cost_allocation_pct) AS avg_allocation_pct,
            SUM(oms.duration_minutes * oms.cost_allocation_pct / 100.0) AS allocated_minutes
        FROM production.operator_machine_sessions oms
        INNER JOIN box00_adn.staff s ON s.id = oms.operator_id
        INNER JOIN master.machines m ON m.id = oms.machine_id
        WHERE {' AND '.join(where)}
        AND {rls_sql}
        GROUP BY oms.operator_id, s.first_name, s.last_name,
                 oms.machine_id, m.name, m.machine_category, oms.role
        ORDER BY operator_name, machine_name
    """
    rows = db.execute_query(sql, tuple(params))
    return _serialize_rows(rows)

# ── GET /operator-machines/machines-available ─────────────────────

@router.get("/machines-available")
@catch_api_errors
async def get_available_machines(
    db: Database = Depends(get_db),
    _user: dict = Depends(get_current_user),
):
    """All active machines with current operator status."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(_user, "")
    rows = db.execute_query(
        f"""SELECT * FROM production.v_machine_operator_status
        WHERE {rls_sql}
           ORDER BY machine_category, machine_name"""
    )
    return _serialize_rows(rows)

# ── GET /operator-machines/operators-on-shift ─────────────────────

@router.get("/operators-on-shift")
@catch_api_errors
async def get_operators_on_shift(
    db: Database = Depends(get_db),
    _user: dict = Depends(get_current_user),
):
    """Get operators currently active (from staff with active status)."""
    rows = db.execute_query(
        """SELECT s.id, s.first_name + ' ' + s.last_name AS name,
                  s.badge_rfid, ISNULL(d.name, 'Unassigned') AS department, s.job_title,
                  ISNULL(a.machine_count, 0) AS machine_count,
                  a.machines_list,
                  a.primary_machine,
                  a.total_allocation_pct
           FROM box00_adn.staff s
           LEFT JOIN box00_adn.departments d ON d.id = s.department_id
           LEFT JOIN production.v_operator_current_assignments a ON a.operator_id = s.id
           WHERE s.is_active = 1
             AND (
               LOWER(d.name) IN ('producción', 'mecanizado', 'matriceria', 'mantenimiento',
                                  'taller', 'fabricación', 'cnc', 'prensas', 'calidad')
               OR d.id IS NULL
             )
           ORDER BY s.first_name, s.last_name"""
    )
    return _serialize_rows(rows)
