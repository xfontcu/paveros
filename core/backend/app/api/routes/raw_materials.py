"""Rutas API para Materia Prima - PaverBD v27
Gestión de lotes de materia prima con trazabilidad completa.
Experto #9 (Logística): 'Saber dónde está cada bobina en tiempo real.'
Experto #8 (IATF): 'Vincular certificado 3.1 a cada instancia de componente.'"""
import logging
from typing import Any, Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, Body
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Constantes de validación ──────────────────────────────────────────────
_VALID_FORMAT_TYPES = {"barra", "chapa", "bobina", "bloque", "tubo", "perfil", "disco", "otro"}
_VALID_STATUSES = {
    "pedido", "en_transito", "recibido", "en_inspeccion", "aprobado",
    "rechazado", "en_uso", "agotado",
}
_VALID_INSPECTION_STATUSES = {"pendiente", "aprobada", "rechazada", "condicional"}
_VALID_CERTIFICATE_TYPES = {"3.1", "3.2", "2.2", "2.1"}

# ── Schemas ───────────────────────────────────────────────────────────────

class RawMaterialLotCreate(BaseModel):
    """Datos para registrar un lote de materia prima recibido."""
    company_id: Optional[Any] = None
    lot_code: str = Field(..., min_length=1, max_length=50)
    internal_lot_code: Optional[str] = None
    material_id: UUID
    material_grade: Optional[str] = None
    supplier_id: Optional[UUID] = None
    supplier_lot_ref: Optional[str] = None
    format_type: str
    weight_kg: Optional[float] = None
    dimensions_json: Optional[str] = None
    composition_json: Optional[str] = None
    hardness_hrc: Optional[float] = None
    tensile_strength_mpa: Optional[float] = None
    certificate_type: Optional[str] = None
    certificate_file_path: Optional[str] = None
    certificate_sha256: Optional[str] = None
    received_date: Optional[str] = None
    unit_cost_eur_kg: Optional[float] = None
    total_cost_eur: Optional[float] = None
    invoice_ref: Optional[str] = None

class RawMaterialLotUpdate(BaseModel):
    """Datos para actualizar un lote de materia prima."""
    internal_lot_code: Optional[str] = None
    material_grade: Optional[str] = None
    status: Optional[str] = None
    weight_kg: Optional[float] = None
    dimensions_json: Optional[str] = None
    composition_json: Optional[str] = None
    hardness_hrc: Optional[float] = None
    tensile_strength_mpa: Optional[float] = None
    certificate_type: Optional[str] = None
    certificate_file_path: Optional[str] = None
    certificate_sha256: Optional[str] = None
    unit_cost_eur_kg: Optional[float] = None
    total_cost_eur: Optional[float] = None
    invoice_ref: Optional[str] = None

class InspectionResult(BaseModel):
    """Resultado de inspección de un lote."""
    inspection_status: str
    inspection_notes: Optional[str] = Field(None, max_length=500)

# ── Helpers ───────────────────────────────────────────────────────────────

@catch_api_errors
def _get_lot_or_404(db: Database, lot_id: UUID) -> dict:
    """Obtiene lote activo o lanza 404."""
    result = db.execute_query(
        "SELECT id, company_id, lot_code FROM engineering.raw_material_lots WHERE id = ? AND is_active = 1",
        [str(lot_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Lote de materia prima no encontrado")
    return result[0]

# ── Endpoints: CRUD de lotes ──────────────────────────────────────────────

@router.get("/")
@catch_api_errors
def list_raw_material_lots(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    material_id: Optional[UUID] = None,
    supplier_id: Optional[UUID] = None,
    status: Optional[str] = None,
    lot_code: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar lotes de materia prima (RLS por company_id)."""
    conditions = ["rml.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "rml.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # RLS: filtro por company_id del JWT

    if material_id:
        conditions.append("rml.material_id = ?")
        params.append(str(material_id))
    if supplier_id:
        conditions.append("rml.supplier_id = ?")
        params.append(str(supplier_id))
    if status:
        if status not in _VALID_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no válido: {status}")
        conditions.append("rml.status = ?")
        params.append(status)
    if lot_code:
        conditions.append("(rml.lot_code LIKE ? OR rml.internal_lot_code LIKE ?)")
        like = f"%{lot_code}%"
        params.extend([like, like])

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT rml.id, rml.lot_code, rml.internal_lot_code,
               rml.material_grade, rml.format_type,
               rml.format_type AS material_format,
               rml.weight_kg, rml.status, rml.inspection_status,
               rml.received_date, rml.received_date AS reception_date,
               rml.certificate_type,
               rml.unit_cost_eur_kg, rml.total_cost_eur,
               rml.created_at,
               mat.name AS material_name,
               s.name AS supplier_name,
               comp.name AS empresa
        FROM engineering.raw_material_lots rml
        JOIN master.materials mat ON mat.id = rml.material_id
        LEFT JOIN master.suppliers s ON s.id = rml.supplier_id
        JOIN box00_adn.companies comp ON comp.id = rml.company_id
        WHERE {where}
        ORDER BY rml.received_date DESC, rml.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.get("/traceability/{lot_code}")
@catch_api_errors
def trace_lot(
    lot_code: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Trazabilidad completa: lote -> componentes -> troqueles -> OTs."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "rml.")
    rls_sql_ci, rls_params_ci = rls_company_filter(current_user, "ci.")
    rls_sql_wo, rls_params_wo = rls_company_filter(current_user, "wo.")
    # 1. Obtener el lote
    lot = db.execute_query(
        f"""SELECT rml.id, rml.lot_code, rml.internal_lot_code,
                  rml.material_grade, rml.format_type, rml.weight_kg,
                  rml.status, rml.inspection_status,
                  rml.certificate_type, rml.certificate_file_path,
                  rml.composition_json, rml.received_date,
                  mat.name AS material_name,
                  s.name AS supplier_name
           FROM engineering.raw_material_lots rml
           JOIN master.materials mat ON mat.id = rml.material_id
           LEFT JOIN master.suppliers s ON s.id = rml.supplier_id
           WHERE rml.lot_code = ? AND rml.is_active = 1""",
        [lot_code]
    )
    if not lot:
        raise HTTPException(status_code=404, detail=f"Lote '{lot_code}' no encontrado")

    lot_data = lot[0]
    lot_id = str(lot_data["id"])

    # 2. Componentes fabricados con este lote
    components = db.execute_query(
        f"""SELECT ci.id, ci.barcode_id, ci.smart_code_instance,
                  ci.status AS instance_status, ci.installed_at,
                  dc.position_code, dc.component_category,
                  d.die_number
           FROM engineering.component_instances ci
           JOIN engineering.die_components dc ON dc.id = ci.component_def_id
           JOIN engineering.dies d ON d.id = dc.die_id
           WHERE ci.raw_material_lot_id = ?
           AND {rls_sql_ci}
           ORDER BY ci.installed_at DESC""",
        [lot_id] + rls_params_ci
    )

    # 3. Troqueles afectados (distinct)
    dies = db.execute_query(
        """SELECT DISTINCT d.id, d.die_number, d.die_type, d.status
           FROM engineering.component_instances ci
           JOIN engineering.die_components dc ON dc.id = ci.component_def_id
           JOIN engineering.dies d ON d.id = dc.die_id
           WHERE ci.raw_material_lot_id = ?""",
        [lot_id]
    )

    # 4. OTs relacionadas (donde se instalaron componentes de este lote)
    work_orders = db.execute_query(
        f"""SELECT DISTINCT wo.id, wo.wo_number, wo.maintenance_type,
                  wo.status AS wo_status, wo.completed_at
           FROM maintenance.work_order_components wc
           JOIN engineering.component_instances ci ON ci.id = wc.component_instance_id
           JOIN maintenance.work_orders wo ON wo.id = wc.work_order_id
           WHERE ci.raw_material_lot_id = ? AND wo.is_active = 1
           AND {rls_sql_wo}
           ORDER BY wo.completed_at DESC""",
        [lot_id] + rls_params_wo
    )

    return {
        "lote": lot_data,
        "componentes": components,
        "troqueles": dies,
        "ordenes_trabajo": work_orders,
        "resumen": {
            "total_componentes": len(components),
            "total_troqueles": len(dies),
            "total_ots": len(work_orders),
        },
    }

@router.get("/{lot_id}")
@catch_api_errors
def get_raw_material_lot(
    lot_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de un lote con componentes fabricados con este lote."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    sql = f"""
        SELECT rml.id, rml.lot_code, rml.internal_lot_code,
               rml.material_id, rml.material_grade, rml.supplier_id,
               rml.supplier_lot_ref, rml.format_type,
               rml.format_type AS material_format,
               rml.weight_kg, rml.dimensions_json,
               rml.composition_json, rml.composition_json AS chemical_composition,
               rml.hardness_hrc, rml.tensile_strength_mpa,
               rml.certificate_type, rml.certificate_file_path,
               rml.certificate_file_path AS certificate_url,
               rml.certificate_type AS certificate_number,
               rml.certificate_sha256,
               rml.status, rml.received_date,
               rml.received_date AS reception_date,
               rml.received_by,
               rml.inspection_status, rml.inspection_notes,
               rml.unit_cost_eur_kg, rml.total_cost_eur, rml.invoice_ref,
               rml.created_at, rml.created_by,
               rml.modified_at, rml.modified_by,
               rml.company_id,
               mat.name AS material_name, mat.code AS material_code,
               s.name AS supplier_name,
               comp.name AS empresa,
               CONCAT(staff.first_name, ' ', staff.last_name) AS creado_por,
               CONCAT(rec.first_name, ' ', rec.last_name) AS recibido_por_nombre,
               (SELECT COUNT(*) FROM engineering.component_instances ci
                WHERE ci.raw_material_lot_id = rml.id) AS total_componentes
        FROM engineering.raw_material_lots rml
        JOIN master.materials mat ON mat.id = rml.material_id
        LEFT JOIN master.suppliers s ON s.id = rml.supplier_id
        JOIN box00_adn.companies comp ON comp.id = rml.company_id
        LEFT JOIN box00_adn.staff staff ON staff.id = rml.created_by
        LEFT JOIN box00_adn.staff rec ON rec.id = rml.received_by
        WHERE rml.id = ? AND rml.is_active = 1
    AND {rls_sql}
    """
    result = db.execute_query(sql, [str(lot_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Lote de materia prima no encontrado")
    return result[0]

@router.post("/", status_code=201)
@catch_api_errors
def create_raw_material_lot(
    data: RawMaterialLotCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Registrar lote de materia prima recibido."""
    if data.format_type not in _VALID_FORMAT_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Formato no válido: {data.format_type}. "
                   f"Válidos: {', '.join(sorted(_VALID_FORMAT_TYPES))}",
        )
    if data.certificate_type and data.certificate_type not in _VALID_CERTIFICATE_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de certificado no válido: {data.certificate_type}. "
                   f"Válidos: {', '.join(sorted(_VALID_CERTIFICATE_TYPES))}",
        )

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.raw_material_lots
            (company_id, lot_code, internal_lot_code,
             material_id, material_grade,
             supplier_id, supplier_lot_ref,
             format_type, weight_kg, dimensions_json,
             composition_json, hardness_hrc, tensile_strength_mpa,
             certificate_type, certificate_file_path, certificate_sha256,
             status, received_date, received_by,
             unit_cost_eur_kg, total_cost_eur, invoice_ref,
             created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'recibido', ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        current_user["company_id"], data.lot_code, data.internal_lot_code,
        str(data.material_id), data.material_grade,
        str(data.supplier_id) if data.supplier_id else None,
        data.supplier_lot_ref,
        data.format_type, data.weight_kg, data.dimensions_json,
        data.composition_json, data.hardness_hrc, data.tensile_strength_mpa,
        data.certificate_type, data.certificate_file_path, data.certificate_sha256,
        data.received_date, current_user["staff_id"],
        data.unit_cost_eur_kg, data.total_cost_eur, data.invoice_ref,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Lote de materia prima registrado: '%s' por %s",
        data.lot_code, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "message": "Lote registrado"}

@router.put("/{lot_id}")
@catch_api_errors
def update_raw_material_lot(
    lot_id: UUID,
    data: RawMaterialLotUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Actualizar lote de materia prima."""
    _get_lot_or_404(db, lot_id)

    updates = []
    params = []

    _simple_fields = {
        "internal_lot_code", "material_grade", "weight_kg",
        "dimensions_json", "composition_json", "hardness_hrc",
        "tensile_strength_mpa", "certificate_file_path", "certificate_sha256",
        "unit_cost_eur_kg", "total_cost_eur", "invoice_ref",
    }

    for field, value in data.model_dump(exclude_unset=True).items():
        if field == "status":
            if value not in _VALID_STATUSES:
                raise HTTPException(status_code=400, detail=f"Estado no válido: {value}")
            updates.append("status = ?")
            params.append(value)
        elif field == "certificate_type":
            if value and value not in _VALID_CERTIFICATE_TYPES:
                raise HTTPException(status_code=400, detail=f"Tipo de certificado no válido: {value}")
            updates.append("certificate_type = ?")
            params.append(value)
        elif field in _simple_fields:
            updates.append(f"{field} = ?")
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(lot_id))

    sql = f"UPDATE engineering.raw_material_lots SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Lote %s actualizado por %s", lot_id, current_user["staff_id"])
    return {"message": "Lote actualizado"}

@router.post("/{lot_id}/inspect")
@catch_api_errors
def inspect_lot(
    lot_id: UUID,
    data: InspectionResult,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Registrar resultado de inspección (aprobada/rechazada/condicional)."""
    lot = _get_lot_or_404(db, lot_id)

    if data.inspection_status not in _VALID_INSPECTION_STATUSES:
        raise HTTPException(
            status_code=400,
            detail=f"Estado de inspección no válido: {data.inspection_status}. "
                   f"Válidos: {', '.join(sorted(_VALID_INSPECTION_STATUSES))}",
        )

    # Determinar nuevo status del lote según resultado de inspección
    new_status_map = {
        "aprobada": "aprobado",
        "rechazada": "rechazado",
        "condicional": "aprobado",  # condicional se aprueba con restricciones
        "pendiente": "en_inspeccion",
    }
    new_status = new_status_map.get(data.inspection_status, "en_inspeccion")

    sql = """
        UPDATE engineering.raw_material_lots
        SET inspection_status = ?, inspection_notes = ?,
            status = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        data.inspection_status, data.inspection_notes,
        new_status, current_user["staff_id"], str(lot_id),
    ])
    logger.info(
        "Inspección de lote %s: %s → status=%s por %s",
        lot[0]["lot_code"] if isinstance(lot, list) else lot.get("lot_code", lot_id),
        data.inspection_status, new_status, current_user["staff_id"],
    )
    return {
        "message": "Inspección registrada",
        "inspection_status": data.inspection_status,
        "lot_status": new_status,
    }

@router.get("/{lot_id}/components")
@catch_api_errors
def list_lot_components(
    lot_id: UUID,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar instancias de componente fabricadas con este lote."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    _get_lot_or_404(db, lot_id)

    offset = (page - 1) * page_size

    sql = f"""
        SELECT ci.id, ci.barcode_id, ci.smart_code_instance,
               ci.status AS instance_status, ci.installed_at,
               dc.position_code, dc.component_category,
               d.die_number, d.die_type,
               CONCAT(s.first_name, ' ', s.last_name) AS creado_por
        FROM engineering.component_instances ci
        JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN box00_adn.staff s ON s.id = ci.created_by
        WHERE ci.raw_material_lot_id = ?
        AND {rls_sql}
        ORDER BY ci.installed_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    return db.execute_query(sql, [str(lot_id), offset, page_size] + rls_params)

@router.get("/{lot_id}/inspection")
@catch_api_errors
def get_lot_inspection(
    lot_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "rml.")
    f"""Obtener datos de inspección de un lote."""
    lot = _get_lot_or_404(db, lot_id)
    sql = f"""
        SELECT rml.inspection_status AS status,
               rml.inspection_notes AS notes,
               rml.modified_at AS inspection_date,
               CONCAT(s.first_name, ' ', s.last_name) AS inspector_name
        FROM engineering.raw_material_lots rml
        LEFT JOIN box00_adn.staff s ON s.id = rml.modified_by
        WHERE rml.id = ? AND rml.is_active = 1
    AND {rls_sql}
    """
    result = db.execute_query(sql, [str(lot_id)] + rls_params)
    if not result:
        return {"status": "pendiente", "notes": None, "inspection_date": None, "inspector_name": None}
    return result[0]

class LotInspectionAction(BaseModel):
    notes: Optional[str] = Field(default="", max_length=2000)

@router.post("/{lot_id}/approve")
@catch_api_errors
def approve_lot(
    lot_id: UUID,
    data: LotInspectionAction = LotInspectionAction(),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Aprobar inspeccion de un lote."""
    _get_lot_or_404(db, lot_id)
    notes = data.notes or ""
    sql = """
        UPDATE engineering.raw_material_lots
        SET inspection_status = 'aprobada', inspection_notes = ?,
            status = 'aprobado',
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [notes, current_user["staff_id"], str(lot_id)])
    logger.info("Lote %s aprobado por %s", lot_id, current_user["staff_id"])
    return {"message": "Lote aprobado", "inspection_status": "aprobada", "lot_status": "aprobado"}

@router.post("/{lot_id}/reject")
@catch_api_errors
def reject_lot(
    lot_id: UUID,
    data: LotInspectionAction = LotInspectionAction(),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Rechazar inspeccion de un lote."""
    _get_lot_or_404(db, lot_id)
    notes = data.notes or ""
    sql = """
        UPDATE engineering.raw_material_lots
        SET inspection_status = 'rechazada', inspection_notes = ?,
            status = 'rechazado',
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [notes, current_user["staff_id"], str(lot_id)])
    logger.info("Lote %s rechazado por %s", lot_id, current_user["staff_id"])
    return {"message": "Lote rechazado", "inspection_status": "rechazada", "lot_status": "rechazado"}

@router.post("/{lot_id}/conditional")
@catch_api_errors
def conditional_lot(
    lot_id: UUID,
    data: LotInspectionAction = LotInspectionAction(),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Aprobacion condicional de un lote."""
    _get_lot_or_404(db, lot_id)
    notes = data.notes or ""
    sql = """
        UPDATE engineering.raw_material_lots
        SET inspection_status = 'condicional', inspection_notes = ?,
            status = 'aprobado',
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [notes, current_user["staff_id"], str(lot_id)])
    logger.info("Lote %s aprobado condicional por %s", lot_id, current_user["staff_id"])
    return {"message": "Lote aprobado condicionalmente", "inspection_status": "condicional", "lot_status": "aprobado"}

@router.get("/{lot_id}/traceability")
@catch_api_errors
def trace_lot_by_id(
    lot_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Trazabilidad de un lote por ID (componentes fabricados con este lote)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    lot = _get_lot_or_404(db, lot_id)

    # Componentes con datos de troquel y OT
    components = db.execute_query(
        f"""SELECT ci.id, ci.barcode_id, ci.smart_code_instance AS component_code,
                  dc.position_code AS component_name,
                  dc.component_category,
                  d.id AS die_id, d.die_number,
                  wo.id AS wo_id, wo.wo_number,
                  ci.installed_at
           FROM engineering.component_instances ci
           JOIN engineering.die_components dc ON dc.id = ci.component_def_id
           JOIN engineering.dies d ON d.id = dc.die_id
           LEFT JOIN maintenance.work_order_components wc ON wc.component_instance_id = ci.id
           LEFT JOIN maintenance.work_orders wo ON wo.id = wc.work_order_id AND wo.is_active = 1
           WHERE ci.raw_material_lot_id = ?
           AND {rls_sql}
           ORDER BY ci.installed_at DESC""",
        [str(lot_id)] + rls_params
    )
    return components
