"""Rutas API para Componentes - PaverBD v27
Fase 3: Incluye rectificado (grind) con control de desgaste.
Fase 4: Modelos 3D (WKF/STL/STEP) para vision artificial."""
import os
import hashlib
import json
import logging
from datetime import datetime
from enum import Enum
from typing import Optional
from decimal import Decimal
from uuid import UUID, uuid4
from pathlib import Path
from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File, Form, Request, Response
from fastapi.responses import FileResponse, StreamingResponse
from pydantic import BaseModel, Field
from app.config import settings
from app.database import Database, get_db
from app.schemas.components import (
    ComponentDefCreate, ComponentDefUpdate, ComponentDefResponse,
    ComponentInstanceCreate, ComponentInstanceResponse,
)
from app.services.smart_coding import generate_smart_code_base, generate_instance_code
from app.api.dependencies import get_current_user, require_permission, rls_company_filter, validate_csrf_token
from app.core.error_handler_unified import unified_error_handler, ResourceNotFoundError
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for

_logger = logging.getLogger(__name__)


class DiscardReason(str, Enum):
    """Razones válidas de descarte — Zero-Typing constitucional (BUG-R06)."""
    fin_vida_util = "fin_vida_util"
    fallo_critico = "fallo_critico"
    rotura = "rotura"
    obsolescencia = "obsolescencia"
    calidad_no_conforme = "calidad_no_conforme"
    otro_con_justificacion = "otro_con_justificacion"


class DiscardRequest(BaseModel):
    """Datos para descartar una instancia."""
    reason: DiscardReason = DiscardReason.fin_vida_util
    notes: Optional[str] = Field(None, max_length=500, description="Justificación obligatoria si reason=otro_con_justificacion")


class GrindRequest(BaseModel):
    """Datos para registrar un rectificado."""
    removal_mm: Decimal = Field(..., gt=0, description="Material retirado en mm")
    work_order_id: Optional[UUID] = None
    notes: Optional[str] = None

router = APIRouter()

# Campos permitidos en UPDATE para evitar inyección SQL
_COMPONENT_UPDATE_FIELDS = {
    "component_category", "mdct_component_type_id",
    "material_id", "coating_id", "nominal_length_mm",
    "minimum_safe_length_mm", "max_regrind_cycles", "supplier_id", "supplier_ref",
    "unit_cost_eur", "min_stock_level", "reorder_quantity", "estimated_fab_minutes",
    # V613-V631 Audit fields — IATF / AIAG-VDA / Kraljic / REACH / CBAM / FMECA / ISO 14224 / ISO 14067
    "characteristic_class", "nominal_value", "tolerance_plus_um", "tolerance_minus_um",
    "tolerance_method", "gd_t_callout", "surface_finish_ra_um", "safe_launch_status",
    "kraljic_position", "is_dual_sourced", "supply_risk_score", "profit_impact_score",
    "reach_svhc_declared", "conflict_minerals_status", "cbam_applicable",
    "mtbf_strokes_nominal", "mttr_minutes_nominal",
    "fmeca_severity", "fmeca_occurrence", "fmeca_detection", "action_priority",
    "pcf_carbon_kg_cradle_to_gate", "recycled_content_pct",
}

# ─── MDCT v6.4 §4.3.1 — auto position asignación (Director 2026-05-31) ──────
# Flujo: user elige Tipo MDCT (layer + sub_category) → BD asigna posición
# secuencial libre en el rango del manual. Zero-typing constitucional.

@router.get("/mdct/ranges")
@unified_error_handler
def list_mdct_ranges(request: Request, 
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista los 10 rangos canónicos MDCT v6.4 §4.3.1.

    Source of truth: engineering.mdct_position_ranges (V476).
    Frontend lee esto para el dropdown "Tipo MDCT" en ComponentNew.
    """
    rows = db.execute_query(
        """SELECT id, layer, sub_category, range_min, range_max,
                  manual_section, material_canon, hardness_canon, notes
           FROM engineering.mdct_position_ranges
           WHERE is_active = 1
           ORDER BY range_min"""
    )
    return {"items": rows, "total": len(rows), "manual_section": "4.3.1"}


@router.get("/mdct/types")
@unified_error_handler
def list_mdct_component_types(request: Request, 
    layer: Optional[str] = Query(None, pattern=r"^(INFERIOR|INTERMEDIA|SUPERIOR)$"),
    is_normalized: Optional[bool] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista los tipos de componentes MDCT v6.4 (master.mdct_component_types).

    Source of truth: V606 master.mdct_component_types (tabla maestra Director).
    Frontend lee esto para el dropdown "Tipo componente" en ComponentNew.
    Cada tipo está vinculado a un rango engineering.mdct_position_ranges.
    """
    where = ["t.is_active = 1"]
    params: list = []
    if layer:
        where.append("r.layer = ?")
        params.append(layer)
    if is_normalized is not None:
        where.append("t.is_normalized = ?")
        params.append(1 if is_normalized else 0)
    sql = (
        "SELECT t.id, t.code, t.name_es, t.name_en, t.manual_section, "
        "       t.mdct_range_id, r.layer, r.sub_category, r.range_min, r.range_max, "
        "       t.default_material, t.default_hardness, t.is_normalized, "
        "       t.typical_min_qty, t.notes, t.sort_order "
        "FROM master.mdct_component_types t "
        "INNER JOIN engineering.mdct_position_ranges r ON r.id = t.mdct_range_id "
        "WHERE " + " AND ".join(where) +
        " ORDER BY t.sort_order, t.manual_section, t.name_es"
    )
    rows = db.execute_query(sql, params)
    return {"items": rows, "total": len(rows), "manual": "MDCT v6.4 §4.3.1+"}


# ─── Componentes normalizados (master.normalized_components) ────────────────
# V609 Director 2026-05-31: ref interna Páver (PAV-N-NNNNNN) UNIQUE separada
# de la ref del fabricante (Meusburger E1100, Hasco K100, etc).

@router.get("/normalized")
@unified_error_handler
def list_normalized_components(request: Request, 
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=200),
    search: Optional[str] = Query(None, description="Busca en paver_internal_code, internal_code, description"),
    category: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista componentes normalizados con ref interna Páver + ref fabricante.

    Source: master.normalized_components (191 filas históricas).
    Director 2026-05-31: ambas refs visibles (paver_internal_code primaria).
    """
    where = ["nc.is_active = 1"]
    params: list = []
    if category:
        where.append("nc.component_category = ?")
        params.append(category)
    if search:
        where.append("(nc.paver_internal_code LIKE ? OR nc.internal_code LIKE ? OR nc.description LIKE ?)")
        like = f"%{search}%"
        params.extend([like, like, like])

    offset = (page - 1) * page_size
    sql = f"""
        SELECT nc.id, nc.paver_internal_code, nc.internal_code,
               nc.component_category AS category,
               nc.description, nc.manufacturer, nc.catalog_reference,
               nc.dimensions, nc.material
        FROM master.normalized_components nc
        WHERE {' AND '.join(where)}
        ORDER BY nc.paver_internal_code, nc.internal_code
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    rows = db.execute_query(sql, params)
    return {"items": rows, "page": page, "page_size": page_size}


class AssignPaverRefRequest(BaseModel):
    """Forzar reasignación ref interna Páver (solo admin)."""
    prefix: str = Field("N", pattern=r"^[NFS]$", description="N=Normalizado, F=Fabricado, S=Subcontratado")


@router.post("/normalized/{normalized_id}/assign-paver-ref")
@unified_error_handler
def assign_paver_internal_code(request: Request, 
    normalized_id: UUID,
    body: AssignPaverRefRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Asigna paver_internal_code secuencial al componente normalizado.

    No reasigna si ya tiene uno (idempotente). Llama al SP atómico V609.
    """
    existing = db.execute_query(
        "SELECT paver_internal_code FROM master.normalized_components WHERE id = ?",
        [str(normalized_id)],
    )
    if not existing:
        raise HTTPException(404, "Componente normalizado no encontrado")
    if existing[0].get("paver_internal_code"):
        return {
            "normalized_id": str(normalized_id),
            "paver_internal_code": existing[0]["paver_internal_code"],
            "assigned": False,
            "reason": "already_assigned",
        }
    # Llamada al SP atómico
    new_code_rows = db.execute_query(
        "DECLARE @c VARCHAR(15); EXEC engineering.fn_next_paver_internal_code "
        "@prefix = ?, @new_code = @c OUTPUT; SELECT @c AS new_code",
        [body.prefix],
    )
    new_code = new_code_rows[0]["new_code"] if new_code_rows else None
    if not new_code:
        raise HTTPException(500, "No se pudo generar paver_internal_code")
    db.execute_query(
        "UPDATE master.normalized_components SET paver_internal_code = ? "
        "WHERE id = ? AND paver_internal_code IS NULL",
        [new_code, str(normalized_id)],
    )
    return {
        "normalized_id": str(normalized_id),
        "paver_internal_code": new_code,
        "assigned": True,
    }


@router.get("/next-position")
@unified_error_handler
def get_next_position(request: Request, 
    die_id: UUID = Query(..., description="UUID del troquel"),
    layer: str = Query(..., pattern=r"^(INFERIOR|INTERMEDIA|SUPERIOR)$"),
    sub_category: str = Query(..., min_length=2, max_length=40),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Asigna automáticamente el siguiente position_code libre en el rango MDCT.

    Lógica:
      1. Lee rango (range_min, range_max) de engineering.mdct_position_ranges
         según layer + sub_category solicitado.
      2. Lee componentes existentes del troquel con position_code dentro del rango.
      3. Devuelve el siguiente número entero libre (greedy fill — reusa huecos).

    Director 2026-05-31: posición es responsabilidad BD (autoasignación
    secuencial). Zero-typing — operario solo elige tipo.
    """
    rng_rows = db.execute_query(
        """SELECT range_min, range_max, manual_section, material_canon, hardness_canon
           FROM engineering.mdct_position_ranges
           WHERE is_active = 1 AND layer = ? AND sub_category = ?""",
        [layer, sub_category],
    )
    if not rng_rows:
        # BUG-R05 fix: mensaje genérico al cliente; detalles solo en log server-side.
        _logger.warning(
            "get_next_position: rango MDCT no encontrado — layer=%r sub_category=%r die_id=%s",
            layer, sub_category, str(die_id),
        )
        raise HTTPException(
            404,
            "Rango MDCT no encontrado para los parámetros indicados. "
            "Ver GET /components/mdct/ranges para los 10 rangos canónicos.",
        )
    rng = rng_rows[0]
    rmin, rmax = int(rng["range_min"]), int(rng["range_max"])

    # BUG-R04 fix: también recuperar posiciones no-numéricas para poder loguearlas.
    # TRY_CAST devuelve NULL silenciosamente; las contamos para advertir al operador.
    all_pos_rows = db.execute_query(
        """SELECT position_code,
                  TRY_CAST(position_code AS INT) AS pos_int
           FROM engineering.die_components
           WHERE die_id = ? AND is_active = 1""",
        [str(die_id)],
    )
    non_numeric = [r["position_code"] for r in all_pos_rows if r.get("pos_int") is None]
    if non_numeric:
        _logger.warning(
            "get_next_position: %d position_code(s) no numéricas descartadas de die_id=%s — valores: %s",
            len(non_numeric), str(die_id), non_numeric[:20],
        )
    used_rows = [
        r for r in all_pos_rows
        if r.get("pos_int") is not None
        and rmin <= int(r["pos_int"]) <= rmax
    ]
    used = sorted({int(r["pos_int"]) for r in used_rows})

    next_pos = None
    for n in range(rmin, rmax + 1):
        if n not in used:
            next_pos = n
            break

    if next_pos is None:
        raise HTTPException(
            409,
            f"Rango MDCT {layer}/{sub_category} ({rmin}-{rmax}) saturado en este "
            f"troquel ({len(used)}/{rmax - rmin + 1} posiciones ocupadas). "
            f"Crear sub-rango o revisar manual §{rng['manual_section']}.",
        )

    return {
        "next_position_code": str(next_pos),
        "layer": layer,
        "sub_category": sub_category,
        "range_min": rmin,
        "range_max": rmax,
        "manual_section": rng["manual_section"],
        "material_canon": rng.get("material_canon"),
        "hardness_canon": rng.get("hardness_canon"),
        "used_in_range": len(used),
        "total_in_range": rmax - rmin + 1,
    }


@router.get("/")
@unified_error_handler
def list_components(request: Request, 
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    die_id: Optional[UUID] = None,
    category: Optional[str] = None,
    status: Optional[str] = None,
    search: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar catálogo de componentes (RLS por company_id)"""
    conditions = ["dc.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # RLS: filtro por company_id del die (el company_id está en dies)

    if die_id:
        conditions.append("dc.die_id = ?")
        params.append(str(die_id))
    if category:
        conditions.append("dc.component_category = ?")
        params.append(category)
    if search:
        conditions.append("(dc.position_code LIKE ? OR d.die_number LIKE ?)")
        params.extend([f"%{search}%", f"%{search}%"])

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT dc.id, dc.die_id, dc.position_code, dc.revision_code,
               dc.component_category, dc.nominal_length_mm, dc.minimum_safe_length_mm,
               dc.unit_cost_eur, dc.min_stock_level, dc.modified_at,
               d.die_number, m.name AS material_name, c.name AS coating_name,
               mct.name_es AS mdct_component_type_name_es,
               mct.manual_section AS mdct_component_type_section,
               nc.paver_internal_code AS paver_internal_code,
               (SELECT COUNT(*) FROM engineering.component_instances ci
                WHERE ci.component_def_id = dc.id AND ci.is_active = 1) AS instances_count
        FROM engineering.die_components dc
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN master.materials m ON m.id = dc.material_id
        LEFT JOIN master.coatings c ON c.id = dc.coating_id
        LEFT JOIN master.mdct_component_types mct ON mct.id = dc.mdct_component_type_id
        LEFT JOIN master.normalized_components nc ON nc.id = dc.normalized_component_id
        WHERE {where}
        ORDER BY d.die_number, dc.position_code
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.get("/instances/warehouse")
@unified_error_handler
def warehouse_inventory(request: Request, 
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=200),
    status: Optional[str] = None,
    category: Optional[str] = None,
    die_id: Optional[UUID] = None,
    location: Optional[str] = None,
    search: Optional[str] = None,
    sort_by: Optional[str] = Query("barcode_id", pattern="^(barcode_id|status|regrind_count|current_length_mm|total_strokes|installed_at|created_at)$"),
    sort_dir: Optional[str] = Query("asc", pattern="^(asc|desc)$"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Inventario completo de almacen: TODAS las instancias fisicas con filtros."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    conditions = ["ci.is_active = 1"]
    params: list = []

    if status:
        conditions.append("ci.status = ?")
        params.append(status)
    if category:
        conditions.append("dc.component_category = ?")
        params.append(category)
    if die_id:
        conditions.append("dc.die_id = ?")
        params.append(str(die_id))
    if location:
        conditions.append("(l.name LIKE ? OR l.code LIKE ?)")
        params.extend([f"%{location}%", f"%{location}%"])
    if search:
        conditions.append("""(ci.barcode_id LIKE ? OR ci.smart_code_instance LIKE ?
            OR ci.manufacturing_batch LIKE ? OR dc.position_code LIKE ?
            OR d.die_number LIKE ? OR ci.serial_number LIKE ?)""")
        params.extend([f"%{search}%"] * 6)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    # Count
    count_sql = f"""
        SELECT COUNT(*) AS total
        FROM engineering.component_instances ci
        JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN master.locations l ON l.id = ci.location_id
        WHERE {where}
    """
    count_result = db.execute_query(count_sql, params[:])
    total = count_result[0]["total"] if count_result else 0

    # Data
    # BUG-R03 fix: dict-mapping explícito para sort_by/sort_dir — sin f-string directo
    # sobre input de usuario. Solo valores del dict pueden llegar al ORDER BY.
    _SORT_COLUMN_MAP = {
        "barcode_id": "ci.barcode_id",
        "status": "ci.status",
        "regrind_count": "ci.regrind_count",
        "current_length_mm": "ci.current_length_mm",
        "total_strokes": "ci.total_strokes",
        "installed_at": "ci.installed_at",
        "created_at": "ci.created_at",
    }
    safe_sort_col = _SORT_COLUMN_MAP.get(sort_by or "barcode_id", "ci.barcode_id")
    safe_dir = "DESC" if sort_dir == "desc" else "ASC"

    sql = f"""
        SELECT ci.id, ci.barcode_id, ci.manufacturing_batch, ci.serial_number,
               ci.smart_code_instance, ci.status,
               ci.current_length_mm, ci.regrind_count, ci.total_strokes,
               ci.installed_at, ci.installed_position,
               ci.created_at,
               ci.component_def_id,
               dc.position_code, dc.revision_code, dc.component_category,
               dc.nominal_length_mm, dc.minimum_safe_length_mm,
               dc.max_regrind_cycles, dc.unit_cost_eur, dc.min_stock_level,
               d.id AS die_id, d.die_number,
               cd.die_number AS current_die_number,
               l.name AS location_name,
               m.name AS material_name, co.name AS coating_name,
               CONCAT(sb.first_name, ' ', sb.last_name) AS installed_by_name,
               -- Fabrication summary (OF that created this instance)
               (SELECT TOP 1 mo.of_number
                FROM maintenance.of_components oc
                JOIN maintenance.manufacturing_orders mo ON mo.id = oc.of_id
                WHERE oc.component_def_id = ci.component_def_id
                  AND mo.status IN ('completed', 'active')
                AND {rls_sql}
                ORDER BY mo.created_at DESC) AS fabrication_of_number,
               -- Subcontracted phases count
               (SELECT COUNT(*)
                FROM maintenance.of_components oc2
                JOIN maintenance.of_component_phases ocp ON ocp.of_component_id = oc2.id
                WHERE oc2.component_def_id = ci.component_def_id
                  AND ocp.is_subcontracted = 1) AS subcontracted_phases_count,
               -- Total machining time
               (SELECT ISNULL(SUM(ocp2.actual_minutes), 0)
                FROM maintenance.of_components oc3
                JOIN maintenance.of_component_phases ocp2 ON ocp2.of_component_id = oc3.id
                WHERE oc3.component_def_id = ci.component_def_id
                  AND ocp2.status = 'completed') AS total_machining_minutes
        FROM engineering.component_instances ci
        JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN engineering.dies cd ON cd.id = ci.current_die_id
        LEFT JOIN master.locations l ON l.id = ci.location_id
        LEFT JOIN master.materials m ON m.id = dc.material_id
        LEFT JOIN master.coatings co ON co.id = dc.coating_id
        LEFT JOIN box00_adn.staff sb ON sb.id = ci.installed_by
        WHERE {where}
        ORDER BY {safe_sort_col} {safe_dir}
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    # BUG-R02 fix: rls_params del subquery correlated (fabrication_of_number)
    # deben insertarse en params ANTES de [offset, page_size].
    params.extend(rls_params)
    params.extend([offset, page_size])
    items = db.execute_query(sql, params)

    return {"items": items, "total": total, "page": page, "page_size": page_size}

@router.get("/{component_id}")
@unified_error_handler
def get_component(request: Request, 
    component_id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Detalle de definición de componente con ETag para bloqueo optimista"""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dc.")
    sql = f"""
        SELECT dc.*, d.die_number, m.name AS material_name, m.code AS material_code,
               c.name AS coating_name, s.name AS supplier_name,
               mct.code AS mdct_component_type_code,
               mct.name_es AS mdct_component_type_name_es,
               mct.name_en AS mdct_component_type_name_en,
               mct.manual_section AS mdct_component_type_section,
               nc.paver_internal_code AS paver_internal_code,
               nc.internal_code AS normalized_internal_code,
               nc.description AS normalized_description,
               ft.effective_fab_minutes, ft.fab_time_source, ft.cam_minutes AS cam_fab_minutes
        FROM engineering.die_components dc
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN master.materials m ON m.id = dc.material_id
        LEFT JOIN master.coatings c ON c.id = dc.coating_id
        LEFT JOIN master.suppliers s ON s.id = dc.supplier_id
        LEFT JOIN master.mdct_component_types mct ON mct.id = dc.mdct_component_type_id
        LEFT JOIN master.normalized_components nc ON nc.id = dc.normalized_component_id
        LEFT JOIN engineering.v_die_component_fab_time ft ON ft.component_def_id = dc.id
        WHERE dc.id = ? AND dc.is_active = 1 AND {rls_sql}
    """
    result = db.execute_query(sql, [str(component_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Componente no encontrado")

    row = result[0]
    # Extraer modified_at como ETag y agregarlo al header
    modified_at = row.get("modified_at")
    if modified_at:
        response.headers["ETag"] = str(modified_at)

    return row

@router.post("/", status_code=201)
@unified_error_handler
def create_component(request: Request, 
    data: ComponentDefCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Crear definición de componente"""
    # RLS: Verify die belongs to user's company
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    die_query = f"""
        SELECT die_number FROM engineering.dies d
        WHERE d.id = ? AND d.is_active = 1 AND {rls_sql}
    """
    die = db.execute_query(die_query, [str(data.die_id)] + rls_params)
    if not die:
        raise HTTPException(status_code=404, detail="Troquel no encontrado o sin acceso")

    smart_code = generate_smart_code_base(data.position_code, data.revision_code, die[0]["die_number"])

    # company_id obligatorio (NOT NULL). Backend lo resuelve desde JWT
    # current_user, no del payload (mismo patrón dies.py). Fix bug 515
    # smoke E2E S11 2026-05-29.
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.die_components
            (die_id, company_id, position_code, revision_code, component_category,
             material_id, coating_id, nominal_length_mm, minimum_safe_length_mm,
             max_regrind_cycles, supplier_id, supplier_ref,
             unit_cost_eur, min_stock_level, reorder_quantity, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    params = [
        str(data.die_id), current_user["company_id"],
        data.position_code, data.revision_code,
        data.component_category.value, str(data.material_id),
        str(data.coating_id) if data.coating_id else None,
        data.nominal_length_mm, data.minimum_safe_length_mm,
        data.max_regrind_cycles, str(data.supplier_id) if data.supplier_id else None,
        data.supplier_ref, data.unit_cost_eur, data.min_stock_level,
        data.reorder_quantity, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    component_id = result[0]["id"]

    # Audit log (INSERT)
    audit_sql = """
        INSERT INTO dbo.audit_ledger
            (table_name, schema_name, operation, record_id, user_name, modified_by, new_values, company_id)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    """
    created_values = {
        "position_code": data.position_code,
        "revision_code": data.revision_code,
        "component_category": data.component_category.value,
        "material_id": str(data.material_id),
        "coating_id": str(data.coating_id) if data.coating_id else None,
        "nominal_length_mm": data.nominal_length_mm,
        "minimum_safe_length_mm": data.minimum_safe_length_mm,
        "max_regrind_cycles": data.max_regrind_cycles,
        "supplier_id": str(data.supplier_id) if data.supplier_id else None,
        "supplier_ref": data.supplier_ref,
        "unit_cost_eur": str(data.unit_cost_eur),
        "min_stock_level": data.min_stock_level,
        "reorder_quantity": data.reorder_quantity,
    }
    audit_params = [
        "die_components",
        "engineering",
        "INSERT",
        str(component_id),
        current_user.get("email", "system"),
        current_user.get("staff_id"),
        json.dumps(created_values),
        current_user.get("company_id"),
    ]
    db.execute_non_query(audit_sql, audit_params)

    return {"id": component_id, "smart_code_base": smart_code}

@router.put("/{component_id}")
@unified_error_handler
def update_component(
    component_id: UUID,
    data: ComponentDefUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
    csrf_token: str = Depends(validate_csrf_token),
    response: Response = None
):
    """Actualizar definición de componente con bloqueo optimista (If-Match ETag)

    Requiere header If-Match con el ETag (modified_at) obtenido en la lectura anterior.
    Devuelve nuevo ETag en respuesta para escrituras posteriores.
    """
    # Validar If-Match contra modified_at actual
    if_match_header = request.headers.get("If-Match")
    if if_match_header:
        # Obtener modified_at actual de la BD
        current_row = db.execute_query(
            "SELECT modified_at FROM engineering.die_components WHERE id = ? AND is_active = 1",
            [str(component_id)]
        )
        if not current_row:
            raise HTTPException(status_code=404, detail="Componente no encontrado")

        current_modified_at = current_row[0]["modified_at"]
        # Verificar que el cliente envía el ETag actual; si no, es conflicto
        if str(current_modified_at) != if_match_header:
            raise HTTPException(
                status_code=409,
                detail={
                    "message": "Componente fue modificado por otro usuario. Recarga y reintenta.",
                    "current_etag": str(current_modified_at)
                }
            )

    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _COMPONENT_UPDATE_FIELDS:
            continue
        updates.append(f"{field} = ?")
        if isinstance(value, UUID):
            params.append(str(value))
        elif hasattr(value, "value"):
            params.append(value.value)
        else:
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    # Get RLS filter for audit purposes
    rls_sql_audit, rls_params_audit = rls_company_filter(current_user, "dc.")

    # Get old values BEFORE update
    old_row = db.execute_query(
        f"SELECT position_code, revision_code, component_category, material_id, coating_id, "
        f"nominal_length_mm, minimum_safe_length_mm, max_regrind_cycles, supplier_id, supplier_ref, "
        f"unit_cost_eur, min_stock_level, reorder_quantity "
        f"FROM engineering.die_components WHERE id = ? AND is_active = 1 AND {rls_sql_audit}",
        [str(component_id)] + rls_params_audit
    )

    if not old_row:
        raise HTTPException(status_code=404, detail="Componente no encontrado o sin permisos")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(component_id))

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dc.")
    params.extend(rls_params)

    sql = f"UPDATE engineering.die_components SET {', '.join(updates)} WHERE id = ? AND is_active = 1 AND {rls_sql}"
    rows_affected = db.execute_non_query(sql, params)

    # Get new values AFTER update for audit
    rls_sql_new, rls_params_new = rls_company_filter(current_user, "dc.")
    new_row = db.execute_query(
        f"SELECT position_code, revision_code, component_category, material_id, coating_id, "
        f"nominal_length_mm, minimum_safe_length_mm, max_regrind_cycles, supplier_id, supplier_ref, "
        f"unit_cost_eur, min_stock_level, reorder_quantity, modified_at "
        f"FROM engineering.die_components WHERE id = ? AND is_active = 1 AND {rls_sql_new}",
        [str(component_id)] + rls_params_new
    )

    new_etag = str(new_row[0]["modified_at"]) if new_row else None

    # Audit log (UPDATE) - log only changed fields for clarity
    audit_sql = """
        INSERT INTO dbo.audit_ledger
            (table_name, schema_name, operation, record_id, user_name, modified_by, old_values, new_values, company_id)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    """
    old_values = {
        "position_code": old_row[0]["position_code"],
        "revision_code": old_row[0]["revision_code"],
        "component_category": old_row[0]["component_category"],
        "material_id": str(old_row[0]["material_id"]) if old_row[0]["material_id"] else None,
        "coating_id": str(old_row[0]["coating_id"]) if old_row[0]["coating_id"] else None,
        "nominal_length_mm": old_row[0]["nominal_length_mm"],
        "minimum_safe_length_mm": old_row[0]["minimum_safe_length_mm"],
        "max_regrind_cycles": old_row[0]["max_regrind_cycles"],
        "supplier_id": str(old_row[0]["supplier_id"]) if old_row[0]["supplier_id"] else None,
        "supplier_ref": old_row[0]["supplier_ref"],
        "unit_cost_eur": str(old_row[0]["unit_cost_eur"]),
        "min_stock_level": old_row[0]["min_stock_level"],
        "reorder_quantity": old_row[0]["reorder_quantity"],
    }
    new_values = {
        "position_code": new_row[0]["position_code"],
        "revision_code": new_row[0]["revision_code"],
        "component_category": new_row[0]["component_category"],
        "material_id": str(new_row[0]["material_id"]) if new_row[0]["material_id"] else None,
        "coating_id": str(new_row[0]["coating_id"]) if new_row[0]["coating_id"] else None,
        "nominal_length_mm": new_row[0]["nominal_length_mm"],
        "minimum_safe_length_mm": new_row[0]["minimum_safe_length_mm"],
        "max_regrind_cycles": new_row[0]["max_regrind_cycles"],
        "supplier_id": str(new_row[0]["supplier_id"]) if new_row[0]["supplier_id"] else None,
        "supplier_ref": new_row[0]["supplier_ref"],
        "unit_cost_eur": str(new_row[0]["unit_cost_eur"]),
        "min_stock_level": new_row[0]["min_stock_level"],
        "reorder_quantity": new_row[0]["reorder_quantity"],
    }
    audit_params = [
        "die_components",
        "engineering",
        "UPDATE",
        str(component_id),
        current_user.get("email", "system"),
        current_user.get("staff_id"),
        json.dumps(old_values),
        json.dumps(new_values),
        current_user.get("company_id"),
    ]
    db.execute_non_query(audit_sql, audit_params)

    return {
        "message": "Componente actualizado",
        "etag": new_etag
    }

@router.delete("/{component_id}")
@unified_error_handler
def delete_component(request: Request, 
    component_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Eliminar (soft-delete) definición de componente"""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dc.")

    # Get component values BEFORE soft-delete for audit trail
    deleted_row = db.execute_query(
        f"SELECT position_code, revision_code, component_category, material_id, coating_id, "
        f"nominal_length_mm, minimum_safe_length_mm, max_regrind_cycles, supplier_id, supplier_ref, "
        f"unit_cost_eur, min_stock_level, reorder_quantity "
        f"FROM engineering.die_components WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [str(component_id)] + rls_params
    )

    if not deleted_row:
        raise HTTPException(status_code=404, detail="Componente no encontrado")

    sql = f"""
        UPDATE engineering.die_components
        SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1 AND {rls_sql}
    """
    params = [current_user["staff_id"], str(component_id)]
    params.extend(rls_params)

    rows_affected = db.execute_non_query(sql, params)

    if rows_affected == 0:
        raise HTTPException(status_code=404, detail="Componente no encontrado")

    # Audit log (DELETE)
    audit_sql = """
        INSERT INTO dbo.audit_ledger
            (table_name, schema_name, operation, record_id, user_name, modified_by, old_values, company_id)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    """
    deleted_values = {
        "position_code": deleted_row[0]["position_code"],
        "revision_code": deleted_row[0]["revision_code"],
        "component_category": deleted_row[0]["component_category"],
        "material_id": str(deleted_row[0]["material_id"]) if deleted_row[0]["material_id"] else None,
        "coating_id": str(deleted_row[0]["coating_id"]) if deleted_row[0]["coating_id"] else None,
        "nominal_length_mm": deleted_row[0]["nominal_length_mm"],
        "minimum_safe_length_mm": deleted_row[0]["minimum_safe_length_mm"],
        "max_regrind_cycles": deleted_row[0]["max_regrind_cycles"],
        "supplier_id": str(deleted_row[0]["supplier_id"]) if deleted_row[0]["supplier_id"] else None,
        "supplier_ref": deleted_row[0]["supplier_ref"],
        "unit_cost_eur": str(deleted_row[0]["unit_cost_eur"]),
        "min_stock_level": deleted_row[0]["min_stock_level"],
        "reorder_quantity": deleted_row[0]["reorder_quantity"],
    }
    audit_params = [
        "die_components",
        "engineering",
        "DELETE",
        str(component_id),
        current_user.get("email", "system"),
        current_user.get("staff_id"),
        json.dumps(deleted_values),
        current_user.get("company_id"),
    ]
    db.execute_non_query(audit_sql, audit_params)

    return {"message": "Componente eliminado", "id": str(component_id)}

@router.get("/{component_id}/instances")
@unified_error_handler
def list_instances(request: Request, component_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Instancias físicas de un componente"""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    sql = f"""
        SELECT ci.id, ci.barcode_id, ci.manufacturing_batch, ci.smart_code_instance,
               ci.status, ci.current_length_mm, ci.regrind_count, ci.total_strokes,
               ci.installed_at, ci.installed_position,
               d.die_number AS current_die_number,
               l.name AS location_name,
               CONCAT(s.first_name, ' ', s.last_name) AS installed_by_name
        FROM engineering.component_instances ci
        LEFT JOIN engineering.dies d ON d.id = ci.current_die_id
        LEFT JOIN master.locations l ON l.id = ci.location_id
        LEFT JOIN box00_adn.staff s ON s.id = ci.installed_by
        WHERE ci.component_def_id = ? AND ci.is_active = 1
        AND {rls_sql}
        ORDER BY ci.barcode_id
    """
    return db.execute_query(sql, [str(component_id)] + rls_params)

@router.post("/{component_id}/instances", status_code=201)
@unified_error_handler
def create_instance(request: Request, 
    component_id: UUID,
    data: ComponentInstanceCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Crear instancia física con barcode auto-generado"""
    # Obtener smart_code_base
    comp = db.execute_query("""
        SELECT dc.position_code, dc.revision_code, dc.nominal_length_mm, d.die_number
        FROM engineering.die_components dc
        JOIN engineering.dies d ON d.id = dc.die_id
        WHERE dc.id = ?
    """, [str(component_id)])
    if not comp:
        raise HTTPException(status_code=404, detail="Definición de componente no encontrada")

    c = comp[0]
    smart_base = generate_smart_code_base(c["position_code"], c["revision_code"], c["die_number"])
    smart_instance = generate_instance_code(smart_base, data.manufacturing_batch)
    barcode_id = f"BC-{uuid4().hex[:12].upper()}"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, barcode_id NVARCHAR(100));
        INSERT INTO engineering.component_instances
            (component_def_id, barcode_id, manufacturing_batch, smart_code_instance,
             status, current_length_mm, location_id, created_by)
        OUTPUT INSERTED.id, INSERTED.barcode_id INTO @tmp
        VALUES (?, ?, ?, ?, 'in_stock', ?, ?, ?)
                SELECT id, barcode_id FROM @tmp;
    """
    params = [
        str(component_id), barcode_id, data.manufacturing_batch,
        smart_instance, data.current_length_mm or c["nominal_length_mm"],
        str(data.location_id) if data.location_id else None,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    return {"id": result[0]["id"], "barcode_id": result[0]["barcode_id"], "smart_code": smart_instance}

@router.post("/instances/{instance_id}/install")
@unified_error_handler
def install_instance(request: Request, 
    instance_id: UUID,
    die_id: UUID,
    position: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Instalar instancia en un troquel.

    Operación atómica: actualiza instancia, ajusta stock_levels y registra lifecycle.
    """
    instance_id_str = str(instance_id)
    die_id_str = str(die_id)
    staff_id = current_user["staff_id"]

    with db.transaction() as tx:
        # 1. Obtener datos de la instancia antes de actualizar
        tx.execute("""
            SELECT ci.component_def_id, ci.location_id, d.company_id
            FROM engineering.component_instances ci
            JOIN engineering.die_components dc ON dc.id = ci.component_def_id
            JOIN engineering.dies d ON d.id = dc.die_id
            WHERE ci.id = ? AND ci.status = 'in_stock' AND ci.is_active = 1
        """, [instance_id_str])
        cols = [desc[0] for desc in tx.description] if tx.description else []
        row = tx.fetchone()
        if not row:
            raise HTTPException(status_code=400, detail="Instancia no disponible para instalar")
        inst_data = dict(zip(cols, row))

        # 2. Actualizar estado de la instancia
        tx.execute("""
            UPDATE engineering.component_instances
            SET status = 'installed', current_die_id = ?, installed_position = ?,
                installed_at = SYSDATETIME(), installed_by = ?,
                modified_at = SYSDATETIME(), modified_by = ?
            WHERE id = ? AND status = 'in_stock' AND is_active = 1
        """, [die_id_str, position, staff_id, staff_id, instance_id_str])
        if tx.rowcount == 0:
            raise HTTPException(status_code=400, detail="Instancia no disponible para instalar (conflicto concurrente)")

        # 3. Descontar del stock_levels de la ubicación origen (si tiene)
        if inst_data.get("location_id"):
            tx.execute("""
                MERGE INTO maintenance.stock_levels WITH (HOLDLOCK) AS target
                USING (SELECT ? AS cdi, ? AS li) AS source (cdi, li)
                ON target.component_def_id = source.cdi AND target.location_id = source.li
                WHEN MATCHED THEN
                    UPDATE SET current_quantity = current_quantity - 1,
                               last_movement_at = SYSDATETIME(),
                               modified_at = SYSDATETIME()
                WHEN NOT MATCHED THEN
                    INSERT (company_id, component_def_id, location_id, current_quantity, last_movement_at)
                    VALUES (?, ?, ?, -1, SYSDATETIME());
            """, [
                str(inst_data["component_def_id"]),
                str(inst_data["location_id"]),
                inst_data["company_id"],
                str(inst_data["component_def_id"]),
                str(inst_data["location_id"]),
            ])

        # 4. Registrar en lifecycle
        tx.execute("""
            INSERT INTO maintenance.component_lifecycle_log
                (component_instance_id, event_type, die_id, performed_by, event_notes)
            VALUES (?, 'installed', ?, ?, 'Instalación en troquel')
        """, [instance_id_str, die_id_str, staff_id])

    return {"message": "Instancia instalada"}

@router.post("/instances/{instance_id}/remove")
@unified_error_handler
def remove_instance(request: Request, 
    instance_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Retirar instancia de un troquel.

    Operación atómica: actualiza instancia, ajusta stock_levels y registra lifecycle.
    """
    instance_id_str = str(instance_id)
    staff_id = current_user["staff_id"]

    with db.transaction() as tx:
        # 1. Capturar datos actuales de la instancia instalada
        tx.execute("""
            SELECT ci.current_die_id, ci.component_def_id, ci.location_id, d.company_id
            FROM engineering.component_instances ci
            JOIN engineering.die_components dc ON dc.id = ci.component_def_id
            JOIN engineering.dies d ON d.id = dc.die_id
            WHERE ci.id = ? AND ci.status = 'installed' AND ci.is_active = 1
        """, [instance_id_str])
        cols = [desc[0] for desc in tx.description] if tx.description else []
        row = tx.fetchone()
        if not row:
            raise HTTPException(status_code=400, detail="Instancia no está instalada")
        inst_data = dict(zip(cols, row))
        die_id = inst_data.get("current_die_id")

        # 2. Actualizar estado de la instancia
        tx.execute("""
            UPDATE engineering.component_instances
            SET status = 'in_stock', current_die_id = NULL, installed_position = NULL,
                installed_at = NULL, installed_by = NULL,
                modified_at = SYSDATETIME(), modified_by = ?
            WHERE id = ? AND status = 'installed' AND is_active = 1
        """, [staff_id, instance_id_str])
        if tx.rowcount == 0:
            raise HTTPException(status_code=400, detail="Instancia no está instalada (conflicto concurrente)")

        # 3. Devolver al stock_levels de la ubicación (si tiene)
        if inst_data.get("location_id"):
            tx.execute("""
                MERGE INTO maintenance.stock_levels WITH (HOLDLOCK) AS target
                USING (SELECT ? AS cdi, ? AS li) AS source (cdi, li)
                ON target.component_def_id = source.cdi AND target.location_id = source.li
                WHEN MATCHED THEN
                    UPDATE SET current_quantity = current_quantity + 1,
                               last_movement_at = SYSDATETIME(),
                               modified_at = SYSDATETIME()
                WHEN NOT MATCHED THEN
                    INSERT (company_id, component_def_id, location_id, current_quantity, last_movement_at)
                    VALUES (?, ?, ?, 1, SYSDATETIME());
            """, [
                str(inst_data["component_def_id"]),
                str(inst_data["location_id"]),
                inst_data["company_id"],
                str(inst_data["component_def_id"]),
                str(inst_data["location_id"]),
            ])

        # 4. Registrar en lifecycle
        tx.execute("""
            INSERT INTO maintenance.component_lifecycle_log
                (component_instance_id, event_type, die_id, performed_by, event_notes)
            VALUES (?, 'removed', ?, ?, 'Retirada de troquel')
        """, [instance_id_str, str(die_id) if die_id else None, staff_id])

    return {"message": "Instancia retirada"}

@router.post("/instances/{instance_id}/grind")
@unified_error_handler
def grind_instance(request: Request, 
    instance_id: UUID,
    data: GrindRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Registrar rectificado de una instancia.

    Validaciones:
    - La instancia debe estar in_stock o in_maintenance (no instalada)
    - La longitud resultante no puede ser menor que minimum_safe_length_mm
    - No se pueden superar max_regrind_cycles
    """
    # Obtener instancia + definición para validar
    inst = db.execute_query("""
        SELECT ci.id, ci.status, ci.current_length_mm, ci.regrind_count,
               ci.current_die_id,
               dc.minimum_safe_length_mm, dc.max_regrind_cycles,
               dc.nominal_length_mm, dc.position_code, dc.die_id
        FROM engineering.component_instances ci
        JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        WHERE ci.id = ? AND ci.is_active = 1
    """, [str(instance_id)])

    if not inst:
        raise HTTPException(status_code=404, detail="Instancia no encontrada")

    i = inst[0]

    # Validar estado
    if i["status"] not in ("in_stock", "in_maintenance"):
        raise HTTPException(
            status_code=400,
            detail=f"No se puede rectificar una instancia con estado '{i['status']}'. "
                   "Debe estar 'in_stock' o 'in_maintenance'."
        )

    # Validar longitud resultante
    new_length = Decimal(str(i["current_length_mm"])) - data.removal_mm
    min_safe = Decimal(str(i["minimum_safe_length_mm"])) if i["minimum_safe_length_mm"] else Decimal("0")
    if new_length < min_safe:
        raise HTTPException(
            status_code=400,
            detail=f"Rectificado rechazado: longitud resultante ({new_length:.2f} mm) "
                   f"inferior al mínimo seguro ({min_safe:.2f} mm). "
                   f"Máximo material a retirar: {Decimal(str(i['current_length_mm'])) - min_safe:.2f} mm."
        )

    # Validar ciclos de rectificado
    current_cycles = i["regrind_count"] or 0
    max_cycles = i["max_regrind_cycles"] or 999
    if current_cycles + 1 > max_cycles:
        raise HTTPException(
            status_code=400,
            detail=f"Rectificado rechazado: la instancia ya ha alcanzado el máximo de "
                   f"ciclos de rectificado ({max_cycles}). Considere descartarla."
        )

    # Aplicar rectificado
    db.execute_non_query("""
        UPDATE engineering.component_instances
        SET current_length_mm = ?,
            regrind_count = ISNULL(regrind_count, 0) + 1,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [float(new_length), current_user["staff_id"], str(instance_id)])

    # Registrar en lifecycle
    notes = f"Rectificado: -{float(data.removal_mm):.2f} mm → {float(new_length):.2f} mm (ciclo {current_cycles + 1}/{max_cycles})"
    if data.notes:
        notes += f". {data.notes}"

    db.execute_non_query("""
        INSERT INTO maintenance.component_lifecycle_log
            (component_instance_id, event_type, die_id, work_order_id,
             length_at_event_mm, performed_by, event_notes)
        VALUES (?, 'ground', ?, ?, ?, ?, ?)
    """, [
        str(instance_id), str(i["die_id"]),
        str(data.work_order_id) if data.work_order_id else None,
        float(new_length), current_user["staff_id"], notes,
    ])

    # Alerta si queda poca vida útil (< 20% del margen original)
    warning = None
    nominal = Decimal(str(i["nominal_length_mm"])) if i["nominal_length_mm"] else None
    if nominal and min_safe > 0:
        total_allowance = nominal - min_safe
        remaining = new_length - min_safe
        if total_allowance > 0 and remaining / total_allowance < Decimal("0.2"):
            warning = f"⚠ Vida útil baja: queda {float(remaining):.2f} mm de margen ({float(remaining / total_allowance * 100):.0f}%)"

    return {
        "message": "Rectificado registrado",
        "new_length_mm": float(new_length),
        "regrind_count": current_cycles + 1,
        "max_regrind_cycles": max_cycles,
        "warning": warning,
    }

@router.post("/instances/{instance_id}/discard")
@unified_error_handler
def discard_instance(request: Request, 
    instance_id: UUID,
    data: DiscardRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Descartar instancia (marcar como discarded).

    BUG-R06 fix: reason ahora es enum DiscardReason (Zero-Typing constitucional).
    Si reason=otro_con_justificacion, se recomienda incluir notes con justificación.
    """
    inst = db.execute_query(
        "SELECT status, current_die_id FROM engineering.component_instances WHERE id = ? AND is_active = 1",
        [str(instance_id)]
    )
    if not inst:
        raise HTTPException(status_code=404, detail="Instancia no encontrada")
    if inst[0]["status"] == "installed":
        raise HTTPException(status_code=400, detail="No se puede descartar una instancia instalada. Retírela primero.")

    # Validación adicional: "otro_con_justificacion" requiere notes
    if data.reason == DiscardReason.otro_con_justificacion and not (data.notes or "").strip():
        raise HTTPException(
            status_code=422,
            detail="Si el motivo es 'otro_con_justificacion', el campo 'notes' es obligatorio.",
        )

    event_notes = f"{data.reason.value}" + (f" — {data.notes}" if data.notes else "")

    db.execute_non_query("""
        UPDATE engineering.component_instances
        SET status = 'discarded', modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [current_user["staff_id"], str(instance_id)])

    db.execute_non_query("""
        INSERT INTO maintenance.component_lifecycle_log
            (component_instance_id, event_type, performed_by, event_notes)
        VALUES (?, 'discarded', ?, ?)
    """, [str(instance_id), current_user["staff_id"], event_notes])

    return {"message": "Instancia descartada", "status": "discarded", "reason": data.reason.value}

@router.get("/instances/{instance_id}/wear-history")
@unified_error_handler
def get_instance_wear_history(request: Request, 
    instance_id: str,
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Historial de desgaste de una instancia — para grafico curva de vida."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "cl.")
    sql_events = (
        "SELECT cl.event_type, cl.created_at AS event_date, cl.event_notes,"
        " cl.length_at_event_mm, cl.strokes_at_event,"
        " ci.current_length_mm, ci.regrind_count,"
        " dc.max_regrind_cycles, dc.nominal_length_mm AS original_length_mm,"
        " ci.total_strokes"
        " FROM maintenance.component_lifecycle_log cl"
        " JOIN engineering.component_instances ci ON ci.id = cl.component_instance_id"
        " LEFT JOIN engineering.die_components dc ON dc.id = ci.component_def_id"
        " WHERE cl.component_instance_id = ?"
        " AND " + rls_sql +
        " ORDER BY cl.created_at ASC"
    )
    events = db.execute_query(sql_events, [instance_id] + rls_params)

    return {"instance_id": instance_id, "events": events}

@router.get("/instances/{instance_id}/fabrication-history")
@unified_error_handler
def instance_fabrication_history(request: Request, instance_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Historial completo de fabricación: OFs, fases, tiempos, subcontratación, costes."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    iid = str(instance_id)

    # Get instance + component_def_id
    sql_inst = (
        "SELECT ci.id, ci.component_def_id, ci.barcode_id, ci.manufacturing_batch,"
        " ci.smart_code_instance, ci.created_at AS instance_created_at,"
        " dc.position_code, dc.component_category, dc.die_id,"
        " d.die_number"
        " FROM engineering.component_instances ci"
        " JOIN engineering.die_components dc ON dc.id = ci.component_def_id"
        " JOIN engineering.dies d ON d.id = dc.die_id"
        " WHERE ci.id = ? AND ci.is_active = 1"
        " AND " + rls_sql
    )
    inst = db.execute_query(sql_inst, [iid] + rls_params)
    if not inst:
        raise HTTPException(status_code=404, detail="Instancia no encontrada")

    comp_def_id = inst[0]["component_def_id"]

    # Manufacturing orders that fabricated this component definition
    sql_ofs = (
        "SELECT mo.id AS of_id, mo.of_number, mo.status AS of_status,"
        " mo.planned_start, mo.planned_end, mo.actual_start, mo.actual_end,"
        " mo.estimated_cost, mo.actual_cost,"
        " oc.id AS of_component_id, oc.quantity_planned, oc.quantity_completed,"
        " oc.manufacturing_method, oc.line_status"
        " FROM maintenance.of_components oc"
        " JOIN maintenance.manufacturing_orders mo ON mo.id = oc.of_id"
        " WHERE oc.component_def_id = ?"
        " AND " + rls_sql +
        " ORDER BY mo.created_at DESC"
    )
    ofs = db.execute_query(sql_ofs, [str(comp_def_id)] + rls_params)

    # Phases for each OF component
    of_component_ids = [str(o["of_component_id"]) for o in ofs if o.get("of_component_id")]
    phases = []
    if of_component_ids:
        placeholders = ",".join(["?"] * len(of_component_ids))
        sql_phases = (
            "SELECT ocp.id, ocp.of_component_id, ocp.sequence_order,"
            " ocp.status AS phase_status,"
            " ocp.estimated_minutes, ocp.actual_minutes,"
            " ocp.started_at, ocp.completed_at,"
            " ocp.is_subcontracted, ocp.subcontract_cost, ocp.subcontract_po_number,"
            " ocp.labor_cost_eur, ocp.machine_cost_eur, ocp.consumables_cost_eur,"
            " ocp.total_cost_eur,"
            " ocp.supplier_delivery_date, ocp.supplier_actual_delivery,"
            " pt.code AS phase_code, pt.name AS phase_name,"
            " pt.is_subcontractable,"
            " s.name AS supplier_name,"
            " CONCAT(op.first_name, ' ', op.last_name) AS operator_name"
            " FROM maintenance.of_component_phases ocp"
            " JOIN master.manufacturing_phase_types pt ON pt.id = ocp.phase_type_id"
            " LEFT JOIN master.suppliers s ON s.id = ocp.supplier_id"
            " LEFT JOIN box00_adn.staff op ON op.id = ocp.operator_id"
            " WHERE ocp.of_component_id IN (" + placeholders + ")"
            " AND " + rls_sql +
            " ORDER BY ocp.of_component_id, ocp.sequence_order"
        )
        phases = db.execute_query(sql_phases, of_component_ids)

    # Subcontracting orders for this component
    sql_subcontracts = (
        "SELECT so.id, so.order_code, so.service_type, so.specification,"
        " so.supplier_name, so.quantity, so.unit_price_eur, so.total_eur,"
        " so.status AS subcontract_status,"
        " so.delivery_date_requested, so.delivery_date_confirmed,"
        " wo.wo_number AS source_wo_number"
        " FROM procurement.subcontract_orders so"
        " LEFT JOIN maintenance.work_orders wo ON wo.id = so.wo_id"
        " WHERE so.component_def_id = ?"
        " AND " + rls_sql +
        " ORDER BY so.created_at DESC"
    )
    subcontracts = db.execute_query(sql_subcontracts, [str(comp_def_id)] + rls_params)

    # Material traceability
    sql_traceability = (
        "SELECT mt.id, mt.hardness_hrc, mt.hardness_measured_at,"
        " mt.thermal_treatment_type, mt.thermal_validated,"
        " mt.material_code, mt.heat_lot,"
        " mt.spectrometry_verified, mt.spectrometry_date"
        " FROM maintenance.material_traceability mt"
        " WHERE mt.component_instance_id = ?"
        " AND " + rls_sql +
        " ORDER BY mt.created_at DESC"
    )
    traceability = db.execute_query(sql_traceability, [iid] + rls_params)

    # Subcontract certificates
    sql_certificates = (
        "SELECT sc.id, sc.certificate_type, sc.certificate_code,"
        " sc.result_value, sc.result_ok, sc.specification_met,"
        " so.supplier_name, so.service_type"
        " FROM procurement.subcontract_certificates sc"
        " JOIN procurement.subcontract_orders so ON so.id = sc.order_id"
        " WHERE so.component_def_id = ?"
        " AND " + rls_sql +
        " ORDER BY sc.created_at DESC"
    )
    certificates = db.execute_query(sql_certificates, [str(comp_def_id)] + rls_params)

    # Group phases by of_component_id
    phases_by_oc: dict = {}
    for p in phases:
        oc_id = str(p["of_component_id"])
        if oc_id not in phases_by_oc:
            phases_by_oc[oc_id] = []
        phases_by_oc[oc_id].append(p)

    # Enrich OFs with their phases
    for of in ofs:
        oc_id = str(of["of_component_id"]) if of.get("of_component_id") else None
        of["phases"] = phases_by_oc.get(oc_id, [])
        of["total_actual_minutes"] = sum(p.get("actual_minutes") or 0 for p in of["phases"])
        of["total_estimated_minutes"] = sum(p.get("estimated_minutes") or 0 for p in of["phases"])
        of["total_cost"] = sum(p.get("total_cost_eur") or 0 for p in of["phases"])
        of["subcontracted_count"] = sum(1 for p in of["phases"] if p.get("is_subcontracted"))

    return {
        "instance": inst[0],
        "manufacturing_orders": ofs,
        "subcontracts": subcontracts,
        "material_traceability": traceability,
        "certificates": certificates,
    }

@router.get("/instances/{instance_id}/history")
@unified_error_handler
def instance_history(request: Request, instance_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Historial de una instancia"""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "cl.")
    sql = f"""
        SELECT cl.id, cl.component_instance_id, cl.event_type, cl.die_id,
               cl.work_order_id, cl.location_id, cl.strokes_at_event,
               cl.length_at_event_mm, cl.performed_by, cl.event_notes,
               cl.stamped_material_id, cl.strokes_since_last_event, cl.length_loss_mm,
               cl.created_at, cl.created_by, cl.modified_at, cl.modified_by, cl.is_active,
               d.die_number,
               CONCAT(s.first_name, ' ', s.last_name) AS performed_by_name
        FROM maintenance.component_lifecycle_log cl
        LEFT JOIN engineering.dies d ON d.id = cl.die_id
        LEFT JOIN box00_adn.staff s ON s.id = cl.performed_by
        WHERE cl.component_instance_id = ?
        AND {rls_sql}
        ORDER BY cl.created_at DESC
    """
    return db.execute_query(sql, [str(instance_id)] + rls_params)

# ─── Modelos 3D ─────────────────────────────────────────────────────────

@router.post("/{component_id}/3d-models", status_code=201)
@unified_error_handler
async def upload_3d_model(request: Request, 
    component_id: UUID,
    file: UploadFile = File(...),
    notes: Optional[str] = Form(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Subir archivo 3D (WKF, STL, STEP) para un componente."""
    # Verificar componente existe
    comp = db.execute_query(
        "SELECT id FROM engineering.die_components WHERE id = ? AND is_active = 1",
        [str(component_id)]
    )
    if not comp:
        raise HTTPException(status_code=404, detail="Componente no encontrado")

    # Validar extension
    _, ext = os.path.splitext(file.filename or "")
    ext = ext.lower()
    if ext not in settings.ALLOWED_3D_FORMATS:
        raise HTTPException(
            status_code=400,
            detail=f"Formato no permitido: {ext}. Permitidos: {settings.ALLOWED_3D_FORMATS}"
        )

    # Leer contenido
    content = await file.read()
    file_size = len(content)

    # Validar tamano
    max_bytes = settings.MAX_UPLOAD_SIZE_MB * 1024 * 1024
    if file_size > max_bytes:
        raise HTTPException(
            status_code=400,
            detail=f"Archivo demasiado grande: {file_size / (1024*1024):.1f}MB. Maximo: {settings.MAX_UPLOAD_SIZE_MB}MB"
        )

    # Calcular hash SHA-256
    file_hash = hashlib.sha256(content).hexdigest()

    # Crear directorio
    comp_dir = os.path.join(settings.STORAGE_ROOT, settings.MODELS_3D_DIR, str(component_id))
    os.makedirs(comp_dir, exist_ok=True)

    # Nombre archivo: hash12_original
    safe_name = file.filename.replace(" ", "_").replace("/", "_").replace("\\", "_")
    disk_name = f"{file_hash[:12]}_{safe_name}"
    file_path_relative = f"{str(component_id)}/{disk_name}"
    full_path = os.path.join(comp_dir, disk_name)

    # Escribir archivo
    with open(full_path, "wb") as f:
        f.write(content)

    # Determinar version
    last_version = db.execute_scalar("""
        SELECT ISNULL(MAX(version), 0)
        FROM engineering.component_3d_models
        WHERE component_def_id = ? AND is_active = 1
    """, [str(component_id)]) or 0

    # Si es el primero, es primary; si no, no
    is_first = last_version == 0

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.component_3d_models
            (component_def_id, file_name, file_path, file_size_bytes,
             file_hash_sha256, file_format, version, is_primary,
             upload_notes, uploaded_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [
        str(component_id), file.filename, file_path_relative, file_size,
        file_hash, ext.lstrip("."), last_version + 1, 1 if is_first else 0,
        notes, current_user["staff_id"],
    ])

    _logger.info("Modelo 3D subido: %s para componente %s (%d bytes)", file.filename, component_id, file_size)

    return {
        "id": result[0]["id"],
        "file_name": file.filename,
        "file_size_bytes": file_size,
        "file_hash": file_hash,
        "version": last_version + 1,
        "is_primary": is_first,
    }

@router.get("/{component_id}/3d-models")
@unified_error_handler
def list_3d_models(request: Request, 
    component_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    f"""Listar modelos 3D de un componente."""
    sql_3d_models = (
        "SELECT m.*, CONCAT(s.first_name, ' ', s.last_name) AS uploaded_by_name"
        " FROM engineering.component_3d_models m"
        " LEFT JOIN box00_adn.staff s ON s.id = m.uploaded_by"
        " WHERE m.component_def_id = ? AND m.is_active = 1"
        " AND " + rls_sql +
        " ORDER BY m.version DESC"
    )
    models = db.execute_query(sql_3d_models, [str(component_id)] + rls_params)
    return models

@router.get("/{component_id}/3d-models/{model_id}/download")
@unified_error_handler
def download_3d_model(request: Request, 
    component_id: UUID,
    model_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Descargar archivo 3D."""
    model = db.execute_query("""
        SELECT file_name, file_path
        FROM engineering.component_3d_models
        WHERE id = ? AND component_def_id = ? AND is_active = 1
    """, [str(model_id), str(component_id)])

    if not model:
        raise HTTPException(status_code=404, detail="Modelo 3D no encontrado")

    full_path = os.path.join(settings.STORAGE_ROOT, settings.MODELS_3D_DIR, model[0]["file_path"])

    if not os.path.exists(full_path):
        raise HTTPException(status_code=404, detail="Archivo 3D no encontrado en disco")

    return FileResponse(
        full_path,
        media_type="application/octet-stream",
        filename=model[0]["file_name"],
    )

@router.delete("/{component_id}/3d-models/{model_id}")
@unified_error_handler
def delete_3d_model(request: Request, 
    component_id: UUID,
    model_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Eliminar modelo 3D (soft-delete)."""
    rows = db.execute_non_query("""
        UPDATE engineering.component_3d_models
        SET is_active = 0, modified_at = SYSDATETIME()
        WHERE id = ? AND component_def_id = ? AND is_active = 1
    """, [str(model_id), str(component_id)])

    if rows == 0:
        raise HTTPException(status_code=404, detail="Modelo 3D no encontrado")

    return {"message": "Modelo 3D eliminado"}

@router.put("/{component_id}/3d-models/{model_id}/set-primary")
@unified_error_handler
def set_primary_3d_model(request: Request, 
    component_id: UUID,
    model_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Marcar modelo como principal para vision artificial."""
    # Quitar primary de todos
    db.execute_non_query("""
        UPDATE engineering.component_3d_models
        SET is_primary = 0, modified_at = SYSDATETIME()
        WHERE component_def_id = ? AND is_active = 1
    """, [str(component_id)])

    # Poner primary al seleccionado
    rows = db.execute_non_query("""
        UPDATE engineering.component_3d_models
        SET is_primary = 1, modified_at = SYSDATETIME()
        WHERE id = ? AND component_def_id = ? AND is_active = 1
    """, [str(model_id), str(component_id)])

    if rows == 0:
        raise HTTPException(status_code=404, detail="Modelo 3D no encontrado")

    return {"message": "Modelo marcado como principal"}


# ─── Regrind Log (maintenance.component_regrind_log) ────────────────────────

class RegrindCreate(BaseModel):
    """Datos para crear un registro de rectificado."""
    regrind_type: str = Field(..., max_length=50)
    regrind_number: int = Field(..., ge=0, le=32767)
    material_removed_mm: Optional[Decimal] = Field(None, ge=0)
    remaining_life_mm: Optional[Decimal] = Field(None, ge=0)
    strokes_at_regrind: Optional[int] = Field(None, ge=0)
    performed_by: UUID
    performed_at: datetime
    cost_eur: Optional[Decimal] = Field(None, ge=0)
    work_order_id: Optional[UUID] = None
    notes: Optional[str] = Field(None, max_length=1000)


class RegrindUpdate(BaseModel):
    """Campos actualizables de un registro de rectificado."""
    regrind_type: Optional[str] = Field(None, max_length=50)
    material_removed_mm: Optional[Decimal] = Field(None, ge=0)
    remaining_life_mm: Optional[Decimal] = Field(None, ge=0)
    cost_eur: Optional[Decimal] = Field(None, ge=0)
    notes: Optional[str] = Field(None, max_length=1000)


@router.get("/component-instances/{instance_id}/regrinds")
@unified_error_handler
def list_regrinds(request: Request, 
    instance_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.read")),
):
    """Listado de rectificados de una instancia, ordenados por fecha DESC."""
    rows = db.execute_query(
        """
        SELECT id, component_instance_id, work_order_id, regrind_type,
               regrind_number, material_removed_mm, remaining_life_mm,
               strokes_at_regrind, performed_by, performed_at,
               cost_eur, notes, created_at, created_by, modified_at, company_id
        FROM maintenance.component_regrind_log
        WHERE component_instance_id = ? AND is_active = 1
        ORDER BY performed_at DESC
        """,
        [str(instance_id)],
    )
    return {"items": rows, "total": len(rows)}


@router.post("/component-instances/{instance_id}/regrinds", status_code=201)
@unified_error_handler
def create_regrind(request: Request, 
    instance_id: UUID,
    data: RegrindCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Registrar un nuevo rectificado para una instancia de componente (IATF 16949)."""
    # Verificar que la instancia existe
    inst = db.execute_query(
        "SELECT id, company_id FROM engineering.component_instances WHERE id = ? AND is_active = 1",
        [str(instance_id)],
    )
    if not inst:
        raise HTTPException(status_code=404, detail="Instancia de componente no encontrada")

    result = db.execute_query(
        """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.component_regrind_log
            (component_instance_id, work_order_id, regrind_type, regrind_number,
             material_removed_mm, remaining_life_mm, strokes_at_regrind,
             performed_by, performed_at, cost_eur, notes,
             created_by, company_id)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
        """,
        [
            str(instance_id),
            str(data.work_order_id) if data.work_order_id else None,
            data.regrind_type,
            data.regrind_number,
            float(data.material_removed_mm) if data.material_removed_mm is not None else None,
            float(data.remaining_life_mm) if data.remaining_life_mm is not None else None,
            data.strokes_at_regrind,
            str(data.performed_by),
            data.performed_at,
            float(data.cost_eur) if data.cost_eur is not None else None,
            data.notes,
            current_user["staff_id"],
            inst[0]["company_id"],
        ],
    )
    new_id = result[0]["id"]

    db.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["component_regrind_log", "maintenance", "CREATE", str(new_id), current_user.get("email", "system"),
         current_user.get("staff_id"), f"Regrind {data.regrind_number} creado para instancia {instance_id}"],
    )

    return {"id": new_id}


@router.get("/component-regrinds/{id}")
@unified_error_handler
def get_regrind(request: Request, 
    id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.read")),
):
    """Detalle de un rectificado con ETag para bloqueo optimista."""
    rows = db.execute_query(
        """
        SELECT id, component_instance_id, work_order_id, regrind_type,
               regrind_number, material_removed_mm, remaining_life_mm,
               strokes_at_regrind, performed_by, performed_at,
               cost_eur, notes, created_at, created_by, modified_at, company_id,
               row_version
        FROM maintenance.component_regrind_log
        WHERE id = ? AND is_active = 1
        """,
        [str(id)],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Registro de rectificado no encontrado")
    return set_etag_from_row(response, rows[0], lock_column="row_version")


@router.put("/component-regrinds/{id}")
@unified_error_handler
def update_regrind(
    id: UUID,
    data: RegrindUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Actualizar un rectificado con validación optimista (If-Match)."""
    validate_if_match_for(request, db, "maintenance.component_regrind_log", str(id))

    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        updates.append(f"{field} = ?")
        params.append(float(value) if isinstance(value, Decimal) else value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    params.append(str(id))
    db.execute_non_query(
        f"UPDATE maintenance.component_regrind_log SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
        params,
    )

    db.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["component_regrind_log", "maintenance", "UPDATE", str(id), current_user.get("email", "system"),
         current_user.get("staff_id"), f"Regrind actualizado por {current_user.get('staff_id')}"],
    )

    return {"message": "Rectificado actualizado"}


@router.delete("/component-regrinds/{id}")
@unified_error_handler
def delete_regrind(
    id: UUID,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Soft-delete de un rectificado con validación optimista (If-Match)."""
    validate_if_match_for(request, db, "maintenance.component_regrind_log", str(id))

    rows_affected = db.execute_non_query(
        "UPDATE maintenance.component_regrind_log SET is_active = 0, modified_at = SYSDATETIME() WHERE id = ? AND is_active = 1",
        [str(id)],
    )
    if rows_affected == 0:
        raise HTTPException(status_code=404, detail="Registro de rectificado no encontrado")

    db.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["component_regrind_log", "maintenance", "DELETE", str(id), current_user.get("email", "system"),
         current_user.get("staff_id"), f"Regrind eliminado (soft) por {current_user.get('staff_id')}"],
    )

    return {"message": "Rectificado eliminado"}


# ─── V613-V631 Audit Readiness + IoT Sensors + Failure History ───────────────


@router.get("/{component_id}/audit-readiness")
@unified_error_handler
def component_audit_readiness(request: Request, 
    component_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Score audit-readiness del componente (0-100) para auditorías automoción.

    Check-list IATF 16949 + AIAG-VDA + Kraljic + REACH + CBAM:
      - KPC tolerances assigned (15 pts): characteristic_class + nominal_value definidos
      - Safe launch released (10 pts): safe_launch_status = 'released'
      - PFMEA AP sin H bloqueante (10 pts): action_priority != 'H'
      - Dual sourced si Kraljic estratégico (10 pts): is_dual_sourced=True o no estratégico
      - REACH declared (10 pts): reach_svhc_declared declarado
      - Conflict minerals verificado (10 pts): conflict_minerals_status declarado
      - CBAM declared (5 pts): cbam_applicable declarado
      - MTBF/MTTR calibrados (10 pts): ambos valores asignados
      - Attachments plano+VISI+STEP (10 pts): al menos 1 attachment activo
      - paver_internal_code asignado (5 pts): nc.paver_internal_code no nulo
      - Documentación firmada (5 pts): tiene al menos 1 instancia activa (proxy)
    """
    rows = db.execute_query(
        """SELECT dc.*, nc.paver_internal_code
           FROM engineering.die_components dc
           LEFT JOIN master.normalized_components nc ON nc.id = dc.normalized_component_id
           WHERE dc.id = ? AND dc.is_active = 1""",
        [str(component_id)],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Componente no encontrado")
    c = rows[0]

    score = 0
    checks = []

    def _chk(item: str, passed: bool, weight: int, detail: str = "") -> None:
        nonlocal score
        if passed:
            score += weight
        checks.append({"item": item, "passed": passed, "weight": weight, "detail": detail})

    # 1. KPC tolerances (15 pts)
    has_kpc = bool(c.get("characteristic_class") and c.get("nominal_value") is not None)
    _chk("KPC tolerances assigned", has_kpc, 15,
         "characteristic_class + nominal_value requeridos" if not has_kpc else "")

    # 2. Safe launch (10 pts)
    sls = c.get("safe_launch_status")
    _chk("Safe launch released", sls == "released", 10,
         f"Estado actual: {sls or 'no asignado'}" if sls != "released" else "")

    # 3. PFMEA AP sin H bloqueante (10 pts)
    ap = c.get("action_priority")
    pfmea_ok = ap != "H"  # None o M/L son OK
    _chk("PFMEA AP no bloqueante", pfmea_ok, 10,
         "action_priority=H requiere acción correctiva antes de auditoría" if not pfmea_ok else "")

    # 4. Dual sourced si estratégico (10 pts)
    is_strategic = c.get("kraljic_position") == "estrategico"
    is_dual = bool(c.get("is_dual_sourced"))
    dual_ok = (not is_strategic) or is_dual
    _chk("Dual sourced (Kraljic estratégico)", dual_ok, 10,
         "Componente estratégico requiere dual sourcing" if not dual_ok else "")

    # 5. REACH declared (10 pts)
    reach_declared = c.get("reach_svhc_declared") is not None
    _chk("REACH SVHC declared", reach_declared, 10,
         "reach_svhc_declared no informado" if not reach_declared else "")

    # 6. Conflict minerals (10 pts)
    cm_ok = bool(c.get("conflict_minerals_status"))
    _chk("Conflict minerals status verified", cm_ok, 10,
         "conflict_minerals_status no declarado" if not cm_ok else "")

    # 7. CBAM (5 pts)
    cbam_ok = c.get("cbam_applicable") is not None
    _chk("CBAM applicability declared", cbam_ok, 5,
         "cbam_applicable no informado" if not cbam_ok else "")

    # 8. MTBF/MTTR calibrados (10 pts)
    mtbf_ok = c.get("mtbf_strokes_nominal") is not None and c.get("mttr_minutes_nominal") is not None
    _chk("MTBF/MTTR calibrated", mtbf_ok, 10,
         "mtbf_strokes_nominal y/o mttr_minutes_nominal no asignados" if not mtbf_ok else "")

    # 9. Attachments plano+VISI+STEP (10 pts)
    att_rows = db.execute_query(
        "SELECT COUNT(*) AS cnt FROM engineering.die_component_attachments "
        "WHERE die_component_id = ? AND is_active = 1",
        [str(component_id)],
    )
    att_count = att_rows[0]["cnt"] if att_rows else 0
    att_ok = att_count >= 1
    _chk("Attachments (plano/VISI/STEP)", att_ok, 10,
         f"Sin attachments activos ({att_count})" if not att_ok else f"{att_count} attachment(s)")

    # 10. paver_internal_code (5 pts)
    pic_ok = bool(c.get("paver_internal_code"))
    _chk("paver_internal_code asignado", pic_ok, 5,
         "Sin código interno Páver" if not pic_ok else c["paver_internal_code"])

    # 11. Documentación firmada — proxy: al menos 1 instancia activa (5 pts)
    inst_rows = db.execute_query(
        "SELECT COUNT(*) AS cnt FROM engineering.component_instances "
        "WHERE component_def_id = ? AND is_active = 1",
        [str(component_id)],
    )
    inst_count = inst_rows[0]["cnt"] if inst_rows else 0
    doc_ok = inst_count >= 1
    _chk("Documentación / instancia activa", doc_ok, 5,
         "Sin instancias físicas registradas" if not doc_ok else f"{inst_count} instancia(s)")

    verdict = "READY" if score >= 80 else ("PARTIAL" if score >= 50 else "BLOCKED")
    return {
        "component_id": str(component_id),
        "audit_score": score,
        "max_score": 100,
        "verdict": verdict,
        "checks": checks,
    }


@router.get("/{component_id}/sensors")
@unified_error_handler
def component_sensors(request: Request, 
    component_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista IoT sensor assignments del componente (V627).

    Source: iot.component_sensor_assignments + iot.sensor_profiles.
    Devuelve solo asignaciones activas con datos completos del perfil de sensor.
    """
    rows = db.execute_query(
        """SELECT a.id, a.sensor_serial_number, a.mount_position, a.mount_orientation,
                  a.assigned_at, a.last_data_received_at,
                  sp.code AS sensor_code, sp.sensor_type, sp.manufacturer, sp.model,
                  sp.measurement_range_min, sp.measurement_range_max, sp.unit,
                  sp.sampling_rate_hz
           FROM iot.component_sensor_assignments a
           INNER JOIN iot.sensor_profiles sp ON sp.id = a.sensor_profile_id
           WHERE a.die_component_id = ? AND a.is_active = 1
           ORDER BY a.assigned_at DESC""",
        [str(component_id)],
    )
    return {"items": rows, "total": len(rows)}


@router.get("/{component_id}/failure-history")
@unified_error_handler
def component_failure_history(request: Request, 
    component_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Historial fallos del componente (V618 component_failures + ISO 14224).

    Une engineering.component_failures con el catálogo de modos de fallo
    (master.failure_modes, ISO 14224) y la taxonomía de causas raíz
    (master.root_cause_taxonomy). Orden cronológico DESC.
    """
    rows = db.execute_query(
        """SELECT cf.id, cf.detected_at, cf.strokes_at_failure, cf.notes,
                  fm.code AS failure_mode_code, fm.name_es AS failure_mode_name,
                  fm.iso_14224_category, fm.typical_severity,
                  rc.code AS root_cause_code, rc.name_es AS root_cause_name
           FROM engineering.component_failures cf
           LEFT JOIN master.failure_modes fm ON fm.id = cf.failure_mode_id
           LEFT JOIN master.root_cause_taxonomy rc ON rc.code = cf.root_cause_code
           WHERE cf.die_component_id = ?
           ORDER BY cf.detected_at DESC""",
        [str(component_id)],
    )
    return {"items": rows, "total": len(rows)}


# ─── Attachments (plano/VISI/STEP) — V607 engineering.die_component_attachments ─

_ATTACHMENT_ALLOWED_TYPES = {"drawing", "visi", "step"}

_ATTACHMENT_ALLOWED_EXT: dict[str, set[str]] = {
    "drawing": {".pdf", ".dwg", ".dxf"},
    "visi":    {".wkf"},
    "step":    {".step", ".stp"},
}

_ATTACHMENT_MIME: dict[str, str] = {
    ".pdf":  "application/pdf",
    ".dwg":  "application/acad",
    ".dxf":  "application/dxf",
    ".wkf":  "application/octet-stream",
    ".step": "application/step",
    ".stp":  "application/step",
}

# Límite por defecto: 50 MB (independiente del MAX_UPLOAD_SIZE_MB global de 500 MB)
_ATTACHMENT_MAX_BYTES: int = 50 * 1024 * 1024


def _attachment_storage_dir(component_id: UUID, attachment_type: str) -> Path:
    """Devuelve el directorio de almacenamiento para attachments de un componente."""
    return Path(settings.STORAGE_ROOT) / "components" / str(component_id) / attachment_type


def _audit_attachment(db: Database, table_op: str, record_id: str, current_user: dict, note: str) -> None:
    """Inserta entry en dbo.audit_ledger (mismo patrón que regrinds y 3d-models)."""
    try:
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger
                   (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            [
                "die_component_attachments", "engineering", table_op, record_id,
                current_user.get("email", "system"),
                current_user.get("staff_id"),
                note,
            ],
        )
    except Exception:
        # Audit nunca debe hacer fallar la operación principal
        _logger.warning("audit_ledger INSERT falló para record_id=%s op=%s", record_id, table_op)


@router.post("/{component_id}/attachments", status_code=201)
@unified_error_handler
async def upload_attachment(request: Request, 
    component_id: UUID,
    attachment_type: str = Form(..., description="Tipo: drawing | visi | step"),
    file: UploadFile = File(...),
    notes: Optional[str] = Form(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Subir attachment (plano/VISI/STEP) a un componente de troquel.

    Reglas:
    - Valida que component_id existe (RLS implícito vía require_permission).
    - Valida attachment_type ∈ {drawing, visi, step}.
    - Valida extensión de fichero según tipo.
    - Límite 50 MB por fichero.
    - SHA-256 calculado en backend; nunca se confía en el cliente.
    - Marcamos versión anterior is_current=0 antes de insertar la nueva.
    - Guarda en F:/PaverOS/storage/components/{id}/{type}/v{N}_{sha8}.{ext}
    - Registra en dbo.audit_ledger.

    Response 201: {id, version, sha256_hash, file_size_bytes, storage_path}
    """
    # 1. Validar attachment_type
    attachment_type = attachment_type.strip().lower()
    if attachment_type not in _ATTACHMENT_ALLOWED_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"attachment_type inválido: '{attachment_type}'. "
                   f"Valores permitidos: {sorted(_ATTACHMENT_ALLOWED_TYPES)}",
        )

    # 2. Verificar componente existe (antes de procesar bytes — evita trabajo inútil)
    comp = db.execute_query(
        "SELECT id, company_id FROM engineering.die_components WHERE id = ? AND is_active = 1",
        [str(component_id)],
    )
    if not comp:
        raise HTTPException(status_code=404, detail="Componente no encontrado")

    company_id = comp[0]["company_id"]

    # 3. Validar extensión — sin path traversal (os.path.basename sobre el filename)
    raw_filename = os.path.basename(file.filename or "unnamed")
    _, ext = os.path.splitext(raw_filename)
    ext = ext.lower()

    allowed_exts = _ATTACHMENT_ALLOWED_EXT[attachment_type]
    if ext not in allowed_exts:
        raise HTTPException(
            status_code=400,
            detail=f"Extensión '{ext}' no permitida para tipo '{attachment_type}'. "
                   f"Permitidas: {sorted(allowed_exts)}",
        )

    # 4. Leer contenido y validar tamaño
    content = await file.read()
    file_size = len(content)
    if file_size > _ATTACHMENT_MAX_BYTES:
        raise HTTPException(
            status_code=400,
            detail=(
                f"Fichero demasiado grande: {file_size / (1024 * 1024):.1f} MB. "
                f"Máximo permitido: {_ATTACHMENT_MAX_BYTES // (1024 * 1024)} MB."
            ),
        )
    if file_size == 0:
        raise HTTPException(status_code=400, detail="El fichero está vacío.")

    # 5. SHA-256
    sha256_hash = hashlib.sha256(content).hexdigest()

    # 6. Calcular siguiente version
    last_ver = db.execute_scalar(
        """SELECT ISNULL(MAX(version), 0)
           FROM engineering.die_component_attachments
           WHERE die_component_id = ? AND attachment_type = ? AND is_active = 1""",
        [str(component_id), attachment_type],
    ) or 0
    new_version = int(last_ver) + 1

    # 7. Construir storage_path — pathlib cross-platform, sin path traversal
    safe_ext = ext.lstrip(".")
    disk_filename = f"v{new_version}_{sha256_hash[:8]}.{safe_ext}"
    storage_dir = _attachment_storage_dir(component_id, attachment_type)
    storage_dir.mkdir(parents=True, exist_ok=True)
    full_path = storage_dir / disk_filename
    # storage_path relativo guardado en BD (STORAGE_ROOT es la raíz absoluta)
    storage_path_rel = str(
        Path("components") / str(component_id) / attachment_type / disk_filename
    )

    # 8. Escribir fichero a disco
    try:
        with open(full_path, "wb") as fh:
            fh.write(content)
    except OSError as exc:
        _logger.error("Error escribiendo attachment a disco: %s", exc)
        raise HTTPException(
            status_code=503,
            detail=f"Error de escritura en storage: {exc}",
        )

    mime_type = _ATTACHMENT_MIME.get(ext, "application/octet-stream")

    # 9. Marcar versión anterior is_current=0 (para este componente+tipo)
    db.execute_non_query(
        """UPDATE engineering.die_component_attachments
              SET is_current = 0, modified_at = SYSDATETIME()
            WHERE die_component_id = ? AND attachment_type = ? AND is_current = 1 AND is_active = 1""",
        [str(component_id), attachment_type],
    )

    # 10. INSERT registro en BD
    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
           INSERT INTO engineering.die_component_attachments
               (company_id, die_component_id, attachment_type,
                file_name, file_ext, file_size_bytes, sha256_hash,
                mime_type, storage_path, version, is_current,
                uploaded_by, notes)
           OUTPUT INSERTED.id INTO @tmp
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?);
           SELECT id FROM @tmp;""",
        [
            str(company_id), str(component_id), attachment_type,
            raw_filename, ext, file_size, sha256_hash,
            mime_type, storage_path_rel, new_version,
            current_user["staff_id"], notes,
        ],
    )
    new_id = result[0]["id"]

    _logger.info(
        "Attachment subido: %s tipo=%s v%d sha=%s componente=%s (%d bytes)",
        raw_filename, attachment_type, new_version, sha256_hash[:8], component_id, file_size,
    )

    # 11. Audit
    _audit_attachment(
        db, "CREATE", str(new_id), current_user,
        f"Attachment {attachment_type} v{new_version} subido: {raw_filename} ({file_size} bytes)",
    )

    return {
        "id": new_id,
        "version": new_version,
        "sha256_hash": sha256_hash,
        "file_size_bytes": file_size,
        "storage_path": storage_path_rel,
    }


@router.get("/{component_id}/attachments")
@unified_error_handler
def list_attachments(request: Request, 
    component_id: UUID,
    current_only: bool = Query(True, description="Si True, devuelve solo is_current=1 por cada tipo"),
    attachment_type: Optional[str] = Query(None, description="Filtrar por tipo: drawing|visi|step"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar attachments de un componente de troquel.

    Por defecto devuelve solo la versión vigente (is_current=1) de cada tipo.
    Con current_only=false devuelve el historial completo de versiones.
    """
    # Verificar componente
    comp = db.execute_query(
        "SELECT id FROM engineering.die_components WHERE id = ? AND is_active = 1",
        [str(component_id)],
    )
    if not comp:
        raise HTTPException(status_code=404, detail="Componente no encontrado")

    conditions = [
        "a.die_component_id = ?",
        "a.is_active = 1",
    ]
    params: list = [str(component_id)]

    if current_only:
        conditions.append("a.is_current = 1")

    if attachment_type:
        attachment_type_clean = attachment_type.strip().lower()
        if attachment_type_clean not in _ATTACHMENT_ALLOWED_TYPES:
            raise HTTPException(
                status_code=400,
                detail=f"attachment_type inválido: '{attachment_type_clean}'. "
                       f"Valores permitidos: {sorted(_ATTACHMENT_ALLOWED_TYPES)}",
            )
        conditions.append("a.attachment_type = ?")
        params.append(attachment_type_clean)

    where = " AND ".join(conditions)
    sql = (
        f"SELECT a.id, a.attachment_type, a.file_name, a.version, a.is_current,"
        f"       a.sha256_hash, a.file_size_bytes, a.mime_type,"
        f"       a.uploaded_at, a.uploaded_by, a.notes,"
        f"       CONCAT(s.first_name, ' ', s.last_name) AS uploaded_by_name"
        f" FROM engineering.die_component_attachments a"
        f" LEFT JOIN box00_adn.staff s ON s.id = a.uploaded_by"
        f" WHERE {where}"
        f" ORDER BY a.attachment_type, a.version DESC"
    )
    items = db.execute_query(sql, params)
    return {"items": items, "total": len(items)}


@router.get("/{component_id}/attachments/{attachment_id}/download")
@unified_error_handler
def download_attachment(request: Request, 
    component_id: UUID,
    attachment_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Descargar fichero attachment desde el storage del servidor.

    Headers: Content-Disposition + Content-Type según mime_type BD.
    No borra ni modifica ningún dato; solo streaming del fichero en disco.
    """
    row = db.execute_query(
        """SELECT id, file_name, storage_path, mime_type
             FROM engineering.die_component_attachments
            WHERE id = ? AND die_component_id = ? AND is_active = 1""",
        [str(attachment_id), str(component_id)],
    )
    if not row:
        raise HTTPException(status_code=404, detail="Attachment no encontrado")

    att = row[0]
    full_path = Path(settings.STORAGE_ROOT) / att["storage_path"]

    if not full_path.exists():
        _logger.error(
            "Attachment BD id=%s apunta a fichero inexistente: %s", attachment_id, full_path
        )
        raise HTTPException(status_code=404, detail="Fichero attachment no encontrado en disco")

    # Nombre seguro para Content-Disposition (sin path traversal)
    safe_display_name = os.path.basename(att["file_name"] or att["storage_path"])
    mime = att.get("mime_type") or "application/octet-stream"

    def _file_iterator(path: Path, chunk_size: int = 65536):
        with open(path, "rb") as fh:
            while chunk := fh.read(chunk_size):
                yield chunk

    return StreamingResponse(
        _file_iterator(full_path),
        media_type=mime,
        headers={
            "Content-Disposition": f'attachment; filename="{safe_display_name}"',
            "Content-Length": str(full_path.stat().st_size),
        },
    )


@router.delete("/{component_id}/attachments/{attachment_id}")
@unified_error_handler
def delete_attachment(request: Request, 
    component_id: UUID,
    attachment_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
    csrf_token: str = Depends(validate_csrf_token),
):
    """Soft-delete de un attachment (marca is_active=0, no borra fichero físico).

    Si el attachment era is_current=1, también pone is_current=0 —
    la versión anterior NO se reactiva automáticamente (HITL: el operario decide).
    Registra en dbo.audit_ledger.
    """
    row = db.execute_query(
        """SELECT id, is_current, attachment_type, file_name, version
             FROM engineering.die_component_attachments
            WHERE id = ? AND die_component_id = ? AND is_active = 1""",
        [str(attachment_id), str(component_id)],
    )
    if not row:
        raise HTTPException(status_code=404, detail="Attachment no encontrado")

    att = row[0]
    was_current = bool(att.get("is_current"))

    rows_affected = db.execute_non_query(
        """UPDATE engineering.die_component_attachments
              SET is_active = 0, is_current = 0, modified_at = SYSDATETIME()
            WHERE id = ? AND die_component_id = ? AND is_active = 1""",
        [str(attachment_id), str(component_id)],
    )
    if rows_affected == 0:
        raise HTTPException(status_code=404, detail="Attachment no encontrado o ya eliminado")

    note = (
        f"Attachment {att['attachment_type']} v{att['version']} eliminado (soft): "
        f"{att['file_name']}. Era vigente: {was_current}."
    )
    _audit_attachment(db, "DELETE", str(attachment_id), current_user, note)

    _logger.info(
        "Attachment soft-deleted: id=%s tipo=%s v%d was_current=%s componente=%s",
        attachment_id, att["attachment_type"], att["version"], was_current, component_id,
    )

    return {
        "message": "Attachment eliminado",
        "id": str(attachment_id),
        "was_current": was_current,
    }


# ─── CSR Links (IATF Annex B) + Interchangeability Groups ────────────────────


@router.get("/{component_id}/csr-links")
@unified_error_handler
def component_csr_links(request: Request, 
    component_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Customer Specific Requirements vinculados al componente (IATF 16949 Annex B).

    Source: engineering.die_component_csr_links + master.csr_requirements.
    Devuelve todas las vinculaciones activas con datos del requisito cliente.
    """
    rows = db.execute_query(
        """SELECT l.id, l.csr_requirement_id, l.compliance_status, l.verified_by, l.verified_at,
                  c.customer_name, c.requirement_code, c.title, c.severity, c.norm_reference
           FROM engineering.die_component_csr_links l
           INNER JOIN master.csr_requirements c ON c.id = l.csr_requirement_id
           WHERE l.die_component_id = ? AND l.is_active = 1
           ORDER BY c.severity DESC, c.customer_name""",
        [str(component_id)],
    )
    return {"items": rows, "total": len(rows)}


@router.get("/{component_id}/interchangeability-groups")
@unified_error_handler
def component_interchange_groups(request: Request, 
    component_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Grupos de intercambiabilidad a los que pertenece el componente (engineering).

    Source: engineering.die_component_group_memberships + engineering.interchangeability_groups.
    Orden por compatibility_score DESC (mejor candidato primero).
    """
    rows = db.execute_query(
        """SELECT m.id, m.compatibility_score, m.verified_at,
                  g.id AS group_id, g.group_code, g.name_es, g.category
           FROM engineering.die_component_group_memberships m
           INNER JOIN engineering.interchangeability_groups g ON g.id = m.group_id
           WHERE m.die_component_id = ? AND m.is_active = 1 AND g.is_active = 1
           ORDER BY m.compatibility_score DESC""",
        [str(component_id)],
    )
    return {"items": rows, "total": len(rows)}
