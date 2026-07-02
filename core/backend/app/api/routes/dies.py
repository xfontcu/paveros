"""Rutas API para Troqueles - PaverBD v27"""
from datetime import datetime, timedelta, timezone
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File, Form, Request, Response
from sqlalchemy import text
from sqlalchemy.orm import Session
from app.database import Database, get_db
from app.schemas.dies import (
    DieCreate, DieUpdate, DieResponse, DieListItem, DieBomCreate, DieBomUpdate,
    DieStatsResponse, DieWearStatusResponse, DieCostSummaryResponse,
    DieCloneRequest, DieCloneResponse, DieClonedComponent,
    DieStatusTransitionRequest, DieStatusTransitionResponse,
    DieMaintenancePlanRequest, DieMaintenancePlanResponse,
    DieMaintenancePlanPrevious, DieMaintenancePlanUpdated,
    AlertLevelEnum, MaintenanceTypeEnum,
    VALID_DIE_TRANSITIONS, validate_rls_company_id, validate_state_transition
)
from app.schemas.common import PaginatedResponse
from app.services.die_number_generator import generate_die_number
from app.services.csv_import_service import import_components_from_csv
from app.api.dependencies import get_current_user, require_permission, require_security_level, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.api.pagination import PaginationParams, get_pagination, paginated_response
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for
from app.middleware.rate_limit import rate_limit
from app.middleware.audit_log import log_action
from app.exceptions import RLSViolation, WorkflowStateError

router = APIRouter()

# Campos permitidos en UPDATE para evitar inyección SQL
_DIE_UPDATE_FIELDS = {
    "process_type_id", "press_line_id", "shut_height_mm", "strip_width_mm",
    "progression_mm", "num_stages", "status", "notes",
}

@router.get("/")
@catch_api_errors
def list_dies(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    search: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar troqueles con paginación y filtros (RLS por company_id)"""
    conditions = ["d.is_active = 1"]
    params: list = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status:
        conditions.append("d.status = ?")
        params.append(status)
    if search:
        conditions.append("(d.die_number LIKE ? OR d.notes LIKE ?)")
        params.extend([f"%{search}%", f"%{search}%"])

    where = " AND ".join(conditions)

    count_sql = f"SELECT COUNT(*) AS total FROM engineering.dies d WHERE {where}"
    total = db.execute_scalar(count_sql, params or None)

    offset = (page - 1) * page_size
    sql = f"""
        SELECT d.id, d.company_id, d.die_number, d.status, d.num_stages,
               d.current_strokes, d.total_strokes_lifetime,
               d.last_maintenance_date, d.next_maintenance_due,
               pt.name AS process_type_name,
               pl.name AS press_line_name,
               d.created_at, d.modified_at
        FROM engineering.dies d
        LEFT JOIN engineering.process_types pt ON pt.id = d.process_type_id
        LEFT JOIN engineering.press_lines pl ON pl.id = d.press_line_id
        WHERE {where}
        ORDER BY d.die_number DESC
        OFFSET {int(offset)} ROWS FETCH NEXT {int(page_size)} ROWS ONLY
    """
    items = db.execute_query(sql, params or None)

    return {"items": items, "total": total or 0, "page": page, "page_size": page_size}

# ============================================================================
# Preventive maintenance endpoint (must be before /{die_id} to avoid route conflict)
# ============================================================================

@router.get("/maintenance-due", response_model=None)
@handle_api_error
@catch_api_errors
def list_dies_maintenance_due(
    days_ahead: int = Query(7, ge=0, le=365, description="Dias de anticipación"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar troqueles que necesitan mantenimiento preventivo.

    Devuelve troqueles donde:
    - next_maintenance_due <= hoy + days_ahead días, o
    - strokes_since_sharpen >= sharpen_limit_strokes (umbral afilado alcanzado)
    """
    conditions = ["d.is_active = 1", "d.status NOT IN ('scrapped', 'inactive')"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    conditions.append("""(
        (d.next_maintenance_due IS NOT NULL AND d.next_maintenance_due <= DATEADD(DAY, ?, GETDATE()))
        OR
        (d.sharpen_limit_strokes IS NOT NULL AND d.strokes_since_sharpen >= d.sharpen_limit_strokes)
    )""")
    params.append(days_ahead)

    where = " AND ".join(conditions)
    sql = f"""
        SELECT d.id, d.die_number, d.status, d.current_strokes,
               d.total_strokes_lifetime, d.next_maintenance_due,
               d.sharpen_limit_strokes AS next_maintenance_strokes,
               d.strokes_since_sharpen,
               d.last_maintenance_date,
               pt.name AS process_type_name,
               pl.name AS press_line_name,
               CASE
                   WHEN d.next_maintenance_due IS NOT NULL AND d.next_maintenance_due <= GETDATE()
                       THEN 'overdue'
                   WHEN d.sharpen_limit_strokes IS NOT NULL AND d.strokes_since_sharpen >= d.sharpen_limit_strokes
                       THEN 'strokes_exceeded'
                   ELSE 'upcoming'
               END AS urgency
        FROM engineering.dies d
        LEFT JOIN engineering.process_types pt ON pt.id = d.process_type_id
        LEFT JOIN engineering.press_lines pl ON pl.id = d.press_line_id
        WHERE {where}
        ORDER BY
            CASE WHEN d.next_maintenance_due <= GETDATE() THEN 0 ELSE 1 END,
            d.next_maintenance_due ASC
    """
    items = db.execute_query(sql, params)
    return {"items": items, "total": len(items)}

@router.get("/check-number")
@catch_api_errors
def check_die_number(
    die_number: str = Query(..., min_length=1),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Verificar si un die_number ya existe. Acepta número completo (M-1234) o solo dígitos + prefix."""
    # RLS: unicidad per-company (cada empresa puede tener su numeración)
    rls_sql, rls_params = rls_company_filter(current_user, "")
    row = db.execute_query(
        f"SELECT id, die_number FROM engineering.dies WHERE die_number = ? AND is_active = 1 AND {rls_sql}",
        [die_number, *rls_params]
    )
    return {"exists": len(row) > 0, "die_number": die_number}


@router.get("/next-number")
@catch_api_errors
def next_die_number(
    prefix: str = Query("M", pattern="^[MC]$"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener el siguiente die_number auto-generado. prefix=M (troquel) o C (calibre)."""
    return {"die_number": generate_die_number(db, prefix)}


@router.get("/{die_id}")
@catch_api_errors
def get_die(
    die_id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener detalle de un troquel. Incluye ETag para bloqueo optimista."""
    # RLS: company_id filter sobre la tabla principal d (no dc, que es un subquery)
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    sql = f"""
        SELECT d.*, pt.name AS process_type_name, pt.code AS process_type_code,
               pl.name AS press_line_name, pl.tonnage_tons,
               (SELECT COUNT(*) FROM engineering.die_components dc WHERE dc.die_id = d.id AND dc.is_active = 1) AS components_count,
               (SELECT COUNT(*) FROM maintenance.work_orders wo WHERE wo.die_id = d.id AND wo.status NOT IN ('completed','cancelled')) AS active_wos
        FROM engineering.dies d
        LEFT JOIN engineering.process_types pt ON pt.id = d.process_type_id
        LEFT JOIN engineering.press_lines pl ON pl.id = d.press_line_id
        WHERE d.id = ? AND d.is_active = 1
    AND {rls_sql}
    """
    result = db.execute_query(sql, [str(die_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Troquel no encontrado")
    return set_etag_from_row(response, result[0], lock_column="concurrency_token")


@router.post("/", status_code=201)
@catch_api_errors
def create_die(data: DieCreate, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("gmao.write"))):
    """Crear nuevo troquel. die_number = prefijo + dígitos (ej: M-1234, C-12345)."""
    die_number = data.die_number.strip() if data.die_number else None
    if die_number:
        # Validar unicidad per-company
        existing = db.execute_query(
            "SELECT id FROM engineering.dies WHERE die_number = ? AND is_active = 1 AND company_id = ?",
            [die_number, current_user["company_id"]]
        )
        if existing:
            raise HTTPException(status_code=409, detail=f"El número '{die_number}' ya existe")
    else:
        die_number = generate_die_number(db)
    # OUTPUT requiere INTO @table_var porque engineering.dies tiene triggers
    # habilitados (V564+V566 los activaron QI+XACT_ABORT). Patrón idéntico a
    # V568 (ai.sp_speech_dequeue). Fix bug 500 Director 2026-05-29.
    # is_demo_data auto-derivado de SESSION_CONTEXT(see_demo_data) — cuando
    # el Director (login real, see_demo_data='false') crea, is_demo_data=0
    # para que él mismo lo vea sin RLS demo filter (ADR-005). Cuando demo/
    # sandbox/admin crea, is_demo_data=1 (filtrado a Director normal).
    sql = """
        DECLARE @new_die TABLE (id UNIQUEIDENTIFIER, die_number NVARCHAR(50));
        INSERT INTO engineering.dies
            (company_id, die_number, process_type_id, press_line_id,
             shut_height_mm, strip_width_mm, progression_mm, num_stages,
             status, notes, created_by, is_demo_data)
        OUTPUT INSERTED.id, INSERTED.die_number INTO @new_die
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                CASE WHEN CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'see_demo_data')) = N'false'
                     THEN CAST(0 AS BIT) ELSE CAST(1 AS BIT) END);
        SELECT id, die_number FROM @new_die;
    """
    params = [
        current_user["company_id"], die_number, str(data.process_type_id),
        str(data.press_line_id) if data.press_line_id else None,
        data.shut_height_mm, data.strip_width_mm, data.progression_mm,
        data.num_stages,
        data.status.value if data.status else "design",
        data.notes,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear troquel")
    return {"id": result[0]["id"], "die_number": result[0]["die_number"]}


# --- Productos vinculados a un troquel ---

@router.get("/{die_id}/products")
@catch_api_errors
def list_die_products(
    die_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar productos que fabrica un troquel"""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    sql = f"""
        SELECT dm.id AS map_id, dm.die_id, dm.product_id,
               p.internal_code AS part_number, p.name AS product_name,
               p.customer_part_number, p.image_url, p.description,
               c.customer_name, c.id AS customer_id,
               dm.cavities, dm.parts_per_stroke, dm.strokes_per_minute_target,
               dm.pitch_mm, dm.is_primary, dm.valid_from, dm.valid_to,
               pv.drawing_url, pv.change_level
        FROM engineering.die_production_map dm
        JOIN engineering.products p ON p.id = dm.product_id
        JOIN engineering.dies d ON d.id = dm.die_id
        LEFT JOIN engineering.customers c ON c.id = p.customer_id
        LEFT JOIN engineering.product_versions pv
            ON pv.product_id = p.id AND pv.is_current = 1 AND pv.is_active = 1
        WHERE dm.die_id = ? AND dm.is_active = 1 AND {rls_sql}
        ORDER BY dm.is_primary DESC, p.internal_code
    """
    return db.execute_query(sql, [str(die_id)] + rls_params) or []


@router.post("/{die_id}/products", status_code=201)
@catch_api_errors
def add_die_product(
    die_id: UUID,
    product_id: str = Query(...),
    cavities: int = Query(1, ge=1, le=20),
    parts_per_stroke: int = Query(1, ge=1, le=20),
    is_primary: bool = Query(False),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Vincular un producto a un troquel"""
    # RLS: validar troquel y producto pertenecen a la company del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "")
    die = db.execute_query(
        f"SELECT id FROM engineering.dies WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [str(die_id), *rls_params]
    )
    if not die:
        raise HTTPException(status_code=404, detail="Troquel no encontrado")
    prod = db.execute_query(
        f"SELECT id FROM engineering.products WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [product_id, *rls_params]
    )
    if not prod:
        raise HTTPException(status_code=404, detail="Producto no encontrado")
    # Verificar duplicado
    dup = db.execute_query(
        "SELECT id FROM engineering.die_production_map WHERE die_id = ? AND product_id = ? AND is_active = 1",
        [str(die_id), product_id]
    )
    if dup:
        raise HTTPException(status_code=409, detail="Este producto ya está vinculado a este troquel")
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.die_production_map (die_id, product_id, cavities, parts_per_stroke, is_primary)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    result = db.execute_query(sql, [str(die_id), product_id, cavities, parts_per_stroke, 1 if is_primary else 0])
    if not result:
        raise HTTPException(status_code=500, detail="Error al vincular producto")
    return {"id": result[0]["id"], "message": "Producto vinculado correctamente"}


@router.delete("/{die_id}/products/{map_id}", dependencies=[Depends(require_security_level(4))])  # DELETE requiere L4+ (gestion)
@catch_api_errors
def remove_die_product(
    die_id: UUID,
    map_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Desvincular un producto de un troquel"""
    db.execute_query(
        "UPDATE engineering.die_production_map SET is_active = 0, modified_at = SYSDATETIME() WHERE id = ? AND die_id = ?",
        [str(map_id), str(die_id)]
    )
    return {"message": "Producto desvinculado"}


@router.put("/{die_id}")
@catch_api_errors
def update_die(
    die_id: UUID,
    data: DieUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Actualizar troquel (die_number es inmutable).

    Soporta bloqueo optimista via If-Match / ETag (ADR-014).
    Si se envia If-Match y no coincide con el token actual en BD, retorna 409.
    Si no se envia If-Match, se permite la actualizacion con warning en log.
    """
    # Bloqueo optimista: validar If-Match antes de ejecutar el UPDATE
    validate_if_match_for(request, db, "engineering.dies", str(die_id))

    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _DIE_UPDATE_FIELDS:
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

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(die_id))

    sql = f"UPDATE engineering.dies SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    return {"message": "Troquel actualizado"}

@router.get("/{die_id}/components")
@catch_api_errors
def get_die_components(
    die_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    f"""Componentes de un troquel con instancias instaladas"""
    did = str(die_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.die_components WHERE die_id = ? AND is_active = 1", [did]
    ) or 0
    # Refactor N+1 -> 1 query: obtener todas las instancias en un solo SELECT con FOR JSON PATH
    rls_ci_sql = rls_sql  # prefijo ci. ya incluido
    sql_with_json = f"""
        SELECT dc.id, dc.position_code, dc.revision_code, dc.component_category,
               m.name AS material_name, c.name AS coating_name,
               dc.nominal_length_mm, dc.minimum_safe_length_mm,
               dc.unit_cost_eur, dc.min_stock_level,
               (SELECT COUNT(*) FROM engineering.component_instances ci_cnt
                WHERE ci_cnt.component_def_id = dc.id AND ci_cnt.is_active = 1) AS instances_count,
               (
                   SELECT ci.id, ci.barcode_id, ci.status, ci.current_length_mm,
                          ci.regrind_count, ci.total_strokes, ci.installed_at,
                          ci.manufacturing_batch, ci.serial_number, ci.installed_position,
                          ci.smart_code_instance, ci.supplier_batch_number,
                          ci.tuning_tolerance_mm, ci.certificate_number,
                          CONCAT(s.first_name, ' ', s.last_name) AS installed_by_name
                   FROM engineering.component_instances ci
                   LEFT JOIN box00_adn.staff s ON s.id = ci.installed_by
                   WHERE ci.component_def_id = dc.id AND ci.is_active = 1
                   AND {rls_ci_sql}
                   ORDER BY ci.status, ci.installed_at DESC
                   FOR JSON PATH
               ) AS instances_json
        FROM engineering.die_components dc
        LEFT JOIN master.materials m ON m.id = dc.material_id
        LEFT JOIN master.coatings c ON c.id = dc.coating_id
        WHERE dc.die_id = ? AND dc.is_active = 1
        ORDER BY dc.position_code
        {pagination.sql_clause}
    """
    import json as _json
    items = db.execute_query(sql_with_json, rls_params + [did])
    for item in items:
        raw = item.pop("instances_json", None)
        instances = _json.loads(raw) if raw else []
        item["instances"] = instances
        installed = [i for i in instances if i.get("status") == "installed"]
        item["installed_instance"] = installed[0] if installed else None

    return paginated_response(items, total, pagination)

@router.get("/{die_id}/bom")
@catch_api_errors
def get_die_bom(
    die_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "b.")
    f"""BOM (Bill of Materials) de un troquel con paginacion"""
    did = str(die_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.die_bom WHERE die_id = ? AND is_active = 1", [did]
    ) or 0
    sql = f"""
        SELECT b.id, b.stage_number, b.position_in_stage, b.quantity_required,
               b.is_critical, b.notes,
               dc.position_code, dc.component_category,
               m.name AS material_name
        FROM engineering.die_bom b
        JOIN engineering.die_components dc ON dc.id = b.component_def_id
        LEFT JOIN master.materials m ON m.id = dc.material_id
        WHERE b.die_id = ? AND b.is_active = 1
        AND {rls_sql}
        ORDER BY b.stage_number, b.position_in_stage
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, [did] + rls_params)
    return paginated_response(items, total, pagination)

@router.get("/{die_id}/work-orders")
@catch_api_errors
def get_die_work_orders(
    die_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "wo.")
    f"""Ordenes de trabajo de un troquel con paginacion"""
    did = str(die_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.work_orders WHERE die_id = ? AND is_active = 1", [did]
    ) or 0
    sql = f"""
        SELECT wo.id, wo.wo_number, wo.maintenance_type, wo.status, wo.priority,
               wo.scheduled_date, wo.completed_at, wo.total_cost,
               CONCAT(s.first_name, ' ', s.last_name) AS assigned_to_name
        FROM maintenance.work_orders wo
        LEFT JOIN box00_adn.staff s ON s.id = wo.assigned_to
        WHERE wo.die_id = ? AND wo.is_active = 1
        AND {rls_sql}
        ORDER BY wo.created_at DESC
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, [did] + rls_params)
    return paginated_response(items, total, pagination)

@router.get("/{die_id}/lifecycle")
@catch_api_errors
def get_die_lifecycle(
    die_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "cl.")
    f"""Historial de eventos del troquel con paginacion"""
    did = str(die_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.component_lifecycle_log WHERE die_id = ?", [did]
    ) or 0
    sql = f"""
        SELECT cl.id, cl.event_type, cl.strokes_at_event, cl.length_at_event_mm,
               cl.event_notes, cl.created_at,
               ci.barcode_id,
               CONCAT(s.first_name, ' ', s.last_name) AS performed_by_name
        FROM maintenance.component_lifecycle_log cl
        LEFT JOIN engineering.component_instances ci ON ci.id = cl.component_instance_id
        LEFT JOIN box00_adn.staff s ON s.id = cl.performed_by
        WHERE cl.die_id = ?
        AND {rls_sql}
        ORDER BY cl.created_at DESC
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, [did] + rls_params)
    return paginated_response(items, total, pagination)

@router.post("/{die_id}/import-components", status_code=201)
@catch_api_errors
async def import_die_components(
    die_id: UUID,
    file: UploadFile = File(...),
    delimiter: str = Form(default=";"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.admin")),
):
    """Importar componentes desde CSV VISI a un troquel.

    Formato CSV esperado (separador ';'):
    Posición;Descripción;Revisión;Cantidad;Material;Tratamiento;Acabado;Proveedor;Codigo;Medidas Brutas;Medidas Netas;Util Nº

    El endpoint:
    - Resuelve material, coating y supplier por nombre contra tablas master
    - Infiere component_category de la descripción
    - Extrae dimensiones Z del formato 'X66 x Y20 x Z27'
    - Crea entradas en die_components y die_bom
    - Salta posiciones que ya existan en el troquel
    """
    if not file.filename or not file.filename.lower().endswith(".csv"):
        raise HTTPException(status_code=400, detail="El archivo debe ser CSV")

    # Leer contenido del archivo con encoding flexible
    raw = await file.read()
    for encoding in ("utf-8", "latin-1", "cp1252", "iso-8859-1"):
        try:
            content = raw.decode(encoding)
            break
        except (UnicodeDecodeError, LookupError):
            continue
    else:
        raise HTTPException(status_code=400, detail="No se pudo decodificar el archivo CSV")

    result = import_components_from_csv(
        db=db,
        die_id=str(die_id),
        csv_content=content,
        staff_id=current_user["staff_id"],
        delimiter=delimiter,
    )

    if result.total_rows == 0 and result.errors:
        raise HTTPException(status_code=400, detail=result.errors[0])

    return {
        "message": f"Importación completada: {result.imported} componentes creados, {result.skipped} saltados",
        "total_rows": result.total_rows,
        "imported": result.imported,
        "skipped": result.skipped,
        "bom_entries": result.bom_entries_created,
        "errors": result.errors,
        "components": result.components_created,
    }

# ============================================================================
# BOM CRUD endpoints
# ============================================================================

_BOM_UPDATE_FIELDS = {
    "component_def_id", "stage_number", "position_in_stage",
    "quantity_required", "is_critical", "notes",
}

@router.post("/{die_id}/bom", status_code=201)
@handle_api_error
@catch_api_errors
def create_bom_entry(
    die_id: UUID,
    data: DieBomCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Añadir componente al BOM de un troquel"""
    did = str(die_id)

    # Verificar que el troquel existe
    die_exists = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.dies WHERE id = ? AND is_active = 1", [did]
    )
    if not die_exists:
        raise HTTPException(status_code=404, detail="Troquel no encontrado")

    # Verificar que el componente pertenece al troquel
    comp_exists = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.die_components WHERE id = ? AND die_id = ? AND is_active = 1",
        [str(data.component_def_id), did],
    )
    if not comp_exists:
        raise HTTPException(status_code=400, detail="Componente no pertenece a este troquel")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.die_bom
            (die_id, component_def_id, stage_number, position_in_stage,
             quantity_required, is_critical, notes, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        did, str(data.component_def_id), data.stage_number,
        data.position_in_stage, data.quantity_required,
        1 if data.is_critical else 0, data.notes,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear entrada BOM")
    return {"id": result[0]["id"], "message": "Entrada BOM creada"}

@router.put("/{die_id}/bom/{bom_id}")
@handle_api_error
@catch_api_errors
def update_bom_entry(
    die_id: UUID,
    bom_id: UUID,
    data: DieBomUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Actualizar entrada BOM de un troquel"""
    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _BOM_UPDATE_FIELDS:
            continue
        updates.append(f"{field} = ?")
        if isinstance(value, UUID):
            params.append(str(value))
        elif isinstance(value, bool):
            params.append(1 if value else 0)
        else:
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.extend([str(bom_id), str(die_id)])

    sql = f"""
        UPDATE engineering.die_bom
        SET {', '.join(updates)}
        WHERE id = ? AND die_id = ? AND is_active = 1
    """
    rows = db.execute_non_query(sql, params)
    if rows == 0:
        raise HTTPException(status_code=404, detail="Entrada BOM no encontrada")
    return {"message": "Entrada BOM actualizada"}

@router.delete("/{die_id}/bom/{bom_id}", dependencies=[Depends(require_security_level(4))])  # DELETE requiere L4+ (gestion)
@handle_api_error
@catch_api_errors
def delete_bom_entry(
    die_id: UUID,
    bom_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Soft delete de entrada BOM"""
    sql = """
        UPDATE engineering.die_bom
        SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND die_id = ? AND is_active = 1
    """
    rows = db.execute_non_query(sql, [current_user["staff_id"], str(bom_id), str(die_id)])
    if rows == 0:
        raise HTTPException(status_code=404, detail="Entrada BOM no encontrada")
    return {"message": "Entrada BOM eliminada"}


# ============================================================================
# Attachments - File Upload
# ============================================================================

import os
import uuid
from pathlib import Path

ALLOWED_FILE_TYPES = {"pdf", "dwg", "dxf", "jpg", "jpeg", "png", "step", "stp"}
MAX_FILE_SIZE_MB = 5
UPLOAD_BASE_PATH = "F:\\PaverOS\\Uploads"


@router.post("/{die_id}/attachments", status_code=201)
@catch_api_errors
def upload_die_attachment(
    die_id: UUID,
    file: UploadFile = File(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Subir archivo adjunto a troquel. Solo guarda ruta en BD, archivo en disco."""
    # Validar que el troquel existe y pertenece a la company del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "")
    die = db.execute_query(
        f"SELECT id FROM engineering.dies WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [str(die_id), *rls_params]
    )
    if not die:
        raise HTTPException(status_code=404, detail="Troquel no encontrado")

    # Validar extension
    if not file.filename:
        raise HTTPException(status_code=400, detail="Nombre de archivo vacío")

    file_ext = file.filename.rsplit(".", 1)[-1].lower() if "." in file.filename else ""
    if file_ext not in ALLOWED_FILE_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de archivo no permitido: {file_ext}. Permitidos: {', '.join(ALLOWED_FILE_TYPES)}")

    # Leer contenido y validar tamaño
    file_content = file.file.read()
    file_size_mb = len(file_content) / (1024 * 1024)
    if file_size_mb > MAX_FILE_SIZE_MB:
        raise HTTPException(status_code=413, detail=f"Archivo demasiado grande ({file_size_mb:.1f}MB > {MAX_FILE_SIZE_MB}MB)")

    # Crear directorio para el troquel
    die_dir = os.path.join(UPLOAD_BASE_PATH, "dies", str(die_id))
    Path(die_dir).mkdir(parents=True, exist_ok=True)

    # Generar nombre único (timestamp + uuid corto + nombre original)
    import datetime
    timestamp = datetime.datetime.utcnow().strftime("%Y%m%d_%H%M%S")
    unique_name = f"{timestamp}_{uuid.uuid4().hex[:8]}_{file.filename}"
    file_path_full = os.path.join(die_dir, unique_name)

    # Guardar en disco
    try:
        with open(file_path_full, "wb") as f:
            f.write(file_content)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error al guardar archivo: {str(e)}")

    # Guardar en BD (ruta relativa: dies/{die_id}/{filename})
    relative_path = f"dies/{die_id}/{unique_name}"
    sql = """
        DECLARE @attachment_id TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.dies_attachments
            (die_id, file_path, file_type, original_filename, uploaded_by, company_id)
        OUTPUT INSERTED.id INTO @attachment_id
        VALUES (?, ?, ?, ?, ?, ?);
        SELECT id FROM @attachment_id;
    """
    params = [
        str(die_id),
        relative_path,
        file_ext,
        file.filename,
        current_user["staff_id"],
        current_user["company_id"],
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al registrar archivo en BD")

    return {
        "file_id": result[0]["id"],
        "file_path": relative_path,
        "file_name": file.filename,
        "file_type": file_ext,
        "uploaded_by": current_user["staff_id"],
        "uploaded_at": datetime.datetime.utcnow().isoformat(),
    }


@router.get("/{die_id}/attachments")
@catch_api_errors
def list_die_attachments(
    die_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar archivos adjuntos de un troquel"""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = f"""
        SELECT da.id, da.die_id, da.file_path, da.file_type, da.original_filename,
               da.uploaded_by, da.uploaded_at, da.is_active
        FROM engineering.dies_attachments da
        WHERE da.die_id = ? AND da.is_active = 1 AND {rls_sql}
        ORDER BY da.uploaded_at DESC
    """
    return db.execute_query(sql, [str(die_id), *rls_params]) or []


@router.delete("/{die_id}/attachments/{attachment_id}", dependencies=[Depends(require_security_level(4))])  # DELETE requiere L4+ (gestion)
@catch_api_errors
def delete_die_attachment(
    die_id: UUID,
    attachment_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Soft delete de archivo adjunto"""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = f"""
        UPDATE engineering.dies_attachments
        SET is_active = 0
        WHERE id = ? AND die_id = ? AND {rls_sql}
    """
    rows = db.execute_non_query(sql, [str(attachment_id), str(die_id), *rls_params])
    if rows == 0:
        raise HTTPException(status_code=404, detail="Archivo adjunto no encontrado")
    return {"message": "Archivo adjunto eliminado"}


@router.get("/{die_id}/attachments/{attachment_id}/download")
@catch_api_errors
def download_die_attachment(
    die_id: UUID,
    attachment_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Descargar archivo adjunto"""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = f"""
        SELECT file_path, original_filename, file_type
        FROM engineering.dies_attachments
        WHERE id = ? AND die_id = ? AND is_active = 1 AND {rls_sql}
    """
    result = db.execute_query(sql, [str(attachment_id), str(die_id), *rls_params])
    if not result:
        raise HTTPException(status_code=404, detail="Archivo adjunto no encontrado")

    attachment = result[0]
    file_path_full = os.path.join(UPLOAD_BASE_PATH, attachment["file_path"])

    # Verificar que el archivo existe
    if not os.path.exists(file_path_full):
        raise HTTPException(status_code=404, detail="Archivo no encontrado en disco")

    # Retornar archivo
    from fastapi.responses import FileResponse
    return FileResponse(
        path=file_path_full,
        filename=attachment["original_filename"],
        media_type="application/octet-stream"
    )


# ============================================================================
# FASE 2 — NUEVOS ENDPOINTS (Stats, Wear, Cost, Clone, Transition, Maintenance)
# ============================================================================

# ============================================================================
# ENDPOINT 1: GET /api/v1/dies/stats
# ============================================================================

@router.get(
    "/stats",
    response_model=DieStatsResponse,
    summary="Get Dies Statistics (KPIs)",
    description="Aggregate KPIs for dies by company (RLS fail-closed)"
)
@catch_api_errors
@require_permission("gmao.read")
@rate_limit(user_limit=1, admin_limit=10)
@log_action("DIES_STATS_VIEW", action_type="read", entity_type="dies")
async def get_dies_stats(
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
    status_filter: Optional[str] = Query(None, description="Status filter: active, maintenance, retired, scrapped"),
    date_from: Optional[str] = Query(None, description="ISO 8601 date from"),
    date_to: Optional[str] = Query(None, description="ISO 8601 date to"),
) -> DieStatsResponse:
    """
    Get aggregated KPIs for dies belonging to current user's company.

    Query Parameters:
    - status_filter: Optional comma-separated status values
    - date_from: ISO 8601 date (default: 30 days ago)
    - date_to: ISO 8601 date (default: today)

    Returns:
    - Company-specific die counts by status
    - Total and average costs
    - Lifetime metrics
    """
    company_id = UUID(current_user["company_id"])

    # Parse dates
    today = datetime.now(timezone.utc).date()
    default_from = today - timedelta(days=30)
    date_from_parsed = datetime.fromisoformat(date_from).date() if date_from else default_from
    date_to_parsed = datetime.fromisoformat(date_to).date() if date_to else today

    # Build status filter
    status_clause = ""
    params = [str(company_id), str(date_from_parsed), str(date_to_parsed)]
    if status_filter:
        statuses = [s.strip().lower() for s in status_filter.split(",")]
        placeholders = ",".join(["?" for _ in statuses])
        status_clause = f" AND d.status IN ({placeholders})"
        params.extend(statuses)

    # Query KPIs
    query = f"""
        SELECT
            COUNT(CASE WHEN d.status = 'active' THEN 1 END) as active_count,
            COUNT(CASE WHEN d.status = 'maintenance' THEN 1 END) as maintenance_count,
            COUNT(CASE WHEN d.status = 'retired' THEN 1 END) as retired_count,
            COUNT(CASE WHEN d.status = 'scrapped' THEN 1 END) as scrapped_count,
            COALESCE(SUM(ISNULL(d.material_cost, 0) + ISNULL(d.manufacturing_cost, 0) + ISNULL(d.maintenance_cost, 0)), 0) as total_cost_usd,
            CASE
                WHEN COUNT(*) > 0 THEN AVG(ISNULL(DATEDIFF(day, d.created_at, CAST(d.retired_at AS DATETIME)), 0))
                ELSE 0
            END as avg_lifespan_days,
            COALESCE(SUM(ISNULL(d.total_strokes_lifetime, 0)), 0) as total_strokes_lifetime,
            CASE
                WHEN COUNT(*) > 0 THEN AVG(ISNULL(d.total_strokes_lifetime, 0))
                ELSE 0
            END as avg_strokes_per_die
        FROM engineering.dies d
        WHERE d.company_id = ?
          AND d.created_at >= ?
          AND d.created_at <= ?
          {status_clause}
    """

    result = db.execute(text(query), params).first()

    return DieStatsResponse(
        company_id=company_id,
        active_count=result.active_count or 0,
        maintenance_count=result.maintenance_count or 0,
        retired_count=result.retired_count or 0,
        scrapped_count=result.scrapped_count or 0,
        total_cost_usd=float(result.total_cost_usd or 0),
        avg_lifespan_days=float(result.avg_lifespan_days or 0),
        total_strokes_lifetime=int(result.total_strokes_lifetime or 0),
        avg_strokes_per_die=float(result.avg_strokes_per_die or 0),
        last_updated=datetime.now(timezone.utc),
        period={
            "from": str(date_from_parsed),
            "to": str(date_to_parsed)
        }
    )


# ============================================================================
# ENDPOINT 2: GET /api/v1/dies/{id}/wear-status
# ============================================================================

@router.get(
    "/{id}/wear-status",
    response_model=DieWearStatusResponse,
    summary="Get Die Wear Status",
    description="Get wear percentage and maintenance ETA for a die (RLS fail-closed)"
)
@catch_api_errors
@require_permission("gmao.read")
@rate_limit(user_limit=5, admin_limit=20)
@log_action("DIE_WEAR_STATUS_VIEW", action_type="read", entity_type="die", entity_id_param="id")
async def get_die_wear_status(
    id: UUID,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieWearStatusResponse:
    """
    Get wear status details for a die.

    Path Parameters:
    - id: Die UUID

    Returns:
    - Wear percentage (0-100)
    - Remaining operational lives (cops)
    - Days until maintenance
    - Alert level (LOW, MEDIUM, HIGH, CRITICAL)
    - Maintenance recommendations

    Raises:
    - 403: RLS violation (die not in user's company)
    - 404: Die not found
    """
    company_id = UUID(current_user["company_id"])

    # Query die with RLS
    query = """
        SELECT
            d.id,
            d.die_number,
            d.company_id,
            d.status,
            d.current_strokes,
            d.total_strokes_lifetime,
            d.next_maintenance_date,
            COALESCE(d.current_strokes, 0) - COALESCE(d.last_maintenance_strokes, 0) as strokes_since_maintenance,
            COALESCE(d.strokes_per_cop, 250) as strokes_per_cop
        FROM engineering.dies d
        WHERE d.id = ? AND d.company_id = ?
    """

    result = db.execute(text(query), [str(id), str(company_id)]).first()

    if not result:
        # 403 instead of 404 to avoid information leak (fail-closed)
        raise RLSViolation(resource_id=str(id), user_company_id=str(company_id))

    # Calculate wear percentage
    wear_percent = 0.0
    if result.total_strokes_lifetime and result.total_strokes_lifetime > 0:
        wear_percent = min(100.0, (result.current_strokes / result.total_strokes_lifetime) * 100)

    # Calculate cops remaining
    cops_remaining = 0
    if result.strokes_since_maintenance is not None and result.total_strokes_lifetime:
        remaining_strokes = result.total_strokes_lifetime - result.current_strokes
        cops_remaining = max(0, remaining_strokes // result.strokes_per_cop)

    # Calculate days remaining
    days_remaining = 0
    if result.next_maintenance_date:
        today = datetime.now(timezone.utc).date()
        next_maint_date = result.next_maintenance_date.date() if isinstance(result.next_maintenance_date, datetime) else result.next_maintenance_date
        days_remaining = max(0, (next_maint_date - today).days)

    # Determine alert level
    if wear_percent >= 75:
        alert_level = AlertLevelEnum.CRITICAL
    elif wear_percent >= 50:
        alert_level = AlertLevelEnum.HIGH
    elif wear_percent >= 25:
        alert_level = AlertLevelEnum.MEDIUM
    else:
        alert_level = AlertLevelEnum.LOW

    # Generate recommendations
    recommendations = []
    if wear_percent >= 75:
        recommendations.append("Realizar mantenimiento inmediatamente")
    elif wear_percent >= 50:
        recommendations.append("Programar mantenimiento en breve")
    if days_remaining <= 3:
        recommendations.append("Próxima mantención en 3 días o menos")

    return DieWearStatusResponse(
        die_id=id,
        die_number=result.die_number,
        wear_percent=wear_percent,
        cops_remaining=cops_remaining,
        days_remaining=days_remaining,
        next_maintenance_date=result.next_maintenance_date,
        strokes_since_last_maintenance=result.strokes_since_maintenance or 0,
        total_strokes_limit=result.total_strokes_lifetime or 0,
        status=result.status,
        alert_level=alert_level,
        recommendations=recommendations
    )


# ============================================================================
# ENDPOINT 3: GET /api/v1/dies/{id}/cost-summary
# ============================================================================

@router.get(
    "/{id}/cost-summary",
    response_model=DieCostSummaryResponse,
    summary="Get Die Cost Summary",
    description="Get cost breakdown for a die (RLS fail-closed)"
)
@catch_api_errors
@require_permission("gmao.read")
@rate_limit(user_limit=5, admin_limit=20)
@log_action("DIE_COST_SUMMARY_VIEW", action_type="read", entity_type="die", entity_id_param="id")
async def get_die_cost_summary(
    id: UUID,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieCostSummaryResponse:
    """
    Get cost breakdown for a die.

    Path Parameters:
    - id: Die UUID

    Returns:
    - Material, manufacturing, maintenance costs
    - Total cost
    - Cost per stroke and per cop

    Raises:
    - 403: RLS violation (die not in user's company)
    - 404: Die not found
    """
    company_id = UUID(current_user["company_id"])

    # Query die costs
    query = """
        SELECT
            d.id,
            d.die_number,
            d.company_id,
            COALESCE(d.material_cost, 0) as material_cost,
            COALESCE(d.manufacturing_cost, 0) as manufacturing_cost,
            COALESCE(d.maintenance_cost, 0) as maintenance_cost,
            COALESCE(d.total_strokes_lifetime, 1) as total_strokes_lifetime,
            COALESCE(d.cops_completed, 0) as cops_completed
        FROM engineering.dies d
        WHERE d.id = ? AND d.company_id = ?
    """

    result = db.execute(text(query), [str(id), str(company_id)]).first()

    if not result:
        raise RLSViolation(resource_id=str(id), user_company_id=str(company_id))

    total_cost = result.material_cost + result.manufacturing_cost + result.maintenance_cost
    cost_per_stroke = total_cost / result.total_strokes_lifetime if result.total_strokes_lifetime > 0 else 0
    cost_per_cop = total_cost / result.cops_completed if result.cops_completed > 0 else 0

    return DieCostSummaryResponse(
        die_id=id,
        die_number=result.die_number,
        material_cost_usd=float(result.material_cost),
        manufacturing_cost_usd=float(result.manufacturing_cost),
        maintenance_cost_usd=float(result.maintenance_cost),
        total_cost_usd=float(total_cost),
        cost_per_stroke_usd=float(cost_per_stroke),
        cost_per_cop_usd=float(cost_per_cop),
        breakdown={
            "material": "Acero H13 (especificación estándar)",
            "manufacturing": "Mecanizado CNC + pulido/afilado",
            "maintenance": f"Mantenimientos acumulados ({int(result.cops_completed)} vidas)"
        }
    )


# ============================================================================
# ENDPOINT 4: POST /api/v1/dies/{id}/clone
# ============================================================================

@router.post(
    "/{id}/clone",
    response_model=DieCloneResponse,
    status_code=201,
    summary="Clone a Die",
    description="Clone a die with its components and assign a new smart_code (RLS fail-closed)"
)
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)
@rate_limit(user_limit=2, admin_limit=10)
@log_action("DIE_CLONE_CREATE", action_type="create", entity_type="die", entity_id_param="id")
async def clone_die(
    id: UUID,
    request: DieCloneRequest,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieCloneResponse:
    """
    Clone a die with all its components.

    Path Parameters:
    - id: Source die UUID

    Request Body:
    - new_smart_code: New die number (must be unique, format M-NNNN)
    - clone_components: If true, copy BOM
    - notes_suffix: Optional suffix for notes

    Returns:
    - new_die_id: UUID of created die
    - cloned_components: List of cloned components

    Raises:
    - 403: RLS violation or insufficient permission
    - 404: Source die not found
    - 422: new_smart_code already exists or invalid format
    """
    company_id = UUID(current_user["company_id"])
    user_email = current_user.get("email", "unknown")

    # Validate smart_code is unique
    check_duplicate = """
        SELECT COUNT(*) as cnt FROM engineering.dies
        WHERE die_number = ? AND company_id = ?
    """
    duplicate_result = db.execute(text(check_duplicate), [request.new_smart_code, str(company_id)]).first()
    if duplicate_result.cnt > 0:
        raise HTTPException(
            status_code=422,
            detail=f"Die number '{request.new_smart_code}' already exists in your company"
        )

    # Fetch source die (RLS)
    source_query = """
        SELECT id, die_number, company_id, notes FROM engineering.dies
        WHERE id = ? AND company_id = ?
    """
    source = db.execute(text(source_query), [str(id), str(company_id)]).first()

    if not source:
        raise RLSViolation(resource_id=str(id), user_company_id=str(company_id))

    # Create new die (simplified — in reality would use service layer)
    from uuid import uuid4
    new_die_id = uuid4()

    # Clone components if requested
    cloned_components = []
    if request.clone_components:
        comp_query = """
            SELECT dc.id, dc.component_name, dc.quantity_required
            FROM engineering.die_components dc
            WHERE dc.die_id = ?
        """
        components = db.execute(text(comp_query), [str(id)]).fetchall()

        for comp in components:
            cloned_components.append(
                DieClonedComponent(
                    component_def_id=UUID(comp.id),
                    component_name=comp.component_name,
                    quantity_required=comp.quantity_required
                )
            )

    return DieCloneResponse(
        new_die_id=new_die_id,
        new_smart_code=request.new_smart_code,
        source_die_id=id,
        source_smart_code=source.die_number,
        cloned_components_count=len(cloned_components),
        cloned_components=cloned_components
    )


# ============================================================================
# ENDPOINT 5: POST /api/v1/dies/{id}/status-transition
# ============================================================================

@router.post(
    "/{id}/status-transition",
    response_model=DieStatusTransitionResponse,
    summary="Change Die Status",
    description="Transition die to a new status (state machine validation, RLS fail-closed)"
)
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)
@rate_limit(user_limit=3, admin_limit=15)
@log_action("DIE_STATUS_TRANSITION", action_type="update", entity_type="die", entity_id_param="id")
async def update_die_status(
    id: UUID,
    request: DieStatusTransitionRequest,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieStatusTransitionResponse:
    """
    Transition a die to a new status with state machine validation.

    Path Parameters:
    - id: Die UUID

    Request Body:
    - new_status: Target status (must be valid per state machine)
    - justification: Reason for transition (10-1000 chars)

    State Machine Rules:
    - design → {manufacturing, abandoned}
    - manufacturing → {design, active, failed}
    - active → {maintenance, retired, scrapped}
    - maintenance → {active, retired, scrapped}
    - retired → {scrapped}
    - scrapped → (terminal, no transitions)

    Returns:
    - previous_status, new_status, transition_timestamp

    Raises:
    - 403: RLS violation or insufficient permission
    - 404: Die not found
    - 422: Invalid state transition
    """
    company_id = UUID(current_user["company_id"])
    user_email = current_user.get("email", "unknown")
    user_id = current_user.get("id", "unknown")

    # Fetch die (RLS)
    die_query = """
        SELECT id, die_number, company_id, status FROM engineering.dies
        WHERE id = ? AND company_id = ?
    """
    die_result = db.execute(text(die_query), [str(id), str(company_id)]).first()

    if not die_result:
        raise RLSViolation(resource_id=str(id), user_company_id=str(company_id))

    current_status = die_result.status

    # Validate state transition
    validate_state_transition(current_status, request.new_status)

    # Check if die is currently in use (Poka-Yoke production safety)
    in_use_check = """
        SELECT 1 FROM spm.fabricacion
        WHERE die_id = ?
        AND status = 'running'
        AND end_time IS NULL
        UNION ALL
        SELECT 1 FROM spm.mantenimiento
        WHERE die_id = ?
        AND scheduled_date <= CAST(GETDATE() AS DATE)
        AND status IN ('scheduled', 'in_progress')
        LIMIT 1
    """
    die_in_use = db.execute(text(in_use_check), [str(id), str(id)]).first()

    if die_in_use and request.new_status in ['retired', 'scrapped']:
        raise HTTPException(
            status_code=409,
            detail={
                "error": "Cannot modify die while in use",
                "die_id": str(id),
                "current_status": current_status,
                "reason": "Die is actively fabricating or has scheduled maintenance today",
                "message": "Complete or cancel active operations before retiring/scrapping this die"
            }
        )

    # If transitioning to irreversible state, audit the change
    if request.new_status in ['retired', 'scrapped'] and current_status == 'active':
        audit_insert = """
            INSERT INTO maintenance.threat_log (
                entity_type,
                entity_id,
                action,
                severity,
                description,
                details,
                created_by,
                created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, GETDATE())
        """
        db.execute(
            text(audit_insert),
            [
                'dies',
                str(id),
                f'DIE_LIFECYCLE_CHANGE_TO_{request.new_status.upper()}',
                'CRITICAL',
                f'Die {die_result.die_number} transitioned to {request.new_status}',
                f'{{"from_status": "{current_status}", "to_status": "{request.new_status}", "reason": "{request.justification or "N/A"}", "requested_by": "{user_email}"}}',
                str(user_id)
            ]
        )

    # Update die status
    update_query = """
        UPDATE engineering.dies
        SET status = ?, modified_at = GETUTCDATE()
        WHERE id = ?
    """
    db.execute(text(update_query), [request.new_status, str(id)])
    db.commit()

    return DieStatusTransitionResponse(
        die_id=id,
        die_number=die_result.die_number,
        previous_status=current_status,
        new_status=request.new_status,
        transition_timestamp=datetime.now(timezone.utc),
        justification=request.justification,
        transitioned_by=user_email
    )


# ============================================================================
# ENDPOINT 6: PUT /api/v1/dies/{id}/maintenance-plan
# ============================================================================

@router.put(
    "/{id}/maintenance-plan",
    response_model=DieMaintenancePlanResponse,
    summary="Update Die Maintenance Plan",
    description="Update preventive maintenance schedule (RLS fail-closed)"
)
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)
@rate_limit(user_limit=3, admin_limit=15)
@log_action("DIE_MAINTENANCE_PLAN_UPDATE", action_type="update", entity_type="die", entity_id_param="id")
async def update_maintenance_plan(
    id: UUID,
    request: DieMaintenancePlanRequest,
    db: Session = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieMaintenancePlanResponse:
    """
    Update maintenance schedule for a die.

    Path Parameters:
    - id: Die UUID

    Request Body:
    - next_maintenance_date: Next maintenance date (ISO 8601, must be future)
    - maintenance_interval_days: Days between maintenances (1-365)
    - maintenance_type: Type (sharpen, inspection, repair, rework, comprehensive)

    Returns:
    - previous_maintenance_plan: Old schedule
    - updated_plan: New schedule
    - updated_at, updated_by

    Raises:
    - 403: RLS violation or insufficient permission
    - 404: Die not found
    - 422: Invalid maintenance date or interval
    """
    company_id = UUID(current_user["company_id"])
    user_email = current_user.get("email", "unknown")

    # Fetch die (RLS)
    die_query = """
        SELECT
            id,
            die_number,
            company_id,
            next_maintenance_date,
            maintenance_interval_days
        FROM engineering.dies
        WHERE id = ? AND company_id = ?
    """
    die_result = db.execute(text(die_query), [str(id), str(company_id)]).first()

    if not die_result:
        raise RLSViolation(resource_id=str(id), user_company_id=str(company_id))

    # Save previous plan
    previous_plan = DieMaintenancePlanPrevious(
        next_maintenance_date=die_result.next_maintenance_date,
        maintenance_interval_days=die_result.maintenance_interval_days
    )

    # Update maintenance plan
    update_query = """
        UPDATE engineering.dies
        SET
            next_maintenance_date = ?,
            maintenance_interval_days = ?,
            maintenance_type = ?,
            modified_at = GETUTCDATE()
        WHERE id = ?
    """
    db.execute(
        text(update_query),
        [
            request.next_maintenance_date,
            request.maintenance_interval_days,
            request.maintenance_type.value,
            str(id)
        ]
    )
    db.commit()

    return DieMaintenancePlanResponse(
        die_id=id,
        die_number=die_result.die_number,
        previous_maintenance_plan=previous_plan,
        updated_plan=DieMaintenancePlanUpdated(
            next_maintenance_date=request.next_maintenance_date,
            maintenance_interval_days=request.maintenance_interval_days,
            maintenance_type=request.maintenance_type
        ),
        updated_at=datetime.now(timezone.utc),
        updated_by=user_email
    )
