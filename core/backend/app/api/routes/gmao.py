"""
GMAO (CMMS) Endpoints — Physical Asset Maintenance
PaverBD -- 2026-04-08

Endpoints for:
- Maintenance schedules CRUD (preventive/predictive)
- MTBF/MTTR metrics
- Die timeline (full lifecycle events)
- Asset register CRUD (ISO 55001)
"""

import logging
from typing import Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from pydantic import BaseModel

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, require_permission
from app.api.error_handler_fixed import catch_api_errors
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/gmao", tags=["GMAO / CMMS"])


# ══════════════════════════════════════════════════════════════════════
# Maintenance Schedules CRUD
# ══════════════════════════════════════════════════════════════════════

class ScheduleCreate(BaseModel):
    schedule_code: str
    description: str
    maintenance_section: str = "general"
    target_type: str = "machine"  # machine, die, instrument
    target_machine_id: Optional[str] = None
    target_die_id: Optional[str] = None
    target_instrument_id: Optional[str] = None
    frequency_type: str = "days"  # days, strokes, hours
    frequency_value: int = 30
    warning_threshold_pct: int = 80
    estimated_minutes: Optional[int] = None
    priority: str = "medium"
    task_type: str = "preventive"
    assigned_to_default: Optional[str] = None
    requires_parts: bool = False
    parts_list: Optional[str] = None


class ScheduleUpdate(BaseModel):
    description: Optional[str] = None
    maintenance_section: Optional[str] = None
    frequency_type: Optional[str] = None
    frequency_value: Optional[int] = None
    warning_threshold_pct: Optional[int] = None
    estimated_minutes: Optional[int] = None
    priority: Optional[str] = None
    assigned_to_default: Optional[str] = None
    requires_parts: Optional[bool] = None
    parts_list: Optional[str] = None
    is_active: Optional[bool] = None


@router.get("/schedules")
@catch_api_errors
def list_schedules(
    section: Optional[str] = None,
    target_type: Optional[str] = None,
    active_only: bool = True,
    limit: int = 100,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """List all maintenance schedules with status."""
    where = []
    params: list = []
    if active_only:
        where.append("ms.is_active = 1")
    if section:
        where.append("ms.maintenance_section = ?")
        params.append(section)
    if target_type:
        where.append("ms.target_type = ?")
        params.append(target_type)
    where_sql = " AND ".join(where) if where else "1=1"
    params = [limit] + params
    return db.execute_query("""
        SELECT TOP(?)
               ms.id, ms.schedule_code, ms.description, ms.maintenance_section,
               ms.target_type, ms.target_machine_id, ms.target_die_id, ms.target_instrument_id,
               ms.frequency_type, ms.frequency_value, ms.warning_threshold_pct,
               ms.estimated_minutes, ms.priority, ms.task_type, ms.assigned_to_default,
               ms.requires_parts, ms.parts_list, ms.is_active,
               ms.created_at, ms.last_executed_at, ms.next_due_at,
               ms.accumulated_strokes_since_last, ms.company_id,
               ms.created_by, ms.modified_at, ms.modified_by, ms.is_demo_data,
               CONVERT(NVARCHAR(18), CONVERT(BINARY(8), ms.row_version), 1) AS row_version,
               m.name AS machine_name,
               d.die_number,
               (s.first_name + ' ' + s.last_name) AS assigned_to_name,
               CASE
                   WHEN ms.frequency_type = 'days' AND ms.next_due_at < GETDATE() THEN 'overdue'
                   WHEN ms.frequency_type = 'days' AND ms.next_due_at < DATEADD(DAY,
                       ms.frequency_value * ms.warning_threshold_pct / 100, ms.last_executed_at) THEN 'warning'
                   WHEN ms.frequency_type = 'strokes' AND ms.accumulated_strokes_since_last >=
                       ms.frequency_value * ms.warning_threshold_pct / 100 THEN 'warning'
                   ELSE 'ok'
               END AS alert_status
        FROM maintenance.maintenance_schedules ms
        LEFT JOIN master.machines m ON m.id = ms.target_machine_id
        LEFT JOIN engineering.dies d ON d.id = ms.target_die_id
        LEFT JOIN box00_adn.staff s ON s.id = ms.assigned_to_default
        WHERE """ + where_sql + """
        ORDER BY
            CASE WHEN ms.next_due_at < GETDATE() THEN 0 ELSE 1 END,
            ms.next_due_at
    """, params)


@router.get("/schedules/{schedule_id}")
@catch_api_errors
def get_schedule(
    schedule_id: int,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Get schedule detail. Incluye ETag para bloqueo optimista."""
    row = db.execute_query(
        "SELECT * FROM maintenance.maintenance_schedules WHERE id = ?",
        [schedule_id])
    if not row:
        raise HTTPException(404, "Programacion no encontrada")
    return set_etag_from_row(response, row[0], lock_column="row_version")


@router.post("/schedules", status_code=201)
@catch_api_errors
def create_schedule(
    data: ScheduleCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Create a new maintenance schedule."""
    VALID_SECTIONS = {"troqueles", "prensas", "desengrase", "cmm", "mecanizado", "general", "instalaciones"}
    VALID_TYPES = {"days", "strokes", "hours"}
    VALID_TARGETS = {"machine", "die", "instrument"}

    if data.maintenance_section not in VALID_SECTIONS:
        raise HTTPException(400, f"Seccion no valida: {', '.join(VALID_SECTIONS)}")
    if data.frequency_type not in VALID_TYPES:
        raise HTTPException(400, f"Tipo frecuencia no valido: {', '.join(VALID_TYPES)}")
    if data.target_type not in VALID_TARGETS:
        raise HTTPException(400, f"Tipo target no valido: {', '.join(VALID_TARGETS)}")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.maintenance_schedules
            (schedule_code, description, maintenance_section, target_type,
             target_machine_id, target_die_id, target_instrument_id,
             frequency_type, frequency_value, warning_threshold_pct,
             estimated_minutes, priority, task_type, assigned_to_default,
             requires_parts, parts_list, company_id, next_due_at)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                DATEADD(DAY, ?, GETDATE()))
                SELECT id FROM @tmp;
    """, [data.schedule_code, data.description, data.maintenance_section,
          data.target_type, data.target_machine_id, data.target_die_id,
          data.target_instrument_id, data.frequency_type, data.frequency_value,
          data.warning_threshold_pct, data.estimated_minutes, data.priority,
          data.task_type, data.assigned_to_default,
          1 if data.requires_parts else 0, data.parts_list,
          current_user.get("company_id", 10), data.frequency_value])

    return {"id": result[0]["id"], "message": "Programacion creada"}


@router.put("/schedules/{schedule_id}")
@catch_api_errors
def update_schedule(
    schedule_id: int,
    data: ScheduleUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Actualizar programacion de mantenimiento.

    Soporta bloqueo optimista via If-Match / ETag (ADR-014).
    Si se envia If-Match y no coincide con el token actual en BD, retorna 409.
    Si no se envia If-Match, se permite la actualizacion con warning en log.
    """
    # Bloqueo optimista: validar If-Match antes de ejecutar el UPDATE
    validate_if_match_for(request, db, "maintenance.maintenance_schedules", str(schedule_id))

    existing = db.execute_query(
        "SELECT id FROM maintenance.maintenance_schedules WHERE id = ?",
        [schedule_id])
    if not existing:
        raise HTTPException(404, "Programacion no encontrada")

    updates = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        if value is not None:
            if field == "is_active":
                updates.append(f"{field} = ?")
                params.append(1 if value else 0)
            elif field == "requires_parts":
                updates.append(f"{field} = ?")
                params.append(1 if value else 0)
            else:
                updates.append(f"{field} = ?")
                params.append(value)

    if not updates:
        return {"message": "Nada que actualizar"}

    params.append(schedule_id)
    db.execute_non_query(
        f"UPDATE maintenance.maintenance_schedules SET {', '.join(updates)} WHERE id = ?",
        tuple(params))
    return {"message": "Programacion actualizada"}


@router.delete("/schedules/{schedule_id}")
@catch_api_errors
def deactivate_schedule(
    schedule_id: int,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Soft-delete a schedule."""
    db.execute_non_query(
        "UPDATE maintenance.maintenance_schedules SET is_active = 0 WHERE id = ?",
        (schedule_id,))
    return {"message": "Programacion desactivada"}


# ══════════════════════════════════════════════════════════════════════
# MTBF / MTTR Metrics
# ══════════════════════════════════════════════════════════════════════

@router.get("/mtbf-mttr")
@catch_api_errors
def get_mtbf_mttr(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Get MTBF and MTTR metrics from the pre-calculated view."""
    return db.execute_query("""
        SELECT * FROM maintenance.v_mtbf_mttr
        ORDER BY mtbf_hours ASC
    """)


@router.get("/mtbf-mttr/summary")
@catch_api_errors
def get_mtbf_mttr_summary(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Get aggregated MTBF/MTTR summary."""
    return db.execute_query("""
        SELECT
            COUNT(*) AS total_assets,
            AVG(mtbf_hours) AS avg_mtbf_hours,
            AVG(mttr_hours) AS avg_mttr_hours,
            MIN(mtbf_hours) AS min_mtbf_hours,
            MAX(mtbf_hours) AS max_mtbf_hours,
            SUM(CASE WHEN mtbf_hours < 100 THEN 1 ELSE 0 END) AS critical_count,
            SUM(CASE WHEN mtbf_hours BETWEEN 100 AND 500 THEN 1 ELSE 0 END) AS warning_count,
            SUM(CASE WHEN mtbf_hours > 500 THEN 1 ELSE 0 END) AS healthy_count
        FROM maintenance.v_mtbf_mttr
    """)


# ══════════════════════════════════════════════════════════════════════
# Die Timeline (Full lifecycle events)
# ══════════════════════════════════════════════════════════════════════

@router.get("/die-timeline/{die_id}")
@catch_api_errors
def get_die_timeline(
    die_id: UUID,
    limit: int = 100,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Get complete timeline of events for a die.

    Combines: work orders, component actions, production runs, incidents.
    """
    die = db.execute_query(
        "SELECT die_number, status, total_strokes_lifetime FROM engineering.dies WHERE id = ?",
        [str(die_id)])
    if not die:
        raise HTTPException(404, "Troquel no encontrado")

    # Work Orders
    work_orders = db.execute_query("""
        SELECT TOP(?) 'work_order' AS event_type,
               wo.id AS event_id, wo.wo_number AS event_code,
               wo.description, wo.status,
               wo.started_at AS event_date,
               wo.completed_at,
               wo.total_cost AS cost_eur,
               (s.first_name + ' ' + s.last_name) AS assigned_to,
               wo.priority
        FROM maintenance.work_orders wo
        LEFT JOIN box00_adn.staff s ON s.id = wo.assigned_to
        WHERE wo.die_id = ? AND wo.is_active = 1
        ORDER BY COALESCE(wo.started_at, wo.created_at) DESC
    """, [limit, str(die_id)])

    # Component lifecycle actions
    component_actions = db.execute_query("""
        SELECT TOP(?) 'component_action' AS event_type,
               woc.id AS event_id,
               dc.position_code AS event_code,
               woc.action_type AS description,
               woc.action_type AS status,
               woc.created_at AS event_date,
               NULL AS completed_at,
               NULL AS cost_eur,
               (s.first_name + ' ' + s.last_name) AS assigned_to,
               dc.component_category AS priority
        FROM maintenance.work_order_components woc
        JOIN maintenance.work_orders wo ON wo.id = woc.work_order_id
        JOIN engineering.die_components dc ON dc.id = woc.component_def_id
        LEFT JOIN box00_adn.staff s ON s.id = woc.created_by
        WHERE wo.die_id = ? AND woc.is_active = 1
        ORDER BY woc.created_at DESC
    """, [limit, str(die_id)])

    # Incidents
    incidents = db.execute_query("""
        SELECT TOP(?) 'incident' AS event_type,
               i.id AS event_id,
               'INC-' + CAST(i.id AS VARCHAR) AS event_code,
               i.description,
               i.severity AS status,
               i.detected_at AS event_date,
               i.resolved_at AS completed_at,
               i.cost_impact AS cost_eur,
               (s.first_name + ' ' + s.last_name) AS assigned_to,
               i.severity AS priority
        FROM maintenance.of_incidents i
        LEFT JOIN box00_adn.staff s ON s.id = i.detected_by
        WHERE i.die_id = ?
        ORDER BY i.detected_at DESC
    """, [limit, str(die_id)])

    # Combine and sort
    all_events = work_orders + component_actions + incidents
    all_events.sort(key=lambda e: str(e.get("event_date") or ""), reverse=True)

    # Summary stats
    total_ots = len([e for e in all_events if e["event_type"] == "work_order"])
    total_grinds = len([e for e in all_events
                        if e["event_type"] == "component_action"
                        and e.get("description") == "ground"])
    total_cost = sum(float(e.get("cost_eur") or 0) for e in all_events)

    return {
        "die_id": str(die_id),
        "die_number": die[0]["die_number"],
        "die_status": die[0]["status"],
        "total_strokes": die[0].get("total_strokes_lifetime", 0),
        "summary": {
            "total_events": len(all_events),
            "total_work_orders": total_ots,
            "total_grinds": total_grinds,
            "total_cost_eur": round(total_cost, 2),
        },
        "events": all_events[:limit],
    }


# ══════════════════════════════════════════════════════════════════════
# Asset Register CRUD (ISO 55001) - complementa isa95_vda.py
# ══════════════════════════════════════════════════════════════════════

class AssetCreate(BaseModel):
    asset_code: str
    asset_name: str
    asset_class: str = "machine"
    location: Optional[str] = None
    criticality: str = "medium"
    replacement_value_eur: Optional[float] = None
    installation_date: Optional[str] = None
    expected_life_years: Optional[int] = None


class AssetUpdate(BaseModel):
    asset_name: Optional[str] = None
    location: Optional[str] = None
    criticality: Optional[str] = None
    condition_grade: Optional[str] = None
    replacement_value_eur: Optional[float] = None
    expected_life_years: Optional[int] = None


@router.get("/assets")
@catch_api_errors
def list_assets(
    asset_class: Optional[str] = None,
    criticality: Optional[str] = None,
    limit: int = 200,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """List all assets with condition info."""
    where = ["ar.is_active = 1"]
    params: list = []
    if asset_class:
        where.append("ar.asset_class = ?")
        params.append(asset_class)
    if criticality:
        where.append("ar.criticality = ?")
        params.append(criticality)
    params = [limit] + params
    return db.execute_query("""
        SELECT TOP(?) ar.*,
               DATEDIFF(DAY, GETDATE(), ar.next_assessment_date) AS days_to_assessment
        FROM maintenance.asset_register ar
        WHERE """ + ' AND '.join(where) + """
        ORDER BY
            CASE ar.criticality WHEN 'critical' THEN 1 WHEN 'high' THEN 2
                WHEN 'medium' THEN 3 ELSE 4 END,
            ar.asset_name
    """, params)


@router.post("/assets", status_code=201)
@catch_api_errors
def create_asset(
    data: AssetCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Register a new asset."""
    VALID_CRITICALITIES = {"critical", "high", "medium", "low"}
    if data.criticality not in VALID_CRITICALITIES:
        raise HTTPException(400, f"Criticidad no valida: {', '.join(VALID_CRITICALITIES)}")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.asset_register
            (asset_code, asset_name, asset_class, location, criticality,
             replacement_value_eur, installation_date, expected_life_years,
             company_id)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [data.asset_code, data.asset_name, data.asset_class,
          data.location, data.criticality, data.replacement_value_eur,
          data.installation_date, data.expected_life_years,
          current_user.get("company_id", 10)])
    return {"id": result[0]["id"], "message": "Activo registrado"}


@router.put("/assets/{asset_id}")
@catch_api_errors
def update_asset(
    asset_id: int,
    data: AssetUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Update asset info."""
    updates = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        if value is not None:
            updates.append(f"{field} = ?")
            params.append(value)
    if not updates:
        return {"message": "Nada que actualizar"}
    updates.append("updated_at = SYSDATETIME()")
    params.append(asset_id)
    db.execute_non_query(
        f"UPDATE maintenance.asset_register SET {', '.join(updates)} WHERE id = ?",
        tuple(params))
    return {"message": "Activo actualizado"}


# ══════════════════════════════════════════════════════════════════════
# OEE Integration trigger for maintenance
# ══════════════════════════════════════════════════════════════════════

@router.get("/oee-maintenance-alerts")
@catch_api_errors
def get_oee_maintenance_alerts(
    threshold: float = 65.0,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Get machines where OEE is below threshold — candidates for preventive maintenance."""
    return db.execute_query("""
        SELECT TOP(20)
            ds.machine_id, m.name AS machine_name,
            AVG(ds.oee_pct) AS avg_oee_7d,
            COUNT(*) AS days_measured,
            MIN(ds.oee_pct) AS min_oee,
            MAX(ds.oee_pct) AS max_oee
        FROM telemetry.oee_daily_summaries ds
        JOIN master.machines m ON m.id = ds.machine_id
        WHERE ds.summary_date >= DATEADD(DAY, -7, GETDATE())
        GROUP BY ds.machine_id, m.name
        HAVING AVG(ds.oee_pct) < ?
        ORDER BY AVG(ds.oee_pct) ASC
    """, [threshold])


# ══════════════════════════════════════════════════════════════════════
# Component Instances Warehouse View
# ══════════════════════════════════════════════════════════════════════

@router.get("/warehouse-instances")
@catch_api_errors
def list_warehouse_instances(
    status: Optional[str] = None,
    die_id: Optional[str] = None,
    limit: int = 100,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """List all component instances with their current status — warehouse view."""
    where = ["ci.is_active = 1"]
    params: list = []
    if status:
        where.append("ci.status = ?")
        params.append(status)
    if die_id:
        where.append("dc.die_id = ?")
        params.append(die_id)
    params = [limit] + params
    return db.execute_query("""
        SELECT TOP(?) ci.id, ci.barcode_id, ci.manufacturing_batch AS lot_code,
               ci.status, ci.regrind_count,
               dc.position_code, dc.component_category,
               dc.max_regrind_cycles,
               dc.nominal_length_mm, ci.current_length_mm,
               d.die_number, d.id AS die_id,
               m.name AS material_name,
               ci.location_id AS location,
               ci.created_at AS manufactured_at,
               CASE WHEN dc.max_regrind_cycles > 0
                    THEN CAST(ci.regrind_count AS FLOAT) / dc.max_regrind_cycles * 100
                    ELSE 0 END AS life_used_pct
        FROM engineering.component_instances ci
        JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN master.materials m ON m.id = dc.material_id
        WHERE """ + ' AND '.join(where) + """
        ORDER BY d.die_number, dc.position_code, ci.manufacturing_batch
    """, params)
