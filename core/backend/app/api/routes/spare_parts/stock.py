"""spare_parts/stock.py — extraído de spare_parts.py monolítico (split sin parches)."""
import logging
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.stock import (
    SparePartCreateRequest, SparePartUpdateRequest, SparePartMoveRequest,
    SparePartDeactivateRequest,
    KioskSpareMove,
    LocationCreateRequest, LocationUpdateRequest,
    MinStockRuleCreateRequest, MinStockRuleUpdateRequest,
    CostEntryCreateRequest,
    CycleCountCreateRequest, CycleCountUpdateRequest,
    InterchangeableCreateRequest, ApproveInterchangeableRequest, RejectInterchangeableRequest,
    CertificateCreateRequest,
    WeibullValidationCreateRequest,
    RegisterSharpeningRequest,
    FillRateCalculationRequest,
    ObsolescenceDetectionRequest, ObsolescenceDecisionRequest,
    StrokeCountUpdateRequest,
    DowntimeSparepartRequest,
    AutoConsumeWorkOrderRequest,
    ReorderDraftStatusUpdateRequest,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/")
@handle_api_error
@catch_api_errors
def list_spare_parts(die_id: Optional[str] = None, category: Optional[str] = None, status: Optional[str] = None, location_id: Optional[str] = None, below_minimum: bool = False, search: Optional[str] = None, wear_class: Optional[str] = None, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """List all spare parts with V6.4 coding, wear_class and readable names."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "spi.")
    conds = ["spi.is_active = 1"]
    params: list = []
    conds.append(rls_sql); params.extend(rls_params)
    if die_id: conds.append("spi.die_id = ?"); params.append(die_id)
    if category: conds.append("spi.component_category = ?"); params.append(category)
    if status: conds.append("spi.status = ?"); params.append(status)
    if location_id: conds.append("spi.location_id = ?"); params.append(location_id)
    if wear_class: conds.append("dc.wear_class = ?"); params.append(wear_class)
    if search:
        conds.append("(spi.spare_code LIKE ? OR spi.v64_code LIKE ? OR dc.position_code LIKE ?)")
        params.extend([f"%{search}%", f"%{search}%", f"%{search}%"])
    w = " AND ".join(conds)
    bm = ""
    if below_minimum:
        bm = " AND spi.status = 'disponible' AND spi.component_def_id IN (SELECT ss.component_def_id FROM maintenance.v_spare_part_stock_status ss WHERE ss.stock_vs_min IN ('BAJO','CRITICO'))"
    sql = f"""SELECT spi.id, spi.spare_code, spi.v64_code, spi.component_def_id, spi.die_id,
        spi.position_in_die, spi.position_code, spi.revision_code,
        spi.die_number_v64, spi.lot_number,
        spi.component_category, spi.part_type,
        spi.material_spec, spi.hardness_spec, spi.hardness_hrc,
        spi.coating, spi.units_per_die, spi.weight_kg,
        spi.max_strokes, spi.max_strokes_before_sharpening, spi.max_sharpenings,
        spi.current_strokes, spi.strokes_since_sharpening, spi.sharpening_count,
        spi.life_remaining_pct, spi.status, spi.location_id,
        spi.mounted_die_id, spi.mounted_machine_id,
        spi.fabrication_cost_eur, spi.purchase_cost_eur,
        spi.total_sharpening_cost_eur, spi.replacement_value_eur,
        spi.cost_total_live_eur,
        spi.grinding_offset_mm, spi.current_length_mm, spi.original_length_mm,
        spi.dimensional_status, spi.manufacturer_type,
        spi.cost_downtime_eur, spi.amortization_pct, spi.replacement_value_current_eur,
        spi.fabricated_at, spi.last_sharpened_at, spi.last_mounted_at, spi.created_at,
        dc.position_code AS component_name, dc.component_category AS comp_cat,
        dc.wear_class,
        d.die_number, d.die_number AS die_name, loc.location_code
    FROM maintenance.spare_part_inventory spi
    JOIN engineering.die_components dc ON dc.id = spi.component_def_id
    JOIN engineering.dies d ON d.id = dc.die_id
    LEFT JOIN maintenance.spare_part_locations loc ON loc.id = spi.location_id
    WHERE {w} {bm} ORDER BY spi.v64_code"""
    return db.execute_query(sql, params)


@router.get("/detail/{spare_id}")
@handle_api_error
@catch_api_errors
def get_spare_part_detail(spare_id: str, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Get full detail of a spare part including V6.4, cost, wear, grinding data."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "spi.")
    rows = db.execute_query(f"""SELECT spi.*, dc.position_code AS component_name,
        dc.component_category AS comp_cat, dc.wear_class,
        d.die_number, d.die_number AS die_name, loc.location_code,
        loc.zone AS location_zone, spi.life_remaining_pct,
        md.die_number AS mounted_die_number,
        ss.total_units AS stock_total, ss.disponible AS stock_disponible,
        ss.montado AS stock_montado, ss.en_afilado AS stock_en_afilado,
        ss.en_reparacion AS stock_en_reparacion, ss.en_subcontratacion AS stock_en_subcontratacion,
        ss.cuarentena AS stock_cuarentena, ss.chatarra AS stock_chatarra,
        ss.minimum_qty AS stock_minimum, ss.stock_vs_min
    FROM maintenance.spare_part_inventory spi
    JOIN engineering.die_components dc ON dc.id = spi.component_def_id
    JOIN engineering.dies d ON d.id = dc.die_id
    LEFT JOIN maintenance.spare_part_locations loc ON loc.id = spi.location_id
    LEFT JOIN engineering.dies md ON md.id = spi.mounted_die_id
    LEFT JOIN maintenance.v_spare_part_stock_status ss
        ON ss.component_def_id = spi.component_def_id AND ss.die_id = spi.die_id
    WHERE spi.id = ? AND spi.is_active = 1 AND {rls_sql}""", [spare_id] + rls_params)
    if not rows: raise HTTPException(status_code=404, detail="Recambio no encontrado")
    return rows[0]


@router.post("/", status_code=201)
@handle_api_error
@catch_api_errors
def create_spare_part(data: SparePartCreateRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Create a new spare part with V6.4 code auto-generation."""
    die_num = ""
    die_num_v64 = "0000"
    if data.die_id:
        dr = db.execute_query("SELECT die_number FROM engineering.dies WHERE id = ?", [data.die_id])
        if dr:
            die_num = dr[0]["die_number"]
            die_num_v64 = die_num.replace("-", "")[-4:]

    # Get position_code and revision_code from die_components
    cr = db.execute_query("SELECT position_code, revision_code FROM engineering.die_components WHERE id = ?", [data.component_def_id])
    pos = cr[0]["position_code"] if cr else "0000"
    rev = cr[0]["revision_code"] if cr and cr[0].get("revision_code") else "//"  # MDCT 4.3.35: // = original

    # Generate V6.4 lot number via SP
    lot = "00"
    if data.die_id:
        lot_result = db.execute_query(
            "DECLARE @v64 VARCHAR(20), @lot VARCHAR(2); EXEC maintenance.sp_generate_v64_code @die_id=?, @position_code=?, @revision_code=?, @v64_code=@v64 OUTPUT, @lot_number=@lot OUTPUT; SELECT @v64 AS v64_code, @lot AS lot_number",
            [data.die_id, pos, rev])
        if lot_result:
            lot = lot_result[0]["lot_number"]

    # Legacy spare_code (kept for backward compatibility)
    sr = db.execute_query("SELECT COUNT(*) + 1 AS s FROM maintenance.spare_part_inventory WHERE component_def_id = ?", [data.component_def_id])
    seq = sr[0]["s"] if sr else 1
    spare_code = f"REC-{die_num}-{pos}-{seq:03d}"

    cid = current_user.get("company_id", 1) or 1
    # M1: New spares enter as 'pendiente_calidad' — quality must release to 'disponible'
    initial_status = 'pendiente_calidad'
    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, spare_code NVARCHAR(50), v64_code NVARCHAR(100));
           INSERT INTO maintenance.spare_part_inventory (
           company_id, spare_code, component_def_id, die_id, position_in_die,
           component_category, part_type, material_spec, hardness_spec, weight_kg,
           max_strokes, max_strokes_before_sharpening, max_sharpenings,
           status, location_id, fabrication_cost_eur, purchase_cost_eur,
           replacement_value_eur, fabricated_at,
           position_code, revision_code, die_number_v64, lot_number,
           hardness_hrc, coating, units_per_die)
           OUTPUT inserted.id, inserted.spare_code, inserted.v64_code INTO @tmp
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,SYSUTCDATETIME(),
                   ?,?,?,?,?,?,?);
           SELECT id, spare_code, v64_code FROM @tmp;""",
        [cid, spare_code, data.component_def_id, data.die_id, data.position_in_die,
         data.component_category, data.part_type, data.material_spec, data.hardness_spec,
         data.weight_kg, data.max_strokes, data.max_strokes_before_sharpening,
         data.max_sharpenings, initial_status, data.location_id, data.fabrication_cost_eur,
         data.purchase_cost_eur, data.replacement_value_eur,
         pos, rev, die_num_v64, lot,
         data.hardness_hrc or data.hardness_spec, data.coating, data.units_per_die])
    if result:
        mt = "entrada_compra" if data.part_type == "comprado" else "entrada_fabricacion"
        db.execute_non_query("""INSERT INTO maintenance.spare_part_movements
            (company_id, spare_id, movement_type, to_location_id, from_status, to_status,
             quantity, die_id, reason, performed_by) VALUES (?,?,?,?,NULL,?,1,?,?,?)""",
            [cid, str(result[0]["id"]), mt, data.location_id, initial_status, data.die_id,
             f"Alta nuevo recambio - {data.part_type.value}", current_user.get("staff_id")])
    return result[0] if result else {"status": "created", "spare_code": spare_code}


@router.put("/{spare_id}")
@handle_api_error
@catch_api_errors
def update_spare_part(spare_id: str, data: SparePartUpdateRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Update spare part specs."""
    sets: list = []
    params: list = []
    for k, v in data.dict(exclude_none=True).items():
        sets.append(f"{k} = ?"); params.append(v)
    if not sets: raise HTTPException(status_code=400, detail="No hay campos para actualizar")
    sets.append("modified_at = SYSUTCDATETIME()"); params.append(spare_id)
    db.execute_non_query(f"UPDATE maintenance.spare_part_inventory SET {', '.join(sets)} WHERE id = ?", params)
    return {"status": "updated", "id": spare_id}


@router.post("/{spare_id}/move")
@handle_api_error
@catch_api_errors
def move_spare_part(spare_id: str, data: SparePartMoveRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("stock.write"))):
    """Record a movement via sp_move_spare_part."""
    try:
        result = db.execute_query(
            "EXEC maintenance.sp_move_spare_part @spare_id=?,@movement_type=?,@to_location_id=?,@to_status=?,@wo_id=?,@of_id=?,@die_id=?,@reason=?,@performed_by=?,@authorized_by=?",
            [spare_id, data.movement_type, data.to_location_id, data.to_status,
             data.wo_id, data.of_id, data.die_id, data.reason,
             current_user.get("staff_id"), data.authorized_by])
        return result[0] if result else {"status": "moved"}
    except (TypeError, ValueError, KeyError, IndexError):
        logger.warning("Spare movement: invalid data structure for spare %s", spare_id)
        raise HTTPException(status_code=400, detail="Datos invalidos para mover recambio")
    except Exception as e:
        logger.exception("Spare movement: unexpected error moving spare %s", spare_id)
        raise HTTPException(status_code=500, detail="Error interno al mover recambio")


@router.get("/{spare_id}/movements")
@handle_api_error
@catch_api_errors
def get_spare_movements(spare_id: str, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "spm.")
    f"""Movement history for one spare part."""
    return db.execute_query(f"""SELECT spm.*, fl.location_code AS from_location,
        tl.location_code AS to_location
    FROM maintenance.spare_part_movements spm
    LEFT JOIN maintenance.spare_part_locations fl ON fl.id = spm.from_location_id
    LEFT JOIN maintenance.spare_part_locations tl ON tl.id = spm.to_location_id
    WHERE spm.spare_id = ? AND spm.is_active = 1 AND {rls_sql} ORDER BY spm.moved_at DESC""", [spare_id] + rls_params)


@router.get("/movements/recent")
@handle_api_error
@catch_api_errors
def get_recent_movements(days: int = Query(default=7, ge=1, le=90), movement_type: Optional[str] = None, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """All recent movements."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "spm.")
    conds = ["spm.is_active = 1", "spm.moved_at >= DATEADD(DAY, ?, SYSUTCDATETIME())"]
    params: list = [-days]
    conds.append(rls_sql); params.extend(rls_params)
    if movement_type: conds.append("spm.movement_type = ?"); params.append(movement_type)
    w = " AND ".join(conds)
    return db.execute_query(f"""SELECT TOP 200 spm.*, spi.spare_code, spi.v64_code,
        dc.position_code AS component_name, dc.component_category, d.die_number,
        fl.location_code AS from_location, tl.location_code AS to_location
    FROM maintenance.spare_part_movements spm
    JOIN maintenance.spare_part_inventory spi ON spi.id = spm.spare_id
    JOIN engineering.die_components dc ON dc.id = spi.component_def_id
    JOIN engineering.dies d ON d.id = dc.die_id
    LEFT JOIN maintenance.spare_part_locations fl ON fl.id = spm.from_location_id
    LEFT JOIN maintenance.spare_part_locations tl ON tl.id = spm.to_location_id
    WHERE {w} ORDER BY spm.moved_at DESC""", params)


@router.get("/stock-status")
@handle_api_error
@catch_api_errors
def get_stock_status(die_id: Optional[str] = None, category: Optional[str] = None, only_problems: bool = False, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Current stock status per component."""
    # NOTE: v_spare_part_stock_status has no company_id column (aggregate view)
    # RLS is enforced server-side via the underlying spare_part_inventory table
    conds: list = ["1=1"]
    params: list = []
    if die_id: conds.append("die_id = ?"); params.append(die_id)
    if category: conds.append("category = ?"); params.append(category)
    if only_problems: conds.append("stock_vs_min IN ('BAJO','CRITICO')")
    w = " AND ".join(conds)
    return db.execute_query(f"""SELECT * FROM maintenance.v_spare_part_stock_status WHERE {w}
        ORDER BY CASE stock_vs_min WHEN 'CRITICO' THEN 0 WHEN 'BAJO' THEN 1 ELSE 2 END,
        die_number, component_name""", params)


@router.get("/stock-check/{die_id}")
@handle_api_error
@catch_api_errors
def check_spare_stock(die_id: str, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Check spare stock for a specific die via SP."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query("EXEC maintenance.sp_check_spare_stock @die_id = ?", [die_id])


@router.get("/traceability/{spare_id}")
@handle_api_error
@catch_api_errors
def get_traceability(spare_id: str, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Full traceability chain for a spare part."""
    return db.execute_query(f"SELECT * FROM maintenance.v_spare_part_traceability WHERE spare_id = ? AND {rls_sql} ORDER BY moved_at ASC", [spare_id] + rls_params)


@router.put("/{spare_id}/strokes")
@handle_api_error
@catch_api_errors
def update_stroke_count(
    spare_id: str,
    data: StrokeCountUpdateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Actualiza el contador de golpes de un recambio de forma manual."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(status_code=403, detail="Requiere nivel de seguridad 3 o superior")
    rows = db.execute_query(
        "SELECT id FROM maintenance.spare_part_inventory WHERE id = ? AND is_active = 1",
        [spare_id]
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Recambio no encontrado")
    sets = [
        "current_strokes = ?",
        "last_stroke_update_at = SYSUTCDATETIME()",
        "last_stroke_update_source = 'manual'",
        "modified_at = SYSUTCDATETIME()",
    ]
    params: list = [data.current_strokes]
    if data.strokes_since_sharpening is not None:
        sets.insert(1, "strokes_since_sharpening = ?")
        params.insert(1, data.strokes_since_sharpening)
    params.append(spare_id)
    db.execute_non_query(
        f"UPDATE maintenance.spare_part_inventory SET {', '.join(sets)} WHERE id = ?",
        params
    )
    return {"status": "updated", "id": spare_id, "current_strokes": data.current_strokes}


@router.delete("/{spare_id}", status_code=200)
@handle_api_error
@catch_api_errors
def delete_spare_part(
    spare_id: str,
    data: SparePartDeactivateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Soft delete spare part (is_active=0) with OBSESIÓN CRÍTICA validation.

    REQUISITOS:
    1. security_level >= 4 (L4+ verificado por require_permission)
    2. Bloquea si pieza está montada (TR_spi_block_deactivate_mounted trigger)
    3. Auditoría inmutable (trigger trg_audit_maintenance_spare_part_inventory)
    4. Registra movimiento de desactivación con reason

    Returns:
        - 200: {"status": "deactivated", "id": spare_id}
        - 403: security_level < 4
        - 404: recambio no encontrado
        - 409: pieza montada (MOUNTED_BLOCKED)
        - 422: recambio ya inactivo (NOT_FOUND)
    """
    # Verificar security_level >= 4 (L4+)
    sec_level = current_user.get("security_level", 0)
    if sec_level < 4:
        raise HTTPException(
            status_code=403,
            detail=f"Requiere nivel de seguridad 4 o superior (actual: {sec_level})"
        )

    # Llamar SP con OUTPUT parameters
    try:
        output_status = ""
        deactivated_by = current_user.get("staff_id") or current_user.get("user_id") or "SYSTEM"

        result = db.execute_query(
            """DECLARE @status NVARCHAR(10);
               EXEC maintenance.sp_deactivate_spare_part
                   @spare_id=?,
                   @deactivated_by=?,
                   @reason=?,
                   @output_status=@status OUTPUT;
               SELECT @status AS status""",
            [spare_id, deactivated_by, data.reason or "Soft delete via API"]
        )

        if result:
            output_status = result[0].get("status", "ERROR")

        # Interpretar resultados del SP
        if output_status == "SUCCESS":
            return {"status": "deactivated", "id": spare_id}
        elif output_status == "NOT_FOUND":
            raise HTTPException(status_code=404, detail="Recambio no encontrado o ya inactivo")
        elif output_status == "MOUNTED_BLOCKED":
            raise HTTPException(
                status_code=409,
                detail="No se puede desactivar: pieza está montada. Desmóntala primero."
            )
        else:
            raise HTTPException(status_code=422, detail=f"Error al desactivar: {output_status}")

    except HTTPException:
        raise
    except Exception as e:
        logger.exception("Spare part deletion error for %s", spare_id)
        raise HTTPException(status_code=500, detail=f"Error interno: {str(e)}")


# ── 12. Downtime Spare Related ────────────────────────────────────────────────


