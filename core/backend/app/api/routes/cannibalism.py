"""
Component Cannibalism API — PaverBD Migration 132
Emergency component transfers between dies.
L3+ authorization required.
"""
import logging
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

class CannibalismCreate(BaseModel):
    source_die_id: str
    source_position: str
    source_spare_id: Optional[str] = None
    target_die_id: str
    target_position: str
    reason: str
    urgency: str = "alta"
    source_die_status_before: Optional[str] = None
    source_die_impact: Optional[str] = None
    estimated_replacement_date: Optional[str] = None

class CannibalismResolve(BaseModel):
    replacement_wo_id: Optional[str] = None
    resolution_notes: Optional[str] = None

# -------------------------------------------------------------------
# GET /cannibalism — List all cannibalism events
# -------------------------------------------------------------------
@router.get("/")
@handle_api_error
@catch_api_errors
async def list_cannibalisms(
    resolved: Optional[bool] = Query(None, description="Filter by resolved status"),
    source_die_id: Optional[str] = None,
    target_die_id: Optional[str] = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List all cannibalism events with die names."""
    conditions = ["cc.is_active = 1"]
    params = []

    # RLS: company_id filter.
    # NOTE: maintenance.component_cannibalism has NO company_id column in
    # PaverBD_STAGING. Company scoping is derived from the source die
    # (engineering.dies sd), which is always JOINed below and DOES expose
    # company_id. Routing the RLS alias to "sd." avoids Msg 207
    # (Invalid column name 'company_id').
    rls_sql, rls_params = rls_company_filter(user, "sd.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if resolved is not None:
        conditions.append("cc.resolved = ?")
        params.append(1 if resolved else 0)
    if source_die_id:
        conditions.append("cc.source_die_id = ?")
        params.append(source_die_id)
    if target_die_id:
        conditions.append("cc.target_die_id = ?")
        params.append(target_die_id)

    where = " AND ".join(conditions)
    sql_cannibalism = (
        "SELECT cc.id, cc.source_die_id, sd.die_number AS source_die_number,"
        " sd.notes AS source_die_desc,"
        " cc.source_position, cc.source_spare_id,"
        " cc.target_die_id, td.die_number AS target_die_number,"
        " td.notes AS target_die_desc,"
        " cc.target_position, cc.reason, cc.urgency,"
        " cc.authorized_by, au.full_name AS authorized_by_name,"
        " cc.source_die_status_before, cc.source_die_impact,"
        " cc.estimated_replacement_date,"
        " cc.replacement_wo_id, cc.resolved, cc.resolved_at,"
        " cc.resolved_by, cc.resolution_notes,"
        " cc.performed_by, pu.full_name AS performed_by_name,"
        " cc.performed_at, cc.created_at"
        " FROM maintenance.component_cannibalism cc"
        " JOIN engineering.dies sd ON sd.id = cc.source_die_id"
        " JOIN engineering.dies td ON td.id = cc.target_die_id"
        " LEFT JOIN auth.users au ON au.id = cc.authorized_by"
        " LEFT JOIN auth.users pu ON pu.id = cc.performed_by"
        " WHERE " + where +
        " ORDER BY cc.created_at DESC"
    )
    rows = db.execute_query(sql_cannibalism, params)
    return rows or []

# -------------------------------------------------------------------
# GET /cannibalism/active — Unresolved cannibalisms
# -------------------------------------------------------------------
@router.get("/active")
@handle_api_error
@catch_api_errors
async def active_cannibalisms(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Unresolved cannibalisms — source dies waiting for replacement."""
    # RLS: company_id filter via source die (sd.) — component_cannibalism
    # has no company_id column in STAGING; scope through engineering.dies sd.
    rls_sql, rls_params = rls_company_filter(user, "sd.")
    rows = db.execute_query("""
        SELECT cc.id, cc.source_die_id, sd.die_number AS source_die_number,
               sd.notes AS source_die_desc,
               cc.source_position, cc.target_die_id,
               td.die_number AS target_die_number,
               td.notes AS target_die_desc,
               cc.target_position, cc.reason, cc.urgency,
               cc.source_die_impact, cc.estimated_replacement_date,
               cc.performed_by, pu.full_name AS performed_by_name,
               cc.performed_at,
               DATEDIFF(DAY, cc.performed_at, SYSUTCDATETIME()) AS days_open
        FROM maintenance.component_cannibalism cc
        JOIN engineering.dies sd ON sd.id = cc.source_die_id
        JOIN engineering.dies td ON td.id = cc.target_die_id
        LEFT JOIN auth.users pu ON pu.id = cc.performed_by
        WHERE cc.resolved = 0 AND cc.is_active = 1
        AND {}
        ORDER BY cc.urgency DESC, cc.performed_at ASC
    """.format(rls_sql), rls_params)
    return rows or []

# -------------------------------------------------------------------
# GET /cannibalism/stats — Summary statistics
# -------------------------------------------------------------------
@router.get("/stats/summary")
@handle_api_error
@catch_api_errors
async def cannibalism_stats(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter via source die (sd.). component_cannibalism has
    # no company_id column in STAGING, so JOIN engineering.dies sd (source die)
    # and scope through sd.company_id. All aggregate columns are aliased to cc.
    rls_sql, rls_params = rls_company_filter(user, "sd.")
    row = db.execute_query("""
        SELECT
            COUNT(*) AS total,
            SUM(CASE WHEN cc.resolved = 0 AND cc.is_active = 1 THEN 1 ELSE 0 END) AS active_count,
            SUM(CASE WHEN cc.resolved = 1 THEN 1 ELSE 0 END) AS resolved_count,
            SUM(CASE WHEN cc.urgency = 'critica' AND cc.resolved = 0 AND cc.is_active = 1 THEN 1 ELSE 0 END) AS critical_count,
            AVG(CASE WHEN cc.resolved = 1 THEN DATEDIFF(DAY, cc.performed_at, cc.resolved_at) END) AS avg_resolution_days
        FROM maintenance.component_cannibalism cc
        JOIN engineering.dies sd ON sd.id = cc.source_die_id
        WHERE cc.is_active = 1
        AND {}
    """.format(rls_sql), rls_params)
    return row[0] if row else {}

# -------------------------------------------------------------------
# GET /cannibalism/{id} — Detail
# -------------------------------------------------------------------
@router.get("/{cannibalism_id}")
@handle_api_error
@catch_api_errors
async def get_cannibalism(
    cannibalism_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get cannibalism detail."""
    # RLS: company_id filter via source die (sd.) — component_cannibalism has
    # no company_id column in STAGING; scope through engineering.dies sd.
    rls_sql, rls_params = rls_company_filter(user, "sd.")
    rows = db.execute_query("""
        SELECT cc.*, sd.die_number AS source_die_number,
               sd.notes AS source_die_desc,
               td.die_number AS target_die_number,
               td.notes AS target_die_desc,
               au.full_name AS authorized_by_name,
               pu.full_name AS performed_by_name,
               ru.full_name AS resolved_by_name
        FROM maintenance.component_cannibalism cc
        JOIN engineering.dies sd ON sd.id = cc.source_die_id
        JOIN engineering.dies td ON td.id = cc.target_die_id
        LEFT JOIN auth.users au ON au.id = cc.authorized_by
        LEFT JOIN auth.users pu ON pu.id = cc.performed_by
        LEFT JOIN auth.users ru ON ru.id = cc.resolved_by
        WHERE cc.id = ? AND cc.is_active = 1
        AND {rls_sql}
    """.format(rls_sql=rls_sql), [cannibalism_id] + rls_params)
    if not rows:
        raise HTTPException(status_code=404, detail="Cannibalism record not found")
    return rows[0]

# -------------------------------------------------------------------
# POST /cannibalism — Register cannibalism (L3+ required)
# -------------------------------------------------------------------
@router.post("/")
@handle_api_error
@catch_api_errors
async def create_cannibalism(
    body: CannibalismCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission("maintenance.write")),
):
    """
    Register a component cannibalism event.
    L3+ authorization required. Validates dies exist and are different.
    """
    # Validate security level
    if user.get("security_level", 0) < 3:
        raise HTTPException(status_code=403, detail="Se requiere nivel L3+ para autorizar canibalismos")

    # Validate dies exist and are different
    if body.source_die_id == body.target_die_id:
        raise HTTPException(status_code=400, detail="El troquel origen y destino deben ser diferentes")

    source = db.execute_query("SELECT id, die_number FROM engineering.dies WHERE id = ?", [body.source_die_id])
    if not source:
        raise HTTPException(status_code=404, detail="Troquel origen no encontrado")

    target = db.execute_query("SELECT id, die_number FROM engineering.dies WHERE id = ?", [body.target_die_id])
    if not target:
        raise HTTPException(status_code=404, detail="Troquel destino no encontrado")

    # Insert cannibalism record
    new_id = db.execute_scalar("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.component_cannibalism
            (source_die_id, source_position, source_spare_id,
             target_die_id, target_position,
             reason, urgency, authorized_by,
             source_die_status_before, source_die_impact,
             estimated_replacement_date,
             performed_by, performed_at)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, SYSUTCDATETIME())
                SELECT id FROM @tmp;
    """, [
        body.source_die_id, body.source_position, body.source_spare_id,
        body.target_die_id, body.target_position,
        body.reason, body.urgency, user.get("staff_id"),
        body.source_die_status_before, body.source_die_impact,
        body.estimated_replacement_date,
        user.get("staff_id"),
    ])

    logger.info(
        "Cannibalism registered: %s -> %s by %s (reason: %s)",
        source[0]["die_number"], target[0]["die_number"],
        user.get("email"), body.reason
    )

    return {
        "id": str(new_id),
        "message": f"Canibalismo registrado: {source[0]['die_number']} -> {target[0]['die_number']}",
    }

# -------------------------------------------------------------------
# POST /cannibalism/{id}/resolve — Mark resolved
# -------------------------------------------------------------------
@router.post("/{cannibalism_id}/resolve")
@handle_api_error
@catch_api_errors
async def resolve_cannibalism(
    cannibalism_id: str,
    body: CannibalismResolve,
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission("maintenance.write")),
):
    """Mark a cannibalism as resolved (replacement fabricated/installed)."""
    existing = db.execute_query(
        "SELECT id, resolved FROM maintenance.component_cannibalism WHERE id = ? AND is_active = 1",
        [cannibalism_id]
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Registro no encontrado")
    if existing[0].get("resolved"):
        raise HTTPException(status_code=400, detail="Ya esta resuelto")

    db.execute_non_query("""
        UPDATE maintenance.component_cannibalism
        SET resolved = 1,
            resolved_at = SYSUTCDATETIME(),
            resolved_by = ?,
            replacement_wo_id = ?,
            resolution_notes = ?
        WHERE id = ?
    """, [
        user.get("staff_id"),
        body.replacement_wo_id,
        body.resolution_notes,
        cannibalism_id,
    ])

    return {"message": "Canibalismo resuelto", "id": cannibalism_id}
