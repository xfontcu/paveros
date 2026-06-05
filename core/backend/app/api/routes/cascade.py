"""Rutas API para Cascada Documental Completa (5.5 niveles) - PaverBD
Nivel 0: OT Mecanizado / OT Mantenimiento
Nivel 1: OF Produccion / Hoja Ruta / Pedidos
Nivel 2: Ingenieria (Pautas, AMFE, CNC, Banda)
Nivel 3: Produccion (Registros, Mediciones, Gates)
Nivel 4: Calidad (Certificados, NC, 8D)
Nivel 4.5: Comercial (Albaranes, Facturas, Rentabilidad)

Complementa document_chain.py con: entity-based queries, quality gates,
press clearance GO/NO-GO, full traceability, initial series."""
import logging
import json
from typing import Optional, List
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.pagination import PaginationParams, get_pagination, paginate_query, paginated_response
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Validation constants ─────────────────────────────────────────────────
_VALID_ENTITY_TYPES = {'wo', 'of', 'die', 'product', 'customer', 'machine'}
_VALID_GATE_STATUSES = {'pending', 'passed', 'failed', 'overridden', 'blocked'}

# ── Pydantic Schemas ─────────────────────────────────────────────────────

class GatePassRequest(BaseModel):
    evidence: Optional[str] = None
    notes: Optional[str] = None

class GateOverrideRequest(BaseModel):
    reason: str = Field(..., min_length=10, max_length=1000)
    notes: Optional[str] = None

class DocumentApproveRequest(BaseModel):
    notes: Optional[str] = None

class ControlPlanCharacteristicCreate(BaseModel):
    item_number: int
    operation_name: Optional[str] = None
    characteristic: str = Field(..., min_length=1, max_length=200)
    char_type: str
    specification: Optional[str] = None
    tolerance: Optional[str] = None
    measurement_method: Optional[str] = None
    sample_size: Optional[str] = None
    sample_frequency: Optional[str] = None
    control_method: Optional[str] = None
    reaction_plan: Optional[str] = None
    is_critical: bool = False
    is_significant: bool = False

class MeasurementRecord(BaseModel):
    plan_item_id: int
    of_id: Optional[str] = None
    document_chain_id: Optional[str] = None
    stroke_number: Optional[int] = None
    sample_number: Optional[int] = None
    measured_value: Optional[float] = None
    result: str
    visual_result: Optional[bool] = None
    visual_notes: Optional[str] = None
    operator_id: Optional[str] = None
    source: str = 'kiosco'

class InitialSeriesRequest(BaseModel):
    plan_item_id: int
    pieces: List[float] = Field(..., min_length=1, max_length=25,
                                description="Measured values for each piece")
    operator_id: Optional[str] = None
    source: str = 'kiosco'

class ProductionRegisterRecord(BaseModel):
    of_id: str
    register_type: str
    stroke_number: Optional[int] = None
    operator_id: Optional[str] = None
    machine_id: Optional[str] = None
    shift: Optional[str] = None
    register_data: Optional[dict] = None
    result: Optional[str] = None
    notes: Optional[str] = None

class CascadeDocumentCreate(BaseModel):
    document_code: str = Field(..., min_length=1, max_length=30)
    document_type: str
    title: str = Field(..., min_length=1, max_length=300)
    description: Optional[str] = None
    parent_id: Optional[str] = None
    chain_level: int = 0
    wo_id: Optional[str] = None
    of_id: Optional[str] = None
    die_id: Optional[str] = None
    product_id: Optional[str] = None
    customer_id: Optional[str] = None
    operator_id: Optional[str] = None
    machine_id: Optional[str] = None
    material_id: Optional[str] = None
    body_data: Optional[dict] = None
    status: str = 'borrador'

# ── Helper ───────────────────────────────────────────────────────────────

@catch_api_errors
def _entity_column(entity_type: str) -> str:
    """Map entity_type to the FK column in quality.document_chain."""
    mapping = {
        'wo': 'wo_id',
        'of': 'of_id',
        'die': 'die_id',
        'product': 'product_id',
        'customer': 'customer_id',
        'machine': 'machine_id',
    }
    col = mapping.get(entity_type)
    if not col:
        raise HTTPException(400, f"Invalid entity_type: {entity_type}. "
                                 f"Valid: {', '.join(sorted(_VALID_ENTITY_TYPES))}")
    return col

@catch_api_errors
def _parse_json_fields(row: dict, fields: tuple = ('header_snapshot', 'body_data')) -> dict:
    """Parse JSON string fields in a row dict."""
    for jf in fields:
        val = row.get(jf)
        if val and isinstance(val, str):
            try:
                row[jf] = json.loads(val)
            except (json.JSONDecodeError, TypeError):
                pass
    return row

# ═════════════════════════════════════════════════════════════════════════
# 1-6  CASCADE CORE
# ═════════════════════════════════════════════════════════════════════════

@router.get("/cascade/chain/{entity_type}/{entity_id}")
@handle_api_error
@catch_api_errors
async def get_cascade_chain(
    entity_type: str,
    entity_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Get full document chain for a WO/OF/die/product/customer/machine.
    Returns hierarchical tree with parent/child relationships."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dc.")
    col = _entity_column(entity_type)

    sql_full_tree = (
        "WITH roots AS ("
        " SELECT DISTINCT chain_root_id"
        " FROM quality.document_chain"
        " WHERE " + col + " = ? AND is_active = 1"
        "),"
        " full_tree AS ("
        " SELECT dc.id, dc.document_code, dc.document_type, dc.title,"
        " dc.description, dc.status, dc.parent_id, dc.chain_root_id,"
        " dc.chain_level, dc.chain_position,"
        " dc.wo_id, dc.of_id, dc.die_id, dc.product_id,"
        " dc.customer_id, dc.operator_id, dc.machine_id,"
        " dc.header_snapshot, dc.body_data,"
        " dc.revision, dc.approved_by, dc.approved_at,"
        " dc.created_at, dc.created_by"
        " FROM quality.document_chain dc"
        " INNER JOIN roots r ON dc.chain_root_id = r.chain_root_id"
        " WHERE dc.is_active = 1"
        ")"
        " SELECT * FROM full_tree"
        " AND " + rls_sql +
        " ORDER BY chain_root_id, chain_level, chain_position"
    )
    rows = db.execute_query(sql_full_tree, (entity_id,) + tuple(rls_params))

    if not rows:
        return {"entity_type": entity_type, "entity_id": entity_id,
                "total": 0, "documents": []}

    result = [_parse_json_fields(dict(r)) for r in rows]
    return {
        "entity_type": entity_type,
        "entity_id": entity_id,
        "total": len(result),
        "documents": result,
    }

@router.get("/cascade/document/{doc_id}")
@handle_api_error
@catch_api_errors
async def get_cascade_document(
    doc_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Get single document with header, body, and direct children."""
    sql_doc = (
        "SELECT id, document_code, document_type, title, description,"
        " parent_id, chain_root_id, chain_level, chain_position,"
        " wo_id, of_id, die_id, component_id, machine_id,"
        " product_id, customer_id, operator_id, material_id,"
        " header_snapshot, body_data, status,"
        " approved_by, approved_at,"
        " revision, is_active, created_at, created_by, modified_at, modified_by"
        " FROM quality.document_chain"
        " WHERE id = ? AND is_active = 1"
        " AND " + rls_sql
    )
    doc_rows = db.execute_query(sql_doc, (doc_id,) + tuple(rls_params))
    if not doc_rows:
        raise HTTPException(404, "Document not found")

    doc = _parse_json_fields(dict(doc_rows[0]))

    # Fetch direct children
    sql_children = (
        "SELECT id, document_code, document_type, title, status,"
        " chain_level, chain_position, revision, created_at"
        " FROM quality.document_chain"
        " WHERE parent_id = ? AND is_active = 1"
        " AND " + rls_sql +
        " ORDER BY chain_position"
    )
    children = db.execute_query(sql_children, (doc_id,) + tuple(rls_params))
    doc['children'] = [dict(c) for c in children] if children else []

    # Fetch parent info if exists
    if doc.get('parent_id'):
        sql_parent = (
            "SELECT id, document_code, document_type, title, status"
            " FROM quality.document_chain"
            " WHERE id = ? AND is_active = 1"
            " AND " + rls_sql
        )
        parent = db.execute_query(sql_parent, (str(doc['parent_id']),) + tuple(rls_params))
        doc['parent'] = dict(parent[0]) if parent else None
    else:
        doc['parent'] = None

    return doc

@router.post("/cascade/document", status_code=201)
@handle_api_error
@catch_api_errors
async def create_cascade_document(
    data: CascadeDocumentCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Create a new document in the cascade chain.
    Auto-fills header_snapshot from BD context (WO/OF/die/product)."""
    user_id = str(current_user.get('user_id', ''))

    # Auto-build header from BD entities
    header = {}
    if data.wo_id:
        wo = db.execute_query(
            "SELECT wo_number, description, maintenance_type, priority "
            "FROM maintenance.work_orders WHERE id = ?", (data.wo_id,))
        if wo:
            header['work_order'] = dict(wo[0])
    if data.of_id:
        of = db.execute_query(
            "SELECT order_number, die_id, product_id, quantity, status "
            "FROM production.production_orders WHERE id = ?", (data.of_id,))
        if of:
            header['manufacturing_order'] = dict(of[0])
    if data.die_id:
        die = db.execute_query(
            "SELECT die_code, description, status "
            "FROM engineering.dies WHERE id = ?", (data.die_id,))
        if die:
            header['die'] = dict(die[0])
    if data.product_id:
        prod = db.execute_query(
            "SELECT product_code, product_name, material_type "
            "FROM engineering.products WHERE id = ?", (data.product_id,))
        if prod:
            header['product'] = dict(prod[0])
    if data.customer_id:
        cust = db.execute_query(
            "SELECT customer_code, customer_name "
            "FROM engineering.customers WHERE id = ?", (data.customer_id,))
        if cust:
            header['customer'] = dict(cust[0])

    header_json = json.dumps(header) if header else None
    body_json = json.dumps(data.body_data) if data.body_data else None

    # Resolve chain_root_id from parent
    chain_root_id = None
    chain_level = data.chain_level
    if data.parent_id:
        parent = db.execute_query(
            "SELECT chain_root_id, chain_level FROM quality.document_chain WHERE id = ?",
            (data.parent_id,))
        if not parent:
            raise HTTPException(400, "Parent document not found")
        chain_root_id = str(parent[0]['chain_root_id'])
        if chain_level == 0:
            chain_level = (parent[0].get('chain_level') or 0) + 1

    # Determine chain_position
    if data.parent_id:
        pos_row = db.execute_query(
            "SELECT ISNULL(MAX(chain_position), 0) + 1 AS next_pos "
            "FROM quality.document_chain WHERE parent_id = ? AND is_active = 1",
            (data.parent_id,))
        chain_position = pos_row[0]['next_pos'] if pos_row else 1
    else:
        chain_position = 1

    is_root = data.parent_id is None

    if is_root:
        rows = db.execute_query("""
            DECLARE @new_id UNIQUEIDENTIFIER = NEWID();
            INSERT INTO quality.document_chain (
                id, document_code, document_type, title, description,
                parent_id, chain_root_id, chain_level, chain_position,
                wo_id, of_id, die_id, product_id, customer_id,
                operator_id, machine_id, material_id,
                header_snapshot, body_data, status, created_by
            )
            VALUES (
                @new_id, ?, ?, ?, ?,
                NULL, @new_id, ?, ?,
                ?, ?, ?, ?, ?,
                ?, ?, ?,
                ?, ?, ?, ?
            );
            SELECT @new_id AS id;
        """, (
            data.document_code, data.document_type, data.title, data.description,
            chain_level, chain_position,
            data.wo_id, data.of_id, data.die_id, data.product_id, data.customer_id,
            data.operator_id, data.machine_id, data.material_id,
            header_json, body_json, data.status, user_id,
        ))
    else:
        rows = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO quality.document_chain (
                document_code, document_type, title, description,
                parent_id, chain_root_id, chain_level, chain_position,
                wo_id, of_id, die_id, product_id, customer_id,
                operator_id, machine_id, material_id,
                header_snapshot, body_data, status, created_by
            )
            OUTPUT INSERTED.id INTO @tmp
            VALUES (
                ?, ?, ?, ?,
                ?, ?, ?, ?,
                ?, ?, ?, ?, ?,
                ?, ?, ?,
                ?, ?, ?, ?
            )
                    SELECT id FROM @tmp;
        """, (
            data.document_code, data.document_type, data.title, data.description,
            data.parent_id, chain_root_id, chain_level, chain_position,
            data.wo_id, data.of_id, data.die_id, data.product_id, data.customer_id,
            data.operator_id, data.machine_id, data.material_id,
            header_json, body_json, data.status, user_id,
        ))

    if rows:
        new_id = str(rows[0]['id'])
        return {"id": new_id, "document_code": data.document_code,
                "chain_level": chain_level, "header_auto_filled": bool(header)}
    raise HTTPException(500, "Failed to create document")

@router.put("/cascade/document/{doc_id}/approve")
@handle_api_error
@catch_api_errors
async def approve_cascade_document(
    doc_id: str,
    data: DocumentApproveRequest = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission(3)),
):
    """Approve a document in the cascade (sets approved_by/at, status='aprobado').
    Requires security_level >= 3."""
    user_id = str(current_user.get('user_id', ''))

    doc = db.execute_query(
        "SELECT status FROM quality.document_chain WHERE id = ? AND is_active = 1",
        (doc_id,))
    if not doc:
        raise HTTPException(404, "Document not found")
    if doc[0]['status'] == 'aprobado':
        raise HTTPException(400, "Document is already approved")
    if doc[0]['status'] == 'anulado':
        raise HTTPException(400, "Cannot approve an annulled document")

    notes_text = data.notes if data and data.notes else None
    db.execute_query("""
        UPDATE quality.document_chain
        SET status = 'aprobado',
            approved_by = ?,
            approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(),
            modified_by = ?
        WHERE id = ? AND is_active = 1
    """, (user_id, user_id, doc_id))

    # If there is a gate associated with this document type, try to pass it
    try:
        db.execute_query("""
            UPDATE quality.quality_gates
            SET status = 'passed',
                evaluated_by = ?,
                evaluated_at = SYSUTCDATETIME(),
                evidence = ?
            WHERE entity_id = (
                SELECT COALESCE(of_id, wo_id) FROM quality.document_chain WHERE id = ?
            )
            AND gate_code = (
                SELECT UPPER(document_type) FROM quality.document_chain WHERE id = ?
            )
            AND status = 'pending'
        """, (user_id, notes_text, doc_id, doc_id))
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Gate auto-pass on approval skipped: data error")
    except Exception as e:
        logger.exception("Gate auto-pass on approval unexpected error")

    return {"message": "Document approved", "doc_id": doc_id}

@router.get("/cascade/types")
@handle_api_error
@catch_api_errors
async def list_cascade_types(
    category: Optional[str] = Query(None),
    cascade_level: Optional[int] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """List all document_type_definitions with cascade metadata."""
    query = """
        SELECT id, document_type, display_name, description, category,
               auto_generate_from, cascade_level,
               header_fields, body_template,
               requires_approval, is_gate, generates_word,
               is_active, created_at
        FROM quality.document_type_definitions
        WHERE is_active = 1
    """
    params: list = []
    if category:
        query += " AND category = ?"
        params.append(category)
    if cascade_level is not None:
        query += " AND cascade_level = ?"
        params.append(cascade_level)
    query += " ORDER BY cascade_level, category, document_type"

    rows = db.execute_query(query, tuple(params) if params else None)
    result = []
    for r in (rows or []):
        item = _parse_json_fields(dict(r), ('header_fields', 'body_template'))
        result.append(item)
    return result

@router.get("/cascade/progress/{entity_type}/{entity_id}")
@handle_api_error
@catch_api_errors
async def get_cascade_progress(
    entity_type: str,
    entity_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Cascade completion progress: total/completed/pending/gates for an entity."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    col = _entity_column(entity_type)

    # Document stats
    sql_doc_stats = (
        "SELECT"
        " COUNT(*) AS total_documents,"
        " SUM(CASE WHEN status = 'aprobado' THEN 1 ELSE 0 END) AS approved,"
        " SUM(CASE WHEN status = 'borrador' THEN 1 ELSE 0 END) AS draft,"
        " SUM(CASE WHEN status = 'activo' THEN 1 ELSE 0 END) AS active,"
        " SUM(CASE WHEN status = 'cerrado' THEN 1 ELSE 0 END) AS closed,"
        " SUM(CASE WHEN status = 'anulado' THEN 1 ELSE 0 END) AS annulled,"
        " COUNT(DISTINCT chain_root_id) AS chain_count,"
        " MAX(chain_level) AS max_depth"
        " FROM quality.document_chain"
        " WHERE " + col + " = ? AND is_active = 1"
        " AND " + rls_sql
    )
    doc_stats = db.execute_query(sql_doc_stats, (entity_id,) + tuple(rls_params))

    stats = dict(doc_stats[0]) if doc_stats else {}

    # Gate stats (if quality_gates table exists)
    gate_stats = {}
    try:
        sql_gates = (
            "SELECT"
            " COUNT(*) AS total_gates,"
            " SUM(CASE WHEN status = 'passed' THEN 1 ELSE 0 END) AS passed,"
            " SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END) AS pending,"
            " SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END) AS failed,"
            " SUM(CASE WHEN status = 'blocked' THEN 1 ELSE 0 END) AS blocked,"
            " SUM(CASE WHEN status = 'overridden' THEN 1 ELSE 0 END) AS overridden,"
            " SUM(CASE WHEN required_for_production = 1 AND status NOT IN ('passed', 'overridden')"
            " THEN 1 ELSE 0 END) AS blocking_production"
            " FROM quality.quality_gates"
            " WHERE entity_type = ? AND entity_id = ?"
            " AND " + rls_sql
        )
        gates = db.execute_query(sql_gates, (entity_type, entity_id) + tuple(rls_params))
        if gates:
            gate_stats = dict(gates[0])
    except (KeyError, IndexError, ValueError):
        logger.debug("quality_gates query skipped: data error")
    except Exception as e:
        logger.exception("quality_gates query unexpected error")

    # By cascade_level breakdown
    level_breakdown = []
    try:
        sql_levels = (
            "SELECT chain_level,"
            " COUNT(*) AS total,"
            " SUM(CASE WHEN status = 'aprobado' THEN 1 ELSE 0 END) AS approved"
            " FROM quality.document_chain"
            " WHERE " + col + " = ? AND is_active = 1"
            " AND " + rls_sql +
            " GROUP BY chain_level"
            " ORDER BY chain_level"
        )
        levels = db.execute_query(sql_levels, (entity_id,) + tuple(rls_params))
        level_breakdown = [dict(l) for l in levels] if levels else []
    except (KeyError, IndexError, ValueError):
        logger.debug("Level breakdown skipped: data error")
    except Exception as e:
        logger.exception("Level breakdown unexpected error")

    total = stats.get('total_documents', 0) or 0
    approved = stats.get('approved', 0) or 0
    completion_pct = round((approved / total * 100), 1) if total > 0 else 0.0

    return {
        "entity_type": entity_type,
        "entity_id": entity_id,
        "completion_pct": completion_pct,
        "documents": stats,
        "gates": gate_stats,
        "by_level": level_breakdown,
    }

# ═════════════════════════════════════════════════════════════════════════
# 7-11  QUALITY GATES
# ═════════════════════════════════════════════════════════════════════════

@router.get("/cascade/gates/{entity_type}/{entity_id}")
@handle_api_error
@catch_api_errors
async def get_entity_gates(
    entity_type: str,
    entity_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Get all quality gates for an entity (OF/WO/die)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    if entity_type not in _VALID_ENTITY_TYPES:
        raise HTTPException(400, f"Invalid entity_type: {entity_type}")

    sql_entity_gates = (
        "SELECT id, entity_type, entity_id, gate_code, gate_name,"
        " status, required_for_production,"
        " evaluated_by, evaluated_at, evidence,"
        " override_by, override_at, override_reason,"
        " created_at"
        " FROM quality.quality_gates"
        " WHERE entity_type = ? AND entity_id = ?"
        " AND " + rls_sql +
        " ORDER BY created_at"
    )
    rows = db.execute_query(sql_entity_gates, (entity_type, entity_id) + tuple(rls_params))
    return [dict(r) for r in rows] if rows else []

@router.post("/cascade/gates/{entity_type}/{entity_id}/evaluate")
@handle_api_error
@catch_api_errors
async def evaluate_entity_gates(
    entity_type: str,
    entity_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Evaluate all gates for an entity.
    Checks document approvals, measurements, control plans, etc."""
    if entity_type not in _VALID_ENTITY_TYPES:
        raise HTTPException(400, f"Invalid entity_type: {entity_type}")

    user_id = str(current_user.get('user_id', ''))

    # Try calling SP first
    try:
        sp_result = db.execute_query(
            "EXEC quality.sp_evaluate_gates @entity_type=?, @entity_id=?, @evaluated_by=?",
            (entity_type, entity_id, user_id))
        if sp_result:
            return {"message": "Gates evaluated via SP", "results": [dict(r) for r in sp_result]}
    except (KeyError, IndexError, ValueError):
        logger.debug("sp_evaluate_gates data error, using inline logic")
    except Exception as e:
        logger.debug("sp_evaluate_gates unavailable, using inline logic")

    # Inline gate evaluation
    col = _entity_column(entity_type)
    results = []

    gates = db.execute_query("""
        SELECT id, gate_code, status, required_for_production
        FROM quality.quality_gates
        WHERE entity_type = ? AND entity_id = ? AND status = 'pending'
    """, (entity_type, entity_id))

    for gate in (gates or []):
        gate_code = gate['gate_code']
        gate_id = gate['id']
        new_status = 'pending'

        # Check if corresponding document is approved
        sql_doc_check = (
            "SELECT COUNT(*) AS cnt"
            " FROM quality.document_chain"
            " WHERE " + col + " = ? AND UPPER(document_type) = ? AND status = 'aprobado' AND is_active = 1"
        )
        doc_check = db.execute_query(sql_doc_check, (entity_id, gate_code))

        if doc_check and doc_check[0]['cnt'] > 0:
            new_status = 'passed'
            db.execute_query("""
                UPDATE quality.quality_gates
                SET status = 'passed', evaluated_by = ?, evaluated_at = SYSUTCDATETIME()
                WHERE id = ?
            """, (user_id, gate_id))

        results.append({
            "gate_id": gate_id,
            "gate_code": gate_code,
            "previous_status": 'pending',
            "new_status": new_status,
        })

    return {"message": f"Evaluated {len(results)} gates", "results": results}

@router.post("/cascade/gates/{gate_id}/pass")
@handle_api_error
@catch_api_errors
async def pass_gate(
    gate_id: str,
    data: GatePassRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission(3)),
):
    """Manually pass a gate (with optional evidence). Requires L3+."""
    user_id = str(current_user.get('user_id', ''))

    gate = db.execute_query(
        "SELECT status FROM quality.quality_gates WHERE id = ?", (gate_id,))
    if not gate:
        raise HTTPException(404, "Gate not found")
    if gate[0]['status'] in ('passed', 'overridden'):
        raise HTTPException(400, f"Gate already {gate[0]['status']}")

    db.execute_query("""
        UPDATE quality.quality_gates
        SET status = 'passed',
            evaluated_by = ?,
            evaluated_at = SYSUTCDATETIME(),
            evidence = ?
        WHERE id = ?
    """, (user_id, data.evidence, gate_id))
    return {"message": "Gate passed", "gate_id": gate_id}

@router.post("/cascade/gates/{gate_id}/override")
@handle_api_error
@catch_api_errors
async def override_gate(
    gate_id: str,
    data: GateOverrideRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission(4)),
):
    """Override a blocked/failed gate. Requires L4+ and a mandatory reason."""
    user_id = str(current_user.get('user_id', ''))

    gate = db.execute_query(
        "SELECT status, gate_code, entity_type, entity_id "
        "FROM quality.quality_gates WHERE id = ?", (gate_id,))
    if not gate:
        raise HTTPException(404, "Gate not found")
    if gate[0]['status'] == 'passed':
        raise HTTPException(400, "Gate is already passed, no override needed")

    db.execute_query("""
        UPDATE quality.quality_gates
        SET status = 'overridden',
            override_by = ?,
            override_at = SYSUTCDATETIME(),
            override_reason = ?
        WHERE id = ?
    """, (user_id, data.reason, gate_id))

    # Log override event via event bus if available
    try:
        db.execute_query("""
            EXEC nexus.sp_emit_event_safe
                @event_type = 'gate_override',
                @source_schema = 'quality',
                @source_table = 'quality_gates',
                @source_id = ?,
                @payload = ?
        """, (gate_id, json.dumps({
            "gate_code": gate[0]['gate_code'],
            "entity_type": gate[0]['entity_type'],
            "entity_id": str(gate[0]['entity_id']),
            "overridden_by": user_id,
            "reason": data.reason,
        })))
    except (KeyError, IndexError, ValueError, TypeError):
        logger.debug("Event emission for gate override skipped: data error")
    except Exception as e:
        logger.debug("Event emission for gate override skipped: unexpected error")

    return {"message": "Gate overridden", "gate_id": gate_id,
            "warning": "This override is audited and traceable"}

@router.get("/cascade/gates/press-clearance/{of_id}")
@handle_api_error
@catch_api_errors
async def get_press_clearance(
    of_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Check if a Manufacturing Order is cleared for production (GO/NO-GO).
    Evaluates: PAUTA_APROBADA, SERIE_INICIAL_OK, MAQUINA_ASIGNADA, TROQUEL_OK."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    # Try SP first
    try:
        sp_result = db.execute_query(
            "EXEC quality.sp_press_clearance @of_id=?", (of_id,))
        if sp_result:
            row = dict(sp_result[0])
            return row
    except (KeyError, IndexError, ValueError):
        logger.debug("sp_press_clearance data error, using inline")
    except Exception as e:
        logger.debug("sp_press_clearance unavailable, using inline")

    # Inline press clearance check
    checks = {}

    # 1. Control plan approved?
    sql_cp = (
        "SELECT COUNT(*) AS cnt FROM quality.control_plans"
        " WHERE product_id = (SELECT product_id FROM production.production_orders WHERE id = ?)"
        " AND status = 'aprobada' AND is_active = 1"
        " AND " + rls_sql
    )
    cp = db.execute_query(sql_cp, (of_id,) + tuple(rls_params))
    checks['pauta_aprobada'] = bool(cp and cp[0]['cnt'] > 0)

    # 2. Initial series OK?
    sql_series = (
        "SELECT COUNT(*) AS cnt FROM quality.production_registers"
        " WHERE of_id = ? AND register_type = 'aprobacion_serie'"
        " AND result = 'OK' AND is_active = 1"
        " AND " + rls_sql
    )
    series = db.execute_query(sql_series, (of_id,) + tuple(rls_params))
    checks['serie_inicial_ok'] = bool(series and series[0]['cnt'] > 0)

    # 3. Machine assigned?
    sql_machine = (
        "SELECT machine_id FROM production.production_orders WHERE id = ?"
        " AND " + rls_sql
    )
    machine = db.execute_query(sql_machine, (of_id,) + tuple(rls_params))
    checks['maquina_asignada'] = bool(machine and machine[0].get('machine_id'))

    # 4. Die OK?
    sql_die = (
        "SELECT d.status FROM engineering.dies d"
        " INNER JOIN production.production_orders po ON po.die_id = d.id"
        " WHERE po.id = ?"
        " AND " + rls_sql
    )
    die = db.execute_query(sql_die, (of_id,) + tuple(rls_params))
    checks['troquel_ok'] = bool(die and die[0].get('status') in ('active', 'activo', 'disponible'))

    # 5. Gate check from quality_gates
    blocking = 0
    try:
        sql_gate_block = (
            "SELECT COUNT(*) AS cnt FROM quality.quality_gates"
            " WHERE entity_type = 'of' AND entity_id = ?"
            " AND required_for_production = 1"
            " AND status NOT IN ('passed', 'overridden')"
            " AND " + rls_sql
        )
        gate_block = db.execute_query(sql_gate_block, (of_id,) + tuple(rls_params))
        blocking = gate_block[0]['cnt'] if gate_block else 0
    except (KeyError, IndexError, ValueError):
        logger.debug("Gate block query data error")
        blocking = 0
    except Exception as e:
        logger.exception("Gate block query unexpected error")
        blocking = 0
    checks['gates_blocking'] = blocking

    all_passed = all([
        checks['pauta_aprobada'],
        checks['serie_inicial_ok'],
        checks['maquina_asignada'],
        checks['troquel_ok'],
        checks['gates_blocking'] == 0,
    ])

    return {
        "of_id": of_id,
        "clearance": "GO" if all_passed else "NO-GO",
        "checks": checks,
        "can_start_production": all_passed,
    }

# ═════════════════════════════════════════════════════════════════════════
# 12-15  CONTROL PLANS (cascade-level)
# ═════════════════════════════════════════════════════════════════════════

@router.get("/cascade/control-plans/{plan_id}")
@handle_api_error
@catch_api_errors
async def get_control_plan_with_characteristics(
    plan_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "cpi.")
    f"""Get control plan with all characteristics (items)."""
    sql_plan = (
        "SELECT id, plan_code, plan_type, title, revision, product_id, die_id,"
        " amfe_id, status, approved_by, approved_at, initial_series_count,"
        " requires_supervisor_approval, created_at, is_active"
        " FROM quality.control_plans"
        " WHERE id = ? AND is_active = 1"
        " AND " + rls_sql
    )
    plan = db.execute_query(sql_plan, (plan_id,) + tuple(rls_params))
    if not plan:
        raise HTTPException(404, "Control plan not found")
    result = dict(plan[0])

    # Refactor N+1 -> 1 query: LEFT JOIN control_measurements + GROUP BY
    sql_plan_items = (
        "SELECT cpi.cpi_id, cpi.cp_id, cpi.item_number, cpi.operation_name,"
        " cpi.characteristic, cpi.char_type, cpi.specification, cpi.tolerance,"
        " cpi.measurement_method, cpi.sample_size, cpi.sample_frequency,"
        " cpi.control_method, cpi.reaction_plan,"
        " cpi.is_critical, cpi.is_significant, cpi.created_at,"
        " COUNT(cm.id) AS meas_total,"
        " SUM(CASE WHEN cm.result = 'OK' THEN 1 ELSE 0 END) AS meas_ok_count,"
        " SUM(CASE WHEN cm.result = 'NOK' THEN 1 ELSE 0 END) AS meas_nok_count,"
        " AVG(cm.measured_value) AS meas_avg_value,"
        " MAX(cm.measured_at) AS meas_last_measured_at"
        " FROM quality.control_plan_items cpi"
        " INNER JOIN quality.control_plan_headers cph"
        " ON cpi.cp_id = cph.cp_id"
        " LEFT JOIN quality.control_measurements cm"
        " ON cm.plan_item_id = cpi.cpi_id AND cm.is_active = 1"
        " WHERE cph.cp_code = ?"
        " AND " + rls_sql +
        " GROUP BY cpi.cpi_id, cpi.cp_id, cpi.item_number, cpi.operation_name,"
        " cpi.characteristic, cpi.char_type, cpi.specification, cpi.tolerance,"
        " cpi.measurement_method, cpi.sample_size, cpi.sample_frequency,"
        " cpi.control_method, cpi.reaction_plan,"
        " cpi.is_critical, cpi.is_significant, cpi.created_at"
        " ORDER BY cpi.item_number"
    )
    items = db.execute_query(sql_plan_items, (result.get('plan_code', ''),) + tuple(rls_params))
    characteristics = []
    for row in items:
        char = dict(row)
        char['measurement_summary'] = {
            'total': char.pop('meas_total', 0),
            'ok_count': char.pop('meas_ok_count', 0),
            'nok_count': char.pop('meas_nok_count', 0),
            'avg_value': char.pop('meas_avg_value', None),
            'last_measured_at': char.pop('meas_last_measured_at', None),
        }
        characteristics.append(char)
    result['characteristics'] = characteristics

    return result

@router.post("/cascade/control-plans/{plan_id}/characteristics", status_code=201)
@handle_api_error
@catch_api_errors
async def add_plan_characteristic(
    plan_id: str,
    data: ControlPlanCharacteristicCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Add a characteristic to a control plan."""
    plan = db.execute_query(
        "SELECT plan_code, status FROM quality.control_plans WHERE id = ? AND is_active = 1",
        (plan_id,))
    if not plan:
        raise HTTPException(404, "Control plan not found")
    if plan[0]['status'] not in ('borrador', 'en_revision'):
        raise HTTPException(400, "Cannot add characteristics to an approved/closed plan")

    cp_header = db.execute_query(
        "SELECT cp_id FROM quality.control_plan_headers WHERE cp_code = ?",
        (plan[0]['plan_code'],))
    if not cp_header:
        raise HTTPException(404, "Control plan header bridge not found")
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
    cpi_id = rows[0].get('cpi_id') if rows else None
    return {"cpi_id": cpi_id, "message": "Characteristic added to plan"}

@router.put("/cascade/control-plans/{plan_id}/approve")
@handle_api_error
@catch_api_errors
async def approve_control_plan_cascade(
    plan_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission(4)),
):
    """Approve control plan and auto-pass PAUTA_APROBADA gate. Requires L4+."""
    user_id = str(current_user.get('user_id', ''))

    plan = db.execute_query(
        "SELECT status, product_id, die_id FROM quality.control_plans "
        "WHERE id = ? AND is_active = 1", (plan_id,))
    if not plan:
        raise HTTPException(404, "Control plan not found")
    if plan[0]['status'] == 'aprobada':
        raise HTTPException(400, "Plan already approved")

    db.execute_query("""
        UPDATE quality.control_plans
        SET status = 'aprobada',
            approved_by = ?,
            approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME()
        WHERE id = ? AND is_active = 1
    """, (user_id, plan_id))

    # Auto-pass PAUTA_APROBADA gates for related OFs
    passed_gates = 0
    try:
        product_id = plan[0].get('product_id')
        if product_id:
            result = db.execute_query("""
                UPDATE quality.quality_gates
                SET status = 'passed',
                    evaluated_by = ?,
                    evaluated_at = SYSUTCDATETIME(),
                    evidence = ?
                WHERE gate_code = 'PAUTA_APROBADA'
                  AND status = 'pending'
                  AND entity_id IN (
                      SELECT id FROM production.production_orders
                      WHERE product_id = ? AND status NOT IN ('completed', 'cancelled')
                  );
                SELECT @@ROWCOUNT AS cnt;
            """, (user_id, f"Control plan {plan_id} approved", str(product_id)))
            passed_gates = result[0]['cnt'] if result else 0
    except (KeyError, IndexError, ValueError):
        logger.debug("Auto-pass PAUTA_APROBADA gates skipped: data error")
        passed_gates = 0
    except Exception as e:
        logger.debug("Auto-pass PAUTA_APROBADA gates skipped: unexpected error")
        passed_gates = 0

    return {"message": "Control plan approved",
            "gates_auto_passed": passed_gates}

@router.get("/cascade/control-plans/by-product/{product_id}")
@handle_api_error
@catch_api_errors
async def get_plans_by_product(
    product_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Get all control plans for a product."""
    sql_product_plans = (
        "SELECT id, plan_code, plan_type, title, revision, status,"
        " approved_by, approved_at, initial_series_count,"
        " requires_supervisor_approval, created_at"
        " FROM quality.control_plans"
        " WHERE product_id = ? AND is_active = 1"
        " AND " + rls_sql +
        " ORDER BY revision DESC, created_at DESC"
    )
    rows = db.execute_query(sql_product_plans, (product_id,) + tuple(rls_params))
    return [dict(r) for r in rows] if rows else []

# ═════════════════════════════════════════════════════════════════════════
# 16-18  MEASUREMENTS
# ═════════════════════════════════════════════════════════════════════════

@router.post("/cascade/measurements", status_code=201)
@handle_api_error
@catch_api_errors
async def record_cascade_measurement(
    data: MeasurementRecord,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Record a single measurement (from kiosk, CMM, or manual)."""
    user_id = str(current_user.get('user_id', ''))
    operator = data.operator_id or user_id

    rows = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO quality.control_measurements (
            plan_item_id, of_id, document_chain_id,
            stroke_number, sample_number,
            measured_value, result, visual_result, visual_notes,
            operator_id, source
        )
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, (
        data.plan_item_id, data.of_id, data.document_chain_id,
        data.stroke_number, data.sample_number,
        data.measured_value, data.result,
        1 if data.visual_result else (0 if data.visual_result is False else None),
        data.visual_notes, operator, data.source,
    ))
    if not rows:
        raise HTTPException(500, "Failed to record measurement")
    return {"id": str(rows[0]['id']), "result": data.result}

@router.get("/cascade/measurements/{of_id}")
@handle_api_error
@catch_api_errors
async def get_measurements_for_of(
    of_id: str,
    plan_item_id: Optional[int] = Query(None),
    result_filter: Optional[str] = Query(None, alias="result"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Get all measurements for a Manufacturing Order, with optional filters."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "cm.")
    query = f"""
        SELECT cm.id, cm.plan_item_id, cm.of_id, cm.wo_id,
               cm.stroke_number, cm.sample_number,
               cm.measured_value, cm.result, cm.visual_result, cm.visual_notes,
               cm.x_bar, cm.r_value, cm.cp, cm.cpk,
               cm.operator_id, cm.measured_at, cm.source,
               cpi.characteristic AS item_name,
               cpi.char_type AS control_type,
               cpi.specification, cpi.tolerance
        FROM quality.control_measurements cm
        LEFT JOIN quality.control_plan_items cpi ON cpi.cpi_id = cm.plan_item_id
        WHERE cm.of_id = ? AND cm.is_active = 1
    AND {rls_sql}
    """
    params: list = [of_id]
    if plan_item_id is not None:
        query += " AND cm.plan_item_id = ?"
        params.append(plan_item_id)
    if result_filter:
        query += " AND cm.result = ?"
        params.append(result_filter)
    query += " ORDER BY cm.measured_at DESC"

    rows = db.execute_query(query, tuple(params))
    return [dict(r) for r in rows] if rows else []

@router.post("/cascade/measurements/initial-series/{of_id}", status_code=201)
@handle_api_error
@catch_api_errors
async def record_initial_series(
    of_id: str,
    data: InitialSeriesRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Record initial series measurements (typically 5 pieces).
    If all OK, auto-creates 'aprobacion_serie' production register."""
    user_id = str(current_user.get('user_id', ''))
    operator = data.operator_id or user_id

    # Get characteristic spec for evaluation
    spec = db.execute_query("""
        SELECT cpi.specification, cpi.tolerance, cpi.characteristic
        FROM quality.control_plan_items cpi
        WHERE cpi.cpi_id = ?
    """, (data.plan_item_id,))

    measurement_ids = []
    results = []

    for i, value in enumerate(data.pieces, start=1):
        # Simple OK/NOK evaluation based on tolerance if available
        result = 'OK'
        if spec and spec[0].get('tolerance'):
            tol_str = spec[0]['tolerance']
            try:
                # Parse tolerance like "0.05" or "+/-0.05" or "10.0-10.5"
                if '-' in tol_str and not tol_str.startswith('+/-') and not tol_str.startswith('-'):
                    parts = tol_str.split('-')
                    low, high = float(parts[0].strip()), float(parts[1].strip())
                    if not (low <= value <= high):
                        result = 'NOK'
            except (ValueError, IndexError):
                pass

        rows = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO quality.control_measurements (
                plan_item_id, of_id, stroke_number, sample_number,
                measured_value, result, operator_id, source
            )
            OUTPUT INSERTED.id INTO @tmp
            VALUES (?, ?, 0, ?, ?, ?, ?, ?)
                    SELECT id FROM @tmp;
        """, (data.plan_item_id, of_id, i, value, result, operator, data.source))

        if rows:
            measurement_ids.append(str(rows[0]['id']))
        results.append(result)

    all_ok = all(r == 'OK' for r in results)

    # Auto-create production register for series approval
    register_result = 'OK' if all_ok else 'NOK'
    db.execute_query("""
        INSERT INTO quality.production_registers (
            of_id, register_type, operator_id, result, notes, registered_by
        )
        VALUES (?, 'aprobacion_serie', ?, ?, ?, ?)
    """, (
        of_id, operator, register_result,
        f"Serie inicial {len(data.pieces)} piezas: {sum(1 for r in results if r == 'OK')}/{len(results)} OK",
        user_id,
    ))

    # If all OK, try to pass SERIE_INICIAL_OK gate
    if all_ok:
        try:
            db.execute_query("""
                UPDATE quality.quality_gates
                SET status = 'passed',
                    evaluated_by = ?,
                    evaluated_at = SYSUTCDATETIME(),
                    evidence = ?
                WHERE entity_type = 'of' AND entity_id = ?
                  AND gate_code = 'SERIE_INICIAL_OK'
                  AND status = 'pending'
            """, (user_id, f"{len(data.pieces)} pieces all OK", of_id))
        except (ValueError, TypeError, KeyError, IndexError):
            logger.debug("Auto-pass SERIE_INICIAL_OK gate skipped: data error")
        except Exception as e:
            logger.debug("Auto-pass SERIE_INICIAL_OK gate skipped: unexpected error")

    return {
        "of_id": of_id,
        "pieces_measured": len(data.pieces),
        "results": results,
        "all_ok": all_ok,
        "series_approved": all_ok,
        "measurement_ids": measurement_ids,
    }

# ═════════════════════════════════════════════════════════════════════════
# 19-20  PRODUCTION REGISTERS
# ═════════════════════════════════════════════════════════════════════════

@router.post("/cascade/registers", status_code=201)
@handle_api_error
@catch_api_errors
async def create_cascade_register(
    data: ProductionRegisterRecord,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Create a production register (start, control, end, incident, etc.)."""
    user_id = str(current_user.get('user_id', ''))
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
        data.operator_id or user_id, data.machine_id, data.shift,
        register_json, data.result, data.notes, user_id,
    ))
    if rows:
        return {"id": str(rows[0]['id']), "register_type": data.register_type}
    raise HTTPException(500, "Failed to create register")

@router.get("/cascade/registers/{of_id}")
@handle_api_error
@catch_api_errors
async def get_cascade_registers(
    of_id: str,
    register_type: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Get all production registers for an OF (full timeline)."""
    query = f"""
        SELECT id, of_id, register_type, stroke_number,
               operator_id, machine_id, shift,
               register_data, result,
               approved_by, approved_at,
               notes, registered_at, registered_by
        FROM quality.production_registers
        WHERE of_id = ? AND is_active = 1
    AND {rls_sql}
    """
    params: list = [of_id]
    if register_type:
        query += " AND register_type = ?"
        params.append(register_type)
    query += " ORDER BY registered_at ASC"

    rows = db.execute_query(query, tuple(params))
    result = []
    for r in (rows or [] + rls_params):
        item = _parse_json_fields(dict(r), ('register_data',))
        result.append(item)
    return result

# ═════════════════════════════════════════════════════════════════════════
# 21-22  TRACEABILITY (cross-level)
# ═════════════════════════════════════════════════════════════════════════

@router.get("/cascade/traceability/{entity_type}/{entity_id}")
@handle_api_error
@catch_api_errors
async def get_full_traceability(
    entity_type: str,
    entity_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Full forward traceability for an entity: all documents, measurements,
    registers, gates, materials — from raw steel to invoice."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "cm.")
    col = _entity_column(entity_type)

    # Documents in chain
    sql_docs = (
        "SELECT id, document_code, document_type, title, status,"
        " chain_level, chain_position, parent_id, chain_root_id,"
        " approved_by, approved_at, created_at"
        " FROM quality.document_chain"
        " WHERE " + col + " = ? AND is_active = 1"
        " AND " + rls_sql +
        " ORDER BY chain_level, chain_position"
    )
    docs = db.execute_query(sql_docs, (entity_id,) + tuple(rls_params))

    # Measurements
    measurements = []
    if entity_type == 'of':
        sql_meas = (
            "SELECT cm.id, cm.plan_item_id, cm.measured_value, cm.result,"
            " cm.measured_at, cm.source,"
            " cpi.characteristic, cpi.specification"
            " FROM quality.control_measurements cm"
            " LEFT JOIN quality.control_plan_items cpi ON cpi.cpi_id = cm.plan_item_id"
            " WHERE cm.of_id = ? AND cm.is_active = 1"
            " AND " + rls_sql +
            " ORDER BY cm.measured_at"
        )
        meas = db.execute_query(sql_meas, (entity_id,) + tuple(rls_params))
        measurements = [dict(m) for m in meas] if meas else []

    # Production registers
    registers = []
    if entity_type == 'of':
        sql_regs = (
            "SELECT id, register_type, stroke_number, result, notes, registered_at"
            " FROM quality.production_registers"
            " WHERE of_id = ? AND is_active = 1"
            " AND " + rls_sql +
            " ORDER BY registered_at"
        )
        regs = db.execute_query(sql_regs, (entity_id,) + tuple(rls_params))
        registers = [dict(r) for r in regs] if regs else []

    # Quality gates
    gates = []
    try:
        sql_gate_rows = (
            "SELECT id, gate_code, gate_name, status, required_for_production,"
            " evaluated_at, override_reason"
            " FROM quality.quality_gates"
            " WHERE entity_type = ? AND entity_id = ?"
            " AND " + rls_sql +
            " ORDER BY created_at"
        )
        gate_rows = db.execute_query(sql_gate_rows, (entity_type, entity_id) + tuple(rls_params))
        gates = [dict(g) for g in gate_rows] if gate_rows else []
    except (KeyError, IndexError, ValueError):
        logger.debug("Gates query data error")
        gates = []
    except Exception as e:
        logger.exception("Gates query unexpected error")
        gates = []

    # Material traceability (if OF has raw materials linked)
    materials = []
    if entity_type == 'of':
        try:
            sql_mat = (
                "SELECT rm.id, rm.material_code, rm.material_name,"
                " rm.heat_number, rm.certificate_number, rm.supplier_id"
                " FROM engineering.raw_materials rm"
                " INNER JOIN production.production_orders po ON po.material_id = rm.id"
                " WHERE po.id = ?"
                " AND " + rls_sql
            )
            mat = db.execute_query(sql_mat, (entity_id,) + tuple(rls_params))
            materials = [dict(m) for m in mat] if mat else []
        except (KeyError, IndexError, ValueError):
            logger.debug("Materials query data error")
            materials = []
        except Exception as e:
            logger.exception("Materials query unexpected error")
            materials = []

    return {
        "entity_type": entity_type,
        "entity_id": entity_id,
        "documents": [dict(d) for d in docs] if docs else [],
        "measurements": measurements,
        "registers": registers,
        "gates": gates,
        "materials": materials,
        "summary": {
            "total_docs": len(docs or []),
            "total_measurements": len(measurements),
            "total_registers": len(registers),
            "total_gates": len(gates),
        },
    }

@router.get("/cascade/traceability/reverse/{doc_id}")
@handle_api_error
@catch_api_errors
async def reverse_trace_document(
    doc_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dc.")
    f"""Reverse trace from any document up to root.
    Uses v_document_traceability view if available, else CTE walk."""
    # Try the view first
    try:
        sql_trace_view = (
            "SELECT origin_doc_id, doc_id, doc_code, doc_type, doc_title,"
            " doc_status, doc_level, full_path, chain_root_id,"
            " root_code, root_title, parent_code, parent_title"
            " FROM quality.v_document_traceability"
            " WHERE origin_doc_id = ?"
            " AND " + rls_sql +
            " ORDER BY doc_level ASC"
        )
        rows = db.execute_query(sql_trace_view, (doc_id,) + tuple(rls_params))
        if rows:
            return {"doc_id": doc_id, "trace": [dict(r) for r in rows]}
    except (KeyError, IndexError, ValueError):
        logger.debug("v_document_traceability data error")
    except Exception as e:
        logger.debug("v_document_traceability unavailable")

    # Fallback: CTE ancestor walk
    sql_ancestors = (
        "WITH ancestors AS ("
        " SELECT id, document_code, document_type, title, status,"
        " parent_id, chain_root_id, chain_level,"
        " wo_id, of_id, die_id, product_id, customer_id"
        " FROM quality.document_chain"
        " WHERE id = ? AND is_active = 1"
        " UNION ALL"
        " SELECT dc.id, dc.document_code, dc.document_type, dc.title, dc.status,"
        " dc.parent_id, dc.chain_root_id, dc.chain_level,"
        " dc.wo_id, dc.of_id, dc.die_id, dc.product_id, dc.customer_id"
        " FROM quality.document_chain dc"
        " INNER JOIN ancestors a ON dc.id = a.parent_id"
        " WHERE dc.is_active = 1"
        ")"
        " SELECT * FROM ancestors"
        " WHERE " + rls_sql +
        " ORDER BY chain_level ASC"
    )
    rows = db.execute_query(sql_ancestors, (doc_id,) + tuple(rls_params))

    if not rows:
        raise HTTPException(404, "Document not found or no ancestry")
    return {"doc_id": doc_id, "trace": [dict(r) for r in rows]}
