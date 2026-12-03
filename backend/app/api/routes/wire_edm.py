"""Rutas API para calculo de tiempos de mecanizado por electroerosion de hilo (Wire EDM).
Calculos de area de corte, tiempos, costes de material y maquina.
Incluye analisis de archivos STEP/STP para extraccion automatica de geometria.
"""
import logging
import os
import re
import tempfile
from typing import Optional, List
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.services.retry_patterns import NetworkRecoveryStrategy, FileIORecoveryStrategy
from app.exceptions import DependencyFailureError, FileIOError

logger = logging.getLogger(__name__)
router = APIRouter()
network_retry_strategy = NetworkRecoveryStrategy()
fileio_retry_strategy = FileIORecoveryStrategy()

# -- Pydantic models ---------------------------------------------------------


class WireEdmCalculationCreate(BaseModel):
    calculation_name: str = Field(..., max_length=200)
    die_id: Optional[str] = None
    component_ref: Optional[str] = None
    piece_length_mm: Optional[float] = None
    piece_width_mm: Optional[float] = None
    piece_height_mm: float  # altura punzon - REQUIRED
    material_id: Optional[str] = None
    material_name: str = Field(..., max_length=200)
    material_density_kg_m3: float = 7800
    material_price_eur_kg: float
    piece_weight_kg: Optional[float] = None  # if None, calculate from dimensions
    wire_cut_perimeter_mm: float
    num_starts: int = 1
    avg_speed_mm2_min: float
    speed_description: Optional[str] = None
    setup_time_min: float = 15
    threading_time_min: float = 3
    machine_id: Optional[str] = None
    machine_name: Optional[str] = None
    machine_rate_eur_h: float = 10
    wire_entry_mm: float = 6
    waste_factor: float = 1.8
    notes: Optional[str] = None


class WireEdmCalculationUpdate(BaseModel):
    calculation_name: Optional[str] = None
    die_id: Optional[str] = None
    component_ref: Optional[str] = None
    piece_length_mm: Optional[float] = None
    piece_width_mm: Optional[float] = None
    piece_height_mm: Optional[float] = None
    material_id: Optional[str] = None
    material_name: Optional[str] = None
    material_density_kg_m3: Optional[float] = None
    material_price_eur_kg: Optional[float] = None
    piece_weight_kg: Optional[float] = None
    wire_cut_perimeter_mm: Optional[float] = None
    num_starts: Optional[int] = None
    avg_speed_mm2_min: Optional[float] = None
    speed_description: Optional[str] = None
    setup_time_min: Optional[float] = None
    threading_time_min: Optional[float] = None
    machine_id: Optional[str] = None
    machine_name: Optional[str] = None
    machine_rate_eur_h: Optional[float] = None
    wire_entry_mm: Optional[float] = None
    waste_factor: Optional[float] = None
    notes: Optional[str] = None


class SpeedPresetCreate(BaseModel):
    preset_name: str = Field(..., max_length=200)
    material_group: str = Field(..., max_length=50)
    avg_speed_mm2_min: float
    description: Optional[str] = None


class MachineSpeedRow(BaseModel):
    height_mm: float
    speed_cut_mm2_min: Optional[float] = None
    speed_1pass_mm2_min: Optional[float] = None
    speed_2pass_mm2_min: Optional[float] = None
    speed_3pass_mm2_min: Optional[float] = None
    speed_cut2pass_mm2_min: Optional[float] = None
    notes: Optional[str] = None


class MachineSpeedTableUpdate(BaseModel):
    speeds: List[MachineSpeedRow]


# -- Helper: interpolate speed from machine speed table ----------------------


@catch_api_errors
def _interpolate_speed(rows: list, height_mm: float, pass_type: str = "cut2pass") -> dict:
    """Interpola velocidad de corte para una altura dada a partir de la tabla de velocidades."""
    col_map = {
        "cut": "speed_cut_mm2_min",
        "1pass": "speed_1pass_mm2_min",
        "2pass": "speed_2pass_mm2_min",
        "3pass": "speed_3pass_mm2_min",
        "cut2pass": "speed_cut2pass_mm2_min",
    }
    col = col_map.get(pass_type, "speed_cut2pass_mm2_min")

    if not rows:
        return {"height_mm": height_mm, "speed_mm2_min": None, "interpolated": False,
                "lower_height": None, "upper_height": None}

    # Sort by height
    sorted_rows = sorted(rows, key=lambda r: r.get("height_mm", 0))

    # Exact match
    for r in sorted_rows:
        if r.get("height_mm") == height_mm and r.get(col) is not None:
            return {"height_mm": height_mm, "speed_mm2_min": r[col], "interpolated": False,
                    "lower_height": None, "upper_height": None}

    # Below minimum
    if height_mm <= sorted_rows[0].get("height_mm", 0):
        speed = sorted_rows[0].get(col)
        return {"height_mm": height_mm, "speed_mm2_min": speed, "interpolated": False,
                "lower_height": None, "upper_height": sorted_rows[0].get("height_mm")}

    # Above maximum
    if height_mm >= sorted_rows[-1].get("height_mm", 0):
        speed = sorted_rows[-1].get(col)
        return {"height_mm": height_mm, "speed_mm2_min": speed, "interpolated": False,
                "lower_height": sorted_rows[-1].get("height_mm"), "upper_height": None}

    # Between two heights: linear interpolation
    lower = None
    upper = None
    for i in range(len(sorted_rows) - 1):
        h_low = sorted_rows[i].get("height_mm", 0)
        h_high = sorted_rows[i + 1].get("height_mm", 0)
        if h_low <= height_mm <= h_high:
            lower = sorted_rows[i]
            upper = sorted_rows[i + 1]
            break

    if lower is None or upper is None:
        return {"height_mm": height_mm, "speed_mm2_min": None, "interpolated": False,
                "lower_height": None, "upper_height": None}

    s_low = lower.get(col)
    s_high = upper.get(col)
    h_low = lower.get("height_mm", 0)
    h_high = upper.get("height_mm", 0)

    if s_low is None or s_high is None or h_high == h_low:
        speed = s_low if s_low is not None else s_high
        return {"height_mm": height_mm, "speed_mm2_min": speed, "interpolated": False,
                "lower_height": h_low, "upper_height": h_high}

    # Linear interpolation
    ratio = (height_mm - h_low) / (h_high - h_low)
    speed = s_low + ratio * (s_high - s_low)

    return {"height_mm": height_mm, "speed_mm2_min": round(speed, 4), "interpolated": True,
            "lower_height": h_low, "upper_height": h_high}


@catch_api_errors
def _lookup_machine_speed(db, machine_id: str, height_mm: float, company_id) -> Optional[float]:
    """Busca velocidad interpolada de la tabla de velocidades de la maquina."""
    rows = db.execute_query("""
        SELECT height_mm, speed_cut_mm2_min, speed_1pass_mm2_min,
               speed_2pass_mm2_min, speed_3pass_mm2_min, speed_cut2pass_mm2_min
        FROM engineering.wire_edm_machine_speeds
        WHERE machine_id = ? AND company_id = ?
        ORDER BY height_mm ASC
    """, [machine_id, company_id])
    if not rows:
        return None
    result = _interpolate_speed(rows, height_mm, "cut2pass")
    return result.get("speed_mm2_min")


# -- Helper: compute derived fields ------------------------------------------


@catch_api_errors
def _compute_fields(data: dict) -> dict:
    """Calcula campos derivados a partir de los datos de entrada."""
    height = data["piece_height_mm"]
    perimeter = data["wire_cut_perimeter_mm"]
    speed = data["avg_speed_mm2_min"]
    setup = data.get("setup_time_min", 15) or 15
    threading = data.get("threading_time_min", 3) or 3
    num_starts = data.get("num_starts", 1) or 1
    density = data.get("material_density_kg_m3", 7800) or 7800
    price_kg = data.get("material_price_eur_kg", 0) or 0
    rate_h = data.get("machine_rate_eur_h", 10) or 10
    wire_entry_mm = data.get("wire_entry_mm", 6) or 6
    waste_factor = data.get("waste_factor", 1.8) or 1.8

    # Weight: from dimensions if not provided
    weight = data.get("piece_weight_kg")
    length = data.get("piece_length_mm")
    width = data.get("piece_width_mm")
    if weight is None and length and width and height:
        volume_mm3 = length * width * height
        weight = (volume_mm3 / 1e9) * density  # mm3 -> m3 -> kg

    # Perimeter adjustment: +wire_entry_mm per start point
    effective_perimeter = perimeter + (wire_entry_mm * num_starts)

    # Cut calculations (using adjusted perimeter)
    cut_area_mm2 = effective_perimeter * height
    cut_time_min = cut_area_mm2 / speed if speed > 0 else 0
    total_time_min = cut_time_min + setup + (num_starts * threading)

    # Cost calculations with waste factor
    if weight:
        material_weight = weight * waste_factor  # waste multiplier
        material_cost_eur = material_weight * price_kg
    else:
        material_cost_eur = 0
    machine_cost_eur = (total_time_min / 60) * rate_h
    total_cost_eur = material_cost_eur + machine_cost_eur

    return {
        "piece_weight_kg": round(weight, 4) if weight else None,
        "cut_area_mm2": round(cut_area_mm2, 2),
        "cut_time_min": round(cut_time_min, 2),
        "total_time_min": round(total_time_min, 2),
        "material_cost_eur": round(material_cost_eur, 4),
        "machine_cost_eur": round(machine_cost_eur, 4),
        "total_cost_eur": round(total_cost_eur, 4),
    }


# -- GET /calculations -------------------------------------------------------


@router.get("/calculations")
@catch_api_errors
def list_calculations(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista todos los calculos de Wire EDM para la empresa del usuario."""
    rls_sql, rls_params = rls_company_filter(current_user, "c.")
    rows = db.execute_query(f"""
        SELECT c.id, c.calculation_name, c.die_id, c.component_ref,
               c.piece_length_mm, c.piece_width_mm, c.piece_height_mm,
               c.material_id, c.material_name, c.material_density_kg_m3,
               c.material_price_eur_kg, c.piece_weight_kg,
               c.wire_cut_perimeter_mm, c.num_starts, c.avg_speed_mm2_min,
               c.speed_description, c.setup_time_min, c.threading_time_min,
               c.machine_id, c.machine_name, c.machine_rate_eur_h,
               c.cut_area_mm2, c.cut_time_min, c.total_time_min,
               c.material_cost_eur, c.machine_cost_eur, c.total_cost_eur,
               c.notes, c.created_at, c.modified_at, c.created_by
        FROM engineering.wire_edm_calculations c
        WHERE c.is_active = 1
        AND {rls_sql}
        ORDER BY c.created_at DESC
    """, rls_params)
    return rows


# -- POST /calculations -------------------------------------------------------


@router.post("/calculations", status_code=201)
@catch_api_errors
def create_calculation(
    data: WireEdmCalculationCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Crea un nuevo calculo de Wire EDM con campos derivados auto-calculados."""
    input_dict = data.model_dump()

    user_id = current_user.get("staff_id")
    company_id = current_user.get("company_id")

    # Auto-lookup speed from machine speed table if not provided
    if data.machine_id and (not data.avg_speed_mm2_min or data.avg_speed_mm2_min == 0):
        looked_up = _lookup_machine_speed(db, data.machine_id, data.piece_height_mm, company_id)
        if looked_up:
            input_dict["avg_speed_mm2_min"] = looked_up

    computed = _compute_fields(input_dict)

    db.execute_non_query("""
        INSERT INTO engineering.wire_edm_calculations (
            calculation_name, die_id, component_ref,
            piece_length_mm, piece_width_mm, piece_height_mm,
            material_id, material_name, material_density_kg_m3,
            material_price_eur_kg, piece_weight_kg,
            wire_cut_perimeter_mm, num_starts, avg_speed_mm2_min,
            speed_description, setup_time_min, threading_time_min,
            machine_id, machine_name, machine_rate_eur_h,
            cut_area_mm2, cut_time_min, total_time_min,
            material_cost_eur, machine_cost_eur, total_cost_eur,
            notes, created_by, company_id
        ) VALUES (
            ?, ?, ?,
            ?, ?, ?,
            ?, ?, ?,
            ?, ?,
            ?, ?, ?,
            ?, ?, ?,
            ?, ?, ?,
            ?, ?, ?,
            ?, ?, ?,
            ?, ?, ?
        )
    """, [
        data.calculation_name, data.die_id, data.component_ref,
        data.piece_length_mm, data.piece_width_mm, data.piece_height_mm,
        data.material_id, data.material_name, data.material_density_kg_m3,
        data.material_price_eur_kg, computed["piece_weight_kg"],
        data.wire_cut_perimeter_mm, data.num_starts, data.avg_speed_mm2_min,
        data.speed_description, data.setup_time_min, data.threading_time_min,
        data.machine_id, data.machine_name, data.machine_rate_eur_h,
        computed["cut_area_mm2"], computed["cut_time_min"], computed["total_time_min"],
        computed["material_cost_eur"], computed["machine_cost_eur"], computed["total_cost_eur"],
        data.notes, user_id, company_id,
    ])

    # Retrieve created record
    new_row = db.execute_query("""
        SELECT TOP 1 id, calculation_name, die_id, component_ref,
               piece_length_mm, piece_width_mm, piece_height_mm,
               material_id, material_name, material_density_kg_m3,
               material_price_eur_kg, piece_weight_kg,
               wire_cut_perimeter_mm, num_starts, avg_speed_mm2_min,
               speed_description, setup_time_min, threading_time_min,
               machine_id, machine_name, machine_rate_eur_h,
               cut_area_mm2, cut_time_min, total_time_min,
               material_cost_eur, machine_cost_eur, total_cost_eur,
               notes, created_at, created_by, company_id
        FROM engineering.wire_edm_calculations
        WHERE created_by = ? AND company_id = ? AND is_active = 1
        ORDER BY created_at DESC
    """, [user_id, company_id])

    return new_row[0] if new_row else {"created": True, **computed}


# -- GET /calculations/{id} ---------------------------------------------------


@router.get("/calculations/{calculation_id}")
@catch_api_errors
def get_calculation(
    calculation_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtiene detalle de un calculo de Wire EDM."""
    rls_sql, rls_params = rls_company_filter(current_user, "c.")
    row = db.execute_query(f"""
        SELECT c.id, c.calculation_name, c.die_id, c.component_ref,
               c.piece_length_mm, c.piece_width_mm, c.piece_height_mm,
               c.material_id, c.material_name, c.material_density_kg_m3,
               c.material_price_eur_kg, c.piece_weight_kg,
               c.wire_cut_perimeter_mm, c.num_starts, c.avg_speed_mm2_min,
               c.speed_description, c.setup_time_min, c.threading_time_min,
               c.machine_id, c.machine_name, c.machine_rate_eur_h,
               c.cut_area_mm2, c.cut_time_min, c.total_time_min,
               c.material_cost_eur, c.machine_cost_eur, c.total_cost_eur,
               c.notes, c.created_at, c.modified_at, c.created_by, c.company_id
        FROM engineering.wire_edm_calculations c
        WHERE c.id = ? AND c.is_active = 1
        AND {rls_sql}
    """, [str(calculation_id)] + rls_params)

    if not row:
        raise HTTPException(status_code=404, detail="Calculo no encontrado")
    return row[0]


# -- PUT /calculations/{id} ---------------------------------------------------


@router.put("/calculations/{calculation_id}")
@catch_api_errors
def update_calculation(
    calculation_id: UUID,
    data: WireEdmCalculationUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualiza un calculo de Wire EDM y recalcula campos derivados."""
    rls_sql, rls_params = rls_company_filter(current_user, "c.")

    # Fetch current record to merge with updates
    existing = db.execute_query(f"""
        SELECT c.calculation_name, c.die_id, c.component_ref,
               c.piece_length_mm, c.piece_width_mm, c.piece_height_mm,
               c.material_id, c.material_name, c.material_density_kg_m3,
               c.material_price_eur_kg, c.piece_weight_kg,
               c.wire_cut_perimeter_mm, c.num_starts, c.avg_speed_mm2_min,
               c.speed_description, c.setup_time_min, c.threading_time_min,
               c.machine_id, c.machine_name, c.machine_rate_eur_h,
               c.notes
        FROM engineering.wire_edm_calculations c
        WHERE c.id = ? AND c.is_active = 1
        AND {rls_sql}
    """, [str(calculation_id)] + rls_params)

    if not existing:
        raise HTTPException(status_code=404, detail="Calculo no encontrado")

    # Merge: use new values where provided, keep existing otherwise
    current = dict(existing[0])
    update_data = data.model_dump(exclude_unset=True)
    for key, val in update_data.items():
        current[key] = val

    # Auto-lookup speed from machine speed table if not provided
    machine_id = current.get("machine_id")
    speed = current.get("avg_speed_mm2_min")
    height = current.get("piece_height_mm")
    if machine_id and height and (not speed or speed == 0):
        company_id = current_user.get("company_id")
        looked_up = _lookup_machine_speed(db, machine_id, height, company_id)
        if looked_up:
            current["avg_speed_mm2_min"] = looked_up

    # Recalculate derived fields
    computed = _compute_fields(current)

    db.execute_non_query(f"""
        UPDATE engineering.wire_edm_calculations SET
            calculation_name = ?, die_id = ?, component_ref = ?,
            piece_length_mm = ?, piece_width_mm = ?, piece_height_mm = ?,
            material_id = ?, material_name = ?, material_density_kg_m3 = ?,
            material_price_eur_kg = ?, piece_weight_kg = ?,
            wire_cut_perimeter_mm = ?, num_starts = ?, avg_speed_mm2_min = ?,
            speed_description = ?, setup_time_min = ?, threading_time_min = ?,
            machine_id = ?, machine_name = ?, machine_rate_eur_h = ?,
            cut_area_mm2 = ?, cut_time_min = ?, total_time_min = ?,
            material_cost_eur = ?, machine_cost_eur = ?, total_cost_eur = ?,
            notes = ?, modified_at = SYSUTCDATETIME()
        WHERE id = ? AND company_id = ?
    """, [
        current["calculation_name"], current.get("die_id"), current.get("component_ref"),
        current.get("piece_length_mm"), current.get("piece_width_mm"), current["piece_height_mm"],
        current.get("material_id"), current["material_name"], current.get("material_density_kg_m3"),
        current.get("material_price_eur_kg"), computed["piece_weight_kg"],
        current["wire_cut_perimeter_mm"], current.get("num_starts"), current["avg_speed_mm2_min"],
        current.get("speed_description"), current.get("setup_time_min"), current.get("threading_time_min"),
        current.get("machine_id"), current.get("machine_name"), current.get("machine_rate_eur_h"),
        computed["cut_area_mm2"], computed["cut_time_min"], computed["total_time_min"],
        computed["material_cost_eur"], computed["machine_cost_eur"], computed["total_cost_eur"],
        current.get("notes"),
        str(calculation_id), current_user.get("company_id"),
    ])

    return {"updated": True, "id": str(calculation_id), **computed}


# -- DELETE /calculations/{id} ------------------------------------------------


@router.delete("/calculations/{calculation_id}")
@catch_api_errors
def delete_calculation(
    calculation_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Soft-delete de un calculo de Wire EDM."""
    rls_sql, rls_params = rls_company_filter(current_user, "")

    existing = db.execute_scalar(f"""
        SELECT COUNT(*) FROM engineering.wire_edm_calculations
        WHERE id = ? AND is_active = 1
        AND {rls_sql}
    """, [str(calculation_id)] + rls_params)

    if not existing:
        raise HTTPException(status_code=404, detail="Calculo no encontrado")

    db.execute_non_query(
        "UPDATE engineering.wire_edm_calculations SET is_active = 0, modified_at = SYSUTCDATETIME() WHERE id = ? AND company_id = ?",
        [str(calculation_id), current_user.get("company_id")],
    )
    return {"deleted": True}


# -- GET /speed-presets -------------------------------------------------------


@router.get("/speed-presets")
@catch_api_errors
def list_speed_presets(
    material_group: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista presets de velocidad de corte Wire EDM, opcionalmente filtrados por grupo de material."""
    rls_sql, rls_params = rls_company_filter(current_user, "p.")
    sql = f"""
        SELECT p.id, p.preset_name, p.material_group,
               p.avg_speed_mm2_min, p.description,
               p.machine_category, p.is_default,
               p.steel_grade, p.hardness_hrc_min, p.hardness_hrc_max,
               p.speed_rough_mm2_min, p.speed_skim_mm2_min,
               p.wire_diameter_mm, p.num_passes_typical, p.source,
               p.created_at
        FROM engineering.wire_edm_speed_presets p
        WHERE p.is_active = 1
        AND {rls_sql}
    """
    params = list(rls_params)
    if material_group:
        sql += " AND p.material_group = ?"
        params.append(material_group)
    sql += " ORDER BY p.material_group, ISNULL(p.steel_grade, 'zzz'), p.avg_speed_mm2_min DESC"
    return db.execute_query(sql, params)


# -- POST /speed-presets ------------------------------------------------------


@router.post("/speed-presets", status_code=201)
@catch_api_errors
def create_speed_preset(
    data: SpeedPresetCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Crea un preset de velocidad de corte personalizado."""
    company_id = current_user.get("company_id")
    user_id = current_user.get("staff_id")

    db.execute_non_query("""
        INSERT INTO engineering.wire_edm_speed_presets (
            preset_name, material_group,
            avg_speed_mm2_min, description, machine_category, company_id
        ) VALUES (?, ?, ?, ?, ?, ?)
    """, [
        data.preset_name, data.material_group,
        data.avg_speed_mm2_min, data.description,
        "edm_wire", company_id,
    ])
    return {"created": True}


# -- GET /materials -----------------------------------------------------------


@router.get("/materials")
@catch_api_errors
def list_materials(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista materiales disponibles para Wire EDM (acero, HSS, carburo, etc.)."""
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    rows = db.execute_query(f"""
        SELECT m.id, m.code, m.name, m.material_group,
               m.density_kg_m3, m.hardness_hrc
        FROM master.materials m
        WHERE m.is_active = 1
        AND m.material_group IN ('steel', 'hss', 'carbide', 'tool_steel', 'stainless_steel')
        AND {rls_sql}
        ORDER BY m.material_group, m.name
    """, rls_params)
    return rows


# -- GET /machines ------------------------------------------------------------


@router.get("/machines")
@catch_api_errors
def list_wire_edm_machines(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista maquinas de electroerosion de hilo."""
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    rows = db.execute_query(f"""
        SELECT m.id, m.name, m.manufacturer, m.model,
               m.machine_rate_eur_hour AS rate_eur_h
        FROM master.machines m
        WHERE m.is_active = 1
        AND m.machine_category = 'edm_wire'
        AND {rls_sql}
        ORDER BY m.name
    """, rls_params)
    return rows


# -- POST /calculate-preview --------------------------------------------------


@router.post("/calculate-preview")
@catch_api_errors
def calculate_preview(
    data: WireEdmCalculationCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Calcula campos derivados sin guardar en BD. Util para preview en frontend."""
    input_dict = data.model_dump()

    # Auto-lookup speed from machine speed table if not provided
    if data.machine_id and (not data.avg_speed_mm2_min or data.avg_speed_mm2_min == 0):
        company_id = current_user.get("company_id")
        looked_up = _lookup_machine_speed(db, data.machine_id, data.piece_height_mm, company_id)
        if looked_up:
            input_dict["avg_speed_mm2_min"] = looked_up

    computed = _compute_fields(input_dict)
    return {
        "calculation_name": data.calculation_name,
        "material_name": data.material_name,
        **computed,
    }


# -- GET /machines/{machine_id}/speeds ----------------------------------------


@router.get("/machines/{machine_id}/speeds")
@catch_api_errors
def get_machine_speeds(
    machine_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtiene la tabla de velocidades de corte para una maquina de hilo."""
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    rows = db.execute_query(f"""
        SELECT s.id, s.machine_id, s.height_mm,
               s.speed_cut_mm2_min, s.speed_1pass_mm2_min,
               s.speed_2pass_mm2_min, s.speed_3pass_mm2_min,
               s.speed_cut2pass_mm2_min, s.notes,
               s.created_at, s.modified_at
        FROM engineering.wire_edm_machine_speeds s
        WHERE s.machine_id = ?
        AND {rls_sql}
        ORDER BY s.height_mm ASC
    """, [machine_id] + list(rls_params))
    return rows


# -- PUT /machines/{machine_id}/speeds ----------------------------------------


@router.put("/machines/{machine_id}/speeds")
@catch_api_errors
def upsert_machine_speeds(
    machine_id: str,
    data: MachineSpeedTableUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Upsert completo de la tabla de velocidades para una maquina (DELETE+INSERT)."""
    company_id = current_user.get("company_id")
    user_id = current_user.get("staff_id")

    # Verify machine exists and belongs to company
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    machine = db.execute_query(f"""
        SELECT m.id FROM master.machines m
        WHERE m.id = ? AND m.is_active = 1
        AND {rls_sql}
    """, [machine_id] + list(rls_params))
    if not machine:
        raise HTTPException(status_code=404, detail="Maquina no encontrada")

    # Delete existing speeds for this machine+company
    db.execute_non_query("""
        DELETE FROM engineering.wire_edm_machine_speeds
        WHERE machine_id = ? AND company_id = ?
    """, [machine_id, company_id])

    # Insert new rows — bulk via OPENJSON (1 query vs N)
    import json as _json
    speeds_json = _json.dumps([
        {
            "height_mm": row.height_mm,
            "speed_cut": row.speed_cut_mm2_min,
            "speed_1pass": row.speed_1pass_mm2_min,
            "speed_2pass": row.speed_2pass_mm2_min,
            "speed_3pass": row.speed_3pass_mm2_min,
            "speed_cut2pass": row.speed_cut2pass_mm2_min,
            "notes": row.notes or "",
        }
        for row in data.speeds
    ])
    db.execute_non_query("""
        INSERT INTO engineering.wire_edm_machine_speeds (
            machine_id, height_mm,
            speed_cut_mm2_min, speed_1pass_mm2_min,
            speed_2pass_mm2_min, speed_3pass_mm2_min,
            speed_cut2pass_mm2_min, notes,
            company_id, created_by
        )
        SELECT CAST(? AS UNIQUEIDENTIFIER), j.height_mm,
               j.speed_cut, j.speed_1pass,
               j.speed_2pass, j.speed_3pass,
               j.speed_cut2pass, j.notes,
               CAST(? AS UNIQUEIDENTIFIER), ?
        FROM OPENJSON(?) WITH (
            height_mm          FLOAT         '$.height_mm',
            speed_cut          FLOAT         '$.speed_cut',
            speed_1pass        FLOAT         '$.speed_1pass',
            speed_2pass        FLOAT         '$.speed_2pass',
            speed_3pass        FLOAT         '$.speed_3pass',
            speed_cut2pass     FLOAT         '$.speed_cut2pass',
            notes              NVARCHAR(500) '$.notes'
        ) j
    """, [machine_id, company_id, user_id, speeds_json])

    return {"updated": True, "machine_id": machine_id, "rows": len(data.speeds)}


# -- GET /machines/{machine_id}/interpolate-speed -----------------------------


@router.get("/machines/{machine_id}/interpolate-speed")
@catch_api_errors
def interpolate_machine_speed(
    machine_id: str,
    height_mm: float = Query(..., description="Altura de la pieza en mm"),
    pass_type: str = Query("cut2pass", description="Tipo de pasada: cut, 1pass, 2pass, 3pass, cut2pass"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtiene velocidad interpolada para una altura y maquina dados."""
    valid_pass_types = ("cut", "1pass", "2pass", "3pass", "cut2pass")
    if pass_type not in valid_pass_types:
        raise HTTPException(status_code=400, detail=f"pass_type debe ser uno de: {', '.join(valid_pass_types)}")

    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    rows = db.execute_query(f"""
        SELECT s.height_mm, s.speed_cut_mm2_min, s.speed_1pass_mm2_min,
               s.speed_2pass_mm2_min, s.speed_3pass_mm2_min, s.speed_cut2pass_mm2_min
        FROM engineering.wire_edm_machine_speeds s
        WHERE s.machine_id = ?
        AND {rls_sql}
        ORDER BY s.height_mm ASC
    """, [machine_id] + list(rls_params))

    if not rows:
        raise HTTPException(status_code=404, detail="No hay tabla de velocidades para esta maquina")

    result = _interpolate_speed(rows, height_mm, pass_type)
    return result


# -- POST /wkf-inspect (diagnóstico XML estructura WKF) -----------------------


@router.post("/wkf-inspect")
@catch_api_errors
async def wkf_inspect(
    file: UploadFile = File(...),
    current_user: dict = Depends(require_security_level(3)),
):
    """Endpoint diagnóstico: extrae y devuelve estructura XML del WKF (primeros 8KB por fichero).

    Útil para entender el formato Cache.xml de VISI y calibrar el parser.
    Solo accesible para nivel de seguridad 3+.
    """
    import tempfile as _tf2
    content = await file.read()
    ext = os.path.splitext(file.filename or "")[1].lower()
    if ext != ".wkf":
        raise HTTPException(status_code=400, detail="Solo archivos .wkf")

    tmp_path = None
    try:
        async def extract_and_analyze():
            with tempfile.NamedTemporaryFile(suffix=".wkf", delete=False) as tmp:
                tmp.write(content)
                tmp_path_inner = tmp.name

            try:
                from app.services.wkf_extractor_service import extract_wkf_xmls
                xmls = extract_wkf_xmls(tmp_path_inner)

                preview = {}
                for fname, xml_text in xmls.items():
                    import defusedxml.ElementTree as _ET2  # XXE-safe (bandit B314)
                    tags_found = set()
                    try:
                        root2 = _ET2.fromstring(xml_text)
                        for el in root2.iter():
                            t = el.tag.split("}")[-1] if "}" in el.tag else el.tag
                            tags_found.add(t)
                            if len(tags_found) > 200:
                                break
                    except (_ET2.ParseError, ValueError, TypeError):
                        logger.debug("WKF inspect: XML parse error for %s", fname)
                    except Exception as e:
                        logger.exception("WKF inspect: unexpected error parsing %s", fname)
                    preview[fname] = {
                        "size_bytes": len(xml_text),
                        "first_500_chars": xml_text[:500],
                        "tags_found": sorted(tags_found)[:100],
                    }

                return {"file": file.filename, "xmls_extracted": len(xmls), "preview": preview}
            finally:
                if tmp_path_inner and os.path.exists(tmp_path_inner):
                    os.unlink(tmp_path_inner)

        try:
            result = await network_retry_strategy.execute_with_retry(
                extract_and_analyze,
                operation_name="wkf_inspect_extract"
            )
            return result
        except DependencyFailureError as e:
            logger.error(f"WKF inspection failed after retries: {e.detail}")
            raise HTTPException(status_code=503, detail="WKF extraction service temporarily unavailable")

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Unexpected error in wkf_inspect: {str(e)}")
        raise HTTPException(500, "Error inspecting WKF file")


# -- POST /analyze-files -------------------------------------------------------

ALLOWED_EXTENSIONS = {".step", ".stp", ".iges", ".igs", ".wkf"}
MAX_FILE_SIZE_MB = 100


@router.post("/analyze-files")
@catch_api_errors
async def analyze_files(
    files: List[UploadFile] = File(..., description="Archivos STEP/STP/IGES/WKF(VISI) para analizar"),
    current_user: dict = Depends(require_security_level(2)),
):
    """Analiza uno o mas archivos de geometria 3D y devuelve perimetro, altura, volumen, etc.

    Formatos soportados:
    - STEP/STP/IGES: Analisis completo con cadquery (bbox, volumen, agujeros, perimetro)
    - WKF (VISI nativo): Extrae XML del ZIP, lee bodies/components/strip study

    Para cada archivo:
    - Extrae bounding box (length, width, height)
    - Calcula volumen y area superficial
    - Detecta agujeros cilindricos (solo STEP)
    - Extrae referencia de troquel del nombre del archivo
    - Devuelve datos listos para rellenar el formulario de calculo Wire EDM
    """
    if not files:
        raise HTTPException(status_code=400, detail="No se han proporcionado archivos")
    if len(files) > 20:
        raise HTTPException(status_code=400, detail="Maximo 20 archivos por peticion")

    results = []

    for upload_file in files:
        filename = upload_file.filename or "unknown"
        ext = os.path.splitext(filename)[1].lower()

        # Validate extension
        if ext not in ALLOWED_EXTENSIONS:
            results.append({
                "filename": filename,
                "status": "error",
                "error": f"Extension no soportada: {ext}. Usa: {', '.join(sorted(ALLOWED_EXTENSIONS))}",
            })
            continue

        # Read file content
        content = await upload_file.read()
        size_mb = len(content) / (1024 * 1024)
        if size_mb > MAX_FILE_SIZE_MB:
            results.append({
                "filename": filename,
                "status": "error",
                "error": f"Archivo demasiado grande: {size_mb:.1f}MB (max {MAX_FILE_SIZE_MB}MB)",
            })
            continue

        # Write to temp file for analysis with FileIO recovery
        async def perform_file_analysis():
            tmp_path = None
            try:
                with tempfile.NamedTemporaryFile(delete=False, suffix=ext) as tmp:
                    tmp.write(content)
                    tmp_path = tmp.name

                # Route to appropriate analyzer
                if ext == ".wkf":
                    analysis = _analyze_wkf_file(tmp_path, filename)
                else:
                    analysis = _analyze_geometry_file(tmp_path, filename)
                return analysis
            finally:
                if tmp_path and os.path.exists(tmp_path):
                    try:
                        os.unlink(tmp_path)
                    except OSError:
                        pass

        try:
            analysis = await fileio_retry_strategy.execute_with_retry(
                perform_file_analysis,
                operation_name=f"analyze_file_{filename}"
            )
            results.append(analysis)
        except FileIOError as e:
            logger.error(f"File analysis failed after retries for {filename}: {e.detail}")
            results.append({
                "filename": filename,
                "status": "error",
                "error": "Error al procesar archivo (I/O)",
            })
        except (ValueError, TypeError, KeyError, IndexError) as e:
            logger.exception("File analysis: data error processing %s", filename)
            results.append({
                "filename": filename,
                "status": "error",
                "error": "Error al procesar archivo",
            })
        except Exception as e:
            logger.exception("File analysis: unexpected error processing %s", filename)
            results.append({
                "filename": filename,
                "status": "error",
                "error": f"Error inesperado: {str(e)[:200]}",
            })

    return {"analyses": results, "total": len(results), "success": sum(1 for r in results if r.get("status") == "completed")}


@catch_api_errors
def _analyze_geometry_file(file_path: str, original_filename: str) -> dict:
    """Analiza un archivo STEP/IGES y extrae metricas relevantes para Wire EDM."""
    from datetime import datetime
    import math

    result = {
        "filename": original_filename,
        "status": "pending",
        "bbox_length_mm": None,
        "bbox_width_mm": None,
        "bbox_height_mm": None,
        "total_volume_mm3": None,
        "total_surface_area_mm2": None,
        "num_holes": 0,
        "num_faces": 0,
        "num_edges": 0,
        "die_reference": None,
        "estimated_perimeter_mm": None,
        "engine": "none",
    }

    # Try to extract die reference from filename
    die_ref = _extract_die_ref(original_filename)
    if die_ref:
        result["die_reference"] = die_ref

    start = datetime.now()

    # Try cadquery engine first
    try:
        import cadquery as cq
        from OCP.GProp import GProp_GProps
        from OCP.BRepGProp import BRepGProp
        from OCP.TopAbs import TopAbs_FACE, TopAbs_EDGE, TopAbs_VERTEX, TopAbs_SOLID
        from OCP.TopExp import TopExp_Explorer
        from OCP.BRepAdaptor import BRepAdaptor_Surface
        from OCP.GeomAbs import GeomAbs_Cylinder

        shape = cq.importers.importStep(file_path)
        solid = shape.val()
        wrapped = solid.wrapped

        # Bounding Box
        bb = solid.BoundingBox()
        result["bbox_length_mm"] = round(bb.xlen, 3)
        result["bbox_width_mm"] = round(bb.ylen, 3)
        result["bbox_height_mm"] = round(bb.zlen, 3)

        # Volume
        vprops = GProp_GProps()
        BRepGProp.VolumeProperties_s(wrapped, vprops)
        result["total_volume_mm3"] = round(abs(vprops.Mass()), 3)

        # Surface area
        sprops = GProp_GProps()
        BRepGProp.SurfaceProperties_s(wrapped, sprops)
        result["total_surface_area_mm2"] = round(abs(sprops.Mass()), 3)

        # Topology counts
        result["num_faces"] = _count_topo(wrapped, TopAbs_FACE)
        result["num_edges"] = _count_topo(wrapped, TopAbs_EDGE)

        # Detect cylindrical holes
        from OCP.TopoDS import TopoDS
        holes = []
        explorer = TopExp_Explorer(wrapped, TopAbs_FACE)
        while explorer.More():
            try:
                face = TopoDS.Face_s(explorer.Current())
                adaptor = BRepAdaptor_Surface(face)
                if adaptor.GetType() == GeomAbs_Cylinder:
                    cyl = adaptor.Cylinder()
                    diameter = round(cyl.Radius() * 2.0, 3)
                    holes.append({"diameter_mm": diameter, "type": "cylindrical"})
            except (AttributeError, TypeError, ValueError):
                logger.debug("Geometry analysis: non-cylindrical face detected")
            except Exception as e:
                logger.exception("Geometry analysis: unexpected error detecting cylindrical hole")
            explorer.Next()

        result["num_holes"] = len(holes)
        if holes:
            result["holes"] = holes

        # Estimate wire cut perimeter from bounding box cross-section
        # For a rectangular punch, perimeter ~ 2*(length + width)
        # This is an approximation - the actual wire path may differ
        if result["bbox_length_mm"] and result["bbox_width_mm"]:
            result["estimated_perimeter_mm"] = round(
                2 * (result["bbox_length_mm"] + result["bbox_width_mm"]), 3
            )

        result["status"] = "completed"
        result["engine"] = "cadquery"

    except ImportError:
        # No cadquery available - try basic file parsing
        logger.info("cadquery no disponible, analisis basico para %s", original_filename)
        result["status"] = "partial"
        result["engine"] = "metadata"
        result["warning"] = "Motor CAD (cadquery) no disponible. Solo metadatos basicos."

    except (AttributeError, TypeError, ValueError, IndexError, KeyError):
        logger.debug("Geometry analysis: cadquery incomplete for %s (missing geometry data)", original_filename)
        result["status"] = "partial"
        result["engine"] = "metadata"
        result["warning"] = "Motor CAD (cadquery) incompleto. Datos basicos disponibles."

    except Exception as e:
        logger.exception("Geometry analysis: unexpected error in cadquery for %s", original_filename)
        result["status"] = "failed"
        result["error"] = str(e)[:300]

    elapsed = (datetime.now() - start).total_seconds() * 1000
    result["analysis_duration_ms"] = int(elapsed)
    return result


@catch_api_errors
def _count_topo(wrapped, shape_type) -> int:
    """Cuenta entidades topologicas de un tipo en un shape OCP."""
    try:
        from OCP.TopExp import TopExp_Explorer
        explorer = TopExp_Explorer(wrapped, shape_type)
        count = 0
        while explorer.More():
            count += 1
            explorer.Next()
        return count
    except (AttributeError, TypeError, IndexError):
        logger.debug("Topology count: invalid shape or type")
        return 0
    except Exception as e:
        logger.exception("Topology count: unexpected error")
        return 0


@catch_api_errors
def _extract_die_ref(filename: str) -> Optional[str]:
    """Extrae referencia de troquel del nombre del archivo."""
    import re
    patterns = [
        r"(M-\d{4}(?:-\d{2})?)",       # M-2503 o M-2503-00
        r"(TROQUEL[_-]?\d+)",            # TROQUEL-123
        r"(DIE[_-]?\d+)",                # DIE-456
        r"(TR\d{4,})",                    # TR2503
        r"(POS\d{2}(?:-\d{2})?)",        # POS01-00
    ]
    for pat in patterns:
        m = re.search(pat, filename, re.IGNORECASE)
        if m:
            return m.group(1).upper()
    return None


@catch_api_errors
def _analyze_wkf_file(file_path: str, original_filename: str) -> dict:
    """Analiza un archivo WKF nativo de VISI y extrae geometria para Wire EDM.

    Los WKF pueden ser ZIP estandar o archivos comprimidos propietarios de VISI.
    Intentamos: 1) zipfile nativo, 2) 7za.exe de Hexagon, 3) lectura binaria.
    """
    import zipfile
    import defusedxml.ElementTree as ET  # XXE-safe (bandit B314)
    from datetime import datetime

    result = {
        "filename": original_filename,
        "status": "pending",
        "bbox_length_mm": None,
        "bbox_width_mm": None,
        "bbox_height_mm": None,
        "total_volume_mm3": None,
        "total_surface_area_mm2": None,
        "num_holes": 0,
        "num_faces": 0,
        "num_edges": 0,
        "die_reference": None,
        "estimated_perimeter_mm": None,
        "engine": "none",
    }

    die_ref = _extract_die_ref(original_filename)
    if die_ref:
        result["die_reference"] = die_ref

    start = datetime.now()

    try:
        # Extract XML contents — try multiple methods
        xml_contents: dict[str, str] = {}

        # Method 1: Standard zipfile (WKF v26-v28 sin cifrar al inicio)
        if zipfile.is_zipfile(file_path):
            try:
                with zipfile.ZipFile(file_path, "r") as zf:
                    for name in zf.namelist():
                        if name.lower().endswith(".xml"):
                            try:
                                xml_contents[name] = zf.read(name).decode("utf-8", errors="replace")
                            except (UnicodeDecodeError, ValueError, KeyError):
                                logger.debug("WKF zipfile: XML decode error for %s", name)
                            except Exception as e:
                                logger.debug("WKF zipfile: unexpected error reading %s", name)
                if xml_contents:
                    logger.info("WKF %s: extraido con zipfile (%d XMLs)", original_filename, len(xml_contents))
            except (OSError, IOError, ValueError):
                logger.debug("WKF zipfile: unable to extract ZIP contents")
            except Exception as e:
                logger.debug("WKF zipfile fallback: %s", e)

        # Method 2: 7za.exe con contraseñas VISI + soporte WKF v29/v30 (ZIP embebido)
        if not xml_contents:
            try:
                from app.services.wkf_extractor_service import find_7za, find_embedded_zip_offset
                import subprocess, tempfile as _tf, os as _os
                exe = find_7za()
                if exe:
                    tmp_dir = _tf.mkdtemp(prefix="paver_wkf_")
                    WRONG_PWD_SIGS = [
                        "wrong password", "incorrect password",
                        "crc failed", "crc error", "data error",
                        "cannot open", "can not open",
                    ]
                    # Lista ampliada para VISI 2025.x (v29/v30) — incluye marca Vero + variantes Hexagon
                    VISI_PWDS = [
                        "hexagon", "Hexagon", "HEXAGON",
                        "hexagon2025", "hexagon2025.2", "Hexagon2025.2",
                        "hexagon2024", "hexagon.2025", "Hexagon.2025",
                        "vero", "Vero", "VERO", "VeroSoftware",
                        "progress", "Progress", "PROGRESS",
                        "ProgressTool", "progresstool", "ProgressDie",
                        "VisiProgress", "visiProgress",
                        "visi", "VISI", "visi.30", "VISI.30",
                        "HxGNVisi2025", "hxgnvisi",
                        "paver", "Paver", "PAVER", "paver2025",
                        "WorkXplore", "workxplore", "3dxpert", "edgecam",
                        "manufacturing", "",
                    ]

                    # WKF v29/v30: buscar ZIP embebido (cabecera VISI-CAD + ZIP al final)
                    actual_7za_target = file_path
                    _embedded_zip_tmp = None
                    zip_offset = find_embedded_zip_offset(file_path)
                    if zip_offset > 1000:
                        logger.info("WKF v29/v30 '%s': ZIP embebido en offset %d", original_filename, zip_offset)
                        try:
                            with open(file_path, "rb") as _f:
                                _f.seek(zip_offset)
                                _zip_data = _f.read()
                            _emb_tmp = _tf.NamedTemporaryFile(suffix=".zip", delete=False, prefix="paver_wkf_emb_")
                            _emb_tmp.write(_zip_data)
                            _emb_tmp.close()
                            _embedded_zip_tmp = _emb_tmp.name
                            actual_7za_target = _embedded_zip_tmp
                        except (OSError, IOError, ValueError):
                            logger.debug("WKF ZIP embebido: read/write error during extraction")
                        except Exception as _e:
                            logger.debug("WKF ZIP embebido: no se pudo extraer: %s", _e)

                    # Límite global: máx 20s para todo el loop de contraseñas
                    # 7za responde en <500ms si la pwd es incorrecta, timeout 4s es suficiente
                    import time as _time
                    _loop_start = _time.time()
                    _MAX_LOOP_SECS = 20

                    for pwd in VISI_PWDS:
                        if _time.time() - _loop_start > _MAX_LOOP_SECS:
                            logger.warning("WKF '%s': loop contraseñas abortado por timeout global (%ds)", original_filename, _MAX_LOOP_SECS)
                            break
                        args = [exe, "x", actual_7za_target, f"-o{tmp_dir}", "-y"]
                        if pwd:
                            args.append(f"-p{pwd}")
                        try:
                            r = subprocess.run(args, capture_output=True, text=True, timeout=4)
                        except subprocess.TimeoutExpired:
                            logger.debug("WKF 7za timeout pwd='%s'", pwd)
                            continue
                        combined = (r.stdout + r.stderr).lower()
                        if r.returncode == 0 or "everything is ok" in combined:
                            for root_d, _dirs, files in _os.walk(tmp_dir):
                                for fname in files:
                                    fpath = _os.path.join(root_d, fname)
                                    try:
                                        for enc in ("utf-8", "latin-1", "cp1252"):
                                            try:
                                                with open(fpath, "r", encoding=enc) as f:
                                                    xml_contents[fname] = f.read()
                                                break
                                            except UnicodeDecodeError:
                                                logger.debug("WKF file read: encoding %s failed for %s", enc, fname)
                                            except (OSError, IOError):
                                                logger.debug("WKF file read: IO error with %s", fname)
                                                break
                                            except Exception as _enc_e:
                                                logger.debug("WKF file read: unexpected error with encoding %s", enc)
                                    except (OSError, IOError):
                                        logger.debug("WKF file read: IO error processing %s", fname)
                                    except Exception as _file_e:
                                        logger.debug("WKF file read: unexpected error processing %s", fname)
                            if xml_contents:
                                logger.info("WKF %s: extraido amb 7za+pwd='%s' offset=%d (%d files)",
                                            original_filename, pwd if pwd else '(buit)', zip_offset, len(xml_contents))
                                break
                        else:
                            logger.debug("WKF 7za pwd='%s' → fail (%s), provant seg.", pwd, combined[:80])
                            continue

                    # Limpiar ZIP temporal
                    if _embedded_zip_tmp:
                        try:
                            _os.unlink(_embedded_zip_tmp)
                        except (OSError, IOError):
                            pass
            except (OSError, IOError, ValueError, TypeError, KeyError) as e:
                logger.debug("WKF extraction data error: %s", str(e))
            except Exception as e:
                logger.debug("WKF 7za fallback: %s", e)

        # Method 3: VISI COM automation (BatchConverter.exe) — DESHABILITADO en flujo automático
        # BatchConverter es GUI y abre ventana en el escritorio sin interacción del usuario.
        # Solo se puede usar cuando el usuario lo solicita explícitamente desde el frontend.
        # Para activarlo: llamar _analyze_wkf_file_with_visi_com() directamente.
        # step_tmp = None  ← deshabilitado intencionalmente

        if not xml_contents:
            result["status"] = "partial"
            result["engine"] = "wkf_error"
            result["warning"] = (
                "WKF xifrat amb contrasenya desconeguda. "
                "Obre el fitxer a VISI → Fitxer → Exporta → STEP/STP → puja el .stp aquí."
            )
            result["hint"] = (
                "També pots usar /wkf-inspect per diagnosticar l'estructura del fitxer."
            )
            elapsed = (datetime.now() - start).total_seconds() * 1000
            result["analysis_duration_ms"] = int(elapsed)
            return result

        # 3. Parse XML for geometry data — VISI Cache.xml
        components = []
        strip_data = {}

        # --- Tags VISI uses for container elements (body/solid/part) ---
        CONTAINER_TAGS = {
            "body", "component", "part", "solid", "assembly",
            # VISI-specific
            "entity", "object", "item", "element", "feature",
            "visiobject", "visibody", "visisolid", "visimodel",
            "cad_body", "cad_solid", "cad_entity", "cad_object",
            "wireframe", "surface", "brep", "shell",
        }
        # --- Numeric child tags for bbox dimensions ---
        BBOX_X_TAGS = {"bbox_x", "bboxsizex", "boundingbox_x", "xsize", "sizex",
                       "xdim", "dimx", "width", "length", "dx", "size_x",
                       "xmin", "x_min", "xmax", "x_max", "x_size",
                       "sizewidth", "sizeheight",  # sometimes swapped
                       }
        BBOX_Y_TAGS = {"bbox_y", "bboxsizey", "boundingbox_y", "ysize", "sizey",
                       "ydim", "dimy", "height", "dy", "size_y",
                       "ymin", "y_min", "ymax", "y_max", "y_size",
                       }
        BBOX_Z_TAGS = {"bbox_z", "bboxsizez", "boundingbox_z", "zsize", "sizez",
                       "zdim", "dimz", "depth", "thickness2", "dz", "size_z",
                       "zmin", "z_min", "zmax", "z_max", "z_size",
                       }
        VOL_TAGS = {"volume", "vol", "volume_mm3", "volumemm3"}
        AREA_TAGS = {"area", "surface_area", "surfacearea", "area_mm2"}

        for xml_name, xml_text in xml_contents.items():
            # Log first part of XML for debugging WKF structure
            logger.debug("WKF Cache XML '%s' (first 500 chars): %s",
                         xml_name, xml_text[:500].replace("\n", " "))

            try:
                root = ET.fromstring(xml_text)
            except ET.ParseError as pe:
                # Try stripping BOM / bad chars
                xml_clean = xml_text.lstrip("\xef\xbb\xbf \t\r\n\x00")
                try:
                    root = ET.fromstring(xml_clean)
                except ET.ParseError:
                    logger.debug("WKF XML parse error in '%s': %s", xml_name, pe)
                    # Regex fallback for strip study
                    _wkf_regex_strip(xml_text, strip_data)
                    continue

            # Log root tag to understand VISI XML structure
            root_tag = root.tag.split("}")[-1] if "}" in root.tag else root.tag
            logger.info("WKF '%s' root tag: <%s> children: %d",
                        xml_name, root_tag, len(list(root)))

            # Walk all elements
            for elem in root.iter():
                tag = elem.tag.split("}")[-1] if "}" in elem.tag else elem.tag
                tag_lower = tag.lower()

                # --- Container element with geometry? ---
                if tag_lower in CONTAINER_TAGS:
                    comp = _parse_wkf_body_v2(elem, BBOX_X_TAGS, BBOX_Y_TAGS, BBOX_Z_TAGS, VOL_TAGS, AREA_TAGS)
                    if comp and (comp.get("bbox_x") or comp.get("volume")):
                        components.append(comp)

                # --- Inline bbox as attributes (common in VISI XML) ---
                # e.g. <BoundingBox xmin="0" xmax="50" ymin="0" ymax="30" zmin="0" zmax="20"/>
                if "bbox" in tag_lower or "boundingbox" in tag_lower or "bound" in tag_lower:
                    comp = _parse_wkf_bbox_attrib(elem)
                    if comp and comp.get("bbox_x"):
                        components.append(comp)

                # --- Direct geometry values as child text ---
                # e.g. <X_Size>50.0</X_Size>
                _wkf_try_extract_geom(elem, tag_lower, BBOX_X_TAGS, BBOX_Y_TAGS, BBOX_Z_TAGS, VOL_TAGS, AREA_TAGS, components)

                # --- Strip study data ---
                _wkf_strip_elem(elem, tag_lower, strip_data)

        # 4. Intentar calcular perimetro real desde entidades 2D del XML
        #    Esto es mas preciso que el bbox rectangular para perfiles complejos
        perimeter_2d: Optional[float] = None
        for xml_name2, xml_text2 in xml_contents.items():
            try:
                root2 = ET.fromstring(xml_text2.lstrip("\xef\xbb\xbf \t\r\n\x00"))
                perim_candidate = _wkf_calc_2d_perimeter(root2)
                if perim_candidate and perim_candidate > 0:
                    perimeter_2d = perim_candidate
                    logger.info("WKF '%s': 2D geometry perimeter = %.3f mm", xml_name2, perimeter_2d)
                    break
            except ET.ParseError:
                logger.debug("WKF 2D perimeter: XML parse error for %s", xml_name2)
            except (ValueError, TypeError):
                logger.debug("WKF 2D perimeter: invalid data type for %s", xml_name2)
            except Exception as e:
                logger.debug("WKF 2D perimeter: unexpected error for %s", xml_name2)

        # 5. Aggregate results — pick largest component or overall bounding box
        if components:
            # Sort by volume (largest first) to use as main piece
            components.sort(key=lambda c: c.get("volume", 0) or 0, reverse=True)
            main = components[0]

            bx = main.get("bbox_x") or 0
            by = main.get("bbox_y") or 0
            bz = main.get("bbox_z") or 0

            result["bbox_length_mm"] = bx or None
            result["bbox_width_mm"] = by or None
            result["bbox_height_mm"] = bz or None
            result["total_volume_mm3"] = main.get("volume")
            result["total_surface_area_mm2"] = main.get("area")
            result["num_faces"] = len(components)

            # Perimeter priority:
            # 1. Direct tag in XML (strip study CuttingPerimeter)
            # 2. 2D entities sum (real wire path)
            # 3. Bbox rectangular estimate (fallback, labeled as estimate)
            if strip_data.get("cutting_perimeter"):
                result["estimated_perimeter_mm"] = round(strip_data["cutting_perimeter"], 3)
                result["perimeter_source"] = "strip_study_tag"
            elif perimeter_2d:
                result["estimated_perimeter_mm"] = perimeter_2d
                result["perimeter_source"] = "2d_entities"
            elif bx > 0 and by > 0:
                result["estimated_perimeter_mm"] = round(2 * (bx + by), 3)
                result["perimeter_source"] = "bbox_estimate"
                result["warning"] = (
                    "Perimetre estimat com 2×(llarg+ample) del bbox. "
                    "Si el perfil no es rectangular, corregeix manualment."
                )

            # Height from strip study if bbox_z missing
            if not result.get("bbox_height_mm") and strip_data.get("cut_height"):
                result["bbox_height_mm"] = round(strip_data["cut_height"], 3)
            if not result.get("bbox_height_mm") and strip_data.get("thickness"):
                result["bbox_height_mm"] = round(strip_data["thickness"], 3)

            result["status"] = "completed"
            result["engine"] = "wkf_xml"

        elif strip_data:
            # No component bodies but strip study / perimeter data found
            if strip_data.get("cutting_perimeter"):
                result["estimated_perimeter_mm"] = round(strip_data["cutting_perimeter"], 3)
                result["perimeter_source"] = "strip_study_tag"
            elif perimeter_2d:
                result["estimated_perimeter_mm"] = perimeter_2d
                result["perimeter_source"] = "2d_entities"
            if strip_data.get("blank_length") and strip_data.get("blank_width"):
                result["bbox_length_mm"] = round(strip_data["blank_length"], 3)
                result["bbox_width_mm"] = round(strip_data["blank_width"], 3)
            if strip_data.get("cut_height"):
                result["bbox_height_mm"] = round(strip_data["cut_height"], 3)
            elif strip_data.get("thickness"):
                result["bbox_height_mm"] = round(strip_data["thickness"], 3)

            result["status"] = "partial" if not result.get("estimated_perimeter_mm") else "completed"
            result["engine"] = "wkf_strip"
            if not result.get("estimated_perimeter_mm"):
                result["warning"] = "Dades de strip study sense perimetre de tall. Introdueix manualment."

        elif perimeter_2d:
            # Only 2D perimeter found, no other geometry
            result["estimated_perimeter_mm"] = perimeter_2d
            result["perimeter_source"] = "2d_entities"
            result["status"] = "partial"
            result["engine"] = "wkf_2d"
            result["warning"] = "Perimetre calculat d'entitats 2D. Comprova altura de tall."
        else:
            result["status"] = "partial"
            result["engine"] = "wkf_zip"
            result["warning"] = "XML trobat pero sense dades de geometria ni perimetre reconegudes."

    except (OSError, IOError):
        logger.exception("WKF analysis: file read error for %s", original_filename)
        result["status"] = "error"
        result["error"] = "Error al leer el archivo WKF"
    except (ValueError, TypeError, KeyError, AttributeError):
        logger.exception("WKF analysis: data parsing error for %s", original_filename)
        result["status"] = "error"
        result["error"] = "Error al procesar datos de WKF"
    except Exception as e:
        logger.exception("WKF analysis: unexpected error for %s", original_filename)
        result["status"] = "error"
        result["error"] = f"Error inesperado: {str(e)[:200]}"

    elapsed = (datetime.now() - start).total_seconds() * 1000
    result["analysis_duration_ms"] = int(elapsed)
    return result


@catch_api_errors
def _parse_wkf_body(elem) -> Optional[dict]:
    """Extrae datos geometricos de un elemento XML body/component/solid de VISI WKF."""
    comp: dict = {}

    # Direct attributes
    for attr in ("name", "Name", "NAME"):
        if attr in elem.attrib:
            comp["name"] = elem.attrib[attr]
            break

    # Walk child elements for geometry values
    for child in elem:
        tag = child.tag.split("}")[-1] if "}" in child.tag else child.tag
        tag_lower = tag.lower()
        text = (child.text or "").strip()
        if not text:
            continue

        try:
            val = float(text)
        except (ValueError, TypeError):
            continue

        # Bounding box dimensions
        if tag_lower in ("bbox_x", "bboxsizex", "boundingbox_x", "xsize", "length", "sizex"):
            comp["bbox_x"] = round(val, 3)
        elif tag_lower in ("bbox_y", "bboxsizey", "boundingbox_y", "ysize", "width", "sizey"):
            comp["bbox_y"] = round(val, 3)
        elif tag_lower in ("bbox_z", "bboxsizez", "boundingbox_z", "zsize", "height", "sizez"):
            comp["bbox_z"] = round(val, 3)
        # Physical properties
        elif tag_lower in ("volume", "vol"):
            comp["volume"] = round(val, 3)
        elif tag_lower in ("area", "surface_area", "surfacearea"):
            comp["area"] = round(val, 3)
        elif tag_lower in ("mass", "weight"):
            comp["mass"] = round(val, 3)

    return comp if comp else None


@catch_api_errors
def _parse_wkf_body_v2(elem, BBOX_X_TAGS, BBOX_Y_TAGS, BBOX_Z_TAGS, VOL_TAGS, AREA_TAGS) -> Optional[dict]:
    """Versión extendida: extrae geometría de elementos contenedor VISI con sets de tags."""
    comp: dict = {}

    # Nombre del elemento
    for attr in ("name", "Name", "NAME", "label", "id", "ID"):
        if attr in elem.attrib:
            comp["name"] = elem.attrib[attr]
            break

    # Check attributes directly on this element
    for attr_name, attr_val in elem.attrib.items():
        ak = attr_name.lower().lstrip("_")
        try:
            val = float(attr_val)
        except (ValueError, TypeError):
            continue
        if ak in BBOX_X_TAGS:
            comp.setdefault("bbox_x", round(val, 3))
        elif ak in BBOX_Y_TAGS:
            comp.setdefault("bbox_y", round(val, 3))
        elif ak in BBOX_Z_TAGS:
            comp.setdefault("bbox_z", round(val, 3))
        elif ak in VOL_TAGS:
            comp.setdefault("volume", round(val, 3))
        elif ak in AREA_TAGS:
            comp.setdefault("area", round(val, 3))

    # Check child element text values
    for child in elem:
        ctag = child.tag.split("}")[-1] if "}" in child.tag else child.tag
        ctag_l = ctag.lower()
        text = (child.text or "").strip()

        # Try numeric text
        if text:
            try:
                val = float(text.replace(",", "."))
                if ctag_l in BBOX_X_TAGS:
                    comp.setdefault("bbox_x", round(val, 3))
                elif ctag_l in BBOX_Y_TAGS:
                    comp.setdefault("bbox_y", round(val, 3))
                elif ctag_l in BBOX_Z_TAGS:
                    comp.setdefault("bbox_z", round(val, 3))
                elif ctag_l in VOL_TAGS:
                    comp.setdefault("volume", round(val, 3))
                elif ctag_l in AREA_TAGS:
                    comp.setdefault("area", round(val, 3))
                elif ctag_l in ("mass", "weight"):
                    comp.setdefault("mass", round(val, 3))
            except (ValueError, TypeError):
                pass

        # Recurse into child attributes
        for attr_name, attr_val in child.attrib.items():
            ak = attr_name.lower().lstrip("_")
            try:
                val = float(attr_val)
            except (ValueError, TypeError):
                continue
            if ak in BBOX_X_TAGS:
                comp.setdefault("bbox_x", round(val, 3))
            elif ak in BBOX_Y_TAGS:
                comp.setdefault("bbox_y", round(val, 3))
            elif ak in BBOX_Z_TAGS:
                comp.setdefault("bbox_z", round(val, 3))
            elif ak in VOL_TAGS:
                comp.setdefault("volume", round(val, 3))
            elif ak in AREA_TAGS:
                comp.setdefault("area", round(val, 3))

    return comp if comp else None


@catch_api_errors
def _parse_wkf_bbox_attrib(elem) -> Optional[dict]:
    """Extrae bbox de elemento con atributos xmin/xmax/ymin/ymax/zmin/zmax."""
    comp: dict = {}
    attribs = {k.lower(): v for k, v in elem.attrib.items()}

    @catch_api_errors
    def _f(key: str) -> Optional[float]:
        v = attribs.get(key)
        if v is None:
            return None
        try:
            return float(v)
        except (ValueError, TypeError):
            return None

    xmin = _f("xmin") or _f("x_min") or _f("minx") or 0
    xmax = _f("xmax") or _f("x_max") or _f("maxx")
    ymin = _f("ymin") or _f("y_min") or _f("miny") or 0
    ymax = _f("ymax") or _f("y_max") or _f("maxy")
    zmin = _f("zmin") or _f("z_min") or _f("minz") or 0
    zmax = _f("zmax") or _f("z_max") or _f("maxz")

    if xmax is not None and xmax > xmin:
        comp["bbox_x"] = round(abs(xmax - xmin), 3)
    if ymax is not None and ymax > ymin:
        comp["bbox_y"] = round(abs(ymax - ymin), 3)
    if zmax is not None and zmax > zmin:
        comp["bbox_z"] = round(abs(zmax - zmin), 3)

    # Also check for direct size attributes
    for sx, sy, sz in [("sx", "sy", "sz"), ("dx", "dy", "dz"),
                        ("sizex", "sizey", "sizez"), ("width", "depth", "height")]:
        vx = _f(sx); vy = _f(sy); vz = _f(sz)
        if vx and vy and vz:
            comp.setdefault("bbox_x", round(vx, 3))
            comp.setdefault("bbox_y", round(vy, 3))
            comp.setdefault("bbox_z", round(vz, 3))
            break

    vol = _f("volume") or _f("vol")
    if vol:
        comp["volume"] = round(vol, 3)

    return comp if comp else None


@catch_api_errors
def _wkf_try_extract_geom(elem, tag_lower, BBOX_X_TAGS, BBOX_Y_TAGS, BBOX_Z_TAGS, VOL_TAGS, AREA_TAGS, components):
    """Extrae geometría directamente de tags de primer nivel con valores numéricos."""
    text = (elem.text or "").strip()
    if not text:
        return
    try:
        val = float(text.replace(",", "."))
    except (ValueError, TypeError):
        return

    # If it's a top-level geometry tag, add to a synthetic component
    if tag_lower in BBOX_X_TAGS or tag_lower in BBOX_Y_TAGS or tag_lower in BBOX_Z_TAGS or tag_lower in VOL_TAGS:
        # Find or create a "global" component
        if not components or "global" not in (components[-1].get("name", "")):
            components.append({"name": "global"})
        comp = components[-1]
        if tag_lower in BBOX_X_TAGS:
            comp.setdefault("bbox_x", round(val, 3))
        elif tag_lower in BBOX_Y_TAGS:
            comp.setdefault("bbox_y", round(val, 3))
        elif tag_lower in BBOX_Z_TAGS:
            comp.setdefault("bbox_z", round(val, 3))
        elif tag_lower in VOL_TAGS:
            comp.setdefault("volume", round(val, 3))
        elif tag_lower in AREA_TAGS:
            comp.setdefault("area", round(val, 3))


@catch_api_errors
def _wkf_strip_elem(elem, tag_lower, strip_data):
    """Extrae datos de strip study y perimetro de corte de un elemento XML VISI."""
    STRIP_MAP = {
        # Strip study
        "stripwidth": "strip_width", "strip_width": "strip_width",
        "coilwidth": "strip_width", "coil_width": "strip_width",
        "blanklength": "blank_length", "blank_length": "blank_length",
        "blankwidth": "blank_width", "blank_width": "blank_width",
        "thickness": "thickness", "sheetthickness": "thickness",
        "material_thickness": "thickness",
        # Perimetro de corte — multiples variantes VISI Progress
        "cuttingperimeter": "cutting_perimeter",
        "cutting_perimeter": "cutting_perimeter",
        "perimeter": "cutting_perimeter",
        "cuttingperim": "cutting_perimeter",
        "wireperimeter": "cutting_perimeter",
        "wire_perimeter": "cutting_perimeter",
        "contourperimeter": "cutting_perimeter",
        "contourlength": "cutting_perimeter",
        "contour_length": "cutting_perimeter",
        "wirelength": "cutting_perimeter",
        "wire_length": "cutting_perimeter",
        "cutlength": "cutting_perimeter",
        "cut_length": "cutting_perimeter",
        "profileperimeter": "cutting_perimeter",
        "profile_perimeter": "cutting_perimeter",
        "punchperimeter": "cutting_perimeter",
        "punch_perimeter": "cutting_perimeter",
        "edgeperimeter": "cutting_perimeter",
        "totalperimeter": "cutting_perimeter",
        "perim": "cutting_perimeter",
        # Tambien como atributos en tags de agujero / punch shape
        "holeperimeter": "cutting_perimeter",
        "shapeperimeter": "cutting_perimeter",
        # Altura de corte
        "height": "cut_height", "punsonheight": "cut_height",
        "punchheight": "cut_height", "punch_height": "cut_height",
        "part_height": "cut_height", "componentheight": "cut_height",
        "wireheight": "cut_height", "cut_height": "cut_height",
        "height_mm": "cut_height",
    }
    if tag_lower not in STRIP_MAP:
        # Also check attributes of this element for perimeter values
        _wkf_strip_attribs(elem, strip_data)
        return
    try:
        val = float((elem.text or "").strip().replace(",", "."))
        if val > 0:
            strip_data[STRIP_MAP[tag_lower]] = val
    except (ValueError, TypeError):
        pass
    # Also check attributes even if tag matched
    _wkf_strip_attribs(elem, strip_data)


@catch_api_errors
def _wkf_strip_attribs(elem, strip_data):
    """Busca perimetro y altura de corte en atributos del elemento."""
    PERIM_ATTR = {
        "perimeter", "cuttingperimeter", "cutting_perimeter", "wirelength",
        "contourlength", "contour_length", "wireperimeter", "wire_perimeter",
        "length", "perim", "profileperimeter",
    }
    HEIGHT_ATTR = {
        "height", "punchheight", "punch_height", "wire_height", "wireheight",
        "componentheight", "part_height", "height_mm", "cut_height",
    }
    for attr_name, attr_val in elem.attrib.items():
        ak = attr_name.lower().lstrip("_")
        try:
            val = float(attr_val)
        except (ValueError, TypeError):
            continue
        if val <= 0:
            continue
        if ak in PERIM_ATTR:
            strip_data.setdefault("cutting_perimeter", val)
        elif ak in HEIGHT_ATTR and val < 2000:  # sanity: heights <2m
            strip_data.setdefault("cut_height", val)


@catch_api_errors
def _wkf_calc_2d_perimeter(root_elem) -> Optional[float]:
    """Intenta calcular el perimetro real sumando entidades 2D (lineas + arcos) del XML.

    VISI Wire EDM guarda el contorno de corte como entidades geometricas:
      <Line x1="0" y1="0" x2="10" y2="0"/>   → longitud = sqrt((x2-x1)²+(y2-y1)²)
      <Arc cx="5" cy="5" r="3" a1="0" a2="90"/>  → longitud = r × |a2-a1| × π/180
      <Segment dx="10" dy="0"/>               → longitud = sqrt(dx²+dy²)
      <Edge length="12.5"/>                    → longitud directa

    Suma de todas las longitudes = perimetro de corte real.
    """
    import math

    total = 0.0
    count = 0

    @catch_api_errors
    def _f(d: dict, *keys) -> Optional[float]:
        for k in keys:
            v = d.get(k)
            if v is not None:
                try:
                    return float(v)
                except (ValueError, TypeError):
                    pass
        return None

    for elem in root_elem.iter():
        tag = elem.tag.split("}")[-1] if "}" in elem.tag else elem.tag
        tl = tag.lower()
        attribs = {k.lower(): v for k, v in elem.attrib.items()}

        # --- Linea: dos puntos ---
        if tl in ("line", "linesegment", "line_segment", "lineentity", "segment_line",
                   "edgeline", "visiedgeline", "geom_line", "lin"):
            x1 = _f(attribs, "x1", "startx", "sx", "x_start", "px1", "p1x")
            y1 = _f(attribs, "y1", "starty", "sy", "y_start", "py1", "p1y")
            x2 = _f(attribs, "x2", "endx", "ex", "x_end", "px2", "p2x")
            y2 = _f(attribs, "y2", "endy", "ey", "y_end", "py2", "p2y")
            if x1 is not None and y1 is not None and x2 is not None and y2 is not None:
                length = math.hypot(x2 - x1, y2 - y1)
                if 0.001 < length < 5000:
                    total += length
                    count += 1
                    continue

        # --- Segmento con delta ---
        if tl in ("segment", "delta", "move", "vector"):
            dx = _f(attribs, "dx", "deltax", "delta_x", "vx")
            dy = _f(attribs, "dy", "deltay", "delta_y", "vy")
            if dx is not None and dy is not None:
                length = math.hypot(dx, dy)
                if 0.001 < length < 5000:
                    total += length
                    count += 1
                    continue

        # --- Arco: centro + radio + angulos ---
        if tl in ("arc", "arcentity", "arc_entity", "visiarc", "geom_arc", "circle_arc",
                   "arcsegment", "arc_segment", "circular_arc", "circlearc"):
            r = _f(attribs, "r", "radius", "rad", "radi")
            a1 = _f(attribs, "a1", "startangle", "start_angle", "angle1", "angstart",
                              "startang", "sa", "sangle", "beginangle")
            a2 = _f(attribs, "a2", "endangle", "end_angle", "angle2", "angend",
                              "endang", "ea", "eangle", "finishangle")
            if r and r > 0 and a1 is not None and a2 is not None:
                # Angle span in degrees → arc length
                span = abs(a2 - a1)
                if span > 180:
                    span = 360 - span  # minor arc
                length = r * span * math.pi / 180.0
                if 0.001 < length < 5000:
                    total += length
                    count += 1
                    continue
            # Fallback: arc with sweep angle
            sweep = _f(attribs, "sweep", "sweepangle", "sweep_angle", "angle", "span",
                                 "totalangle", "total_angle", "angspan")
            if r and r > 0 and sweep is not None and sweep != 0:
                length = r * abs(sweep) * math.pi / 180.0
                if 0.001 < length < 5000:
                    total += length
                    count += 1
                    continue

        # --- Longitud directa en atributo ---
        if tl in ("edge", "geom_edge", "curve", "geom_curve", "spline", "polyline",
                   "edgecurve", "trimmedcurve", "edgeloop", "loop", "contourel",
                   "entity", "geom_entity"):
            length = _f(attribs, "length", "len", "edgelength", "curve_length",
                                  "curvelen", "l", "dist", "distance")
            if length and 0.001 < length < 5000:
                total += length
                count += 1
                continue

        # --- Texto hijo con longitud ---
        if tl in ("length", "len", "edgelength", "curvelength", "segmentlength",
                   "arclength", "linelength"):
            txt = (elem.text or "").strip().replace(",", ".")
            try:
                length = float(txt)
                if 0.001 < length < 5000:
                    total += length
                    count += 1
            except (ValueError, TypeError):
                pass

    if count > 0 and total > 0:
        logger.info("WKF 2D geometry: %d entities → perimeter = %.3f mm", count, total)
        return round(total, 3)
    return None


@catch_api_errors
def _wkf_regex_strip(xml_text: str, strip_data: dict):
    """Fallback regex para extraer strip study y perimetro de XML malformado."""
    PERIM_TAGS = [
        "CuttingPerimeter", "cuttingperimeter", "Perimeter", "perimeter",
        "WirePerimeter", "ContourLength", "contourlength", "WireLength",
        "ProfilePerimeter", "PunchPerimeter", "CutLength",
    ]
    HEIGHT_TAGS = [
        "Thickness", "SheetThickness", "PunchHeight", "punch_height",
        "Height", "ComponentHeight", "WireHeight",
    ]

    for tag in PERIM_TAGS:
        m = re.search(rf"<{re.escape(tag)}[^>]*>([0-9.,]+)<", xml_text, re.IGNORECASE)
        if not m:
            m = re.search(rf'{re.escape(tag)}\s*[=:]\s*["\']?([0-9.,]+)', xml_text, re.IGNORECASE)
        if m:
            try:
                val = float(m.group(1).replace(",", "."))
                if val > 0:
                    strip_data.setdefault("cutting_perimeter", val)
                    break
            except (ValueError, TypeError):
                pass

    for tag in HEIGHT_TAGS:
        m = re.search(rf"<{re.escape(tag)}[^>]*>([0-9.,]+)<", xml_text, re.IGNORECASE)
        if not m:
            m = re.search(rf'{re.escape(tag)}\s*[=:]\s*["\']?([0-9.,]+)', xml_text, re.IGNORECASE)
        if m:
            try:
                val = float(m.group(1).replace(",", "."))
                if 0 < val < 2000:
                    strip_data.setdefault("cut_height", val)
                    break
            except (ValueError, TypeError):
                pass

    # Legacy tags
    legacy = {
        "blank_length": ["BlankLength", "blanklength"],
        "blank_width": ["BlankWidth", "blankwidth"],
        "strip_width": ["StripWidth", "CoilWidth"],
        "thickness": ["Thickness", "SheetThickness"],
    }
    for key, tags in legacy.items():
        if key in strip_data:
            continue
        for tag in tags:
            m = re.search(rf"<{re.escape(tag)}[^>]*>([0-9.,]+)<", xml_text, re.IGNORECASE)
            if m:
                try:
                    strip_data[key] = float(m.group(1).replace(",", "."))
                    break
                except (ValueError, TypeError):
                    pass
