"""
CAM Integration Router — PaverBD (Migration 167)
PEW/WorkNC Hexagon CAM programs, tool libraries, WorkNC XML import.

~11 endpoints for CAM program lifecycle and tool management.

Experto #33: "Traduccion CAD->BD sin errores."
Experto #45: "El mecanizador recibe plantilla perfecta."
"""
import json
import logging
import xml.etree.ElementTree as ET
from typing import Optional, List
from uuid import UUID

from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ── Schemas ──────────────────────────────────────────────────────────────

_VALID_PROGRAM_TYPES = {
    "roughing", "finishing", "drilling", "edm_wire", "edm_sinker",
    "grinding", "turning", "multi_axis",
}
_VALID_STATUSES = {"draft", "validated", "released", "obsolete"}
_VALID_CAM_SOURCES = {"manual", "pew", "worknc", "visi_cam", "import"}
_VALID_TOOL_TYPES = {
    "end_mill", "ball_nose", "drill", "tap", "reamer",
    "edm_wire", "edm_electrode", "insert", "form_tool",
}


class CamProgramCreate(BaseModel):
    die_id: str
    component_def_id: Optional[str] = None
    program_name: str = Field(..., min_length=1, max_length=200)
    program_type: str = Field(..., description="roughing/finishing/drilling/edm_wire/edm_sinker/grinding/turning/multi_axis")
    machine_category: Optional[str] = Field(None, max_length=50)
    estimated_time_minutes: Optional[float] = Field(None, ge=0)
    tool_list_json: Optional[str] = None
    file_path: Optional[str] = Field(None, max_length=500)
    worknc_project_id: Optional[str] = Field(None, max_length=100)
    cam_source: str = "manual"
    notes: Optional[str] = Field(None, max_length=1000)


class CamProgramUpdate(BaseModel):
    program_name: Optional[str] = Field(None, min_length=1, max_length=200)
    program_type: Optional[str] = None
    machine_category: Optional[str] = Field(None, max_length=50)
    estimated_time_minutes: Optional[float] = Field(None, ge=0)
    tool_list_json: Optional[str] = None
    file_path: Optional[str] = Field(None, max_length=500)
    worknc_project_id: Optional[str] = Field(None, max_length=100)
    notes: Optional[str] = Field(None, max_length=1000)


class CamToolCreate(BaseModel):
    tool_code: str = Field(..., min_length=1, max_length=50)
    tool_type: str = Field(..., description="end_mill/ball_nose/drill/tap/reamer/edm_wire/edm_electrode/insert/form_tool")
    diameter_mm: Optional[float] = Field(None, gt=0)
    length_mm: Optional[float] = Field(None, gt=0)
    material: Optional[str] = Field(None, max_length=50)
    manufacturer: Optional[str] = Field(None, max_length=100)
    cost_eur: Optional[float] = Field(None, ge=0)
    avg_life_minutes: Optional[int] = Field(None, gt=0)


class CamToolUpdate(BaseModel):
    tool_type: Optional[str] = None
    diameter_mm: Optional[float] = Field(None, gt=0)
    length_mm: Optional[float] = Field(None, gt=0)
    material: Optional[str] = Field(None, max_length=50)
    manufacturer: Optional[str] = Field(None, max_length=100)
    cost_eur: Optional[float] = Field(None, ge=0)
    avg_life_minutes: Optional[int] = Field(None, gt=0)
    is_active: Optional[bool] = None


# ── SECURITY: Whitelist for dynamic UPDATE fields ────────────────────────

_PROGRAM_UPDATE_FIELDS = {
    "program_name", "program_type", "machine_category",
    "estimated_time_minutes", "tool_list_json", "file_path",
    "worknc_project_id", "notes",
}

_TOOL_UPDATE_FIELDS = {
    "tool_type", "diameter_mm", "length_mm", "material",
    "manufacturer", "cost_eur", "avg_life_minutes", "is_active",
}


# =====================================================================
# CAM PROGRAMS
# =====================================================================

@router.get("/programs")
@handle_api_error
@catch_api_errors
async def list_cam_programs(
    die_id: Optional[str] = None,
    status: Optional[str] = None,
    machine_category: Optional[str] = None,
    program_type: Optional[str] = None,
    cam_source: Optional[str] = None,
    limit: int = Query(50, ge=1, le=200),
    offset: int = Query(0, ge=0),
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """List CAM programs with filters."""
    rls_sql, rls_params = rls_company_filter(user, "cp.")
    where = f"WHERE cp.is_active = 1 AND {rls_sql}"
    params: list = list(rls_params)

    if die_id:
        where += " AND cp.die_id = ?"
        params.append(die_id)
    if status:
        if status not in _VALID_STATUSES:
            raise HTTPException(400, f"Invalid status. Valid: {_VALID_STATUSES}")
        where += " AND cp.status = ?"
        params.append(status)
    if machine_category:
        where += " AND cp.machine_category = ?"
        params.append(machine_category)
    if program_type:
        if program_type not in _VALID_PROGRAM_TYPES:
            raise HTTPException(400, f"Invalid program_type. Valid: {_VALID_PROGRAM_TYPES}")
        where += " AND cp.program_type = ?"
        params.append(program_type)
    if cam_source:
        if cam_source not in _VALID_CAM_SOURCES:
            raise HTTPException(400, f"Invalid cam_source. Valid: {_VALID_CAM_SOURCES}")
        where += " AND cp.cam_source = ?"
        params.append(cam_source)

    total_row = db.execute_query(
        "SELECT COUNT(*) AS total FROM engineering.cam_programs_pew cp " + where, params
    )
    total = total_row[0]["total"] if total_row else 0

    sql_programs = (
        "SELECT cp.id, cp.die_id, d.die_number, cp.component_def_id,"
        " dc.position_code AS component_position,"
        " cp.program_name, cp.program_type, cp.machine_category,"
        " cp.cam_source, cp.estimated_time_minutes,"
        " cp.worknc_project_id, cp.file_path, cp.status, cp.notes,"
        " s.full_name AS created_by_name, cp.created_at, cp.updated_at,"
        " cp.validated_at, cp.released_at"
        " FROM engineering.cam_programs_pew cp"
        " INNER JOIN engineering.dies d ON d.id = cp.die_id"
        " LEFT JOIN engineering.die_components dc ON dc.id = cp.component_def_id"
        " LEFT JOIN rrhh.staff s ON s.id = cp.created_by"
        " " + where +
        " ORDER BY cp.created_at DESC"
        " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    )
    rows = db.execute_query(sql_programs, params + [offset, limit])

    return {"items": rows, "total": total}


@router.get("/programs/{program_id}")
@handle_api_error
@catch_api_errors
async def get_cam_program(
    program_id: str,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """Get CAM program detail including tool list."""
    rls_sql, rls_params = rls_company_filter(user, "cp.")
    sql_program_detail = (
        "SELECT cp.id, cp.die_id, cp.component_def_id, cp.program_name,"
        " cp.program_type, cp.machine_category, cp.estimated_time_minutes,"
        " cp.tool_list_json, cp.file_path, cp.worknc_project_id, cp.cam_source,"
        " cp.status, cp.notes, cp.company_id, cp.created_by, cp.validated_by,"
        " cp.released_by, cp.created_at, cp.updated_at, cp.validated_at,"
        " cp.released_at, cp.is_active,"
        " d.die_number,"
        " dc.position_code AS component_position,"
        " dc.component_category,"
        " s_cr.full_name AS created_by_name,"
        " s_val.full_name AS validated_by_name,"
        " s_rel.full_name AS released_by_name"
        " FROM engineering.cam_programs_pew cp"
        " INNER JOIN engineering.dies d ON d.id = cp.die_id"
        " LEFT JOIN engineering.die_components dc ON dc.id = cp.component_def_id"
        " LEFT JOIN rrhh.staff s_cr ON s_cr.id = cp.created_by"
        " LEFT JOIN rrhh.staff s_val ON s_val.id = cp.validated_by"
        " LEFT JOIN rrhh.staff s_rel ON s_rel.id = cp.released_by"
        " WHERE cp.id = ? AND cp.is_active = 1 AND " + rls_sql
    )
    row = db.execute_query(sql_program_detail, [program_id] + list(rls_params))
    if not row:
        raise HTTPException(404, "CAM program not found")

    # Parse tool_list_json if present
    result = dict(row[0])
    if result.get("tool_list_json"):
        try:
            result["tool_list"] = json.loads(result["tool_list_json"])
        except (json.JSONDecodeError, TypeError):
            result["tool_list"] = []
    else:
        result["tool_list"] = []

    return result


@router.post("/programs")
@handle_api_error
@catch_api_errors
async def create_cam_program(
    data: CamProgramCreate,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """Create a new CAM program (from PEW/WorkNC import or manual entry)."""
    if data.program_type not in _VALID_PROGRAM_TYPES:
        raise HTTPException(400, f"Invalid program_type. Valid: {_VALID_PROGRAM_TYPES}")
    if data.cam_source not in _VALID_CAM_SOURCES:
        raise HTTPException(400, f"Invalid cam_source. Valid: {_VALID_CAM_SOURCES}")

    # Validate die exists
    die = db.execute_query(
        "SELECT id FROM engineering.dies WHERE id = ? AND is_active = 1",
        [data.die_id]
    )
    if not die:
        raise HTTPException(404, "Die not found")

    # Validate component if provided
    if data.component_def_id:
        comp = db.execute_query(
            "SELECT id FROM engineering.die_components WHERE id = ? AND die_id = ?",
            [data.component_def_id, data.die_id]
        )
        if not comp:
            raise HTTPException(404, "Component not found for this die")

    # Validate tool_list_json if provided
    if data.tool_list_json:
        try:
            json.loads(data.tool_list_json)
        except json.JSONDecodeError:
            raise HTTPException(400, "tool_list_json must be valid JSON")

    db.execute_non_query("""
        INSERT INTO engineering.cam_programs_pew (
            die_id, component_def_id, program_name, program_type,
            machine_category, estimated_time_minutes, tool_list_json,
            file_path, worknc_project_id, cam_source, notes,
            company_id, created_by, created_at, updated_at, is_active
        ) VALUES (
            ?, ?, ?, ?,
            ?, ?, ?,
            ?, ?, ?, ?,
            ?, ?, SYSUTCDATETIME(), SYSUTCDATETIME(), 1
        )
    """, [
        data.die_id, data.component_def_id, data.program_name, data.program_type,
        data.machine_category, data.estimated_time_minutes, data.tool_list_json,
        data.file_path, data.worknc_project_id, data.cam_source, data.notes,
        user.get("company_id", 1), user.get("id"),
    ])

    logger.info("CAM program created: %s (die=%s, source=%s)", data.program_name, data.die_id, data.cam_source)
    return {"message": "CAM program created", "program_name": data.program_name}


@router.put("/programs/{program_id}")
@handle_api_error
@catch_api_errors
async def update_cam_program(
    program_id: str,
    data: CamProgramUpdate,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """Update a CAM program (only draft/validated status)."""
    existing = db.execute_query(
        "SELECT id, status FROM engineering.cam_programs_pew WHERE id = ? AND is_active = 1",
        [program_id]
    )
    if not existing:
        raise HTTPException(404, "CAM program not found")
    if existing["status"] == "released":
        raise HTTPException(409, "Cannot modify a released program. Create a new version instead.")

    updates = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        if field not in _PROGRAM_UPDATE_FIELDS:
            continue
        if field == "program_type" and value and value not in _VALID_PROGRAM_TYPES:
            raise HTTPException(400, f"Invalid program_type. Valid: {_VALID_PROGRAM_TYPES}")
        if field == "tool_list_json" and value:
            try:
                json.loads(value)
            except json.JSONDecodeError:
                raise HTTPException(400, "tool_list_json must be valid JSON")
        updates.append(f"{field} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(400, "No fields to update")

    updates.append("updated_at = SYSUTCDATETIME()")
    params.append(program_id)
    db.execute_non_query(
        f"UPDATE engineering.cam_programs_pew SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
        params
    )
    return {"message": "CAM program updated"}


@router.put("/programs/{program_id}/validate")
@handle_api_error
@catch_api_errors
async def validate_cam_program(
    program_id: str,
    db: Database = Depends(get_db),
    user=Depends(require_security_level(2)),
):
    """Validate a CAM program (draft -> validated). Requires security level 2+."""
    existing = db.execute_query(
        "SELECT id, status FROM engineering.cam_programs_pew WHERE id = ? AND is_active = 1",
        [program_id]
    )
    if not existing:
        raise HTTPException(404, "CAM program not found")
    if existing["status"] != "draft":
        raise HTTPException(409, f"Cannot validate program in status '{existing['status']}'. Must be 'draft'.")

    db.execute_non_query("""
        UPDATE engineering.cam_programs_pew
        SET status = 'validated', validated_by = ?, validated_at = SYSUTCDATETIME(),
            updated_at = SYSUTCDATETIME()
        WHERE id = ? AND is_active = 1
    """, [user.get("id"), program_id])

    logger.info("CAM program %s validated by %s", program_id, user.get("email"))
    return {"message": "CAM program validated", "status": "validated"}


@router.put("/programs/{program_id}/release")
@handle_api_error
@catch_api_errors
async def release_cam_program(
    program_id: str,
    db: Database = Depends(get_db),
    user=Depends(require_security_level(3)),
):
    """Release a CAM program for production (validated -> released). Requires security level 3+."""
    existing = db.execute_query(
        "SELECT id, status FROM engineering.cam_programs_pew WHERE id = ? AND is_active = 1",
        [program_id]
    )
    if not existing:
        raise HTTPException(404, "CAM program not found")
    if existing["status"] != "validated":
        raise HTTPException(409, f"Cannot release program in status '{existing['status']}'. Must be 'validated'.")

    db.execute_non_query("""
        UPDATE engineering.cam_programs_pew
        SET status = 'released', released_by = ?, released_at = SYSUTCDATETIME(),
            updated_at = SYSUTCDATETIME()
        WHERE id = ? AND is_active = 1
    """, [user.get("id"), program_id])

    logger.info("CAM program %s released by %s", program_id, user.get("email"))
    return {"message": "CAM program released for production", "status": "released"}


@router.get("/die/{die_id}/programs")
@handle_api_error
@catch_api_errors
async def list_programs_for_die(
    die_id: str,
    status: Optional[str] = None,
    db: Database = Depends(get_db),
    user=Depends(get_current_user),
):
    """Get all CAM programs for a specific die."""
    rls_sql, rls_params = rls_company_filter(user, "cp.")
    where = f"WHERE cp.die_id = ? AND cp.is_active = 1 AND {rls_sql}"
    params: list = [die_id] + list(rls_params)

    if status:
        if status not in _VALID_STATUSES:
            raise HTTPException(400, f"Invalid status. Valid: {_VALID_STATUSES}")
        where += " AND cp.status = ?"
        params.append(status)

    sql_die_programs = (
        "SELECT cp.id, cp.program_name, cp.program_type, cp.machine_category,"
        " cp.cam_source, cp.estimated_time_minutes, cp.status,"
        " cp.worknc_project_id, cp.file_path, cp.notes,"
        " dc.position_code AS component_position,"
        " s.full_name AS created_by_name, cp.created_at"
        " FROM engineering.cam_programs_pew cp"
        " LEFT JOIN engineering.die_components dc ON dc.id = cp.component_def_id"
        " LEFT JOIN rrhh.staff s ON s.id = cp.created_by"
        " " + where +
        " ORDER BY cp.program_type, cp.created_at"
    )
    rows = db.execute_query(sql_die_programs, params)

    return {"die_id": die_id, "items": rows, "total": len(rows)}


# =====================================================================
# TOOL LIBRARY
# =====================================================================

@router.get("/tools")
@handle_api_error
@catch_api_errors
async def list_cam_tools(
    tool_type: Optional[str] = None,
    manufacturer: Optional[str] = None,
    active_only: bool = True,
    limit: int = Query(100, ge=1, le=500),
    offset: int = Query(0, ge=0),
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """List tool library entries."""
    where = "WHERE 1=1"
    params: list = []

    if active_only:
        where += " AND t.is_active = 1"
    if tool_type:
        if tool_type not in _VALID_TOOL_TYPES:
            raise HTTPException(400, f"Invalid tool_type. Valid: {_VALID_TOOL_TYPES}")
        where += " AND t.tool_type = ?"
        params.append(tool_type)
    if manufacturer:
        where += " AND t.manufacturer LIKE ?"
        params.append(f"%{manufacturer}%")

    total_row = db.execute_query(
        "SELECT COUNT(*) AS total FROM engineering.cam_tool_libraries t " + where, params
    )
    total = total_row[0]["total"] if total_row else 0

    sql_tools = (
        "SELECT t.id, t.tool_code, t.tool_type, t.diameter_mm, t.length_mm,"
        " t.material, t.manufacturer, t.cost_eur, t.avg_life_minutes,"
        " t.is_active, t.created_at, t.updated_at"
        " FROM engineering.cam_tool_libraries t"
        " " + where +
        " ORDER BY t.tool_code"
        " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    )
    rows = db.execute_query(sql_tools, params + [offset, limit])

    return {"items": rows, "total": total}


@router.post("/tools")
@handle_api_error
@catch_api_errors
async def create_cam_tool(
    data: CamToolCreate,
    db: Database = Depends(get_db),
    user=Depends(require_security_level(2)),
):
    """Add a tool to the library. Requires security level 2+."""
    if data.tool_type not in _VALID_TOOL_TYPES:
        raise HTTPException(400, f"Invalid tool_type. Valid: {_VALID_TOOL_TYPES}")

    # Check unique tool_code
    existing = db.execute_query(
        "SELECT id FROM engineering.cam_tool_libraries WHERE tool_code = ?",
        [data.tool_code]
    )
    if existing:
        raise HTTPException(409, f"Tool code '{data.tool_code}' already exists")

    db.execute_non_query("""
        INSERT INTO engineering.cam_tool_libraries (
            tool_code, tool_type, diameter_mm, length_mm, material,
            manufacturer, cost_eur, avg_life_minutes,
            is_active, created_at, updated_at
        ) VALUES (
            ?, ?, ?, ?, ?,
            ?, ?, ?,
            1, SYSUTCDATETIME(), SYSUTCDATETIME()
        )
    """, [
        data.tool_code, data.tool_type, data.diameter_mm, data.length_mm,
        data.material, data.manufacturer, data.cost_eur, data.avg_life_minutes,
    ])

    logger.info("CAM tool created: %s (%s)", data.tool_code, data.tool_type)
    return {"message": "Tool added to library", "tool_code": data.tool_code}


@router.put("/tools/{tool_id}")
@handle_api_error
@catch_api_errors
async def update_cam_tool(
    tool_id: str,
    data: CamToolUpdate,
    db: Database = Depends(get_db),
    _user=Depends(require_security_level(2)),
):
    """Update a tool in the library."""
    existing = db.execute_query(
        "SELECT id FROM engineering.cam_tool_libraries WHERE id = ?",
        [tool_id]
    )
    if not existing:
        raise HTTPException(404, "Tool not found")

    updates = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        if field not in _TOOL_UPDATE_FIELDS:
            continue
        if field == "tool_type" and value and value not in _VALID_TOOL_TYPES:
            raise HTTPException(400, f"Invalid tool_type. Valid: {_VALID_TOOL_TYPES}")
        updates.append(f"{field} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(400, "No fields to update")

    updates.append("updated_at = SYSUTCDATETIME()")
    params.append(tool_id)
    db.execute_non_query(
        f"UPDATE engineering.cam_tool_libraries SET {', '.join(updates)} WHERE id = ?",
        params
    )
    return {"message": "Tool updated"}


# =====================================================================
# WORKNC XML IMPORT
# =====================================================================

@catch_api_errors
def _parse_worknc_xml(xml_bytes: bytes) -> dict:
    """Parse a WorkNC XML export file to extract CAM program data.

    WorkNC XML exports typically contain toolpath definitions with:
    - Operation name and type
    - Tool definitions (diameter, length, type)
    - Estimated machining times
    - Machine/post-processor info

    Returns a dict with extracted program and tool data.
    """
    result = {
        "programs": [],
        "tools": [],
    }

    try:
        root = ET.fromstring(xml_bytes)
    except ET.ParseError as e:
        logger.warning("WorkNC XML parse error: %s", e)
        return result

    # WorkNC uses various XML schemas; try common element names
    # Namespace-agnostic search
    ns = ""
    if root.tag.startswith("{"):
        ns = root.tag.split("}")[0] + "}"

    # Extract operations/toolpaths
    for op in root.iter(f"{ns}Operation") if ns else root.iter():
        if op.tag not in ("Operation", "Toolpath", "WorkStep", "MachiningOperation"):
            continue

        prog = {
            "program_name": op.get("name") or op.get("Name") or op.findtext("Name", ""),
            "program_type": _map_worknc_op_type(
                op.get("type") or op.get("Type") or op.findtext("Type", "")
            ),
            "estimated_time_minutes": None,
            "tool_code": None,
        }

        # Extract time
        time_el = op.find("EstimatedTime") or op.find("CycleTime") or op.find("Time")
        if time_el is not None and time_el.text:
            try:
                prog["estimated_time_minutes"] = round(float(time_el.text) / 60.0, 2)
            except ValueError:
                pass

        # Extract tool reference
        tool_el = op.find("Tool") or op.find("ToolRef")
        if tool_el is not None:
            prog["tool_code"] = tool_el.get("code") or tool_el.get("name") or tool_el.findtext("Code", "")

        if prog["program_name"]:
            result["programs"].append(prog)

    # Extract tool definitions
    for tool in root.iter(f"{ns}Tool") if ns else root.iter("Tool"):
        t = {
            "tool_code": tool.get("code") or tool.get("name") or tool.findtext("Code", ""),
            "tool_type": _map_worknc_tool_type(
                tool.get("type") or tool.get("Type") or tool.findtext("Type", "")
            ),
            "diameter_mm": None,
            "length_mm": None,
        }

        dia = tool.find("Diameter") or tool.find("CuttingDiameter")
        if dia is not None and dia.text:
            try:
                t["diameter_mm"] = float(dia.text)
            except ValueError:
                pass

        length = tool.find("Length") or tool.find("OverallLength")
        if length is not None and length.text:
            try:
                t["length_mm"] = float(length.text)
            except ValueError:
                pass

        if t["tool_code"]:
            result["tools"].append(t)

    return result


@catch_api_errors
def _map_worknc_op_type(raw: str) -> str:
    """Map WorkNC operation type string to our program_type enum."""
    raw_lower = (raw or "").lower()
    mapping = {
        "rough": "roughing", "roughing": "roughing", "ebauche": "roughing",
        "finish": "finishing", "finishing": "finishing", "finition": "finishing",
        "drill": "drilling", "drilling": "drilling", "percage": "drilling",
        "wire": "edm_wire", "wire_edm": "edm_wire", "fil": "edm_wire",
        "sinker": "edm_sinker", "sink": "edm_sinker", "enfoncement": "edm_sinker",
        "grind": "grinding", "grinding": "grinding", "rectification": "grinding",
        "turn": "turning", "turning": "turning", "tournage": "turning",
        "5axis": "multi_axis", "multi": "multi_axis", "5_axis": "multi_axis",
    }
    for key, val in mapping.items():
        if key in raw_lower:
            return val
    return "roughing"  # default


@catch_api_errors
def _map_worknc_tool_type(raw: str) -> str:
    """Map WorkNC tool type to our tool_type enum."""
    raw_lower = (raw or "").lower()
    mapping = {
        "end_mill": "end_mill", "endmill": "end_mill", "flat": "end_mill", "fraise": "end_mill",
        "ball": "ball_nose", "ball_nose": "ball_nose", "sphere": "ball_nose",
        "drill": "drill", "foret": "drill",
        "tap": "tap", "taraud": "tap",
        "ream": "reamer", "reamer": "reamer", "alesoir": "reamer",
        "wire": "edm_wire", "fil": "edm_wire",
        "electrode": "edm_electrode",
        "insert": "insert", "plaquette": "insert",
        "form": "form_tool", "special": "form_tool",
    }
    for key, val in mapping.items():
        if key in raw_lower:
            return val
    return "end_mill"


@router.post("/import/worknc")
@handle_api_error
@catch_api_errors
async def import_from_worknc(
    die_id: str = Query(..., description="Die UUID to associate programs with"),
    file: UploadFile = File(..., description="WorkNC XML export file"),
    db: Database = Depends(get_db),
    user=Depends(require_security_level(2)),
):
    """Import CAM programs from a WorkNC XML export file.

    Parses the XML, creates cam_programs_pew entries, and optionally
    adds new tools to the library.
    """
    # Validate die exists
    die = db.execute_query(
        "SELECT id, die_number FROM engineering.dies WHERE id = ? AND is_active = 1",
        [die_id]
    )
    if not die:
        raise HTTPException(404, "Die not found")

    content = await file.read()
    if len(content) == 0:
        raise HTTPException(400, "Empty file")

    parsed = _parse_worknc_xml(content)

    if not parsed["programs"]:
        raise HTTPException(
            422,
            "Could not extract any operations from the WorkNC XML. "
            "Ensure the file contains Operation/Toolpath elements."
        )

    programs_created = 0
    tools_added = 0

    # Add tools to library (skip existing)
    for tool_data in parsed["tools"]:
        if not tool_data["tool_code"]:
            continue
        exists = db.execute_query(
            "SELECT id FROM engineering.cam_tool_libraries WHERE tool_code = ?",
            [tool_data["tool_code"]]
        )
        if not exists:
            db.execute_non_query("""
                INSERT INTO engineering.cam_tool_libraries (
                    tool_code, tool_type, diameter_mm, length_mm,
                    is_active, created_at, updated_at
                ) VALUES (?, ?, ?, ?, 1, SYSUTCDATETIME(), SYSUTCDATETIME())
            """, [
                tool_data["tool_code"], tool_data["tool_type"],
                tool_data["diameter_mm"], tool_data["length_mm"],
            ])
            tools_added += 1

    # Create CAM programs
    for prog in parsed["programs"]:
        # Build tool_list_json referencing tools used
        tool_list = []
        if prog.get("tool_code"):
            tool_list.append({"tool_code": prog["tool_code"]})

        db.execute_non_query("""
            INSERT INTO engineering.cam_programs_pew (
                die_id, program_name, program_type, estimated_time_minutes,
                tool_list_json, worknc_project_id, cam_source, status,
                company_id, created_by, created_at, updated_at, is_active
            ) VALUES (
                ?, ?, ?, ?,
                ?, ?, 'worknc', 'draft',
                ?, ?, SYSUTCDATETIME(), SYSUTCDATETIME(), 1
            )
        """, [
            die_id, prog["program_name"], prog["program_type"],
            prog["estimated_time_minutes"],
            json.dumps(tool_list) if tool_list else None,
            file.filename,
            user.get("company_id", 1), user.get("id"),
        ])
        programs_created += 1

    logger.info(
        "WorkNC import for die %s: %d programs, %d tools from %s",
        die["die_number"], programs_created, tools_added, file.filename
    )

    return {
        "message": f"WorkNC import complete: {programs_created} programs, {tools_added} new tools",
        "die_number": die["die_number"],
        "programs_created": programs_created,
        "tools_added": tools_added,
        "source_file": file.filename,
    }
