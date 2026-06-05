"""Rutas API para Document Cascade Chain - PaverBD Migration 103
"Write Once, Cascade Everywhere"
Document chain, control plans (cascade), measurements, production registers."""
import logging
import json
from typing import Optional, List, Any
from uuid import UUID
from datetime import datetime
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Validation constants ─────────────────────────────────────────────────
_VALID_DOC_TYPES = {
    'ot_mecanizado', 'hoja_ruta', 'programa_cnc', 'pedido_material',
    'albaran_recepcion', 'certificado_material', 'pedido_subcontratacion',
    'albaran_salida', 'albaran_entrada', 'certificado_tt', 'control_dimensional',
    'certificado_dimensional', 'parte_trabajo', 'of_produccion', 'pauta_control',
    'control_inicio_serie', 'registro_produccion', 'control_final_lote',
    'certificado_lote', 'informe_costes', 'informe_costes_ot', 'informe_costes_produccion',
    'dossier_troquel', 'no_conformidad', 'informe_8d', 'oferta_comercial', 'pedido_cliente',
    'albaran_entrega', 'factura', 'informe_rentabilidad', 'reclamacion_cliente',
    'estudio_factibilidad', 'estudio_banda', 'bom_troquel', 'plano_2d',
    'programa_cam', 'amfe', 'plan_control', 'presupuesto_troquel',
    'checklist_mantenimiento', 'instruccion_afilado', 'certificado_calibracion',
    'ot_mantenimiento', 'orden_compra', 'orden_compra_mp',
    'hoja_ruta_afilado', 'informe_dimensional_afilado',
    'proyecto_troquel', 'ppap_dossier',
    'control_dimensional_serie', 'parte_turno', 'informe_oee',
}
_VALID_DOC_STATUSES = {'borrador', 'activo', 'aprobado', 'cerrado', 'anulado'}
_VALID_MEASUREMENT_RESULTS = {'OK', 'NOK', 'WARNING'}
_VALID_MEASUREMENT_SOURCES = {'kiosco', 'cmm', 'manual', 'measurelink'}
_VALID_REGISTER_TYPES = {
    'inicio_serie', 'fin_serie', 'control_dimensional', 'control_visual',
    'control_funcional', 'parada', 'cambio_operario', 'cambio_turno',
    'incidencia', 'ajuste_maquina', 'aprobacion_serie', 'aprobacion_lote',
    'no_conformidad', 'cuarentena',
}

# ── Pydantic Schemas ─────────────────────────────────────────────────────

class DocumentChainCreate(BaseModel):
    document_code: str = Field(..., min_length=1, max_length=30)
    document_type: str
    title: str = Field(..., min_length=1, max_length=300)
    description: Optional[str] = None
    parent_id: Optional[str] = None
    chain_root_id: Optional[str] = None
    chain_level: int = 0
    chain_position: int = 1
    wo_id: Optional[str] = None
    of_id: Optional[str] = None
    die_id: Optional[str] = None
    component_id: Optional[str] = None
    machine_id: Optional[str] = None
    product_id: Optional[str] = None
    customer_id: Optional[str] = None
    operator_id: Optional[str] = None
    material_id: Optional[str] = None
    header_snapshot: Optional[dict] = None
    body_data: Optional[dict] = None
    status: str = 'borrador'

class MeasurementCreate(BaseModel):
    plan_item_id: int
    of_id: Optional[str] = None
    wo_id: Optional[str] = None
    document_chain_id: Optional[str] = None
    stroke_number: Optional[int] = None
    sample_number: Optional[int] = None
    measured_value: Optional[float] = None
    result: str
    visual_result: Optional[bool] = None
    visual_notes: Optional[str] = None
    x_bar: Optional[float] = None
    r_value: Optional[float] = None
    cp: Optional[float] = None
    cpk: Optional[float] = None
    operator_id: Optional[str] = None
    source: str = 'kiosco'

class ProductionRegisterCreate(BaseModel):
    of_id: str
    register_type: str
    stroke_number: Optional[int] = None
    operator_id: Optional[str] = None
    machine_id: Optional[str] = None
    shift: Optional[str] = None
    register_data: Optional[dict] = None
    result: Optional[str] = None
    notes: Optional[str] = None

class ControlPlanUpdate(BaseModel):
    title: Optional[str] = None
    initial_series_count: Optional[int] = None
    requires_supervisor_approval: Optional[bool] = None

class ControlPlanItemCreate(BaseModel):
    item_number: int
    operation_name: Optional[str] = None
    characteristic: str = Field(..., min_length=1, max_length=200)
    char_type: str  # 'visual', 'dimensional', 'funcional'
    specification: Optional[str] = None
    tolerance: Optional[str] = None
    measurement_method: Optional[str] = None
    sample_size: Optional[str] = None
    sample_frequency: Optional[str] = None
    control_method: Optional[str] = None
    reaction_plan: Optional[str] = None
    is_critical: bool = False
    is_significant: bool = False

# ═════════════════════════════════════════════════════════════════════════
# DOCUMENT CHAIN ENDPOINTS
# ═════════════════════════════════════════════════════════════════════════

@router.get("/document-chain/tree/{root_id}")
@handle_api_error
@catch_api_errors
async def get_document_tree(
    root_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "c.")
    f"""Full document tree from a root document."""
    sql_tree = (
        "WITH descendants AS ("
        " SELECT id, document_code, document_type, title, status,"
        " parent_id, chain_root_id, chain_level, chain_position,"
        " wo_id, of_id, die_id, product_id, customer_id,"
        " header_snapshot, body_data, revision, created_at"
        " FROM quality.document_chain"
        " WHERE id = ? AND is_active = 1"
        " UNION ALL"
        " SELECT c.id, c.document_code, c.document_type, c.title, c.status,"
        " c.parent_id, c.chain_root_id, c.chain_level, c.chain_position,"
        " c.wo_id, c.of_id, c.die_id, c.product_id, c.customer_id,"
        " c.header_snapshot, c.body_data, c.revision, c.created_at"
        " FROM quality.document_chain c"
        " INNER JOIN descendants d ON c.parent_id = d.id"
        " WHERE c.is_active = 1"
        ")"
        " SELECT * FROM descendants"
        " WHERE " + rls_sql +
        " ORDER BY chain_level, chain_position"
    )
    rows = db.execute_query(sql_tree, (root_id,) + tuple(rls_params))
    if not rows:
        raise HTTPException(404, "Document chain not found")
    result = []
    for r in rows:
        item = dict(r)
        # Parse JSON fields
        for jf in ('header_snapshot', 'body_data'):
            if item.get(jf) and isinstance(item[jf], str):
                try:
                    item[jf] = json.loads(item[jf])
                except (json.JSONDecodeError, TypeError) as e:
                    logger.debug("DocChain JSON parse fallback: %s", e)
        result.append(item)
    return result

@router.get("/document-chain/trace/{doc_id}")
@handle_api_error
@catch_api_errors
async def trace_document(
    doc_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Trace from any document up to root (full ancestry)."""
    sql_trace = (
        "SELECT origin_doc_id, doc_id, doc_code, doc_type, doc_title,"
        " doc_status, doc_level, full_path, chain_root_id,"
        " root_code, root_title, parent_code, parent_title"
        " FROM quality.v_document_traceability"
        " WHERE origin_doc_id = ?"
        " AND " + rls_sql +
        " ORDER BY doc_level ASC"
    )
    rows = db.execute_query(sql_trace, (doc_id,) + tuple(rls_params))
    return [dict(r) for r in rows] if rows else []

@router.get("/document-chain/children/{doc_id}")
@handle_api_error
@catch_api_errors
async def get_document_children(
    doc_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Direct children of a document."""
    sql_children = (
        "SELECT id, document_code, document_type, title, status,"
        " chain_level, chain_position, created_at"
        " FROM quality.document_chain"
        " WHERE parent_id = ? AND is_active = 1"
        " AND " + rls_sql +
        " ORDER BY chain_position"
    )
    rows = db.execute_query(sql_children, (doc_id,) + tuple(rls_params))
    return [dict(r) for r in rows] if rows else []

@router.post("/document-chain/", status_code=201)
@handle_api_error
@catch_api_errors
async def create_document_in_chain(
    data: DocumentChainCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Create a new document in the chain."""
    if data.document_type not in _VALID_DOC_TYPES:
        raise HTTPException(400, f"Invalid document_type: {data.document_type}")
    if data.status not in _VALID_DOC_STATUSES:
        raise HTTPException(400, f"Invalid status: {data.status}")

    header_json = json.dumps(data.header_snapshot) if data.header_snapshot else None
    body_json = json.dumps(data.body_data) if data.body_data else None

    # If no chain_root_id provided and no parent, the doc is its own root
    # We need to insert then update chain_root_id = id
    is_root = data.parent_id is None and data.chain_root_id is None

    if is_root:
        # Insert with a placeholder, then update
        rows = db.execute_query("""
            DECLARE @new_id UNIQUEIDENTIFIER;
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO quality.document_chain (
                document_code, document_type, title, description,
                parent_id, chain_root_id, chain_level, chain_position,
                wo_id, of_id, die_id, component_id, machine_id,
                product_id, customer_id, operator_id, material_id,
                header_snapshot, body_data, status, created_by
            )
            OUTPUT INSERTED.id INTO @tmp
            VALUES (
                ?, ?, ?, ?,
                NULL, NEWID(), ?, ?,
                ?, ?, ?, ?, ?,
                ?, ?, ?, ?,
                ?, ?, ?, ?
            );
                    SELECT id FROM @tmp;
        """, (
            data.document_code, data.document_type, data.title, data.description,
            data.chain_level, data.chain_position,
            data.wo_id, data.of_id, data.die_id, data.component_id, data.machine_id,
            data.product_id, data.customer_id, data.operator_id, data.material_id,
            header_json, body_json, data.status, str(user.get('user_id', ''))
        ))
        if rows:
            new_id = str(rows[0]['id'])
            # Self-reference: chain_root_id = id
            db.execute_query(
                "UPDATE quality.document_chain SET chain_root_id = id WHERE id = ?",
                (new_id,)
            )
            return {"id": new_id, "document_code": data.document_code}
        raise HTTPException(500, "Failed to create document")
    else:
        chain_root = data.chain_root_id
        if not chain_root and data.parent_id:
            # Inherit root from parent
            parent = db.execute_query(
                "SELECT chain_root_id FROM quality.document_chain WHERE id = ?",
                (data.parent_id,)
            )
            if parent:
                chain_root = str(parent[0]['chain_root_id'])
            else:
                raise HTTPException(400, "Parent document not found")

        rows = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO quality.document_chain (
                document_code, document_type, title, description,
                parent_id, chain_root_id, chain_level, chain_position,
                wo_id, of_id, die_id, component_id, machine_id,
                product_id, customer_id, operator_id, material_id,
                header_snapshot, body_data, status, created_by
            )
            OUTPUT INSERTED.id INTO @tmp
            VALUES (
                ?, ?, ?, ?,
                ?, ?, ?, ?,
                ?, ?, ?, ?, ?,
                ?, ?, ?, ?,
                ?, ?, ?, ?
            )
                    SELECT id FROM @tmp;
        """, (
            data.document_code, data.document_type, data.title, data.description,
            data.parent_id, chain_root, data.chain_level, data.chain_position,
            data.wo_id, data.of_id, data.die_id, data.component_id, data.machine_id,
            data.product_id, data.customer_id, data.operator_id, data.material_id,
            header_json, body_json, data.status, str(user.get('user_id', ''))
        ))
        if rows:
            return {"id": str(rows[0]['id']), "document_code": data.document_code}
        raise HTTPException(500, "Failed to create document")

# --- STATIC ROUTES (must be before /{doc_id} to avoid UUID conflict) ---

@router.get("/document-chain/types")
@handle_api_error
@catch_api_errors
async def list_document_types_early(
    category: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List all document type definitions with cascade rules."""
    query = """
        SELECT id, document_type, display_name, description, category,
               auto_generate_from, cascade_level,
               header_fields, body_template,
               requires_approval, is_gate, generates_word,
               is_active, created_at
        FROM quality.document_type_definitions
        WHERE 1=1
    """
    params: list = []
    if category:
        query += " AND category = ?"
        params.append(category)
    query += " ORDER BY category, cascade_level, document_type"
    rows = db.execute_query(query, tuple(params) if params else None)
    result = []
    for r in (rows or []):
        item = dict(r)
        for jf in ('header_fields', 'body_template'):
            if item.get(jf) and isinstance(item[jf], str):
                try:
                    item[jf] = json.loads(item[jf])
                except (json.JSONDecodeError, TypeError) as e:
                    logger.debug("DocChain JSON parse fallback: %s", e)
        result.append(item)
    return result

@router.get("/document-chain/progress")
@handle_api_error
@catch_api_errors
async def get_cascade_progress_early(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get cascade progress for all chains."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    try:
        rows = db.execute_query("SELECT TOP 50 * FROM quality.v_cascade_progress WHERE " + rls_sql + " ORDER BY chain_root_id", rls_params)
        return rows or []
    except Exception as _e:
        logger.debug("Cascade progress view unavailable: %s", _e)
        return []

# --- DYNAMIC ROUTES ---

@router.get("/document-chain/{doc_id}")
@handle_api_error
@catch_api_errors
async def get_document_detail(
    doc_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Document detail with header_snapshot and body_data."""
    sql_doc_detail = (
        "SELECT id, document_code, document_type, title, description,"
        " parent_id, chain_root_id, chain_level, chain_position,"
        " wo_id, of_id, die_id, component_id, machine_id,"
        " product_id, customer_id, operator_id, material_id,"
        " header_snapshot, body_data, status, approved_by, approved_at,"
        " revision, is_active, created_at, created_by, modified_at, modified_by"
        " FROM quality.document_chain"
        " WHERE id = ? AND is_active = 1"
        " AND " + rls_sql
    )
    rows = db.execute_query(sql_doc_detail, (doc_id,) + tuple(rls_params))
    if not rows:
        raise HTTPException(404, "Document not found")
    item = dict(rows[0])
    for jf in ('header_snapshot', 'body_data'):
        if item.get(jf) and isinstance(item[jf], str):
            try:
                item[jf] = json.loads(item[jf])
            except (json.JSONDecodeError, TypeError) as e:
                logger.debug("DocChain JSON parse fallback: %s", e)
    return item

# ═════════════════════════════════════════════════════════════════════════
# CONTROL PLANS (CASCADE) ENDPOINTS
# ═════════════════════════════════════════════════════════════════════════

@router.get("/control-plans/")
@handle_api_error
@catch_api_errors
async def list_control_plans(
    product_id: Optional[str] = Query(None),
    die_id: Optional[str] = Query(None),
    status: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""List all control plans with optional filters."""
    query = (
        "SELECT plan_id, plan_code, plan_title, revision, status,"
        " initial_series_count, requires_supervisor_approval,"
        " approved_at, created_at, product_name, die_code, approved_by_name"
        " FROM quality.v_control_plan_summary_cascade"
        " WHERE 1=1"
        " AND " + rls_sql
    )
    params: list = []
    if product_id:
        query += " AND plan_id IN (SELECT id FROM quality.control_plans WHERE product_id = ?)"
        params.append(product_id)
    if die_id:
        query += " AND plan_id IN (SELECT id FROM quality.control_plans WHERE die_id = ?)"
        params.append(die_id)
    if status:
        query += " AND status = ?"
        params.append(status)
    query += " ORDER BY created_at DESC"
    rows = db.execute_query(query, tuple(params) if params else None)
    return [dict(r) for r in rows] if rows else []

@router.get("/control-plans/{plan_id}")
@handle_api_error
@catch_api_errors
async def get_control_plan_detail(
    plan_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Plan detail with all items."""
    sql_cp_detail = (
        "SELECT id, plan_code, plan_type, title, revision, product_id, die_id,"
        " amfe_id, status, approved_by, approved_at, initial_series_count,"
        " requires_supervisor_approval, created_at, is_active"
        " FROM quality.control_plans"
        " WHERE id = ? AND is_active = 1"
        " AND " + rls_sql
    )
    plan_rows = db.execute_query(sql_cp_detail, (plan_id,) + tuple(rls_params))
    if not plan_rows:
        raise HTTPException(404, "Control plan not found")
    plan = dict(plan_rows[0])

    # Get items from control_plan_items via cp_id (INT)
    # control_plans.id is UUID, but control_plan_items.cp_id is INT referencing control_plan_headers
    # For the cascade system, items linked via the control_plan_characteristics table or direct query
    # We return what's available
    sql_cp_items = (
        "SELECT cpi_id, cp_id, item_number, operation_name, characteristic,"
        " char_type, specification, tolerance, measurement_method,"
        " sample_size, sample_frequency, control_method, reaction_plan,"
        " is_critical, is_significant, created_at"
        " FROM quality.control_plan_items"
        " WHERE cp_id = (SELECT TOP 1 cp_id FROM quality.control_plan_headers WHERE title = ? OR cp_code = ?)"
        " AND " + rls_sql +
        " ORDER BY item_number"
    )
    items = db.execute_query(sql_cp_items, (plan.get('title', ''), plan.get('plan_code', '')) + tuple(rls_params))
    plan['items'] = [dict(i) for i in items] if items else []
    return plan

@router.put("/control-plans/{plan_id}")
@handle_api_error
@catch_api_errors
async def update_control_plan(
    plan_id: str,
    data: ControlPlanUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update control plan (only if status=borrador)."""
    plan = db.execute_query(
        "SELECT status FROM quality.control_plans WHERE id = ? AND is_active = 1",
        (plan_id,)
    )
    if not plan:
        raise HTTPException(404, "Control plan not found")
    if plan[0]['status'] != 'borrador':
        raise HTTPException(400, "Cannot edit a plan that is not in 'borrador' status")

    updates = []
    params = []
    if data.title is not None:
        updates.append("title = ?")
        params.append(data.title)
    if data.initial_series_count is not None:
        updates.append("initial_series_count = ?")
        params.append(data.initial_series_count)
    if data.requires_supervisor_approval is not None:
        updates.append("requires_supervisor_approval = ?")
        params.append(1 if data.requires_supervisor_approval else 0)
    if not updates:
        raise HTTPException(400, "No fields to update")
    updates.append("modified_at = SYSUTCDATETIME()")
    updates.append("modified_by = ?")
    params.append(str(user.get('user_id', '')))
    params.append(plan_id)

    db.execute_query(
        "UPDATE quality.control_plans SET " + ", ".join(updates) + " WHERE id = ?",
        tuple(params)
    )
    return {"message": "Control plan updated"}

@router.post("/control-plans/{plan_id}/items", status_code=201)
@handle_api_error
@catch_api_errors
async def add_control_plan_item(
    plan_id: str,
    data: ControlPlanItemCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Add a control item to a plan (via control_plan_headers bridge)."""
    # Find corresponding cp_id in control_plan_headers
    cp_header = db.execute_query(
        "SELECT cp_id FROM quality.control_plan_headers WHERE cp_code = (SELECT plan_code FROM quality.control_plans WHERE id = ?)",
        (plan_id,)
    )
    if not cp_header:
        raise HTTPException(404, "Control plan header not found for this plan")
    cp_id = cp_header[0]['cp_id']

    rows = db.execute_query("""
        INSERT INTO quality.control_plan_items (
            cp_id, item_number, operation_name, characteristic, char_type,
            specification, tolerance, measurement_method, sample_size,
            sample_frequency, control_method, reaction_plan,
            is_critical, is_significant
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT SCOPE_IDENTITY() AS cpi_id;
    """, (
        cp_id, data.item_number, data.operation_name, data.characteristic,
        data.char_type, data.specification, data.tolerance,
        data.measurement_method, data.sample_size, data.sample_frequency,
        data.control_method, data.reaction_plan,
        1 if data.is_critical else 0, 1 if data.is_significant else 0,
    ))
    if rows:
        return {"cpi_id": rows[0].get('cpi_id'), "message": "Item added"}
    return {"message": "Item added"}

@router.put("/control-plans/items/{item_id}")
@handle_api_error
@catch_api_errors
async def update_control_plan_item(
    item_id: int,
    data: ControlPlanItemCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update a control plan item."""
    db.execute_query("""
        UPDATE quality.control_plan_items SET
            item_number = ?, operation_name = ?, characteristic = ?,
            char_type = ?, specification = ?, tolerance = ?,
            measurement_method = ?, sample_size = ?, sample_frequency = ?,
            control_method = ?, reaction_plan = ?,
            is_critical = ?, is_significant = ?
        WHERE cpi_id = ?
    """, (
        data.item_number, data.operation_name, data.characteristic,
        data.char_type, data.specification, data.tolerance,
        data.measurement_method, data.sample_size, data.sample_frequency,
        data.control_method, data.reaction_plan,
        1 if data.is_critical else 0, 1 if data.is_significant else 0,
        item_id,
    ))
    return {"message": "Item updated"}

@router.delete("/control-plans/items/{item_id}")
@handle_api_error
@catch_api_errors
async def delete_control_plan_item(
    item_id: int,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Soft-delete a control plan item."""
    # control_plan_items does not have is_active column, so we actually delete
    db.execute_query(
        "DELETE FROM quality.control_plan_items WHERE cpi_id = ?",
        (item_id,)
    )
    return {"message": "Item removed"}

@router.post("/control-plans/{plan_id}/approve")
@handle_api_error
@catch_api_errors
async def approve_control_plan(
    plan_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission(4)),
):
    """Approve a control plan (requires L4+)."""
    db.execute_query("""
        UPDATE quality.control_plans
        SET status = 'aprobada',
            approved_by = ?,
            approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME()
        WHERE id = ? AND is_active = 1
    """, (str(user.get('user_id', '')), plan_id))
    return {"message": "Control plan approved"}

@router.post("/control-plans/{plan_id}/new-revision")
@handle_api_error
@catch_api_errors
async def create_new_revision(
    plan_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Create new revision (copies plan in borrador)."""
    plan = db.execute_query(
        """SELECT id, plan_code, plan_type, title, revision, product_id, die_id, amfe_id, status,
               approved_by, approved_at, customer_approved, customer_approved_date,
               created_at, created_by, modified_at, modified_by, is_active,
               initial_series_count, requires_supervisor_approval, company_id
        FROM quality.control_plans WHERE id = ? AND is_active = 1""",
        (plan_id,)
    )
    if not plan:
        raise HTTPException(404, "Control plan not found")
    p = dict(plan[0])
    new_rev = (p.get('revision') or 1) + 1
    new_code = f"{p['plan_code']}_R{new_rev}"

    rows = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO quality.control_plans (
            plan_code, plan_type, title, revision, product_id, die_id,
            amfe_id, status, initial_series_count, requires_supervisor_approval,
            created_by
        )
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, 'borrador', ?, ?, ?)
                SELECT id FROM @tmp;
    """, (
        new_code, p.get('plan_type'), p.get('title'), new_rev,
        str(p['product_id']) if p.get('product_id') else None,
        str(p['die_id']) if p.get('die_id') else None,
        str(p['amfe_id']) if p.get('amfe_id') else None,
        p.get('initial_series_count', 5),
        p.get('requires_supervisor_approval', 1),
        str(user.get('user_id', '')),
    ))
    if rows:
        return {"id": str(rows[0]['id']), "revision": new_rev, "plan_code": new_code}
    raise HTTPException(500, "Failed to create new revision")

# ═════════════════════════════════════════════════════════════════════════
# MEASUREMENTS ENDPOINTS
# ═════════════════════════════════════════════════════════════════════════

@router.post("/measurements/", status_code=201)
@handle_api_error
@catch_api_errors
async def record_measurement(
    data: MeasurementCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Record a measurement (from kiosk, CMM, or manual)."""
    if data.result not in _VALID_MEASUREMENT_RESULTS:
        raise HTTPException(400, f"Invalid result: {data.result}")
    if data.source not in _VALID_MEASUREMENT_SOURCES:
        raise HTTPException(400, f"Invalid source: {data.source}")

    rows = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO quality.control_measurements (
            plan_item_id, of_id, wo_id, document_chain_id,
            stroke_number, sample_number,
            measured_value, result, visual_result, visual_notes,
            x_bar, r_value, cp, cpk,
            operator_id, source
        )
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, (
        data.plan_item_id, data.of_id, data.wo_id, data.document_chain_id,
        data.stroke_number, data.sample_number,
        data.measured_value, data.result,
        1 if data.visual_result else (0 if data.visual_result is False else None),
        data.visual_notes,
        data.x_bar, data.r_value, data.cp, data.cpk,
        data.operator_id or str(user.get('user_id', '')),
        data.source,
    ))
    if not rows:
        raise HTTPException(500, "Failed to record measurement")

    measurement_id = str(rows[0]['id'])
    response: dict = {"id": measurement_id, "result": data.result}

    # ── Integration: NOK measurement → auto NC + quarantine (Migration 110) ──
    if data.result == 'NOK' and data.of_id:
        try:
            # 1. Try calling sp_create_nc_from_measurement if it exists
            nc_result = None
            try:
                nc_result = db.execute_query(
                    "EXEC quality.sp_create_nc_from_measurement @measurement_id=?",
                    (measurement_id,)
                )
            except Exception as _e:
                logger.debug("sp_create_nc_from_measurement unavailable: %s", _e)

            if not nc_result:
                # Create NC manually from measurement
                nc_rows = db.execute_query("""
                    DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, nc_code NVARCHAR(50));
                    INSERT INTO quality.non_conformities (
                        company_id, nc_code, source_type, title,
                        severity, source_of_id, source_measurement_id,
                        stroke_number, status
                    )
                    OUTPUT INSERTED.id, INSERTED.nc_code INTO @tmp
                    VALUES (
                        1,
                        'NC-AUTO-' + FORMAT(SYSUTCDATETIME(), 'yyMMddHHmmss'),
                        'medicion_nok',
                        ?,
                        'menor',
                        ?, ?, ?, 'abierta'
                    )
                            SELECT id, nc_code FROM @tmp;
                """, (
                    f"Medicion NOK auto-detectada (valor: {data.measured_value})",
                    data.of_id, measurement_id, data.stroke_number,
                ))
                if nc_rows:
                    response["nc_id"] = str(nc_rows[0].get("id", ""))
                    response["nc_code"] = nc_rows[0].get("nc_code", "")

            # 2. Create production register: no_conformidad
            db.execute_query("""
                INSERT INTO quality.production_registers (
                    of_id, register_type, stroke_number,
                    operator_id, result, notes, registered_by
                )
                VALUES (?, 'no_conformidad', ?, ?, 'NOK', ?, ?)
            """, (
                data.of_id, data.stroke_number,
                data.operator_id or str(user.get('user_id', '')),
                f"Auto-NC por medicion NOK (measurement_id={measurement_id})",
                str(user.get('user_id', '')),
            ))

            # 3. Create production register: cuarentena
            db.execute_query("""
                INSERT INTO quality.production_registers (
                    of_id, register_type, stroke_number,
                    operator_id, result, notes, registered_by
                )
                VALUES (?, 'cuarentena', ?, ?, 'NOK', ?, ?)
            """, (
                data.of_id, data.stroke_number,
                data.operator_id or str(user.get('user_id', '')),
                f"Cuarentena auto por medicion NOK (measurement_id={measurement_id})",
                str(user.get('user_id', '')),
            ))

            response["alert"] = "NOK detectado: NC creada y lote en cuarentena"
            logger.info("Auto-NC created for NOK measurement %s on OF %s", measurement_id, data.of_id)
        except (KeyError, TypeError, IndexError, ValueError) as e:
            logger.debug("Auto-NC creation data error: %s", str(e))
            response["nc_warning"] = "Medicion NOK registrada (fallo dato en NC)"
        except Exception as e:
            logger.error("Auto-NC creation failed for measurement %s: %s", measurement_id, e)
            response["nc_warning"] = "Medicion NOK registrada pero fallo al crear NC automatica"

    return response

@router.get("/measurements/by-of/{of_id}")
@handle_api_error
@catch_api_errors
async def get_measurements_by_of(
    of_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "cm.")
    f"""All measurements for a manufacturing order."""
    sql_meas_by_of = (
        "SELECT cm.id, cm.plan_item_id, cm.of_id, cm.wo_id,"
        " cm.stroke_number, cm.sample_number,"
        " cm.measured_value, cm.result, cm.visual_result, cm.visual_notes,"
        " cm.x_bar, cm.r_value, cm.cp, cm.cpk,"
        " cm.operator_id, cm.measured_at, cm.source,"
        " cpi.characteristic AS item_name, cpi.char_type AS control_type"
        " FROM quality.control_measurements cm"
        " LEFT JOIN quality.control_plan_items cpi ON cpi.cpi_id = cm.plan_item_id"
        " WHERE cm.of_id = ? AND cm.is_active = 1"
        " AND " + rls_sql +
        " ORDER BY cm.measured_at DESC"
    )
    rows = db.execute_query(sql_meas_by_of, (of_id,) + tuple(rls_params))
    return [dict(r) for r in rows] if rows else []

@router.get("/measurements/spc/{plan_item_id}")
@handle_api_error
@catch_api_errors
async def get_spc_data(
    plan_item_id: int,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""SPC data for a control item."""
    sql_spc = (
        "SELECT item_id, item_code, item_name, control_type,"
        " nominal_spec, tolerance, is_critical,"
        " plan_code, plan_id,"
        " last_10_values, sample_count, avg_value, stdev_value,"
        " min_value, max_value, current_cp, current_cpk,"
        " last_measured_at, last_result,"
        " trend_direction, alert_level"
        " FROM quality.v_spc_realtime"
        " WHERE item_id = ?"
        " AND " + rls_sql
    )
    rows = db.execute_query(sql_spc, (plan_item_id,) + tuple(rls_params))
    if not rows:
        raise HTTPException(404, "No SPC data found for this item")
    return dict(rows[0])

# ═════════════════════════════════════════════════════════════════════════
# PRODUCTION REGISTERS ENDPOINTS
# ═════════════════════════════════════════════════════════════════════════

@router.post("/production-registers/", status_code=201)
@handle_api_error
@catch_api_errors
async def create_production_register(
    data: ProductionRegisterCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Record any production event."""
    if data.register_type not in _VALID_REGISTER_TYPES:
        raise HTTPException(400, f"Invalid register_type: {data.register_type}")
    if data.result and data.result not in _VALID_MEASUREMENT_RESULTS:
        raise HTTPException(400, f"Invalid result: {data.result}")

    register_json = json.dumps(data.register_data) if data.register_data else None

    rows = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO quality.production_registers (
            of_id, register_type, stroke_number,
            operator_id, machine_id, shift,
            register_data, result, notes, registered_by
        )
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, (
        data.of_id, data.register_type, data.stroke_number,
        data.operator_id, data.machine_id, data.shift,
        register_json, data.result, data.notes,
        str(user.get('user_id', '')),
    ))
    if rows:
        return {"id": str(rows[0]['id']), "register_type": data.register_type}
    raise HTTPException(500, "Failed to create register")

@router.get("/production-registers/by-of/{of_id}")
@handle_api_error
@catch_api_errors
async def get_registers_by_of(
    of_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""All registers for a manufacturing order (full timeline)."""
    sql_regs_by_of = (
        "SELECT id, of_id, register_type, stroke_number,"
        " operator_id, machine_id, shift,"
        " register_data, result,"
        " approved_by, approved_at,"
        " notes, registered_at, registered_by"
        " FROM quality.production_registers"
        " WHERE of_id = ? AND is_active = 1"
        " AND " + rls_sql +
        " ORDER BY registered_at ASC"
    )
    rows = db.execute_query(sql_regs_by_of, (of_id,) + tuple(rls_params))
    result = []
    for r in rows or []:
        item = dict(r)
        if item.get('register_data') and isinstance(item['register_data'], str):
            try:
                item['register_data'] = json.loads(item['register_data'])
            except (json.JSONDecodeError, TypeError) as e:
                logger.debug("DocChain JSON parse fallback: %s", e)
        result.append(item)
    return result

@router.get("/production-registers/by-of/{of_id}/summary")
@handle_api_error
@catch_api_errors
async def get_registers_summary(
    of_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Summary stats for registers of a manufacturing order."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    sql_regs_summary = (
        "SELECT"
        " register_type,"
        " COUNT(*) AS total,"
        " SUM(CASE WHEN result = 'OK' THEN 1 ELSE 0 END) AS ok_count,"
        " SUM(CASE WHEN result = 'NOK' THEN 1 ELSE 0 END) AS nok_count,"
        " SUM(CASE WHEN result = 'WARNING' THEN 1 ELSE 0 END) AS warning_count,"
        " MIN(registered_at) AS first_at,"
        " MAX(registered_at) AS last_at"
        " FROM quality.production_registers"
        " WHERE of_id = ? AND is_active = 1"
        " AND " + rls_sql +
        " GROUP BY register_type"
        " ORDER BY register_type"
    )
    rows = db.execute_query(sql_regs_summary, (of_id,) + tuple(rls_params))
    return [dict(r) for r in rows] if rows else []

# ═════════════════════════════════════════════════════════════════════════
# DOCUMENT CASCADE AUTOMATION (Migration 111)
# ═════════════════════════════════════════════════════════════════════════

class DocumentTypeDefinition(BaseModel):
    id: Optional[int] = None
    document_type: str
    display_name: str
    description: Optional[str] = None
    category: str
    auto_generate_from: Optional[str] = None
    cascade_level: int = 0
    header_fields: Optional[str] = None
    body_template: Optional[str] = None
    requires_approval: bool = False
    is_gate: bool = False
    generates_word: bool = False
    is_active: bool = True

class DocumentTypeUpdate(BaseModel):
    display_name: Optional[str] = None
    description: Optional[str] = None
    auto_generate_from: Optional[str] = None
    cascade_level: Optional[int] = None
    header_fields: Optional[str] = None
    body_template: Optional[str] = None
    requires_approval: Optional[bool] = None
    is_gate: Optional[bool] = None
    generates_word: Optional[bool] = None
    is_active: Optional[bool] = None

@router.put("/document-chain/types/{type_id}")
@handle_api_error
@catch_api_errors
async def update_document_type(
    type_id: int,
    data: DocumentTypeUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission(4)),
):
    """Update a document type definition (L4+)."""
    updates: list = []
    params: list = []

    if data.display_name is not None:
        updates.append("display_name = ?"); params.append(data.display_name)
    if data.description is not None:
        updates.append("description = ?"); params.append(data.description)
    if data.auto_generate_from is not None:
        updates.append("auto_generate_from = ?"); params.append(data.auto_generate_from if data.auto_generate_from else None)
    if data.cascade_level is not None:
        updates.append("cascade_level = ?"); params.append(data.cascade_level)
    if data.header_fields is not None:
        updates.append("header_fields = ?"); params.append(data.header_fields)
    if data.body_template is not None:
        updates.append("body_template = ?"); params.append(data.body_template)
    if data.requires_approval is not None:
        updates.append("requires_approval = ?"); params.append(1 if data.requires_approval else 0)
    if data.is_gate is not None:
        updates.append("is_gate = ?"); params.append(1 if data.is_gate else 0)
    if data.generates_word is not None:
        updates.append("generates_word = ?"); params.append(1 if data.generates_word else 0)
    if data.is_active is not None:
        updates.append("is_active = ?"); params.append(1 if data.is_active else 0)

    if not updates:
        raise HTTPException(400, "No fields to update")

    params.append(type_id)
    db.execute_query(
        f"UPDATE quality.document_type_definitions SET {', '.join(updates)} WHERE id = ?",
        tuple(params)
    )
    return {"message": "Document type updated"}

@router.post("/document-chain/generate-ot-cascade/{wo_id}", status_code=201)
@handle_api_error
@catch_api_errors
async def generate_ot_cascade(
    wo_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Generate full document cascade for a Work Order."""
    user_id = str(user.get('user_id', '')) or None
    try:
        rows = db.execute_query(
            "EXEC quality.sp_generate_ot_cascade @wo_id=?, @created_by=?",
            (wo_id, user_id)
        )
        result = [dict(r) for r in rows] if rows else []
        return {"message": f"OT cascade generated: {len(result)} documents", "documents": result}
    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("OT cascade generation data error: %s", str(e))
        raise HTTPException(400, "Error al generar cascada OT: datos inválidos")
    except Exception as e:
        logger.exception("Failed to generate OT cascade for %s", wo_id)
        raise HTTPException(500, "Error interno al generar cascada OT")

@router.post("/document-chain/generate-of-cascade/{of_id}", status_code=201)
@handle_api_error
@catch_api_errors
async def generate_of_cascade(
    of_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Generate full document cascade for a Manufacturing Order."""
    user_id = str(user.get('user_id', '')) or None
    try:
        rows = db.execute_query(
            "EXEC quality.sp_generate_of_cascade @of_id=?, @created_by=?",
            (of_id, user_id)
        )
        result = [dict(r) for r in rows] if rows else []
        return {"message": f"OF cascade generated: {len(result)} documents", "documents": result}
    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("OF cascade generation data error: %s", str(e))
        raise HTTPException(400, "Error al generar cascada OF: datos inválidos")
    except Exception as e:
        logger.exception("Failed to generate OF cascade for %s", of_id)
        raise HTTPException(500, "Error interno al generar cascada OF")

@router.post("/document-chain/generate-children/{doc_id}", status_code=201)
@handle_api_error
@catch_api_errors
async def generate_children(
    doc_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Generate children for any document in the chain."""
    user_id = str(user.get('user_id', '')) or None
    try:
        rows = db.execute_query(
            "EXEC quality.sp_cascade_generate_children @parent_chain_id=?, @created_by=?",
            (doc_id, user_id)
        )
        if rows:
            count = rows[0].get('children_created', 0)
            return {"message": f"Generated {count} child documents", "children_created": count}
        return {"message": "No children generated", "children_created": 0}
    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("Children generation data error: %s", str(e))
        raise HTTPException(400, "Error al generar documentos hijos: datos inválidos")
    except Exception as e:
        logger.exception("Failed to generate children for %s", doc_id)
        raise HTTPException(500, "Error interno al generar documentos hijos")

@router.get("/document-chain/cascade-preview/{doc_id}")
@handle_api_error
@catch_api_errors
async def cascade_preview(
    doc_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Preview what children would be generated (dry run)."""
    doc = db.execute_query(
        "SELECT document_type, body_data FROM quality.document_chain WHERE id = ? AND is_active = 1",
        (doc_id,)
    )
    if not doc:
        raise HTTPException(404, "Document not found")

    parent_type = doc[0]['document_type']
    body_data = doc[0].get('body_data', '') or ''

    sql_children_preview = (
        "SELECT document_type, display_name, cascade_level, category,"
        " requires_approval, is_gate, generates_word"
        " FROM quality.document_type_definitions"
        " WHERE auto_generate_from = ? AND is_active = 1"
        " AND " + rls_sql +
        " ORDER BY cascade_level, document_type"
    )
    children = db.execute_query(sql_children_preview, (parent_type,) + tuple(rls_params))

    result = []
    for c in (children or []):
        item = dict(c)
        if item['document_type'] == 'pedido_subcontratacion':
            item['condition'] = 'Solo si hay fases subcontratadas'
            item['will_generate'] = '"is_subcontracted":1' in body_data
        elif item['document_type'] == 'programa_cnc':
            item['condition'] = 'Solo si hay fases CNC'
            item['will_generate'] = any(t in body_data for t in ['"phase_type":"cnc"', '"phase_type":"fresado"', '"phase_type":"erosion"'])
        else:
            item['condition'] = None
            item['will_generate'] = True
        result.append(item)

    return {"parent_type": parent_type, "potential_children": result}

@router.post("/document-chain/close-ot/{wo_id}")
@handle_api_error
@catch_api_errors
async def close_ot_cascade(
    wo_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_permission(3)),
):
    """Close OT and generate final documents (informe_costes_ot, dossier_troquel)."""
    user_id = str(user.get('user_id', ''))

    root = db.execute_query("""
        SELECT id, chain_root_id FROM quality.document_chain
        WHERE wo_id = ? AND document_type IN ('ot_mecanizado','ot_mantenimiento')
        AND chain_level = 0 AND is_active = 1
    """, (wo_id,))

    if not root:
        raise HTTPException(404, "No cascade found for this WO")

    root_id = str(root[0]['id'])

    wo_data = db.execute_query("""
        SELECT total_labor_hours, total_parts_cost, total_cost, actual_cost_eur
        FROM maintenance.work_orders WHERE id = ?
    """, (wo_id,))

    cost_data: dict = {}
    if wo_data:
        w = wo_data[0]
        cost_data = {
            "horas_mano_obra": float(w.get('total_labor_hours') or 0),
            "material_eur": float(w.get('total_parts_cost') or 0),
            "total_eur": float(w.get('total_cost') or w.get('actual_cost_eur') or 0),
        }

    existing_cost = db.execute_query("""
        SELECT id FROM quality.document_chain
        WHERE chain_root_id = ? AND document_type = 'informe_costes_ot' AND is_active = 1
    """, (root_id,))

    if existing_cost:
        db.execute_query("""
            UPDATE quality.document_chain
            SET body_data = ?, status = 'activo', modified_at = SYSUTCDATETIME(), modified_by = ?
            WHERE id = ?
        """, (json.dumps(cost_data), user_id, str(existing_cost[0]['id'])))

    db.execute_query("""
        UPDATE quality.document_chain
        SET status = 'cerrado', modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ?
    """, (user_id, root_id))

    return {"message": "OT closed", "cost_data": cost_data}

@router.put("/document-chain/{doc_id}/status")
@handle_api_error
@catch_api_errors
async def update_document_status(
    doc_id: UUID,
    status: str = Query(...),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Update document status (borrador -> activo -> aprobado -> cerrado)."""
    if status not in _VALID_DOC_STATUSES:
        raise HTTPException(400, f"Invalid status: {status}")

    user_id = str(user.get('user_id', ''))
    update_sql = "status = ?, modified_at = SYSUTCDATETIME(), modified_by = ?"
    update_params: list = [status, user_id]

    if status == 'aprobado':
        update_sql += ", approved_by = ?, approved_at = SYSUTCDATETIME()"
        update_params.append(user_id)

    update_params.append(doc_id)
    db.execute_query(
        f"UPDATE quality.document_chain SET {update_sql} WHERE id = ? AND is_active = 1",
        tuple(update_params)
    )
    return {"message": f"Document status updated to {status}"}
