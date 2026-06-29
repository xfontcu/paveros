"""
Digital Thread Router — PaverBD (Migración 039)
Endpoints para Digital Thread, Production Capabilities, Performance Matrix,
Shift Handovers, Process Parameters y Performance Monitoring.
"""
import logging
from typing import Any, Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from app.database import db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ── Pydantic Models ─────────────────────────────────────────────────────────

class DigitalThreadLinkCreate(BaseModel):
    source_schema: str
    source_table: str
    source_id: str
    target_schema: str
    target_table: str
    target_id: str
    link_type: str
    link_metadata: Optional[str] = None
    created_by: Optional[str] = None


class ProductionCapabilityCreate(BaseModel):
    machine_id: str
    capability_type: str
    capability_name: str
    min_value: Optional[float] = None
    max_value: Optional[float] = None
    unit: Optional[str] = None
    company_id: Optional[Any] = None
    notes: Optional[str] = None


class ProductionCapabilityUpdate(BaseModel):
    capability_type: Optional[str] = None
    capability_name: Optional[str] = None
    min_value: Optional[float] = None
    max_value: Optional[float] = None
    unit: Optional[str] = None
    notes: Optional[str] = None
    is_active: Optional[bool] = None


class PerformanceRecordCreate(BaseModel):
    machine_id: str
    product_id: Optional[str] = None
    die_id: Optional[str] = None
    period_year: int
    period_month: int
    planned_qty: Optional[int] = None
    actual_qty: Optional[int] = None
    good_qty: Optional[int] = None
    rejected_qty: Optional[int] = None
    avg_cycle_sec: Optional[float] = None
    oee_pct: Optional[float] = None
    notes: Optional[str] = None


class ShiftHandoverCreate(BaseModel):
    handover_date: str
    shift_from: str
    shift_to: str
    area_name: str
    company_id: Optional[Any] = None
    operator_from: Optional[str] = None
    operator_to: Optional[str] = None
    pending_issues: Optional[str] = None
    completed_tasks: Optional[str] = None
    safety_notes: Optional[str] = None
    quality_notes: Optional[str] = None
    notes: Optional[str] = None


class ProcessParameterCreate(BaseModel):
    machine_id: str
    die_id: Optional[str] = None
    category: str
    param_name: str
    param_value: Optional[str] = None
    min_value: Optional[float] = None
    max_value: Optional[float] = None
    target_value: Optional[float] = None
    unit: Optional[str] = None
    notes: Optional[str] = None


class ProcessParameterUpdate(BaseModel):
    category: Optional[str] = None
    param_name: Optional[str] = None
    param_value: Optional[str] = None
    min_value: Optional[float] = None
    max_value: Optional[float] = None
    target_value: Optional[float] = None
    unit: Optional[str] = None
    notes: Optional[str] = None
    is_active: Optional[bool] = None


# ── Digital Thread Links ────────────────────────────────────────────────────

@router.get("/digital-thread/links")
@catch_api_errors
def list_digital_thread_links(
    source_schema: Optional[str] = Query(None),
    source_table: Optional[str] = Query(None),
    source_id: Optional[str] = Query(None),
    link_type: Optional[str] = Query(None),
    limit: int = Query(100, ge=1, le=1000),
    user: dict = Depends(get_current_user),
):
    """List digital thread links with optional filters."""
    conditions = []
    params = []
    if source_schema:
        conditions.append("source_schema = ?")
        params.append(source_schema)
    if source_table:
        conditions.append("source_table = ?")
        params.append(source_table)
    if source_id:
        conditions.append("source_id = ?")
        params.append(source_id)
    if link_type:
        conditions.append("link_type = ?")
        params.append(link_type)

    where = f"WHERE {' AND '.join(conditions)}" if conditions else ""

    rows = db.execute_query(
        f"""SELECT TOP ({limit}) link_id, source_schema, source_table, source_id,
                target_schema, target_table, target_id,
                link_type, link_metadata, created_by, created_at
            FROM nexus.digital_thread_links
            {where}
            ORDER BY created_at DESC""",
        tuple(params) if params else None
    )
    return {"links": rows, "count": len(rows)}


@router.post("/digital-thread/links")
@handle_api_error
@catch_api_errors
def create_digital_thread_link(body: DigitalThreadLinkCreate, user: dict = Depends(require_permission(2))):
    """Create a new digital thread link between two entities."""
    new_id = db.execute_insert_returning_id(
        """INSERT INTO nexus.digital_thread_links
           (source_schema, source_table, source_id,
            target_schema, target_table, target_id,
            link_type, link_metadata, created_by)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (body.source_schema, body.source_table, body.source_id,
         body.target_schema, body.target_table, body.target_id,
         body.link_type, body.link_metadata, body.created_by)
    )
    return {"id": new_id, "message": "Digital thread link created"}


@router.get("/digital-thread/links/{source_schema}/{source_table}/{source_id}")
@catch_api_errors
def get_entity_links(source_schema: str, source_table: str, source_id: str, user: dict = Depends(get_current_user)):
    """Get all digital thread links for an entity (both as source and target)."""
    # source_id column in nexus.digital_thread_links is INT; a non-integer path
    # param (e.g. a UUID placeholder) would cause a SQL type-conversion error.
    # Validate early and return 404 rather than letting SQL Server raise DataError.
    try:
        source_id_int = int(source_id)
    except (ValueError, TypeError):
        raise HTTPException(status_code=404, detail="Entity not found")

    rows = db.execute_query(
        """SELECT link_id, source_schema, source_table, source_id,
                  target_schema, target_table, target_id,
                  link_type, link_metadata, created_by, created_at
           FROM nexus.digital_thread_links
           WHERE (source_schema = ? AND source_table = ? AND source_id = ?)
              OR (target_schema = ? AND target_table = ? AND target_id = ?)
           ORDER BY created_at DESC""",
        (source_schema, source_table, source_id_int,
         source_schema, source_table, source_id_int)
    )
    return {"links": rows, "count": len(rows)}


@router.get("/digital-thread/graph")
@catch_api_errors
def get_digital_thread_graph(user: dict = Depends(get_current_user)):
    """Get the digital thread graph from the view."""
    rows = db.execute_query("SELECT * FROM nexus.v_digital_thread_graph")
    return {"graph": rows, "count": len(rows)}


# ── Production Capabilities ────────────────────────────────────────────────

@router.get("/digital-thread/capabilities")
@catch_api_errors
def list_capabilities(
    machine_id: Optional[str] = Query(None),
    capability_type: Optional[str] = Query(None),
    company_id: int = Query(20),
    user: dict = Depends(get_current_user),
):
    """List production capabilities with optional filters."""
    rls_sql, rls_params = rls_company_filter(user)
    conditions = [rls_sql]
    params = list(rls_params)
    if machine_id:
        conditions.append("machine_id = ?")
        params.append(machine_id)
    if capability_type:
        conditions.append("capability_type = ?")
        params.append(capability_type)

    where = " AND ".join(conditions)
    rows = db.execute_query(
        f"""SELECT id, machine_id, capability_type, capability_name,
                   min_value, max_value, unit, company_id, notes,
                   is_active, created_at, updated_at
            FROM manufacturing.production_capabilities
            WHERE {where}
            ORDER BY capability_name""",
        tuple(params)
    )
    return {"capabilities": rows, "count": len(rows)}


@router.post("/digital-thread/capabilities")
@handle_api_error
@catch_api_errors
def create_capability(body: ProductionCapabilityCreate, current_user: dict = Depends(require_permission(2))):
    """Create a new production capability."""
    new_id = db.execute_insert_returning_id(
        """INSERT INTO manufacturing.production_capabilities
           (machine_id, capability_type, capability_name,
            min_value, max_value, unit, company_id, notes)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
        (body.machine_id, body.capability_type, body.capability_name,
         body.min_value, body.max_value, body.unit,
         current_user["company_id"], body.notes)
    )
    return {"id": new_id, "message": "Capability created"}


@router.put("/digital-thread/capabilities/{capability_id}")
@catch_api_errors
def update_capability(capability_id: str, body: ProductionCapabilityUpdate, user: dict = Depends(require_permission(2))):
    """Update an existing production capability."""
    updates = []
    params = []
    for field, value in body.dict(exclude_unset=True).items():
        if field == "is_active":
            updates.append(f"{field} = ?")
            params.append(1 if value else 0)
        else:
            updates.append(f"{field} = ?")
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="No fields to update")

    params.append(capability_id)
    affected = db.execute_non_query(
        f"""UPDATE manufacturing.production_capabilities
            SET {', '.join(updates)}
            WHERE id = ?""",
        tuple(params)
    )
    if affected == 0:
        raise HTTPException(status_code=404, detail="Capability not found")
    return {"message": "Capability updated", "affected": affected}


# ── Performance Matrix ──────────────────────────────────────────────────────

@router.get("/digital-thread/performance")
@catch_api_errors
def list_performance(
    machine_id: Optional[str] = Query(None),
    period_year: Optional[int] = Query(None),
    period_month: Optional[int] = Query(None),
    user: dict = Depends(get_current_user),
):
    """List machine-product performance records."""
    conditions = []
    params = []
    if machine_id:
        conditions.append("machine_id = ?")
        params.append(machine_id)
    if period_year:
        conditions.append("period_year = ?")
        params.append(period_year)
    if period_month:
        conditions.append("period_month = ?")
        params.append(period_month)

    where = f"WHERE {' AND '.join(conditions)}" if conditions else ""
    rows = db.execute_query(
        f"""SELECT id, machine_id, product_id, die_id, period_year, period_month,
                   planned_qty, actual_qty, good_qty, rejected_qty,
                   avg_cycle_sec, oee_pct, notes, created_at
            FROM manufacturing.machine_product_performance
            {where}
            ORDER BY period_year DESC, period_month DESC""",
        tuple(params) if params else None
    )
    return {"performance": rows, "count": len(rows)}


@router.post("/digital-thread/performance")
@handle_api_error
@catch_api_errors
def create_performance(body: PerformanceRecordCreate, user: dict = Depends(require_permission(2))):
    """Create or update a performance record."""
    new_id = db.execute_insert_returning_id(
        """INSERT INTO manufacturing.machine_product_performance
           (machine_id, product_id, die_id, period_year, period_month,
            planned_qty, actual_qty, good_qty, rejected_qty,
            avg_cycle_sec, oee_pct, notes)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (body.machine_id, body.product_id, body.die_id,
         body.period_year, body.period_month,
         body.planned_qty, body.actual_qty, body.good_qty,
         body.rejected_qty, body.avg_cycle_sec, body.oee_pct,
         body.notes)
    )
    return {"id": new_id, "message": "Performance record created"}


# ── Shift Handovers ─────────────────────────────────────────────────────────

@router.get("/digital-thread/handovers")
@catch_api_errors
def list_handovers(
    handover_date: Optional[str] = Query(None),
    area_name: Optional[str] = Query(None),
    company_id: int = Query(20),
    user: dict = Depends(get_current_user),
):
    """List shift handovers with optional filters."""
    rls_sql, rls_params = rls_company_filter(user)
    conditions = [rls_sql]
    params = list(rls_params)
    if handover_date:
        conditions.append("handover_date = ?")
        params.append(handover_date)
    if area_name:
        conditions.append("area_name = ?")
        params.append(area_name)

    where = " AND ".join(conditions)
    rows = db.execute_query(
        f"""SELECT id, handover_date, shift_from, shift_to, area_name, company_id,
                   operator_from, operator_to, pending_issues,
                   completed_tasks, safety_notes, quality_notes, notes,
                   acknowledged, acknowledged_at, created_at
            FROM manufacturing.shift_handovers
            WHERE {where}
            ORDER BY handover_date DESC, created_at DESC""",
        tuple(params)
    )
    return {"handovers": rows, "count": len(rows)}


@router.post("/digital-thread/handovers")
@handle_api_error
@catch_api_errors
def create_handover(body: ShiftHandoverCreate, current_user: dict = Depends(require_permission(2))):
    """Create a new shift handover."""
    new_id = db.execute_insert_returning_id(
        """INSERT INTO manufacturing.shift_handovers
           (handover_date, shift_from, shift_to, area_name, company_id,
            operator_from, operator_to, pending_issues,
            completed_tasks, safety_notes, quality_notes, notes)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (body.handover_date, body.shift_from, body.shift_to,
         body.area_name, current_user["company_id"],
         body.operator_from, body.operator_to, body.pending_issues,
         body.completed_tasks, body.safety_notes, body.quality_notes,
         body.notes)
    )
    return {"id": new_id, "message": "Handover created"}


@router.put("/digital-thread/handovers/{handover_id}/acknowledge")
@catch_api_errors
def acknowledge_handover(handover_id: str, user: dict = Depends(require_permission(2))):
    """Acknowledge a shift handover."""
    affected = db.execute_non_query(
        """UPDATE manufacturing.shift_handovers
           SET acknowledged = 1, acknowledged_at = GETDATE()
           WHERE id = ?""",
        (handover_id,)
    )
    if affected == 0:
        raise HTTPException(status_code=404, detail="Handover not found")
    return {"message": "Handover acknowledged", "handover_id": handover_id}


# ── Process Parameters ──────────────────────────────────────────────────────

@router.get("/digital-thread/parameters")
@catch_api_errors
def list_parameters(
    machine_id: Optional[str] = Query(None),
    die_id: Optional[str] = Query(None),
    category: Optional[str] = Query(None),
    user: dict = Depends(get_current_user),
):
    """List process parameters with optional filters."""
    conditions = []
    params = []
    if machine_id:
        conditions.append("machine_id = ?")
        params.append(machine_id)
    if die_id:
        conditions.append("die_id = ?")
        params.append(die_id)
    if category:
        conditions.append("category = ?")
        params.append(category)

    where = f"WHERE {' AND '.join(conditions)}" if conditions else ""
    rows = db.execute_query(
        f"""SELECT id, machine_id, die_id, category, param_name, param_value,
                   min_value, max_value, target_value, unit, notes,
                   is_active, created_at, updated_at
            FROM manufacturing.process_parameters
            {where}
            ORDER BY category, param_name""",
        tuple(params) if params else None
    )
    return {"parameters": rows, "count": len(rows)}


@router.post("/digital-thread/parameters")
@handle_api_error
@catch_api_errors
def create_parameter(body: ProcessParameterCreate, user: dict = Depends(require_permission(2))):
    """Create a new process parameter."""
    new_id = db.execute_insert_returning_id(
        """INSERT INTO manufacturing.process_parameters
           (machine_id, die_id, category, param_name, param_value,
            min_value, max_value, target_value, unit, notes)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (body.machine_id, body.die_id, body.category,
         body.param_name, body.param_value,
         body.min_value, body.max_value, body.target_value,
         body.unit, body.notes)
    )
    return {"id": new_id, "message": "Parameter created"}


@router.put("/digital-thread/parameters/{param_id}")
@catch_api_errors
def update_parameter(param_id: str, body: ProcessParameterUpdate, user: dict = Depends(require_permission(2))):
    """Update an existing process parameter."""
    updates = []
    params = []
    for field, value in body.dict(exclude_unset=True).items():
        if field == "is_active":
            updates.append(f"{field} = ?")
            params.append(1 if value else 0)
        else:
            updates.append(f"{field} = ?")
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="No fields to update")

    params.append(param_id)
    affected = db.execute_non_query(
        f"""UPDATE manufacturing.process_parameters
            SET {', '.join(updates)}
            WHERE id = ?""",
        tuple(params)
    )
    if affected == 0:
        raise HTTPException(status_code=404, detail="Parameter not found")
    return {"message": "Parameter updated", "affected": affected}


# ── System Views ────────────────────────────────────────────────────────────

@router.get("/digital-thread/system-census")
@catch_api_errors
def get_system_census(user: dict = Depends(get_current_user)):
    """System census from nexus.v_system_census view."""
    rows = db.execute_query("SELECT * FROM nexus.v_system_census")
    return {"census": rows, "count": len(rows)}


@router.get("/digital-thread/schema-summary")
@catch_api_errors
def get_schema_summary(user: dict = Depends(get_current_user)):
    """Schema summary — tables/views/procedures/triggers per schema."""
    # nexus.v_schema_summary times out due to an expensive correlated
    # IN-subquery on sys.triggers. Use an equivalent inline query that
    # rewrites the triggers JOIN as a simple correlated scalar subquery,
    # which SQL Server can execute efficiently via index seeks.
    rows = db.execute_query(
        """SELECT
               s.name AS schema_name,
               COUNT(DISTINCT t.object_id) AS tables,
               COUNT(DISTINCT v.object_id) AS views,
               COUNT(DISTINCT p.object_id) AS procedures,
               (SELECT COUNT(*)
                FROM sys.triggers tr
                INNER JOIN sys.tables tt ON tr.parent_id = tt.object_id
                WHERE tt.schema_id = s.schema_id) AS triggers
           FROM sys.schemas s
           LEFT JOIN sys.tables t ON t.schema_id = s.schema_id
           LEFT JOIN sys.views v
               ON v.schema_id = s.schema_id AND v.is_ms_shipped = 0
           LEFT JOIN sys.procedures p
               ON p.schema_id = s.schema_id AND p.is_ms_shipped = 0
           WHERE s.schema_id > 4 AND s.schema_id < 16384
           GROUP BY s.name, s.schema_id
           HAVING COUNT(DISTINCT t.object_id) > 0
               OR COUNT(DISTINCT v.object_id) > 0
               OR COUNT(DISTINCT p.object_id) > 0
           ORDER BY s.name"""
    )
    return {"schemas": rows, "count": len(rows)}


# ── Performance Monitoring ──────────────────────────────────────────────────

@router.get("/digital-thread/expensive-queries")
@catch_api_errors
def get_expensive_queries(user: dict = Depends(require_permission(3))):
    """Top expensive queries from nexus.v_top_expensive_queries view."""
    rows = db.execute_query("SELECT * FROM nexus.v_top_expensive_queries")
    return {"queries": rows, "count": len(rows)}


@router.get("/digital-thread/index-usage")
@catch_api_errors
def get_index_usage(user: dict = Depends(require_permission(3))):
    """Index usage statistics from nexus.v_index_usage_stats view."""
    rows = db.execute_query("SELECT * FROM nexus.v_index_usage_stats")
    return {"indexes": rows, "count": len(rows)}


@router.get("/digital-thread/compression")
@catch_api_errors
def get_compression_status(user: dict = Depends(require_permission(3))):
    """Compression status from nexus.v_compression_status view."""
    rows = db.execute_query("SELECT * FROM nexus.v_compression_status")
    return {"compression": rows, "count": len(rows)}


@router.get("/digital-thread/wait-stats")
@catch_api_errors
def get_wait_stats(user: dict = Depends(require_permission(3))):
    """Wait stats summary from nexus.v_wait_stats_summary view."""
    rows = db.execute_query("SELECT * FROM nexus.v_wait_stats_summary")
    return {"wait_stats": rows, "count": len(rows)}


@router.get("/digital-thread/security-posture")
@catch_api_errors
def get_security_posture(user: dict = Depends(require_permission(4))):
    """Security posture from dome_sec.v_security_posture view."""
    rows = db.execute_query("SELECT * FROM dome_sec.v_security_posture")
    return {"security_posture": rows, "count": len(rows)}
