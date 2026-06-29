"""Rutas API para Módulo Calidad - PaverBD
AMFE, Planes de Control, No Conformidades (8D), SPC, Certificados.
Fix 2026-04-03: comp.company_id → comp.id en JOINs box00_adn.companies."""
import logging
from typing import Any, Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.services.retry_patterns import DatabaseRecoveryStrategy
from app.exceptions import DatabaseFailureError

logger = logging.getLogger(__name__)

router = APIRouter()
db_retry_strategy = DatabaseRecoveryStrategy()

# ── Constantes de validación ──────────────────────────────────────────────
_VALID_AMFE_TYPES = {"diseno", "proceso", "sistema"}
_VALID_AMFE_STATUSES = {"borrador", "en_revision", "aprobado", "obsoleto"}
_VALID_NCR_TYPES = {"interna", "proveedor", "cliente", "proceso"}
_VALID_NCR_SOURCES = {"produccion", "recepcion", "cliente", "auditoria", "inspeccion"}
_VALID_NCR_SEVERITIES = {"menor", "mayor", "critica"}
_VALID_NCR_STATUSES = {"abierta", "contencion", "analisis", "correccion", "verificacion", "cerrada", "cancelada"}
_NCR_STATUS_ALIASES = {"open": "abierta", "closed": "cerrada", "cancelled": "cancelada"}
_VALID_CP_TYPES = {"prototipo", "pre_serie", "produccion"}
_VALID_CP_STATUSES = {"borrador", "en_revision", "aprobado", "obsoleto"}
_VALID_CERT_RESULTS = {"pendiente", "aprobado", "rechazado", "condicional"}


# ── Schemas ───────────────────────────────────────────────────────────────

class AmfeCreate(BaseModel):
    """Datos para crear un documento AMFE."""
    company_id: Optional[Any] = None
    amfe_type: str
    title: str = Field(..., min_length=3, max_length=300)
    die_id: Optional[UUID] = None
    product_id: Optional[UUID] = None
    responsible_id: UUID
    start_date: Optional[str] = None
    target_completion_date: Optional[str] = None
    notes: Optional[str] = None


class AmfeLineCreate(BaseModel):
    """Datos para crear una línea AMFE (modo de fallo)."""
    line_number: int
    process_step: str = Field(..., min_length=1, max_length=200)
    potential_failure_mode: str = Field(..., min_length=1, max_length=500)
    potential_effect: str = Field(..., min_length=1, max_length=500)
    potential_cause: str = Field(..., min_length=1, max_length=500)
    severity: int = Field(..., ge=1, le=10)
    occurrence: int = Field(..., ge=1, le=10)
    detection: int = Field(..., ge=1, le=10)
    current_prevention: Optional[str] = None
    current_detection: Optional[str] = None
    recommended_action: Optional[str] = None
    action_responsible_id: Optional[UUID] = None
    action_deadline: Optional[str] = None


class ControlPlanCreate(BaseModel):
    """Datos para crear un plan de control."""
    company_id: Optional[Any] = None
    plan_type: str
    title: str = Field(..., min_length=3, max_length=300)
    product_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    amfe_id: Optional[UUID] = None


class NcrCreate(BaseModel):
    """Datos para crear una no conformidad."""
    company_id: Optional[Any] = None
    ncr_type: str
    ncr_source: str
    severity_level: str = "menor"
    description: str = Field(..., min_length=5)
    product_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    manufacturing_order_id: Optional[UUID] = None
    customer_id: Optional[UUID] = None
    supplier_id: Optional[UUID] = None
    responsible_id: UUID
    affected_quantity: Optional[int] = None
    total_quantity: Optional[int] = None
    target_closure_date: Optional[str] = None


class NcrUpdate(BaseModel):
    """Datos para actualizar una NCR (pasos 8D, estado, coste)."""
    status: Optional[str] = None
    d1_team_json: Optional[str] = None
    d2_problem_description: Optional[str] = None
    d3_containment_action: Optional[str] = None
    d4_root_cause: Optional[str] = None
    d5_corrective_action: Optional[str] = None
    d6_implementation: Optional[str] = None
    d7_preventive_action: Optional[str] = None
    d8_closure_notes: Optional[str] = None
    scrap_cost_eur: Optional[float] = None
    rework_cost_eur: Optional[float] = None
    total_cost_eur: Optional[float] = None


class SpcMeasurementCreate(BaseModel):
    """Datos para registrar una medición SPC."""
    company_id: Optional[Any] = None
    die_id: Optional[UUID] = None
    manufacturing_order_id: Optional[UUID] = None
    control_plan_char_id: Optional[UUID] = None
    characteristic_name: str = Field(..., min_length=1, max_length=200)
    nominal_value: float
    upper_limit: float
    lower_limit: float
    measured_value: float
    sample_number: Optional[int] = None
    instrument_id: Optional[str] = None


class CertificateCreate(BaseModel):
    """Datos para crear un certificado de calidad por lote."""
    company_id: Optional[Any] = None
    manufacturing_order_id: UUID
    product_id: Optional[UUID] = None
    customer_id: Optional[UUID] = None
    lot_size: int = Field(..., ge=1)
    inspected_quantity: int = Field(..., ge=1)
    accepted_quantity: int = Field(..., ge=0)
    result: str = "pendiente"
    inspector_id: UUID


# ── Helpers ───────────────────────────────────────────────────────────────

@catch_api_errors
def _get_amfe_or_404(db: Database, amfe_id: UUID) -> dict:
    """Obtiene AMFE activo o lanza 404."""
    result = db.execute_query(
        "SELECT id, company_id FROM quality.amfe_documents WHERE id = ? AND is_active = 1",
        [str(amfe_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Documento AMFE no encontrado")
    return result[0]


@catch_api_errors
def _get_ncr_or_404(db: Database, ncr_id: UUID) -> dict:
    """Obtiene NCR activa o lanza 404."""
    result = db.execute_query(
        "SELECT id, company_id, status FROM quality.non_conformances WHERE id = ? AND is_active = 1",
        [str(ncr_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="No conformidad no encontrada")
    return result[0]


# ── AMFE ──────────────────────────────────────────────────────────────────

@router.get("/amfe")
@catch_api_errors
def list_amfe(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    die_id: Optional[UUID] = None,
    product_id: Optional[UUID] = None,
    amfe_type: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar documentos AMFE con filtros."""
    conditions = ["ad.is_active = 1"]
    params = []

    rls_sql, rls_params = rls_company_filter(current_user, "ad.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status:
        if status not in _VALID_AMFE_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado AMFE no valido: {status}")
        conditions.append("ad.status = ?")
        params.append(status)
    if die_id:
        conditions.append("ad.die_id = ?")
        params.append(str(die_id))
    if product_id:
        conditions.append("ad.product_id = ?")
        params.append(str(product_id))
    if amfe_type:
        if amfe_type not in _VALID_AMFE_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo AMFE no valido: {amfe_type}")
        conditions.append("ad.amfe_type = ?")
        params.append(amfe_type)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT ad.id, ad.amfe_code, ad.title, ad.amfe_type, ad.status, ad.revision,
               ad.created_at,
               d.die_number,
               p.internal_code AS product_code,
               CONCAT(r.first_name, ' ', r.last_name) AS responsable,
               (SELECT COUNT(*) FROM quality.amfe_lines al WHERE al.amfe_id = ad.id AND al.is_active = 1) AS total_lines,
               (SELECT MAX(al.rpn) FROM quality.amfe_lines al WHERE al.amfe_id = ad.id AND al.is_active = 1) AS max_rpn
        FROM quality.amfe_documents ad
        LEFT JOIN engineering.dies d ON d.id = ad.die_id
        LEFT JOIN engineering.products p ON p.id = ad.product_id
        JOIN box00_adn.staff r ON r.id = ad.responsible_id
        WHERE {where}
        ORDER BY ad.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.get("/amfe/{amfe_id}")
@catch_api_errors
def get_amfe(
    amfe_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de AMFE con sus líneas."""
    rls_sql, rls_params = rls_company_filter(current_user, "ad.")
    sql = f"""
        SELECT ad.*,
               d.die_number,
               p.internal_code AS product_code,
               CONCAT(r.first_name, ' ', r.last_name) AS responsable,
               CONCAT(a.first_name, ' ', a.last_name) AS aprobado_por_nombre,
               comp.name AS empresa
        FROM quality.amfe_documents ad
        LEFT JOIN engineering.dies d ON d.id = ad.die_id
        LEFT JOIN engineering.products p ON p.id = ad.product_id
        JOIN box00_adn.staff r ON r.id = ad.responsible_id
        LEFT JOIN box00_adn.staff a ON a.id = ad.approved_by
        JOIN box00_adn.companies comp ON comp.id = ad.company_id
        WHERE ad.id = ? AND ad.is_active = 1 AND {rls_sql}
    """
    result = db.execute_query(sql, [str(amfe_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Documento AMFE no encontrado")

    amfe = result[0]

    # Obtener líneas
    lines_sql = """
        SELECT al.*,
               CONCAT(r.first_name, ' ', r.last_name) AS accion_responsable
        FROM quality.amfe_lines al
        LEFT JOIN box00_adn.staff r ON r.id = al.action_responsible_id
        WHERE al.amfe_id = ? AND al.is_active = 1
        ORDER BY al.line_number ASC
    """
    amfe["lines"] = db.execute_query(lines_sql, [str(amfe_id)])
    return amfe


@router.post("/amfe", status_code=201)
@catch_api_errors
def create_amfe(
    data: AmfeCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("quality.write")),
):
    """Crear nuevo documento AMFE."""
    if data.amfe_type not in _VALID_AMFE_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo AMFE no valido: {data.amfe_type}")

    # Generar amfe_code: AMFE-YYYY-NNNN
    count = db.execute_scalar(
        "SELECT COUNT(*) FROM quality.amfe_documents WHERE YEAR(created_at) = YEAR(GETDATE())"
    )
    amfe_code = f"AMFE-{2026}-{(count or 0) + 1:04d}"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, amfe_code NVARCHAR(50));
        INSERT INTO quality.amfe_documents
            (company_id, amfe_code, amfe_type, title, die_id, product_id,
             responsible_id, start_date, target_completion_date, notes, created_by)
        OUTPUT INSERTED.id, INSERTED.amfe_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id, amfe_code FROM @tmp;
    """
    params = [
        current_user["company_id"], amfe_code, data.amfe_type, data.title,
        str(data.die_id) if data.die_id else None,
        str(data.product_id) if data.product_id else None,
        str(data.responsible_id),
        data.start_date, data.target_completion_date, data.notes,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info("AMFE %s creado por %s", amfe_code, current_user["staff_id"])
    return {"id": result[0]["id"], "amfe_code": result[0]["amfe_code"]}


@router.post("/amfe/{amfe_id}/lines", status_code=201)
@catch_api_errors
def create_amfe_line(
    amfe_id: UUID,
    data: AmfeLineCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("quality.write")),
):
    """Añadir línea (modo de fallo) a un AMFE. El RPN se calcula automáticamente."""
    _get_amfe_or_404(db, amfe_id)

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, rpn INT);
        INSERT INTO quality.amfe_lines
            (amfe_id, line_number, process_step, potential_failure_mode,
             potential_effect, potential_cause, severity, occurrence, detection,
             current_prevention, current_detection,
             recommended_action, action_responsible_id, action_deadline)
        OUTPUT INSERTED.id, INSERTED.rpn INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id, rpn FROM @tmp;
    """
    params = [
        str(amfe_id), data.line_number, data.process_step,
        data.potential_failure_mode, data.potential_effect, data.potential_cause,
        data.severity, data.occurrence, data.detection,
        data.current_prevention, data.current_detection,
        data.recommended_action,
        str(data.action_responsible_id) if data.action_responsible_id else None,
        data.action_deadline,
    ]
    result = db.execute_query(sql, params)
    logger.info("Linea AMFE %d añadida a %s (RPN=%s)", data.line_number, amfe_id, result[0]["rpn"])
    return {"id": result[0]["id"], "rpn": result[0]["rpn"]}


# ── Planes de Control ─────────────────────────────────────────────────────

@router.get("/control-plans")
@catch_api_errors
def list_control_plans(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar planes de control."""
    conditions = ["cp.is_active = 1"]
    params = []

    rls_sql, rls_params = rls_company_filter(current_user, "cp.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status:
        if status not in _VALID_CP_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no valido: {status}")
        conditions.append("cp.status = ?")
        params.append(status)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT cp.id, cp.plan_code, cp.title, cp.plan_type, cp.status, cp.revision,
               cp.customer_approved, cp.created_at,
               p.internal_code AS product_code,
               d.die_number,
               CONCAT(a.first_name, ' ', a.last_name) AS aprobado_por,
               (SELECT COUNT(*) FROM quality.control_plan_characteristics cpc
                WHERE cpc.control_plan_id = cp.id AND cpc.is_active = 1) AS total_characteristics
        FROM quality.control_plans cp
        LEFT JOIN engineering.products p ON p.id = cp.product_id
        LEFT JOIN engineering.dies d ON d.id = cp.die_id
        LEFT JOIN box00_adn.staff a ON a.id = cp.approved_by
        WHERE {where}
        ORDER BY cp.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.post("/control-plans", status_code=201)
@catch_api_errors
def create_control_plan(
    data: ControlPlanCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("quality.write")),
):
    """Crear plan de control."""
    if data.plan_type not in _VALID_CP_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de plan no valido: {data.plan_type}")

    count = db.execute_scalar(
        "SELECT COUNT(*) FROM quality.control_plans WHERE YEAR(created_at) = YEAR(GETDATE())"
    )
    plan_code = f"PC-{2026}-{(count or 0) + 1:04d}"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, plan_code NVARCHAR(50));
        INSERT INTO quality.control_plans
            (company_id, plan_code, plan_type, title, product_id, die_id, amfe_id, created_by)
        OUTPUT INSERTED.id, INSERTED.plan_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id, plan_code FROM @tmp;
    """
    params = [
        current_user["company_id"], plan_code, data.plan_type, data.title,
        str(data.product_id) if data.product_id else None,
        str(data.die_id) if data.die_id else None,
        str(data.amfe_id) if data.amfe_id else None,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info("Plan de control %s creado por %s", plan_code, current_user["staff_id"])
    return {"id": result[0]["id"], "plan_code": result[0]["plan_code"]}


# ── No Conformidades (NCR) ────────────────────────────────────────────────

@router.get("/ncr")
@catch_api_errors
def list_ncr(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    severity: Optional[str] = None,
    ncr_type: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar no conformidades con filtros."""
    conditions = ["n.is_active = 1"]
    params = []

    rls_sql, rls_params = rls_company_filter(current_user, "n.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status:
        status = _NCR_STATUS_ALIASES.get(status, status)
        if status not in _VALID_NCR_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado NCR no valido: {status}")
        conditions.append("n.status = ?")
        params.append(status)
    if severity:
        if severity not in _VALID_NCR_SEVERITIES:
            raise HTTPException(status_code=400, detail=f"Severidad no valida: {severity}")
        conditions.append("n.severity_level = ?")
        params.append(severity)
    if ncr_type:
        if ncr_type not in _VALID_NCR_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo NCR no valido: {ncr_type}")
        conditions.append("n.ncr_type = ?")
        params.append(ncr_type)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT n.id, n.ncr_number, n.ncr_type, n.ncr_source, n.severity_level,
               n.status, n.description, n.detected_date, n.target_closure_date,
               n.scrap_cost_eur, n.rework_cost_eur, n.total_cost_eur,
               n.affected_quantity, n.total_quantity,
               d.die_number,
               p.internal_code AS product_code,
               CONCAT(r.first_name, ' ', r.last_name) AS responsable,
               DATEDIFF(DAY, n.detected_date, ISNULL(n.actual_closure_date, GETDATE())) AS dias_abierta,
               comp.name AS empresa
        FROM quality.non_conformances n
        JOIN box00_adn.companies comp ON comp.id = n.company_id
        LEFT JOIN engineering.dies d ON d.id = n.die_id
        LEFT JOIN engineering.products p ON p.id = n.product_id
        JOIN box00_adn.staff r ON r.id = n.responsible_id
        WHERE {where}
        ORDER BY
            CASE n.severity_level WHEN 'critica' THEN 0 WHEN 'mayor' THEN 1 ELSE 2 END,
            n.detected_date DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.get("/ncr/{ncr_id}")
@catch_api_errors
def get_ncr(
    ncr_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle completo de NCR con pasos 8D."""
    rls_sql, rls_params = rls_company_filter(current_user, "n.")
    sql = f"""
        SELECT n.*,
               d.die_number,
               p.internal_code AS product_code,
               c.customer_name,
               s.name AS supplier_name,
               CONCAT(r.first_name, ' ', r.last_name) AS responsable,
               DATEDIFF(DAY, n.detected_date, ISNULL(n.actual_closure_date, GETDATE())) AS dias_abierta,
               comp.name AS empresa
        FROM quality.non_conformances n
        JOIN box00_adn.companies comp ON comp.id = n.company_id
        LEFT JOIN engineering.dies d ON d.id = n.die_id
        LEFT JOIN engineering.products p ON p.id = n.product_id
        LEFT JOIN engineering.customers c ON c.id = n.customer_id
        LEFT JOIN master.suppliers s ON s.id = n.supplier_id
        JOIN box00_adn.staff r ON r.id = n.responsible_id
        WHERE n.id = ? AND n.is_active = 1 AND {rls_sql}
    """
    result = db.execute_query(sql, [str(ncr_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="No conformidad no encontrada")
    return result[0]


@router.post("/ncr", status_code=201)
@catch_api_errors
async def create_ncr(
    data: NcrCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("quality.write")),
):
    """Crear no conformidad. Numero automatico con secuencia."""
    if data.ncr_type not in _VALID_NCR_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo NCR no valido: {data.ncr_type}")
    if data.ncr_source not in _VALID_NCR_SOURCES:
        raise HTTPException(status_code=400, detail=f"Origen NCR no valido: {data.ncr_source}")
    if data.severity_level not in _VALID_NCR_SEVERITIES:
        raise HTTPException(status_code=400, detail=f"Severidad no valida: {data.severity_level}")

    async def perform_create_ncr():
        seq_val = db.execute_scalar("SELECT NEXT VALUE FOR quality.seq_ncr_number")
        ncr_number = f"NCR-{seq_val:05d}"

        sql = """
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, ncr_number NVARCHAR(50));
            INSERT INTO quality.non_conformances
                (company_id, ncr_number, ncr_type, ncr_source, severity_level,
                 description, product_id, die_id, manufacturing_order_id,
                 customer_id, supplier_id, responsible_id,
                 affected_quantity, total_quantity, target_closure_date, created_by)
            OUTPUT INSERTED.id, INSERTED.ncr_number INTO @tmp
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            SELECT id, ncr_number FROM @tmp;
        """
        params = [
            current_user["company_id"], ncr_number, data.ncr_type, data.ncr_source, data.severity_level,
            data.description,
            str(data.product_id) if data.product_id else None,
            str(data.die_id) if data.die_id else None,
            str(data.manufacturing_order_id) if data.manufacturing_order_id else None,
            str(data.customer_id) if data.customer_id else None,
            str(data.supplier_id) if data.supplier_id else None,
            str(data.responsible_id),
            data.affected_quantity, data.total_quantity,
            data.target_closure_date, current_user["staff_id"],
        ]
        result = db.execute_query(sql, params)
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["non_conformances", "quality", "CREATE", str(result[0]["id"]), current_user.get("email", "system"),
             current_user.get("staff_id"), f"NCR {result[0]['ncr_number']} created"]
        )
        logger.info("NCR %s creada por %s (severidad=%s)", ncr_number, current_user["staff_id"], data.severity_level)
        return {"id": result[0]["id"], "ncr_number": result[0]["ncr_number"]}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_create_ncr,
            operation_name="create_ncr"
        )
    except DatabaseFailureError as e:
        logger.error(f"NCR creation failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


@router.put("/ncr/{ncr_id}")
@catch_api_errors
async def update_ncr(
    ncr_id: UUID,
    data: NcrUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("quality.write")),
):
    """Actualizar NCR: pasos 8D, estado, costes."""
    _get_ncr_or_404(db, ncr_id)

    async def perform_update_ncr():
        updates = []
        params = []

        _d_fields = {
            "d1_team_json", "d2_problem_description", "d3_containment_action",
            "d4_root_cause", "d5_corrective_action", "d6_implementation",
            "d7_preventive_action", "d8_closure_notes",
        }
        _cost_fields = {"scrap_cost_eur", "rework_cost_eur", "total_cost_eur"}

        for field, value in data.model_dump(exclude_unset=True).items():
            if field == "status":
                value = _NCR_STATUS_ALIASES.get(value, value)
                if value not in _VALID_NCR_STATUSES:
                    raise HTTPException(status_code=400, detail=f"Estado NCR no valido: {value}")
                updates.append("status = ?")
                params.append(value)
            elif field in _d_fields or field in _cost_fields:
                updates.append(f"{field} = ?")
                params.append(value)

        if not updates:
            raise HTTPException(status_code=400, detail="Sin campos para actualizar")

        updates.append("modified_at = SYSDATETIME()")
        updates.append("modified_by = ?")
        params.append(current_user["staff_id"])
        params.append(str(ncr_id))

        sql = f"UPDATE quality.non_conformances SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
        db.execute_non_query(sql, params)
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["non_conformances", "quality", "UPDATE", str(ncr_id), current_user.get("email", "system"),
             current_user.get("staff_id"), "NCR updated"]
        )
        logger.info("NCR %s actualizada por %s", ncr_id, current_user["staff_id"])
        return {"message": "No conformidad actualizada"}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_update_ncr,
            operation_name="update_ncr"
        )
    except DatabaseFailureError as e:
        logger.error(f"NCR update failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


@router.post("/ncr/{ncr_id}/close")
@catch_api_errors
async def close_ncr(
    ncr_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("quality.write")),
):
    """Cerrar NCR: marca status=cerrada y actual_closure_date=hoy."""
    ncr = _get_ncr_or_404(db, ncr_id)
    if ncr["status"] in ("cerrada", "cancelada"):
        raise HTTPException(status_code=400, detail=f"NCR ya esta en estado '{ncr['status']}'")

    async def perform_close_ncr():
        sql = """
            UPDATE quality.non_conformances
            SET status = 'cerrada', actual_closure_date = CAST(SYSDATETIME() AS DATE),
                modified_at = SYSDATETIME(), modified_by = ?
            WHERE id = ? AND is_active = 1
        """
        db.execute_non_query(sql, [current_user["staff_id"], str(ncr_id)])
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["non_conformances", "quality", "CLOSE", str(ncr_id), current_user.get("email", "system"),
             current_user.get("staff_id"), "NCR closed"]
        )
        logger.info("NCR %s cerrada por %s", ncr_id, current_user["staff_id"])
        return {"message": "NCR cerrada", "status": "cerrada"}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_close_ncr,
            operation_name="close_ncr"
        )
    except DatabaseFailureError as e:
        logger.error(f"NCR closure failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


# ── SPC ───────────────────────────────────────────────────────────────────

@router.get("/spc/{die_id:uuid}")
@catch_api_errors
def get_spc_measurements(
    die_id: UUID,
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=200),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Mediciones SPC de un troquel."""
    offset = (page - 1) * page_size
    sql = """
        SELECT s.id, s.characteristic_name, s.nominal_value,
               s.upper_limit, s.lower_limit, s.measured_value,
               s.is_in_spec, s.deviation_from_nominal,
               s.sample_number, s.measurement_date, s.instrument_id,
               CONCAT(st.first_name, ' ', st.last_name) AS medido_por
        FROM quality.spc_measurements s
        JOIN box00_adn.staff st ON st.id = s.measured_by
        WHERE s.die_id = ? AND s.is_active = 1
        ORDER BY s.measurement_date DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    return db.execute_query(sql, [str(die_id), offset, page_size])


@router.post("/spc", status_code=201)
@catch_api_errors
async def create_spc_measurement(
    data: SpcMeasurementCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("quality.write")),
):
    """Registrar medicion SPC."""
    async def perform_create_spc_measurement():
        sql = """
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, is_in_spec BIT);
            INSERT INTO quality.spc_measurements
                (company_id, die_id, manufacturing_order_id, control_plan_char_id,
                 characteristic_name, nominal_value, upper_limit, lower_limit,
                 measured_value, sample_number, instrument_id, measured_by)
            OUTPUT INSERTED.id, INSERTED.is_in_spec INTO @tmp
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            SELECT id, is_in_spec FROM @tmp;
        """
        params = [
            current_user["company_id"],
            str(data.die_id) if data.die_id else None,
            str(data.manufacturing_order_id) if data.manufacturing_order_id else None,
            str(data.control_plan_char_id) if data.control_plan_char_id else None,
            data.characteristic_name, data.nominal_value,
            data.upper_limit, data.lower_limit, data.measured_value,
            data.sample_number, data.instrument_id,
            current_user["staff_id"],
        ]
        result = db.execute_query(sql, params)
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["spc_measurements", "quality", "CREATE", str(result[0]["id"]), current_user.get("email", "system"),
             current_user.get("staff_id"), f"SPC measurement {data.characteristic_name}"]
        )
        logger.info("Medicion SPC registrada: %s = %s (in_spec=%s)",
                    data.characteristic_name, data.measured_value, result[0]["is_in_spec"])
        return {"id": result[0]["id"], "is_in_spec": result[0]["is_in_spec"]}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_create_spc_measurement,
            operation_name="create_spc_measurement"
        )
    except DatabaseFailureError as e:
        logger.error(f"SPC measurement creation failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


# ── Certificados ──────────────────────────────────────────────────────────

@router.get("/certificates")
@catch_api_errors
def list_certificates(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    result_filter: Optional[str] = Query(None, alias="result"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar certificados de calidad."""
    conditions = ["lc.is_active = 1"]
    params = []

    rls_sql, rls_params = rls_company_filter(current_user, "lc.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if result_filter:
        if result_filter not in _VALID_CERT_RESULTS:
            raise HTTPException(status_code=400, detail=f"Resultado no valido: {result_filter}")
        conditions.append("lc.result = ?")
        params.append(result_filter)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT lc.id, lc.certificate_number, lc.lot_size,
               lc.inspected_quantity, lc.accepted_quantity, lc.rejected_quantity,
               lc.result, lc.inspected_at,
               p.internal_code AS product_code,
               c.customer_name,
               CONCAT(i.first_name, ' ', i.last_name) AS inspector
        FROM quality.lot_certificates lc
        LEFT JOIN engineering.products p ON p.id = lc.product_id
        LEFT JOIN engineering.customers c ON c.id = lc.customer_id
        JOIN box00_adn.staff i ON i.id = lc.inspector_id
        WHERE {where}
        ORDER BY lc.inspected_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.post("/certificates", status_code=201)
@catch_api_errors
def create_certificate(
    data: CertificateCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("quality.write")),
):
    """Crear certificado de calidad por lote."""
    if data.result not in _VALID_CERT_RESULTS:
        raise HTTPException(status_code=400, detail=f"Resultado no valido: {data.result}")

    count = db.execute_scalar(
        "SELECT COUNT(*) FROM quality.lot_certificates WHERE YEAR(created_at) = YEAR(GETDATE())"
    )
    cert_number = f"CERT-{2026}-{(count or 0) + 1:05d}"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, certificate_number NVARCHAR(50));
        INSERT INTO quality.lot_certificates
            (company_id, manufacturing_order_id, product_id, customer_id,
             certificate_number, lot_size, inspected_quantity, accepted_quantity,
             result, inspector_id)
        OUTPUT INSERTED.id, INSERTED.certificate_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id, certificate_number FROM @tmp;
    """
    params = [
        current_user["company_id"],
        str(data.manufacturing_order_id),
        str(data.product_id) if data.product_id else None,
        str(data.customer_id) if data.customer_id else None,
        cert_number, data.lot_size, data.inspected_quantity, data.accepted_quantity,
        data.result, str(data.inspector_id),
    ]
    result = db.execute_query(sql, params)
    logger.info("Certificado %s creado por %s", cert_number, current_user["staff_id"])
    return {"id": result[0]["id"], "certificate_number": result[0]["certificate_number"]}


# ══════════════════════════════════════════════════════════════════════════════
# HOMOLOGATION CHECKLISTS (Migración 013)
# ══════════════════════════════════════════════════════════════════════════════

_VALID_HOMOLOG_TYPES = {
    "homologacion_inicial", "revalidacion", "modificacion",
    "cambio_material", "cambio_proveedor",
}
_VALID_HOMOLOG_STATUSES = {"en_curso", "pendiente_aprobacion", "aprobado", "rechazado", "cancelado"}
_VALID_HOMOLOG_ITEM_CATEGORIES = {
    "dimensional", "material", "ajuste",
    "prueba_estampado", "calidad_pieza", "documentacion",
}
_VALID_HOMOLOG_ITEM_RESULTS = {"pendiente", "aprobado", "rechazado", "condicional", "no_aplica"}


class HomologationChecklistCreate(BaseModel):
    """Datos para crear un checklist de homologación."""
    die_id: UUID
    product_id: Optional[UUID] = None
    company_id: Optional[Any] = None
    checklist_type: str = "homologacion_inicial"
    notes: Optional[str] = None
    use_template: bool = True


class HomologationItemUpdate(BaseModel):
    """Actualizar resultado de un item de homologación."""
    result: str
    notes: Optional[str] = None
    evidence_file_path: Optional[str] = None


# ── Lista de checklists ──

@router.get("/homologation")
@catch_api_errors
async def list_homologation_checklists(
    die_id: Optional[str] = None,
    status: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista checklists de homologación con resumen de progreso."""
    rls_sql, rls_params = rls_company_filter(current_user, "hc")
    conditions = [rls_sql]
    params = list(rls_params)

    if die_id:
        conditions.append("hc.die_id = ?")
        params.append(die_id)
    if status:
        conditions.append("hc.status = ?")
        params.append(status)

    conditions.append("hc.is_active = 1")
    where = "WHERE " + " AND ".join(conditions)

    sql = f"""
        SELECT hc.id, hc.die_id, hc.product_id, hc.company_id,
               hc.checklist_type, hc.status, hc.overall_result,
               hc.created_at, hc.approved_at, hc.notes,
               d.die_number AS die_code, d.notes AS die_description,
               (creator.first_name + ' ' + creator.last_name) AS created_by_name,
               (approver.first_name + ' ' + approver.last_name) AS approved_by_name,
               COUNT(hi.id) AS total_items,
               SUM(CASE WHEN hi.result IN ('aprobado','no_aplica') THEN 1 ELSE 0 END) AS items_ok,
               SUM(CASE WHEN hi.result = 'pendiente' THEN 1 ELSE 0 END) AS items_pendientes
        FROM quality.homologation_checklists hc
        LEFT JOIN quality.homologation_items hi ON hi.checklist_id = hc.id AND hi.is_active = 1
        LEFT JOIN engineering.dies d ON d.id = hc.die_id
        LEFT JOIN box00_adn.staff creator ON creator.id = hc.created_by
        LEFT JOIN box00_adn.staff approver ON approver.id = hc.approved_by
        {where}
        GROUP BY hc.id, hc.die_id, hc.product_id, hc.company_id,
                 hc.checklist_type, hc.status, hc.overall_result,
                 hc.created_at, hc.approved_at, hc.notes,
                 d.die_number, d.notes,
                 creator.first_name, creator.last_name,
                 approver.first_name, approver.last_name
        ORDER BY hc.created_at DESC
    """
    return db.execute_query(sql, params)


# ── Detalle de un checklist ──

@router.get("/homologation/{checklist_id}")
@catch_api_errors
async def get_homologation_checklist(
    checklist_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de un checklist con todos sus items."""
    checklist = db.execute_query(
        """SELECT hc.*, d.die_number AS die_code, d.notes AS die_description,
                  (creator.first_name + ' ' + creator.last_name) AS created_by_name,
                  (approver.first_name + ' ' + approver.last_name) AS approved_by_name
           FROM quality.homologation_checklists hc
           LEFT JOIN engineering.dies d ON d.id = hc.die_id
           LEFT JOIN box00_adn.staff creator ON creator.id = hc.created_by
           LEFT JOIN box00_adn.staff approver ON approver.id = hc.approved_by
           WHERE hc.id = ? AND hc.is_active = 1""",
        (checklist_id,),
    )
    if not checklist:
        raise HTTPException(status_code=404, detail="Checklist no encontrado")

    items = db.execute_query(
        """SELECT hi.*, (v.first_name + ' ' + v.last_name) AS verified_by_name
           FROM quality.homologation_items hi
           LEFT JOIN box00_adn.staff v ON v.id = hi.verified_by
           WHERE hi.checklist_id = ? AND hi.is_active = 1
           ORDER BY hi.item_number""",
        (checklist_id,),
    )

    result = checklist[0]
    result["items"] = items

    # Progreso por categoría
    categories = {}
    for item in items:
        cat = item.get("category", "otro")
        if cat not in categories:
            categories[cat] = {"total": 0, "ok": 0, "pending": 0}
        categories[cat]["total"] += 1
        if item.get("result") in ("aprobado", "no_aplica"):
            categories[cat]["ok"] += 1
        elif item.get("result") == "pendiente":
            categories[cat]["pending"] += 1
    result["progress_by_category"] = categories

    return result


# ── Crear checklist (con template opcional) ──

@router.post("/homologation")
@catch_api_errors
async def create_homologation_checklist(
    data: HomologationChecklistCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crea un nuevo checklist de homologación, opcionalmente con items de template."""
    if data.checklist_type not in _VALID_HOMOLOG_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo inválido: {data.checklist_type}")

    staff_id = current_user["staff_id"]

    # Crear checklist
    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
           INSERT INTO quality.homologation_checklists
               (die_id, product_id, company_id, checklist_type, created_by, notes)
           OUTPUT INSERTED.id INTO @tmp
           VALUES (?, ?, ?, ?, ?, ?);
           SELECT id FROM @tmp;""",
        (
            str(data.die_id),
            str(data.product_id) if data.product_id else None,
            current_user["company_id"],
            data.checklist_type,
            staff_id,
            data.notes,
        ),
    )

    checklist_id = result[0]["id"]

    # Si se solicita template, copiar items de homologation_template_items
    if data.use_template:
        db.execute_non_query(
            """INSERT INTO quality.homologation_items
                   (checklist_id, item_number, category, description, specification)
               SELECT ?, item_number, category, description, specification
               FROM quality.homologation_template_items
               WHERE is_active = 1
               ORDER BY item_number""",
            (str(checklist_id),),
        )

    logger.info(
        "Checklist homologación %s creado para die=%s por %s (template=%s)",
        checklist_id, data.die_id, staff_id, data.use_template,
    )
    return {"id": checklist_id, "message": "Checklist creado"}


# ── Actualizar resultado de un item ──

@router.put("/homologation/items/{item_id}")
@catch_api_errors
async def update_homologation_item(
    item_id: str,
    data: HomologationItemUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Actualiza el resultado de un item del checklist."""
    if data.result not in _VALID_HOMOLOG_ITEM_RESULTS:
        raise HTTPException(status_code=400, detail=f"Resultado inválido: {data.result}")

    staff_id = current_user["staff_id"]

    rows = db.execute_non_query(
        """UPDATE quality.homologation_items
           SET result = ?,
               verified_by = ?,
               verified_at = CASE WHEN ? != 'pendiente' THEN GETDATE() ELSE NULL END,
               notes = ISNULL(?, notes),
               evidence_file_path = ISNULL(?, evidence_file_path)
           WHERE id = ? AND is_active = 1""",
        (data.result, staff_id, data.result, data.notes, data.evidence_file_path, item_id),
    )

    if rows == 0:
        raise HTTPException(status_code=404, detail="Item no encontrado")

    logger.info("Item homologación %s → %s por %s", item_id, data.result, staff_id)
    return {"message": "Item actualizado", "result": data.result}


# ── Aprobar/rechazar checklist completo ──

@router.post("/homologation/{checklist_id}/approve")
@catch_api_errors
async def approve_homologation_checklist(
    checklist_id: str,
    overall_result: str = Query(..., description="aprobado, rechazado o condicional"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Aprueba o rechaza un checklist de homologación completo."""
    if overall_result not in ("aprobado", "rechazado", "condicional"):
        raise HTTPException(status_code=400, detail="Resultado debe ser aprobado, rechazado o condicional")

    staff_id = current_user["staff_id"]
    new_status = "aprobado" if overall_result == "aprobado" else "rechazado"

    rows = db.execute_non_query(
        """UPDATE quality.homologation_checklists
           SET status = ?,
               overall_result = ?,
               approved_by = ?,
               approved_at = GETDATE()
           WHERE id = ? AND is_active = 1 AND status != 'cancelado'""",
        (new_status, overall_result, staff_id, checklist_id),
    )

    if rows == 0:
        raise HTTPException(status_code=404, detail="Checklist no encontrado o ya cancelado")

    logger.info("Checklist %s → %s por %s", checklist_id, overall_result, staff_id)
    return {"message": f"Checklist {overall_result}", "status": new_status}


# ── Template items (para referencia/consulta) ──

@router.get("/homologation/templates/items")
@catch_api_errors
async def list_homologation_template_items(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista los items de template para homologación."""
    return db.execute_query(
        """SELECT id, item_number, category, description, specification, is_active, created_at
           FROM quality.homologation_template_items
           WHERE is_active = 1
           ORDER BY item_number"""
    )


# ── PGO Widget: rankings para portal ──

@router.get("/pgo/rankings")
@catch_api_errors
async def get_pgo_rankings(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Rankings PGO para el widget del portal."""
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    rls_clause = f"AND {rls_sql}" if rls_sql else ""

    # Operario del mes: más horas sin NCR
    best_operator = db.execute_query(f"""
        SELECT TOP 1
            s.id, (s.first_name + ' ' + s.last_name) AS full_name,
            s.employee_code, s.job_title,
            ISNULL(SUM(ISNULL(ptl.duration_minutes, 0) / 60.0), 0) AS total_hours
        FROM box00_adn.staff s
        LEFT JOIN maintenance.phase_time_logs ptl
            ON ptl.operator_id = s.id AND ptl.is_active = 1
            AND ptl.ended_at IS NOT NULL
            AND ptl.started_at >= DATEADD(MONTH, -1, GETDATE())
        WHERE s.is_active = 1 {rls_clause}
          AND s.id NOT IN (
              SELECT DISTINCT n.responsible_id
              FROM quality.non_conformances n
              WHERE n.is_active = 1 AND n.created_at >= DATEADD(MONTH, -1, GETDATE())
                AND n.responsible_id IS NOT NULL
          )
        GROUP BY s.id, s.first_name, s.last_name, s.employee_code, s.job_title
        HAVING SUM(ISNULL(ptl.duration_minutes, 0)) > 0
        ORDER BY total_hours DESC
    """)

    # Mejor calidad: menos quality_flags
    best_quality = db.execute_query(f"""
        SELECT TOP 1
            s.id, (s.first_name + ' ' + s.last_name) AS full_name,
            s.employee_code, s.job_title,
            COUNT(qf.id) AS flag_count
        FROM box00_adn.staff s
        LEFT JOIN maintenance.quality_flags qf
            ON qf.created_by = s.id AND qf.is_active = 1
            AND qf.created_at >= DATEADD(MONTH, -1, GETDATE())
        WHERE s.is_active = 1 {rls_clause}
        GROUP BY s.id, s.first_name, s.last_name, s.employee_code, s.job_title
        ORDER BY flag_count ASC
    """)

    # Mayor aportación Know-How
    best_knowhow = db.execute_query(f"""
        SELECT TOP 1
            s.id, (s.first_name + ' ' + s.last_name) AS full_name,
            s.employee_code, s.job_title,
            COUNT(ke.id) AS entries_count
        FROM box00_adn.staff s
        INNER JOIN knowledge.entries ke ON ke.created_by = s.id AND ke.is_active = 1
            AND ke.created_at >= DATEADD(MONTH, -1, GETDATE())
        WHERE s.is_active = 1 {rls_clause}
        GROUP BY s.id, s.first_name, s.last_name, s.employee_code, s.job_title
        ORDER BY entries_count DESC
    """)

    # Badges recientes del equipo
    recent_badges = db.execute_query(f"""
        SELECT TOP 5
            sb.id, (s.first_name + ' ' + s.last_name) AS full_name,
            rb.badge_name, rb.icon_code AS badge_icon,
            sb.awarded_at, sb.award_context AS reason
        FROM rrhh.staff_badges sb
        INNER JOIN rrhh.reputation_badges rb ON rb.id = sb.badge_id
        INNER JOIN box00_adn.staff s ON s.id = sb.staff_id
        WHERE sb.is_active = 1 AND s.is_active = 1 {rls_clause}
        ORDER BY sb.awarded_at DESC
    """)

    return {
        "best_operator": best_operator[0] if best_operator else None,
        "best_quality": best_quality[0] if best_quality else None,
        "best_knowhow": best_knowhow[0] if best_knowhow else None,
        "recent_badges": recent_badges,
    }
