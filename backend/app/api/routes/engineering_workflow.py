"""
Engineering Workflow Router — PaverBD (Migration 106)
Feasibility Studies, Strip Studies, Die Drawings, Die Budgets,
BOM→WO automation, engineering KPIs dashboard.
VISI Import (strip study from WKF files).

~25 endpoints for the complete engineering workflow.
"""
import logging
import os
import io
import zipfile
import tempfile
import defusedxml.ElementTree as ET  # XXE/billion-laughs safe (bandit B314)
from typing import Optional, List
from uuid import UUID
from datetime import datetime

from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.schemas.engineering import (
    FeasibilityUpdate, FeasibilityCreate, StripStudyCreate, StripStudyUpdate,
    DrawingCreate, DrawingUpdate, BudgetUpdate, BomToWoRequest,
    VisiImportManual, MaterialCalcRequest, CamProgramImport, ComponentExtractRequest,
    VisiComponentImport,
)
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.config import settings
from app.api.error_handler import handle_api_error

logger = logging.getLogger(__name__)
router = APIRouter()


# ── Pydantic Models ──────────────────────────────────────────────────



# ── Security: Column Whitelists ──────────────────────────────────────
# SECURITY: Whitelists of allowed column names for dynamic UPDATE SET clauses.
# Even though field names come from Pydantic models (code-defined), defense-in-depth
# prevents SQL injection if models are ever modified to accept arbitrary fields.

_ALLOWED_STRIP_STUDY_COLS = {
    'company_id', 'product_id', 'die_id', 'feasibility_id',
    'material_spec', 'material_thickness', 'strip_width_mm', 'strip_pitch_mm',
    'pieces_per_stroke', 'material_yield_pct', 'development_area_mm2',
    'weight_per_piece_kg', 'scrap_pct', 'notes',
}

_ALLOWED_DRAWING_COLS = {
    'title', 'file_type', 'status', 'has_gdt', 'key_dimensions',
}

_ALLOWED_BUDGET_COLS = {
    'material_cost_eur', 'machining_hours', 'machining_rate_eur_hour',
    'machining_cost_eur', 'heat_treatment_cost_eur', 'coating_cost_eur',
    'other_subcontract_eur', 'purchased_cost_eur', 'assembly_hours',
    'assembly_cost_eur', 'testing_hours', 'testing_cost_eur',
    'margin_pct', 'status',
}

_ALLOWED_FEASIBILITY_COLS = {
    'customer_name', 'part_reference', 'part_description',
    'material_grade', 'material_thickness', 'material_width',
    'annual_volume', 'part_weight_kg', 'feasibility_result',
    'die_type', 'die_stations', 'estimated_force_tons', 'required_press_type',
    'estimated_die_cost_eur', 'estimated_piece_cost_eur', 'estimated_lead_weeks',
    'risks', 'notes', 'status',
}

import re as _re_ew
from app.api.error_handler_fixed import catch_api_errors
_SAFE_COL_RE = _re_ew.compile(r'^[a-zA-Z_][a-zA-Z0-9_]*$')


@catch_api_errors
def _validate_update_field(field: str, allowed: set) -> str:
    """Validate a column name against a whitelist for use in dynamic SQL."""
    if field not in allowed:
        raise HTTPException(400, f"Campo no permitido para actualizacion: {field}")
    # Belt-and-suspenders: also check format even for whitelisted names
    if not _SAFE_COL_RE.match(field):
        raise HTTPException(400, f"Nombre de columna no valido: {field}")
    return field


# ── Helpers ──────────────────────────────────────────────────────────

# SEC-M03: Queries hardcoded por tabla/columna — elimina f-strings SQL con identificadores
_NEXT_CODE_QUERIES = {
    ("feasibility_studies", "study_code"):
        "SELECT TOP 1 study_code FROM engineering.feasibility_studies WHERE study_code LIKE ? ORDER BY study_code DESC",
    ("strip_studies", "study_code"):
        "SELECT TOP 1 study_code FROM engineering.strip_studies WHERE study_code LIKE ? ORDER BY study_code DESC",
    ("die_drawings", "drawing_code"):
        "SELECT TOP 1 drawing_code FROM engineering.die_drawings WHERE drawing_code LIKE ? ORDER BY drawing_code DESC",
}

# Whitelist derivada del dict de queries
_NEXT_CODE_ALLOWED = set(_NEXT_CODE_QUERIES.keys())


@catch_api_errors
def _next_code(db: Database, prefix: str, table: str, col: str) -> str:
    """Generate next sequential code: PREFIX-YYMM-NNN"""
    # SECURITY: Validate table/col against whitelist to prevent SQL injection
    if (table, col) not in _NEXT_CODE_ALLOWED:
        raise ValueError(f"Invalid table/col for _next_code: {table}.{col}")
    ym = datetime.now().strftime("%y%m")
    pattern = f"{prefix}-{ym}-%"
    row = db.execute_query(
        _NEXT_CODE_QUERIES[(table, col)],
        [pattern]
    )
    if row and row[col]:
        try:
            last_num = int(row[col].split("-")[-1])
        except (ValueError, IndexError):
            last_num = 0
        return f"{prefix}-{ym}-{last_num + 1:03d}"
    return f"{prefix}-{ym}-001"


# =====================================================================
# FEASIBILITY STUDIES
# =====================================================================

@router.get("/feasibility")
@handle_api_error
@catch_api_errors
async def list_feasibility_studies(
    company_id: int = Query(1),
    status: Optional[str] = None,
    limit: int = Query(50, le=200),
    offset: int = Query(0, ge=0),
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """List feasibility studies with filters."""
    rls_sql, rls_params = rls_company_filter(_user, "fs.")
    where = f"WHERE fs.is_active = 1 AND {rls_sql}"
    params: list = list(rls_params)
    if status:
        where += " AND fs.status = ?"
        params.append(status)

    total_row = db.execute_query(
        "SELECT COUNT(*) AS total FROM engineering.feasibility_studies fs " + where, params
    )
    total = total_row[0]["total"] if total_row else 0

    sql_feasibility_list = (
        "SELECT fs.*, (s.first_name + N' ' + s.last_name) AS studied_by_name, (sa.first_name + N' ' + sa.last_name) AS approved_by_name"
        " FROM engineering.feasibility_studies fs"
        " LEFT JOIN box00_adn.staff s ON s.id = fs.created_by"
        " LEFT JOIN box00_adn.staff sa ON sa.id = fs.approved_by"
        " " + where +
        " ORDER BY fs.created_at DESC"
        " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    )
    rows = db.execute_query(sql_feasibility_list, params + [offset, limit])
    return {"items": rows, "total": total}


@router.get("/feasibility/{study_id}")
@handle_api_error
@catch_api_errors
async def get_feasibility_study(
    study_id: str,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """Get a single feasibility study by ID."""
    rls_sql, rls_params = rls_company_filter(_user, "fs.")
    sql_fs_detail = (
        "SELECT fs.*, (s.first_name + N' ' + s.last_name) AS studied_by_name, (sa.first_name + N' ' + sa.last_name) AS approved_by_name"
        " FROM engineering.feasibility_studies fs"
        " LEFT JOIN box00_adn.staff s ON s.id = fs.created_by"
        " LEFT JOIN box00_adn.staff sa ON sa.id = fs.approved_by"
        " WHERE fs.id = ? AND fs.is_active = 1 AND " + rls_sql
    )
    row = db.execute_query(sql_fs_detail, [study_id] + rls_params)
    if not row:
        raise HTTPException(404, "Feasibility study not found")
    return row


@router.post("/feasibility")
@handle_api_error
@catch_api_errors
async def create_feasibility_study(
    data: FeasibilityCreate,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """Create a new feasibility study."""
    code = _next_code(db, "EF", "feasibility_studies", "study_code")
    # Get next study_seq
    seq_row = db.execute_query(
        "SELECT ISNULL(MAX(study_seq), 0) + 1 AS next_seq FROM engineering.feasibility_studies WHERE company_id = ?",
        [current_user["company_id"]]
    )
    next_seq = seq_row["next_seq"] if seq_row else 1

    db.execute_non_query("""
        INSERT INTO engineering.feasibility_studies (
            company_id, study_code, study_seq, status, feasibility_result,
            customer_name, part_reference, part_description,
            material_grade, material_thickness, material_width,
            annual_volume, part_weight_kg,
            die_type, die_stations, estimated_force_tons, required_press_type,
            estimated_die_cost_eur, estimated_piece_cost_eur, estimated_lead_weeks,
            risks, notes,
            created_by, created_at, is_active
        ) VALUES (
            ?, ?, ?, 'borrador', ?,
            ?, ?, ?,
            ?, ?, ?,
            ?, ?,
            ?, ?, ?, ?,
            ?, ?, ?,
            ?, ?,
            ?, SYSUTCDATETIME(), 1
        )
    """, [
        current_user["company_id"], code, next_seq, data.feasibility_result,
        data.customer_name, data.part_reference, data.part_description,
        data.material_grade, data.material_thickness, data.material_width,
        data.annual_volume, data.part_weight_kg,
        data.die_type, data.die_stations, data.estimated_force_tons, data.required_press_type,
        data.estimated_die_cost_eur, data.estimated_piece_cost_eur, data.estimated_lead_weeks,
        data.risks, data.notes,
        user.get("id"),
    ])
    return {"study_code": code, "message": "Feasibility study created"}


@router.put("/feasibility/{study_id}")
@handle_api_error
@catch_api_errors
async def update_feasibility_study(
    study_id: str,
    data: FeasibilityUpdate,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """Update a feasibility study."""
    updates = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        col = _validate_update_field(field, _ALLOWED_FEASIBILITY_COLS)
        updates.append(f"{col} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(400, "No fields to update")

    rls_sql, rls_params = rls_company_filter(_user, "")
    updates.append("modified_at = SYSUTCDATETIME()")
    params.append(study_id)
    params.extend(rls_params)
    db.execute_non_query(
        f"UPDATE engineering.feasibility_studies SET {', '.join(updates)} WHERE id = ? AND is_active = 1 AND {rls_sql}",
        params
    )
    return {"message": "Feasibility study updated"}


@router.post("/feasibility/{study_id}/approve")
@handle_api_error
@catch_api_errors
async def approve_feasibility_study(
    study_id: str,
    db: Database = Depends(get_db),
    user=Depends(require_security_level(3)),
):
    """Approve a feasibility study (level 3+)."""
    rls_sql, rls_params = rls_company_filter(user, "")
    db.execute_non_query(
        "UPDATE engineering.feasibility_studies"
        " SET status = 'aprobado', approved_by = ?, approved_at = SYSUTCDATETIME(), modified_at = SYSUTCDATETIME()"
        " WHERE id = ? AND is_active = 1 AND status IN ('en_estudio', 'completado') AND " + rls_sql,
        [user.get("id"), study_id] + rls_params
    )
    return {"message": "Feasibility study approved"}


# =====================================================================
# STRIP STUDIES
# =====================================================================

@router.get("/strip-studies")
@handle_api_error
@catch_api_errors
async def list_strip_studies(
    company_id: int = Query(1),
    die_id: Optional[str] = None,
    limit: int = Query(50, le=200),
    offset: int = Query(0, ge=0),
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """List strip studies."""
    rls_sql, rls_params = rls_company_filter(_user, "ss.")
    where = f"WHERE ss.is_active = 1 AND {rls_sql}"
    params: list = list(rls_params)
    if die_id:
        where += " AND ss.die_id = ?"
        params.append(die_id)

    sql_strip_list = (
        "SELECT ss.*, d.die_number, p.customer_part_number AS product_code"
        " FROM engineering.strip_studies ss"
        " LEFT JOIN engineering.dies d ON d.id = ss.die_id"
        " LEFT JOIN engineering.products p ON p.id = ss.product_id"
        " " + where +
        " ORDER BY ss.created_at DESC"
        " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    )
    rows = db.execute_query(sql_strip_list, params + [offset, limit])
    return {"items": rows}


@router.get("/strip-studies/{study_id}")
@handle_api_error
@catch_api_errors
async def get_strip_study(
    study_id: str,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(_user, "ss.")
    sql_strip_detail = (
        "SELECT ss.*, d.die_number, p.customer_part_number AS product_code"
        " FROM engineering.strip_studies ss"
        " LEFT JOIN engineering.dies d ON d.id = ss.die_id"
        " LEFT JOIN engineering.products p ON p.id = ss.product_id"
        " WHERE ss.id = ? AND ss.is_active = 1 AND " + rls_sql
    )
    row = db.execute_query(sql_strip_detail, [study_id] + rls_params)
    if not row:
        raise HTTPException(404, "Strip study not found")
    return row


@router.post("/strip-studies")
@handle_api_error
@catch_api_errors
async def create_strip_study(
    data: StripStudyCreate,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    code = _next_code(db, "EB", "strip_studies", "study_code")
    db.execute_non_query("""
        INSERT INTO engineering.strip_studies (
            company_id, study_code, product_id, die_id, feasibility_id,
            material_spec, material_thickness, strip_width_mm, strip_pitch_mm,
            pieces_per_stroke, material_yield_pct, development_area_mm2,
            weight_per_piece_kg, scrap_pct, notes,
            created_by, created_at, is_active
        ) VALUES (
            ?, ?, ?, ?, ?,
            ?, ?, ?, ?,
            ?, ?, ?,
            ?, ?, ?,
            ?, SYSUTCDATETIME(), 1
        )
    """, [
        current_user["company_id"], code, data.product_id, data.die_id, data.feasibility_id,
        data.material_spec, data.material_thickness, data.strip_width_mm, data.strip_pitch_mm,
        data.pieces_per_stroke, data.material_yield_pct, data.development_area_mm2,
        data.weight_per_piece_kg, data.scrap_pct, data.notes,
        user.get("id"),
    ])
    return {"study_code": code, "message": "Strip study created"}


@router.put("/strip-studies/{study_id}")
@handle_api_error
@catch_api_errors
async def update_strip_study(
    study_id: str,
    data: StripStudyUpdate,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    updates = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        col = _validate_update_field(field, _ALLOWED_STRIP_STUDY_COLS)
        updates.append(f"{col} = ?")
        params.append(value)
    if not updates:
        raise HTTPException(400, "No fields to update")
    params.append(study_id)
    db.execute_non_query(
        "UPDATE engineering.strip_studies SET " + ", ".join(updates) + " WHERE id = ? AND is_active = 1",
        params
    )
    return {"message": "Strip study updated"}


# =====================================================================
# DIE DRAWINGS
# =====================================================================

@router.get("/drawings")
@handle_api_error
@catch_api_errors
async def list_drawings(
    die_id: Optional[str] = None,
    status: Optional[str] = None,
    company_id: int = Query(1),
    limit: int = Query(50, le=200),
    offset: int = Query(0, ge=0),
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """List die drawings with status view."""
    rls_sql, rls_params = rls_company_filter(_user, "dd.")
    where = f"WHERE dd.is_active = 1 AND {rls_sql}"
    params: list = list(rls_params)
    if die_id:
        where += " AND dd.die_id = ?"
        params.append(die_id)
    if status:
        where += " AND dd.status = ?"
        params.append(status)

    sql_drawings = (
        "SELECT dd.*, d.die_number,"
        " dc.position_code AS component_position,"
        " dc.component_category,"
        " (s.first_name + N' ' + s.last_name) AS approved_by_name"
        " FROM engineering.die_drawings dd"
        " INNER JOIN engineering.dies d ON d.id = dd.die_id"
        " LEFT JOIN engineering.die_components dc ON dc.id = dd.component_def_id"
        " LEFT JOIN box00_adn.staff s ON s.id = dd.approved_by"
        " " + where +
        " ORDER BY dd.created_at DESC"
        " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    )
    rows = db.execute_query(sql_drawings, params + [offset, limit])
    return {"items": rows}


@router.get("/drawings/{drawing_id}")
@handle_api_error
@catch_api_errors
async def get_drawing(
    drawing_id: str,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(_user, "dd.")
    sql_drawing_detail = (
        "SELECT dd.*, d.die_number,"
        " dc.position_code AS component_position, dc.component_category,"
        " (s.first_name + N' ' + s.last_name) AS approved_by_name"
        " FROM engineering.die_drawings dd"
        " INNER JOIN engineering.dies d ON d.id = dd.die_id"
        " LEFT JOIN engineering.die_components dc ON dc.id = dd.component_def_id"
        " LEFT JOIN box00_adn.staff s ON s.id = dd.approved_by"
        " WHERE dd.id = ? AND dd.is_active = 1 AND " + rls_sql
    )
    row = db.execute_query(sql_drawing_detail, [drawing_id] + rls_params)
    if not row:
        raise HTTPException(404, "Drawing not found")
    return row


@router.post("/drawings")
@handle_api_error
@catch_api_errors
async def create_drawing(
    data: DrawingCreate,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """Create a new drawing entry."""
    code = _next_code(db, "PL", "die_drawings", "drawing_code")
    db.execute_non_query("""
        INSERT INTO engineering.die_drawings (
            company_id, die_id, component_def_id, drawing_code, revision, title,
            file_type, status, has_gdt, key_dimensions,
            created_at, modified_at, is_active
        ) VALUES (
            ?, ?, ?, ?, 1, ?,
            ?, 'borrador', ?, ?,
            SYSUTCDATETIME(), SYSUTCDATETIME(), 1
        )
    """, [
        current_user["company_id"], data.die_id, data.component_def_id, code, data.title,
        data.file_type, data.has_gdt, data.key_dimensions,
    ])
    return {"drawing_code": code, "message": "Drawing created"}


@router.put("/drawings/{drawing_id}")
@handle_api_error
@catch_api_errors
async def update_drawing(
    drawing_id: str,
    data: DrawingUpdate,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    updates = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        col = _validate_update_field(field, _ALLOWED_DRAWING_COLS)
        updates.append(f"{col} = ?")
        params.append(value)
    if not updates:
        raise HTTPException(400, "No fields to update")
    updates.append("modified_at = SYSUTCDATETIME()")
    params.append(drawing_id)
    db.execute_non_query(
        "UPDATE engineering.die_drawings SET " + ", ".join(updates) + " WHERE id = ? AND is_active = 1",
        params
    )
    return {"message": "Drawing updated"}


@router.post("/drawings/{drawing_id}/upload")
@handle_api_error
@catch_api_errors
async def upload_drawing_file(
    drawing_id: str,
    file: UploadFile = File(...),
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """Upload a file for a drawing."""
    drawing = db.execute_query(
        "SELECT id, drawing_code FROM engineering.die_drawings WHERE id = ? AND is_active = 1",
        [drawing_id]
    )
    if not drawing:
        raise HTTPException(404, "Drawing not found")

    # Save to storage
    drawings_dir = os.path.join(settings.STORAGE_ROOT, "drawings")
    os.makedirs(drawings_dir, exist_ok=True)

    ext = os.path.splitext(file.filename or "file.pdf")[1]
    filename = f"{drawing['drawing_code']}{ext}"
    file_path = os.path.join(drawings_dir, filename)

    content = await file.read()
    with open(file_path, "wb") as f:
        f.write(content)

    db.execute_non_query(
        "UPDATE engineering.die_drawings SET file_path = ?, modified_at = SYSUTCDATETIME() WHERE id = ?",
        [file_path, drawing_id]
    )
    return {"file_path": file_path, "message": "File uploaded"}


@router.post("/drawings/{drawing_id}/new-revision")
@handle_api_error
@catch_api_errors
async def create_new_revision(
    drawing_id: str,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """Create a new revision of an existing drawing, marking the old one as obsoleto."""
    old = db.execute_query(
        """SELECT id, die_id, component_def_id, drawing_code, revision, title, file_path, file_type,
               status, has_gdt, key_dimensions, approved_by, approved_at, superseded_by,
               created_at, modified_at, is_active, confidentiality_level, company_id
        FROM engineering.die_drawings WHERE id = ? AND is_active = 1""",
        [drawing_id]
    )
    if not old:
        raise HTTPException(404, "Drawing not found")

    new_rev = (old.get("revision") or 1) + 1
    new_code = _next_code(db, "PL", "die_drawings", "drawing_code")
    new_id_row = db.execute_query("SELECT NEWID() AS new_id", [])
    new_id = new_id_row["new_id"] if new_id_row else None

    # Create new revision
    db.execute_non_query("""
        INSERT INTO engineering.die_drawings (
            id, company_id, die_id, component_def_id, drawing_code, revision, title,
            file_type, status, has_gdt, key_dimensions,
            created_at, modified_at, is_active
        ) VALUES (
            ?, ?, ?, ?, ?, ?, ?,
            ?, 'borrador', ?, ?,
            SYSUTCDATETIME(), SYSUTCDATETIME(), 1
        )
    """, [
        new_id, old.get("company_id", 1), old["die_id"], old.get("component_def_id"),
        new_code, new_rev, old["title"],
        old.get("file_type", "pdf"), old.get("has_gdt", False), old.get("key_dimensions"),
    ])

    # Mark old as obsoleto and link
    db.execute_non_query("""
        UPDATE engineering.die_drawings
        SET status = 'obsoleto', superseded_by = ?, modified_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [new_id, drawing_id])

    return {"new_drawing_id": str(new_id), "drawing_code": new_code, "revision": new_rev}


@router.post("/drawings/{drawing_id}/approve")
@handle_api_error
@catch_api_errors
async def approve_drawing(
    drawing_id: str,
    db: Database = Depends(get_db),
    user=Depends(require_security_level(3)),
):
    """Approve a drawing (level 3+)."""
    db.execute_non_query("""
        UPDATE engineering.die_drawings
        SET status = 'aprobado', approved_by = ?, approved_at = SYSUTCDATETIME(), modified_at = SYSUTCDATETIME()
        WHERE id = ? AND is_active = 1 AND status IN ('borrador', 'revision')
    """, [user.get("id"), drawing_id])
    return {"message": "Drawing approved"}


# =====================================================================
# DIE BUDGETS
# =====================================================================

@router.get("/budgets")
@handle_api_error
@catch_api_errors
async def list_budgets(
    die_id: Optional[str] = None,
    company_id: int = Query(1),
    limit: int = Query(50, le=200),
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(_user, "b.")
    where = f"WHERE b.is_active = 1 AND {rls_sql}"
    params: list = list(rls_params)
    if die_id:
        where += " AND b.die_id = ?"
        params.append(die_id)

    sql_budgets = (
        "SELECT b.*, d.die_number"
        " FROM engineering.die_budgets b"
        " INNER JOIN engineering.dies d ON d.id = b.die_id"
        " " + where +
        " ORDER BY b.created_at DESC"
        " OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY"
    )
    rows = db.execute_query(sql_budgets, params + [limit])
    return {"items": rows}


@router.get("/budgets/{budget_id}")
@handle_api_error
@catch_api_errors
async def get_budget(
    budget_id: str,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(_user, "b.")
    sql_budget_detail = (
        "SELECT b.*, d.die_number"
        " FROM engineering.die_budgets b"
        " INNER JOIN engineering.dies d ON d.id = b.die_id"
        " WHERE b.id = ? AND b.is_active = 1 AND " + rls_sql
    )
    row = db.execute_query(sql_budget_detail, [budget_id] + rls_params)
    if not row:
        raise HTTPException(404, "Budget not found")
    return row


@router.post("/budgets/{die_id}/calculate")
@handle_api_error
@catch_api_errors
async def calculate_budget(
    die_id: str,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """Auto-calculate die budget using sp_calculate_die_budget."""
    try:
        result = db.execute_query(
            "EXEC engineering.sp_calculate_die_budget @die_id=?, @created_by=?",
            [die_id, user.get("id")]
        )
        return {"budget": result, "message": "Budget calculated"}
    except Exception as e:
        logger.exception("Budget calculation failed")
        raise HTTPException(500, "Error interno en cálculo de presupuesto")


@router.put("/budgets/{budget_id}")
@handle_api_error
@catch_api_errors
async def update_budget(
    budget_id: str,
    data: BudgetUpdate,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    updates = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        col = _validate_update_field(field, _ALLOWED_BUDGET_COLS)
        updates.append(f"{col} = ?")
        params.append(value)
    if not updates:
        raise HTTPException(400, "No fields to update")
    params.append(budget_id)
    db.execute_non_query(
        "UPDATE engineering.die_budgets SET " + ", ".join(updates) + " WHERE id = ? AND is_active = 1",
        params
    )
    return {"message": "Budget updated"}


@router.post("/budgets/{budget_id}/approve")
@handle_api_error
@catch_api_errors
async def approve_budget(
    budget_id: str,
    db: Database = Depends(get_db),
    user=Depends(require_security_level(3)),
):
    db.execute_non_query("""
        UPDATE engineering.die_budgets
        SET status = 'aprobado', approved_by = ?, approved_at = SYSUTCDATETIME()
        WHERE id = ? AND is_active = 1 AND status = 'borrador'
    """, [user.get("id"), budget_id])
    return {"message": "Budget approved"}


@router.get("/budgets/by-die/{die_id}/latest")
@handle_api_error
@catch_api_errors
async def get_latest_budget_by_die(
    die_id: str,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """Get the latest approved (or most recent) budget for a die.
    Used by quotation editor to auto-fill die cost."""
    row = db.execute_query("""
        SELECT TOP 1 b.*, d.die_number
        FROM engineering.die_budgets b
        INNER JOIN engineering.dies d ON d.id = b.die_id
        WHERE b.die_id = ? AND b.is_active = 1
        ORDER BY
            CASE WHEN b.status = 'aprobado' THEN 0 ELSE 1 END,
            b.created_at DESC
    """, [die_id])
    if not row:
        raise HTTPException(404, "No budget found for this die")
    return row


@router.get("/budgets/{die_id}/comparison")
@handle_api_error
@catch_api_errors
async def budget_comparison(
    die_id: str,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """Get budget vs actual comparison for a die."""
    row = db.execute_query("""
        SELECT * FROM engineering.v_budget_comparison
        WHERE die_id = ?
    """, [die_id])
    return row or {}


# =====================================================================
# BOM → WORK ORDERS
# =====================================================================

@router.get("/bom/{die_id}")
@handle_api_error
@catch_api_errors
async def get_bom_with_templates(
    die_id: str,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """Get BOM for a die with template match info."""
    rows = db.execute_query("""
        SELECT * FROM engineering.v_die_bom_with_templates
        WHERE die_id = ?
        ORDER BY stage_number, position_in_stage
    """, [die_id])
    return {"items": rows}


@router.post("/bom/generate-wos")
@handle_api_error
@catch_api_errors
async def generate_wos_from_bom(
    data: BomToWoRequest,
    db: Database = Depends(get_db),
    user=Depends(require_security_level(2)),
):
    """Generate work orders from die BOM using machining templates."""
    try:
        sched = data.scheduled_date or None
        result = db.execute_query(
            "EXEC engineering.sp_generate_wos_from_bom @die_id=?, @created_by=?, @priority=?, @scheduled_date=?",
            [data.die_id, user.get("id"), data.priority, sched]
        )
        return {"result": result, "message": "Work orders generated from BOM"}
    except Exception as e:
        logger.exception("BOM→WO generation failed")
        raise HTTPException(500, "Error interno en generación de OTs desde BOM")


# =====================================================================
# ENGINEERING DASHBOARD / KPIs
# =====================================================================

@router.get("/workflow/dashboard")
@handle_api_error
@catch_api_errors
async def engineering_workflow_dashboard(
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """Engineering workflow KPIs."""
    rls_sql, rls_params = rls_company_filter(_user, "")
    rls_where = f"AND {rls_sql}" if rls_sql != "1=1" else ""

    sql_fs_kpi = (
        "SELECT"
        " COUNT(*) AS total,"
        " SUM(CASE WHEN status IN ('borrador','en_estudio') THEN 1 ELSE 0 END) AS in_progress,"
        " SUM(CASE WHEN status = 'aprobado' THEN 1 ELSE 0 END) AS approved,"
        " SUM(CASE WHEN feasibility_result = 'factible' THEN 1 ELSE 0 END) AS feasible,"
        " SUM(CASE WHEN feasibility_result = 'no_factible' THEN 1 ELSE 0 END) AS not_feasible"
        " FROM engineering.feasibility_studies"
        " WHERE is_active = 1 " + rls_where
    )
    fs = db.execute_query(sql_fs_kpi, rls_params)

    sql_dw_kpi = (
        "SELECT"
        " COUNT(*) AS total,"
        " SUM(CASE WHEN status = 'borrador' THEN 1 ELSE 0 END) AS draft,"
        " SUM(CASE WHEN status = 'revision' THEN 1 ELSE 0 END) AS in_review,"
        " SUM(CASE WHEN status = 'aprobado' THEN 1 ELSE 0 END) AS approved"
        " FROM engineering.die_drawings"
        " WHERE is_active = 1 " + rls_where
    )
    dw = db.execute_query(sql_dw_kpi, rls_params)

    sql_bg_kpi = (
        "SELECT"
        " COUNT(*) AS total,"
        " SUM(CASE WHEN status = 'borrador' THEN 1 ELSE 0 END) AS draft,"
        " SUM(CASE WHEN status = 'aprobado' THEN 1 ELSE 0 END) AS approved,"
        " AVG(total_eur) AS avg_budget_eur"
        " FROM engineering.die_budgets"
        " WHERE is_active = 1 " + rls_where
    )
    bg = db.execute_query(sql_bg_kpi, rls_params)

    sql_wo_kpi = (
        "SELECT"
        " COUNT(*) AS total_fab_wos,"
        " SUM(CASE WHEN status = 'pendiente' THEN 1 ELSE 0 END) AS pending,"
        " SUM(CASE WHEN status = 'en_proceso' THEN 1 ELSE 0 END) AS in_progress"
        " FROM maintenance.work_orders"
        " WHERE maintenance_type IN ('mecanizado','fabricacion') AND is_active = 1 " + rls_where
    )
    wo = db.execute_query(sql_wo_kpi, rls_params)

    return {
        "feasibility": fs[0] if fs else {},
        "drawings": dw[0] if dw else {},
        "budgets": bg[0] if bg else {},
        "work_orders": wo[0] if wo else {},
    }


# =====================================================================
# VISI STRIP STUDY IMPORT
# =====================================================================

STEEL_DENSITY_G_CM3 = 7.85  # g/cm³ — standard for steel


@catch_api_errors
def _parse_wkf_xml(xml_bytes: bytes) -> dict:
    """
    Parse VISI WKF XML content to extract strip study parameters.
    WKF files can contain XML with strip layout info including dimensions.
    Returns dict with extracted values (may be partial).
    """
    result: dict = {}
    try:
        root = ET.fromstring(xml_bytes)
    except ET.ParseError:
        return result

    # Search for common VISI XML element patterns
    # VISI stores strip data in various element structures
    tag_map = {
        'StripWidth': 'strip_width_mm',
        'strip_width': 'strip_width_mm',
        'Width': 'strip_width_mm',
        'StripPitch': 'strip_pitch_mm',
        'strip_pitch': 'strip_pitch_mm',
        'Pitch': 'strip_pitch_mm',
        'MaterialThickness': 'material_thickness',
        'material_thickness': 'material_thickness',
        'Thickness': 'material_thickness',
        'DevelopmentArea': 'development_area_mm2',
        'development_area': 'development_area_mm2',
        'Area': 'development_area_mm2',
        'MaterialSpec': 'material_spec',
        'material_spec': 'material_spec',
        'Material': 'material_spec',
    }

    # Walk all elements
    for elem in root.iter():
        tag_clean = elem.tag.split('}')[-1] if '}' in elem.tag else elem.tag
        if tag_clean in tag_map and elem.text and elem.text.strip():
            key = tag_map[tag_clean]
            val = elem.text.strip()
            if key != 'material_spec':
                try:
                    result[key] = float(val)
                except ValueError:
                    pass
            else:
                result[key] = val

        # Also check attributes
        for attr_name, attr_val in elem.attrib.items():
            if attr_name in tag_map and attr_val.strip():
                key = tag_map[attr_name]
                if key != 'material_spec':
                    try:
                        result[key] = float(attr_val.strip())
                    except ValueError:
                        pass
                else:
                    result[key] = attr_val.strip()

    return result


@catch_api_errors
def _calculate_strip_metrics(
    strip_width_mm: float,
    strip_pitch_mm: float,
    material_thickness_mm: float,
    development_area_mm2: Optional[float] = None,
    density_g_cm3: float = STEEL_DENSITY_G_CM3,
) -> dict:
    """Calculate yield, weight, scrap from strip dimensions."""
    # Strip area per stroke = strip_width * strip_pitch
    strip_area_mm2 = strip_width_mm * strip_pitch_mm

    # If we have the actual part development area, calculate yield
    if development_area_mm2 and development_area_mm2 > 0:
        material_yield_pct = round((development_area_mm2 / strip_area_mm2) * 100, 2)
        scrap_pct = round(100 - material_yield_pct, 2)
    else:
        # Without dev area, estimate ~65% yield (typical for progressive dies)
        material_yield_pct = 65.0
        scrap_pct = 35.0

    # Weight per piece (from strip area * thickness * density)
    # Volume cm³ = (strip_area_mm2 * thickness_mm) / 1000  (mm³ to cm³ = /1000)
    volume_cm3 = (strip_area_mm2 * material_thickness_mm) / 1000.0
    weight_per_piece_kg = round((volume_cm3 * density_g_cm3) / 1000.0, 4)

    return {
        "material_yield_pct": material_yield_pct,
        "scrap_pct": scrap_pct,
        "weight_per_piece_kg": weight_per_piece_kg,
        "strip_area_mm2": round(strip_area_mm2, 2),
    }


@router.post("/visi-import")
@handle_api_error
@catch_api_errors
async def visi_import_strip_study(
    file: Optional[UploadFile] = File(None),
    company_id: int = Query(1),
    product_id: Optional[str] = Query(None),
    die_id: Optional[str] = Query(None),
    feasibility_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """
    Import strip study from a WKF file (VISI ZIP archive with XML).
    Extracts strip dimensions from XML, calculates material metrics,
    and creates/updates an engineering.strip_studies record.

    If no file is provided, returns 400 — use POST /visi-import/manual for JSON input.
    """
    if not file or not file.filename:
        raise HTTPException(400, "WKF file required. For manual input use POST /visi-import/manual")

    # Read file content
    content = await file.read()
    if len(content) == 0:
        raise HTTPException(400, "Empty file")

    parsed_data: dict = {}

    # Try to open as ZIP (WKF = ZIP archive)
    try:
        with zipfile.ZipFile(io.BytesIO(content)) as zf:
            # Look for XML files inside the ZIP
            xml_files = [n for n in zf.namelist() if n.lower().endswith('.xml')]
            if not xml_files:
                # Try all files — some WKF archives have non-standard extensions
                xml_files = zf.namelist()

            for xml_name in xml_files:
                xml_bytes = zf.read(xml_name)
                data = _parse_wkf_xml(xml_bytes)
                if data:
                    parsed_data.update(data)
                    if 'strip_width_mm' in parsed_data and 'strip_pitch_mm' in parsed_data:
                        break
    except zipfile.BadZipFile:
        # Not a ZIP — try parsing as raw XML
        data = _parse_wkf_xml(content)
        if data:
            parsed_data.update(data)

    # Zero-pad: cualquier campo numérico string con < 4 dígitos
    from app.services.visi_normalizer import normalize_visi_import_dict
    parsed_data = normalize_visi_import_dict(parsed_data)

    # Validate we have minimum required fields
    strip_width = parsed_data.get('strip_width_mm')
    strip_pitch = parsed_data.get('strip_pitch_mm')
    material_thickness = parsed_data.get('material_thickness')

    if not strip_width or not strip_pitch or not material_thickness:
        raise HTTPException(
            422,
            f"Could not extract required fields from WKF. "
            f"Found: {list(parsed_data.keys())}. "
            f"Required: strip_width_mm, strip_pitch_mm, material_thickness. "
            f"Use POST /visi-import/manual for manual entry."
        )

    # Calculate metrics
    dev_area = parsed_data.get('development_area_mm2')
    metrics = _calculate_strip_metrics(strip_width, strip_pitch, material_thickness, dev_area)

    # Generate study code
    code = _next_code(db, "SS", "strip_studies", "study_code")

    # Save the WKF file
    visi_source_path = None
    if file.filename:
        safe_name = file.filename.replace(' ', '_').replace('..', '_')
        dest_dir = os.path.join(settings.STORAGE_ROOT, "strip_studies")
        os.makedirs(dest_dir, exist_ok=True)
        dest_path = os.path.join(dest_dir, f"{code}_{safe_name}")
        with open(dest_path, 'wb') as f:
            f.write(content)
        visi_source_path = dest_path

    # Insert into strip_studies
    db.execute_non_query("""
        INSERT INTO engineering.strip_studies (
            company_id, study_code, product_id, die_id, feasibility_id,
            material_spec, material_thickness, strip_width_mm, strip_pitch_mm,
            pieces_per_stroke, material_yield_pct, development_area_mm2,
            weight_per_piece_kg, scrap_pct, visi_source_file,
            created_by, created_at, is_active
        ) VALUES (
            ?, ?, ?, ?, ?,
            ?, ?, ?, ?,
            1, ?, ?,
            ?, ?, ?,
            ?, SYSUTCDATETIME(), 1
        )
    """, [
        company_id, code,
        product_id, die_id, feasibility_id,
        parsed_data.get('material_spec'),
        material_thickness, strip_width, strip_pitch,
        metrics['material_yield_pct'], dev_area,
        metrics['weight_per_piece_kg'], metrics['scrap_pct'],
        visi_source_path,
        user.get("id"),
    ])

    logger.info("VISI import → strip study %s created (file=%s)", code, file.filename)

    return {
        "study_code": code,
        "extracted_data": parsed_data,
        "calculations": metrics,
        "visi_source_file": visi_source_path,
        "message": "Strip study created from WKF import",
    }


@router.post("/visi-import/manual")
@handle_api_error
@catch_api_errors
async def visi_import_manual(
    data: VisiImportManual,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """
    Create strip study from manual JSON input (fallback when WKF parsing fails).
    Accepts strip dimensions directly and calculates material metrics.
    """
    metrics = _calculate_strip_metrics(
        data.strip_width_mm, data.strip_pitch_mm,
        data.material_thickness, data.development_area_mm2,
    )

    code = _next_code(db, "SS", "strip_studies", "study_code")

    db.execute_non_query("""
        INSERT INTO engineering.strip_studies (
            company_id, study_code, product_id, die_id, feasibility_id,
            material_spec, material_thickness, strip_width_mm, strip_pitch_mm,
            pieces_per_stroke, material_yield_pct, development_area_mm2,
            weight_per_piece_kg, scrap_pct, notes,
            created_by, created_at, is_active
        ) VALUES (
            ?, ?, ?, ?, ?,
            ?, ?, ?, ?,
            ?, ?, ?,
            ?, ?, ?,
            ?, SYSUTCDATETIME(), 1
        )
    """, [
        current_user["company_id"], code,
        data.product_id, data.die_id, data.feasibility_id,
        data.material_spec, data.material_thickness,
        data.strip_width_mm, data.strip_pitch_mm,
        data.pieces_per_stroke, metrics['material_yield_pct'],
        data.development_area_mm2,
        metrics['weight_per_piece_kg'], metrics['scrap_pct'],
        data.notes,
        user.get("id"),
    ])

    logger.info("Manual VISI import → strip study %s created", code)

    return {
        "study_code": code,
        "calculations": metrics,
        "message": "Strip study created from manual input",
    }


@router.get("/visi-import/calculate-material")
@handle_api_error
@catch_api_errors
async def calculate_material_consumption(
    strip_width_mm: float = Query(..., gt=0),
    strip_pitch_mm: float = Query(..., gt=0),
    material_thickness_mm: float = Query(..., gt=0),
    quantity: int = Query(..., gt=0),
    pieces_per_stroke: int = Query(1, ge=1),
    material_price_per_kg: float = Query(0.0, ge=0),
    density_g_cm3: float = Query(STEEL_DENSITY_G_CM3, gt=0),
    _user=Depends(get_current_user),
):
    """
    Calculate total material needed for a production run.
    Given strip dimensions, quantity, and material price,
    returns total kg needed, total cost, yield%, and scrap.
    """
    metrics = _calculate_strip_metrics(
        strip_width_mm, strip_pitch_mm, material_thickness_mm,
        density_g_cm3=density_g_cm3,
    )

    # Total strokes needed
    strokes_needed = -(-quantity // pieces_per_stroke)  # ceiling division

    # Total strip length (mm)
    total_strip_length_mm = strokes_needed * strip_pitch_mm

    # Total strip volume (mm³) → cm³ → weight
    total_volume_cm3 = (strip_width_mm * material_thickness_mm * total_strip_length_mm) / 1000.0
    total_kg_needed = round((total_volume_cm3 * density_g_cm3) / 1000.0, 3)

    # Scrap kg
    scrap_kg = round(total_kg_needed * (metrics['scrap_pct'] / 100.0), 3)

    # Cost
    total_material_cost = round(total_kg_needed * material_price_per_kg, 2)
    cost_per_piece = round(total_material_cost / quantity, 4) if quantity > 0 else 0

    return {
        "strokes_needed": strokes_needed,
        "total_strip_length_mm": round(total_strip_length_mm, 1),
        "total_kg_needed": total_kg_needed,
        "scrap_kg": scrap_kg,
        "yield_pct": metrics['material_yield_pct'],
        "total_material_cost_eur": total_material_cost,
        "cost_per_piece_eur": cost_per_piece,
        "weight_per_piece_kg": metrics['weight_per_piece_kg'],
    }


# =====================================================================
# FEATURE 2: PEW / WorkNC (Hexagon) CAM PROGRAM IMPORT
# =====================================================================

@router.post("/import-cam-program", status_code=201)
@handle_api_error
@catch_api_errors
async def import_cam_program(
    data: CamProgramImport,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """Import a CAM program from WorkNC or PEW (Hexagon).

    Creates or updates a record in maintenance.cnc_programs linked to the die
    and optionally a component. Stores CAM software source and tool list.
    """
    if data.cam_software not in ("worknc", "pew"):
        raise HTTPException(400, "cam_software must be 'worknc' or 'pew'")

    # Verify die exists
    die = db.execute_query(
        "SELECT id, die_number, company_id FROM engineering.dies WHERE id = ? AND is_active = 1",
        [data.die_id]
    )
    if not die:
        raise HTTPException(404, "Troquel no encontrado")

    company_id = die[0].get("company_id", 1)
    die_number = die[0].get("die_number", "")

    # Generate program_number: CAM-{cam_software}-{die_number}-{seq}
    prefix = f"CAM-{data.cam_software.upper()}-{die_number}"
    existing = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.cnc_programs WHERE program_number LIKE ? AND is_active = 1",
        [f"{prefix}%"]
    ) or 0
    program_number = f"{prefix}-{existing + 1:03d}"

    # Store tool_list as JSON string in notes/cutting_strategy
    tool_list_str = ", ".join(data.tool_list) if data.tool_list else None
    full_notes = []
    if data.notes:
        full_notes.append(data.notes)
    if tool_list_str:
        full_notes.append(f"Herramientas: {tool_list_str}")
    if data.source_file_path:
        full_notes.append(f"Archivo fuente: {data.source_file_path}")
    full_notes.append(f"Software CAM: {data.cam_software.upper()}")
    notes_str = " | ".join(full_notes)

    # Check if program already exists for same die + machine_type + name
    existing_prog = db.execute_query("""
        SELECT id FROM maintenance.cnc_programs
        WHERE die_id = ? AND machine_type = ? AND program_number LIKE ?
          AND is_active = 1
    """, [data.die_id, data.machine_type, f"CAM-{data.cam_software.upper()}-{die_number}%"])

    if existing_prog:
        # Update existing
        prog_id = existing_prog[0]["id"]
        db.execute_non_query("""
            UPDATE maintenance.cnc_programs
            SET version_id = ?, cutting_strategy = ?, estimated_cycle_minutes = ?,
                notes = ?, visi_project_ref = ?,
                modified_at = SYSDATETIME(), modified_by = ?
            WHERE id = ? AND is_active = 1
        """, [
            data.version_id, data.cutting_strategy, data.estimated_cycle_minutes,
            notes_str, data.source_file_path,
            user.get("id"), str(prog_id),
        ])
        logger.info("CAM program updated: %s (die=%s, cam=%s)", prog_id, data.die_id, data.cam_software)
        return {"id": str(prog_id), "program_number": program_number, "action": "updated"}
    else:
        # Create new
        result = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, program_number NVARCHAR(50));
            INSERT INTO maintenance.cnc_programs
                (company_id, program_number, die_id, version_id, machine_type,
                 component_def_id, visi_project_ref, cutting_strategy,
                 estimated_cycle_minutes, notes, status, created_by)
            OUTPUT INSERTED.id, INSERTED.program_number INTO @tmp
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'draft', ?)
                    SELECT id, program_number FROM @tmp;
        """, [
            company_id, program_number, data.die_id, data.version_id, data.machine_type,
            data.component_def_id, data.source_file_path, data.cutting_strategy,
            data.estimated_cycle_minutes, notes_str, user.get("id"),
        ])
        new_id = result[0]["id"] if result else None
        logger.info("CAM program imported: %s → %s (cam=%s)", program_number, new_id, data.cam_software)
        return {"id": str(new_id), "program_number": program_number, "action": "created"}


@router.get("/cam-programs/{die_id}")
@handle_api_error
@catch_api_errors
async def list_cam_programs_by_die(
    die_id: str,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """List all CAM programs (CNC programs) for a specific die, including WorkNC/PEW imports."""
    rows = db.execute_query("""
        SELECT p.id, p.program_number, p.die_id, p.version_id, p.machine_type,
               p.status, p.cutting_strategy, p.estimated_cycle_minutes,
               p.notes, p.visi_project_ref AS source_file_path,
               p.created_at, p.modified_at,
               d.die_number,
               CASE WHEN p.program_number LIKE 'CAM-WORKNC%' THEN 'worknc'
                    WHEN p.program_number LIKE 'CAM-PEW%' THEN 'pew'
                    ELSE 'manual' END AS cam_software,
               CONCAT(s.first_name, ' ', s.last_name) AS created_by_name
        FROM maintenance.cnc_programs p
        LEFT JOIN engineering.dies d ON d.id = p.die_id
        LEFT JOIN box00_adn.staff s ON s.id = p.created_by
        WHERE p.die_id = ? AND p.is_active = 1
        ORDER BY p.created_at DESC
    """, [die_id])
    return {"items": rows, "count": len(rows)}


# =====================================================================
# FEATURE 3: STRIP STUDY TIME ESTIMATE + VISUALIZATION
# =====================================================================

# Rate factors by machining phase category (minutes per kg of material)
_MACHINING_RATE_FACTORS = {
    "prep_raw": 2.0,       # Corte sierra
    "rough_mill": 8.0,     # Desbaste CNC
    "finish_mill": 12.0,   # Acabado CNC
    "edm_wire": 15.0,      # EDM hilo
    "edm_sink": 20.0,      # EDM penetracion
    "grinding": 10.0,      # Rectificado
    "heat_treatment": 0.5,  # Tratamiento termico (por kg, externo)
    "fitting": 3.0,        # Ajuste
    "inspection": 1.5,     # Metrologia
    "polishing": 6.0,      # Pulido
    "coating": 0.3,        # Recubrimiento (externo)
}

# Cost rates (EUR/hour) by category
_COST_RATES_EUR_HOUR = {
    "prep_raw": 35.0,
    "rough_mill": 55.0,
    "finish_mill": 65.0,
    "edm_wire": 50.0,
    "edm_sink": 50.0,
    "grinding": 55.0,
    "heat_treatment": 40.0,
    "fitting": 40.0,
    "inspection": 45.0,
    "polishing": 40.0,
    "coating": 30.0,
}


@router.get("/strip-studies/{study_id}/time-estimate")
@handle_api_error
@catch_api_errors
async def strip_study_time_estimate(
    study_id: str,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """Calculate estimated machining time from strip study data.

    Uses: material_kg * rate_factor_per_phase_category * template phases.
    Returns: total_hours, breakdown by phase, material cost, total cost.
    """
    study = db.execute_query("""
        SELECT ss.*, d.die_number, d.id AS die_id_ref
        FROM engineering.strip_studies ss
        LEFT JOIN engineering.dies d ON d.id = ss.die_id
        WHERE ss.id = ? AND ss.is_active = 1
    """, [study_id])
    if not study:
        raise HTTPException(404, "Strip study not found")
    ss = study[0]

    # Get material weight
    weight_kg = float(ss.get("weight_per_piece_kg") or 0)
    if weight_kg <= 0:
        # Estimate from strip dimensions
        thickness = float(ss.get("material_thickness") or 0)
        width = float(ss.get("strip_width_mm") or 0)
        pitch = float(ss.get("strip_pitch_mm") or 0)
        if thickness > 0 and width > 0 and pitch > 0:
            vol_cm3 = (width * thickness * pitch) / 1000.0
            weight_kg = round((vol_cm3 * STEEL_DENSITY_G_CM3) / 1000.0, 4)

    # Get template phases for this die (if available)
    phases = []
    die_id = ss.get("die_id") or ss.get("die_id_ref")
    if die_id:
        phases = db.execute_query("""
            SELECT mtp.phase_name, mtp.phase_type, mtp.estimated_minutes,
                   mtp.machine_category, mtp.is_subcontracted
            FROM engineering.machining_template_phases mtp
            JOIN engineering.machining_templates mt ON mt.id = mtp.template_id
            WHERE mt.is_active = 1 AND mtp.is_active = 1
              AND mt.component_category IN (
                  SELECT DISTINCT dc.component_category
                  FROM engineering.die_components dc
                  WHERE dc.die_id = ?
              )
            ORDER BY mtp.phase_order
        """, [str(die_id)])

    # If no template phases, use default breakdown
    if not phases:
        phases = [
            {"phase_name": "Corte materia prima", "phase_type": "prep_raw", "machine_category": "saw"},
            {"phase_name": "Desbaste CNC", "phase_type": "rough_mill", "machine_category": "cnc_mill"},
            {"phase_name": "Acabado CNC", "phase_type": "finish_mill", "machine_category": "cnc_mill"},
            {"phase_name": "EDM Hilo", "phase_type": "edm_wire", "machine_category": "edm_wire"},
            {"phase_name": "Rectificado", "phase_type": "grinding", "machine_category": "grinder"},
            {"phase_name": "Ajuste", "phase_type": "fitting", "machine_category": "bench"},
            {"phase_name": "Metrologia", "phase_type": "inspection", "machine_category": "cmm"},
        ]

    breakdown = []
    total_minutes = 0
    total_cost = 0

    for phase in phases:
        phase_type = str(phase.get("phase_type") or phase.get("machine_category") or "")
        rate_factor = _MACHINING_RATE_FACTORS.get(phase_type, 5.0)
        cost_rate = _COST_RATES_EUR_HOUR.get(phase_type, 45.0)

        # If template has estimated_minutes, use that; otherwise calc from weight
        est_min = phase.get("estimated_minutes")
        if est_min and float(est_min) > 0:
            minutes = float(est_min)
        else:
            minutes = weight_kg * rate_factor if weight_kg > 0 else rate_factor * 2  # minimum 2x factor

        phase_cost = round((minutes / 60.0) * cost_rate, 2)
        total_minutes += minutes
        total_cost += phase_cost

        breakdown.append({
            "phase_name": phase.get("phase_name", phase_type),
            "phase_type": phase_type,
            "estimated_minutes": round(minutes, 1),
            "estimated_hours": round(minutes / 60.0, 2),
            "rate_factor_min_per_kg": rate_factor,
            "cost_rate_eur_hour": cost_rate,
            "phase_cost_eur": phase_cost,
            "is_subcontracted": bool(phase.get("is_subcontracted")),
        })

    # Material cost estimate
    material_price_per_kg = 2.5  # Default steel price
    material_cost = round(weight_kg * material_price_per_kg, 2)

    return {
        "study_id": study_id,
        "die_number": ss.get("die_number"),
        "weight_per_piece_kg": round(weight_kg, 4),
        "total_hours": round(total_minutes / 60.0, 2),
        "total_minutes": round(total_minutes, 1),
        "total_machining_cost_eur": round(total_cost, 2),
        "material_cost_eur": material_cost,
        "total_cost_eur": round(total_cost + material_cost, 2),
        "breakdown_by_phase": breakdown,
        "phase_count": len(breakdown),
    }


@router.get("/strip-studies/{study_id}/visualization")
@handle_api_error
@catch_api_errors
async def strip_study_visualization(
    study_id: str,
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """Return visualization data for a strip study.

    Includes: strip geometry, material usage chart data, yield analysis,
    cost per piece breakdown.
    """
    study = db.execute_query("""
        SELECT ss.*, d.die_number
        FROM engineering.strip_studies ss
        LEFT JOIN engineering.dies d ON d.id = ss.die_id
        WHERE ss.id = ? AND ss.is_active = 1
    """, [study_id])
    if not study:
        raise HTTPException(404, "Strip study not found")
    ss = study[0]

    strip_width = float(ss.get("strip_width_mm") or 0)
    strip_pitch = float(ss.get("strip_pitch_mm") or 0)
    thickness = float(ss.get("material_thickness") or 0)
    yield_pct = float(ss.get("material_yield_pct") or 0)
    scrap_pct = float(ss.get("scrap_pct") or (100 - yield_pct) if yield_pct else 0)
    dev_area = float(ss.get("development_area_mm2") or 0)
    weight_kg = float(ss.get("weight_per_piece_kg") or 0)
    pieces_per_stroke = int(ss.get("pieces_per_stroke") or 1)

    # Calculate areas
    strip_area = strip_width * strip_pitch if strip_width and strip_pitch else 0
    useful_area = dev_area if dev_area > 0 else (strip_area * yield_pct / 100 if yield_pct else 0)
    scrap_area = strip_area - useful_area if strip_area > useful_area else 0

    # Material usage chart data
    material_usage = [
        {"category": "Area util", "value": round(useful_area, 1), "color": "#22c55e"},
        {"category": "Desperdicio", "value": round(scrap_area, 1), "color": "#ef4444"},
    ]

    # Cost per piece breakdown (estimates)
    material_price_per_kg = 2.5  # Default
    material_cost_piece = round(weight_kg * material_price_per_kg, 4) if weight_kg else 0
    stamping_cost_piece = 0.05  # ~0.05 EUR/stroke rough estimate
    overhead_pct = 0.15  # 15% overhead
    overhead_cost = round((material_cost_piece + stamping_cost_piece) * overhead_pct, 4)
    total_cost_piece = round(material_cost_piece + stamping_cost_piece + overhead_cost, 4)

    cost_breakdown = [
        {"category": "Material", "value": material_cost_piece, "color": "#3b82f6"},
        {"category": "Estampacion", "value": stamping_cost_piece, "color": "#f59e0b"},
        {"category": "Overhead (15%)", "value": overhead_cost, "color": "#8b5cf6"},
    ]

    # Stations from strip geometry (if available)
    stations = []
    try:
        import json
        stations_raw = ss.get("stations_json")
        if stations_raw:
            stations = json.loads(str(stations_raw)) if isinstance(stations_raw, str) else stations_raw
    except (ValueError, TypeError):
        pass

    return {
        "study_id": study_id,
        "die_number": ss.get("die_number"),
        "strip_width_mm": strip_width,
        "strip_pitch_mm": strip_pitch,
        "material_thickness_mm": thickness,
        "pieces_per_stroke": pieces_per_stroke,
        "yield_pct": round(yield_pct, 1),
        "scrap_pct": round(scrap_pct, 1),
        "strip_area_mm2": round(strip_area, 1),
        "useful_area_mm2": round(useful_area, 1),
        "material_usage_chart": material_usage,
        "cost_per_piece_eur": total_cost_piece,
        "cost_breakdown": cost_breakdown,
        "stations": stations,
        "weight_per_piece_kg": round(weight_kg, 4),
    }


# ── Component Image Extraction from VISI ─────────────────────────────────────


@router.post("/extract-components/{die_id}/upload")
@catch_api_errors
async def extract_components_upload(
    die_id: UUID,
    wkf_file: UploadFile = File(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Extract components from an uploaded WKF file."""
    import tempfile, shutil
    suffix = ".wkf"
    with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as tmp:
        shutil.copyfileobj(wkf_file.file, tmp)
        tmp_path = tmp.name
    try:
        body = ComponentExtractRequest(wkf_path=tmp_path)
        return await extract_components_from_visi(die_id, body, db, current_user)
    finally:
        try:
            os.remove(tmp_path)
        except OSError:
            pass


@router.post("/extract-components/{die_id}")
@catch_api_errors
async def extract_components_from_visi(
    die_id: UUID,
    body: ComponentExtractRequest = ComponentExtractRequest(),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Extract component images and characteristics from a VISI WKF file.

    If wkf_path is not provided, searches for the WKF in VISI storage.
    Updates engineering.die_components with extracted material/dimensions.
    """
    from app.services.visi_component_extractor import extract_die_components

    # Get die number
    die = db.execute_query(
        "SELECT die_number FROM engineering.dies WHERE id = ?", (str(die_id),)
    )
    if not die:
        raise HTTPException(status_code=404, detail=f"Die {die_id} not found")
    die_number = die[0]["die_number"]

    # Resolve WKF path
    wkf_path = body.wkf_path
    if not wkf_path:
        # Search in VISI storage and common locations
        search_dirs = [
            os.path.join(settings.VISI_STORAGE_ROOT, "wkf"),
            os.path.join(settings.STORAGE_ROOT, "visi", "wkf"),
            r"C:\hexagon",
        ]
        for search_dir in search_dirs:
            if not os.path.isdir(search_dir):
                continue
            for fname in os.listdir(search_dir):
                if fname.lower().endswith(".wkf") and die_number.lower() in fname.lower():
                    wkf_path = os.path.join(search_dir, fname)
                    break
            if wkf_path:
                break

    if not wkf_path or not os.path.exists(str(wkf_path)):
        # ── Fallback: extract from die_components already in DB ──
        logger.info("No WKF found for %s, using DB fallback", die_number)
        db_comps = db.execute_query("""
            SELECT dc.id AS component_def_id, dc.position_code,
                   dc.component_category AS category,
                   m.name AS material, c.name AS coating,
                   dc.nominal_length_mm, dc.minimum_safe_length_mm,
                   dc.unit_cost_eur AS fabrication_cost,
                   dc.min_stock_level, dc.max_regrind_cycles AS max_sharpenings,
                   dc.revision_code,
                   (SELECT COUNT(*) FROM engineering.component_instances ci
                    WHERE ci.component_def_id = dc.id AND ci.is_active = 1) AS instances_count
            FROM engineering.die_components dc
            LEFT JOIN master.materials m ON m.id = dc.material_id
            LEFT JOIN master.coatings c ON c.id = dc.coating_id
            WHERE dc.die_id = ? AND dc.is_active = 1
            ORDER BY dc.position_code
        """, [str(die_id)])

        result = {
            "die_number": die_number,
            "wkf_path": None,
            "components_found": len(db_comps),
            "components": db_comps,
            "method": "database_fallback",
            "message": f"No se encontro archivo WKF para {die_number}. "
                       "Mostrando componentes desde la base de datos. "
                       "Para importar desde VISI, coloque el archivo .wkf en la carpeta de almacenamiento.",
        }
        return result

    try:
        result = extract_die_components(die_number, wkf_path)
    except FileNotFoundError:
        raise HTTPException(status_code=404, detail="Archivo WKF no encontrado para el troquel")
    except Exception as e:
        logger.exception("Component extraction failed for %s", die_number)
        raise HTTPException(status_code=500, detail="Error interno en extracción de componentes")

    # Update die_components in DB with extracted data
    images_saved = 0
    for comp in result.get("components", []):
        pos = comp.get("position_code", "")
        if not pos:
            continue

        # Check if component exists in DB
        existing = db.execute_query(
            """SELECT id FROM engineering.die_components
               WHERE die_id = ? AND position_code = ?""",
            (str(die_id), pos),
        )

        material_name = comp.get("material", "") or None
        dims = comp.get("dimensions")
        img = comp.get("image_path")

        # Inject component_def_id so the frontend can POST to /spare-parts/
        if existing:
            comp["component_def_id"] = str(existing[0]["id"])

        if existing:
            # Update existing component with extracted geometry data.
            # Columns: bbox_x_mm, bbox_y_mm, bbox_z_mm, geometry_source,
            #          geometry_updated_at.
            # NOTE: engineering.die_components does NOT have columns
            #       'material', 'dimensions_json' or 'image_path'.
            #       Material is a FK (material_id) resolved separately;
            #       images are stored on disk only.
            updates = []
            params = []

            # Resolve material name → material_id if provided
            if material_name:
                mat_row = db.execute_query(
                    "SELECT id FROM master.materials WHERE name = ?",
                    [material_name],
                )
                if mat_row:
                    updates.append("material_id = ?")
                    params.append(str(mat_row[0]["id"]))

            # Write bbox columns individually (no dimensions_json column)
            if dims:
                bbox_x = dims.get("x")
                bbox_y = dims.get("y")
                bbox_z = dims.get("z")
                if bbox_x is not None:
                    updates.append("bbox_x_mm = ?")
                    params.append(float(bbox_x))
                if bbox_y is not None:
                    updates.append("bbox_y_mm = ?")
                    params.append(float(bbox_y))
                if bbox_z is not None:
                    updates.append("bbox_z_mm = ?")
                    params.append(float(bbox_z))
                    # Also update nominal_length_mm if it is still NULL
                    updates.append(
                        "nominal_length_mm = COALESCE(nominal_length_mm, ?)"
                    )
                    params.append(float(bbox_z))

            if img:
                # Mark geometry as updated from VISI; image lives on disk
                updates.append("geometry_source = ?")
                params.append("visi_extracted")
                updates.append("geometry_updated_at = SYSDATETIME()")
                # Persist image path + extraction metadata (Mig 172)
                updates.append("component_image_path = ?")
                params.append(str(img))
                updates.append("image_extracted_at = SYSDATETIME()")
                updates.append("extraction_method = ?")
                params.append(result.get("method", "xml_fallback"))
                images_saved += 1

            if updates:
                params.append(str(existing[0]["id"]))
                db.execute_non_query(
                    f"UPDATE engineering.die_components SET {', '.join(updates)} WHERE id = ?",
                    tuple(params),
                )
        elif img:
            images_saved += 1

    return {
        "die_id": str(die_id),
        "die_number": die_number,
        "wkf_path": wkf_path,
        "components_found": result["components_found"],
        "images_saved": images_saved,
        "method": result["method"],
        "extracted_at": result["extracted_at"],
        "components": result["components"],
    }


@router.get("/component-image/{die_number}/{position_code}")
@catch_api_errors
async def get_component_image(
    die_number: str,
    position_code: str,
    current_user: dict = Depends(require_security_level(1)),
):
    """Return the PNG image for a specific component of a die.

    Falls back to a placeholder JSON metadata file if no image exists.
    """
    from fastapi.responses import FileResponse

    base_dir = os.path.join(
        r"F:\PaverOS\storage\component_images", die_number
    )

    # Try PNG first
    png_path = os.path.join(base_dir, f"{position_code}.png")
    if os.path.isfile(png_path):
        return FileResponse(
            png_path,
            media_type="image/png",
            filename=f"{die_number}_{position_code}.png",
        )

    # Try JSON metadata fallback
    json_path = os.path.join(base_dir, f"{position_code}.json")
    if os.path.isfile(json_path):
        return FileResponse(
            json_path,
            media_type="application/json",
            filename=f"{die_number}_{position_code}.json",
        )

    raise HTTPException(
        status_code=404,
        detail=f"No image found for {die_number}/{position_code}. "
               f"Run POST /engineering-workflow/extract-components/{{die_id}} first.",
    )


# =====================================================================
# VISI MACRO BRIDGE — Component Import Receiver
# =====================================================================

@router.post("/visi-import-component")
@handle_api_error
@catch_api_errors
async def visi_import_component(
    data: VisiComponentImport,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """Receive component data from VISI VBA macro (paver_visi_bridge).

    Validates die_code exists, then upserts into engineering.die_components
    by (die_id + component_name/position_code). Returns component_id and
    smart_code if available.

    This endpoint is called directly by the VBA macro running inside VISI
    when a user triggers the PaverBD data export from an open 3D model.
    """
    # 1. Validate die_code exists
    die = db.execute_query(
        "SELECT id, die_number, company_id FROM engineering.dies WHERE die_number = ? AND is_active = 1",
        [data.die_code]
    )
    if not die:
        raise HTTPException(
            404,
            f"Die with code '{data.die_code}' not found in engineering.dies. "
            "Ensure the die is registered before importing components."
        )
    die_id = str(die["id"])
    company_id = die.get("company_id", 1)

    # 2. Resolve material name -> material_id
    material_id = None
    mat_row = db.execute_query(
        "SELECT id FROM master.materials WHERE name = ? OR code = ?",
        [data.material, data.material]
    )
    if mat_row:
        material_id = str(mat_row["id"])

    # 3. Check if component already exists for this die + component_name
    existing = db.execute_query(
        """SELECT id, position_code, smart_code
           FROM engineering.die_components
           WHERE die_id = ? AND (position_code = ? OR component_category = ?)
             AND is_active = 1""",
        [die_id, data.component_name, data.component_name]
    )

    if existing:
        # UPDATE existing component with new geometry data
        component_id = str(existing["id"])
        smart_code = existing.get("smart_code")

        updates = [
            "bbox_x_mm = ?", "bbox_y_mm = ?", "bbox_z_mm = ?",
            "geometry_source = ?", "geometry_updated_at = SYSDATETIME()",
            "modified_at = SYSUTCDATETIME()",
        ]
        params = [
            data.bbox_x_mm, data.bbox_y_mm, data.bbox_z_mm,
            "visi_macro",
        ]

        if material_id:
            updates.append("material_id = ?")
            params.append(material_id)

        if data.hardness_hrc is not None:
            updates.append("hardness_spec = ?")
            params.append(f"{data.hardness_hrc} HRC")

        if data.weight_kg is not None and data.weight_kg > 0:
            # Store volume estimate from weight (density ~7.85 kg/dm3 for steel)
            volume_mm3 = (data.weight_kg / 7.85) * 1e6
            updates.append("volume_mm3 = ?")
            params.append(volume_mm3)

        # Also update nominal_length_mm from bbox_z if currently NULL
        updates.append("nominal_length_mm = COALESCE(nominal_length_mm, ?)")
        params.append(data.bbox_z_mm)

        params.append(component_id)
        db.execute_non_query(
            f"UPDATE engineering.die_components SET {', '.join(updates)} WHERE id = ?",
            params
        )

        logger.info(
            "VISI macro import: updated component %s for die %s (material=%s, bbox=%.1fx%.1fx%.1f)",
            data.component_name, data.die_code, data.material,
            data.bbox_x_mm, data.bbox_y_mm, data.bbox_z_mm,
        )

        return {
            "action": "updated",
            "component_id": component_id,
            "smart_code": smart_code,
            "die_code": data.die_code,
            "component_name": data.component_name,
            "message": f"Component '{data.component_name}' updated for die {data.die_code}",
        }

    else:
        # INSERT new component
        new_id_row = db.execute_query("SELECT NEWID() AS new_id", [])
        component_id = str(new_id_row["new_id"]) if new_id_row else None

        hardness_spec_val = f"{data.hardness_hrc} HRC" if data.hardness_hrc else None
        volume_mm3_val = (data.weight_kg / 7.85) * 1e6 if data.weight_kg and data.weight_kg > 0 else None

        db.execute_non_query("""
            INSERT INTO engineering.die_components (
                id, die_id, position_code, revision_code, component_category,
                material_id, hardness_spec, volume_mm3,
                bbox_x_mm, bbox_y_mm, bbox_z_mm,
                nominal_length_mm,
                geometry_source, geometry_updated_at,
                unit_cost_eur, min_stock_level, reorder_quantity,
                wear_class, is_active, created_at, modified_at
            ) VALUES (
                ?, ?, ?, '00', ?,
                ?, ?, ?,
                ?, ?, ?,
                ?,
                'visi_macro', SYSDATETIME(),
                0, 0, 0,
                'A', 1, SYSUTCDATETIME(), SYSUTCDATETIME()
            )
        """, [
            component_id, die_id, data.component_name, data.component_name,
            material_id, hardness_spec_val, volume_mm3_val,
            data.bbox_x_mm, data.bbox_y_mm, data.bbox_z_mm,
            data.bbox_z_mm,
        ])

        logger.info(
            "VISI macro import: created component %s for die %s (material=%s, bbox=%.1fx%.1fx%.1f)",
            data.component_name, data.die_code, data.material,
            data.bbox_x_mm, data.bbox_y_mm, data.bbox_z_mm,
        )

        return {
            "action": "created",
            "component_id": component_id,
            "smart_code": None,
            "die_code": data.die_code,
            "component_name": data.component_name,
            "message": f"Component '{data.component_name}' created for die {data.die_code}",
        }
