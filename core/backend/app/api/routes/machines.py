"""Rutas API para Parque de Maquinaria - PaverBD v27
Gestion de maquinas herramienta: CNC, torno, rectificadora, EDM, sierra, etc.
Incluye: CRUD completo, asignacion de fases, mantenimiento, calibraciones,
vista v_machine_status con alertas y OEE targets.
Migracion 20: master.machines + satelites + machine_id en of_component_phases."""
import logging
import json
from typing import Optional, List
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.config import settings
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.pagination import PaginationParams, get_pagination, paginated_response
from app.api.error_handler_fixed import catch_api_errors
from app.services.retry_patterns import DatabaseRecoveryStrategy
from app.exceptions import DatabaseFailureError

logger = logging.getLogger(__name__)
router = APIRouter()
db_retry_strategy = DatabaseRecoveryStrategy()


# ── Pydantic models ──────────────────────────────────────────────

class MachineCreate(BaseModel):
    company_id: Optional[int] = None
    department_id: Optional[str] = None
    asset_code: str = Field(..., max_length=20)
    name: str = Field(..., max_length=150)
    machine_category: str = Field(..., max_length=30)
    manufacturer: Optional[str] = Field(None, max_length=100)
    model: Optional[str] = Field(None, max_length=100)
    serial_number: Optional[str] = Field(None, max_length=100)
    manufacture_year: Optional[int] = None
    purchase_date: Optional[str] = None
    location_id: Optional[str] = None
    work_cell_id: Optional[str] = None
    num_axes: Optional[int] = None
    max_dim_x_mm: Optional[float] = None
    max_dim_y_mm: Optional[float] = None
    max_dim_z_mm: Optional[float] = None
    max_workpiece_weight_kg: Optional[float] = None
    max_spindle_rpm: Optional[int] = None
    positioning_accuracy_mm: Optional[float] = None
    repeatability_mm: Optional[float] = None
    tech_specs: Optional[dict] = None
    machine_rate_eur_hour: float = Field(0.0, ge=0)
    status: str = Field('available', max_length=20)
    maintenance_interval_hours: Optional[float] = None
    total_hours_operated: float = Field(0.0, ge=0)
    calibration_required: bool = False
    calibration_interval_days: Optional[int] = None
    rated_power_kw: Optional[float] = None
    avg_power_kw: Optional[float] = None
    energy_class: Optional[str] = Field(None, max_length=10)
    target_oee_pct: Optional[float] = Field(85.0, ge=0, le=100)
    target_availability_pct: Optional[float] = Field(90.0, ge=0, le=100)
    target_performance_pct: Optional[float] = Field(95.0, ge=0, le=100)
    target_quality_pct: Optional[float] = Field(99.5, ge=0, le=100)
    purchase_cost_eur: Optional[float] = None
    depreciation_years: Optional[int] = None
    residual_value_eur: Optional[float] = None
    insurance_value_eur: Optional[float] = None
    maintenance_budget_eur_year: Optional[float] = None
    opcua_endpoint: Optional[str] = Field(None, max_length=200)
    iot_device_id: Optional[str] = Field(None, max_length=100)
    is_iot_connected: bool = False
    notes: Optional[str] = Field(None, max_length=1000)


class MachineUpdate(BaseModel):
    company_id: Optional[int] = None
    department_id: Optional[str] = None
    asset_code: Optional[str] = Field(None, max_length=20)
    name: Optional[str] = Field(None, max_length=150)
    machine_category: Optional[str] = Field(None, max_length=30)
    manufacturer: Optional[str] = Field(None, max_length=100)
    model: Optional[str] = Field(None, max_length=100)
    serial_number: Optional[str] = Field(None, max_length=100)
    manufacture_year: Optional[int] = None
    purchase_date: Optional[str] = None
    location_id: Optional[str] = None
    work_cell_id: Optional[str] = None
    num_axes: Optional[int] = None
    max_dim_x_mm: Optional[float] = None
    max_dim_y_mm: Optional[float] = None
    max_dim_z_mm: Optional[float] = None
    max_workpiece_weight_kg: Optional[float] = None
    max_spindle_rpm: Optional[int] = None
    positioning_accuracy_mm: Optional[float] = None
    repeatability_mm: Optional[float] = None
    tech_specs: Optional[dict] = None
    machine_rate_eur_hour: Optional[float] = Field(None, ge=0)
    status: Optional[str] = Field(None, max_length=20)
    maintenance_interval_hours: Optional[float] = None
    last_maintenance_date: Optional[str] = None
    next_maintenance_date: Optional[str] = None
    total_hours_operated: Optional[float] = Field(None, ge=0)
    mtbf_hours: Optional[float] = None
    mttr_hours: Optional[float] = None
    calibration_required: Optional[bool] = None
    calibration_interval_days: Optional[int] = None
    last_calibration_date: Optional[str] = None
    next_calibration_date: Optional[str] = None
    calibration_certificate_ref: Optional[str] = Field(None, max_length=100)
    rated_power_kw: Optional[float] = None
    avg_power_kw: Optional[float] = None
    energy_class: Optional[str] = Field(None, max_length=10)
    target_oee_pct: Optional[float] = Field(None, ge=0, le=100)
    target_availability_pct: Optional[float] = Field(None, ge=0, le=100)
    target_performance_pct: Optional[float] = Field(None, ge=0, le=100)
    target_quality_pct: Optional[float] = Field(None, ge=0, le=100)
    purchase_cost_eur: Optional[float] = None
    depreciation_years: Optional[int] = None
    residual_value_eur: Optional[float] = None
    insurance_value_eur: Optional[float] = None
    maintenance_budget_eur_year: Optional[float] = None
    opcua_endpoint: Optional[str] = Field(None, max_length=200)
    iot_device_id: Optional[str] = Field(None, max_length=100)
    is_iot_connected: Optional[bool] = None
    notes: Optional[str] = Field(None, max_length=1000)


class PhaseAssignmentCreate(BaseModel):
    phase_type_id: str
    machine_rate_override: Optional[float] = Field(None, ge=0)
    is_primary: bool = True
    notes: Optional[str] = Field(None, max_length=300)


class MaintenanceLogCreate(BaseModel):
    maintenance_type: str = Field(..., max_length=20)
    intervention_date: Optional[str] = None
    technician_id: Optional[str] = None
    hours_at_intervention: Optional[float] = None
    duration_hours: Optional[float] = None
    machine_stopped_hours: Optional[float] = None
    description: str = Field(..., max_length=500)
    root_cause: Optional[str] = Field(None, max_length=300)
    parts_replaced: Optional[list] = None
    total_cost_eur: Optional[float] = None
    next_maintenance_date: Optional[str] = None
    notes: Optional[str] = Field(None, max_length=500)


class CalibrationCreate(BaseModel):
    calibration_date: str
    expiry_date: str
    certificate_number: str = Field(..., max_length=100)
    calibration_body: Optional[str] = Field(None, max_length=200)
    result: str = Field('passed', max_length=20)
    uncertainty_declared: Optional[str] = Field(None, max_length=100)
    document_path: Optional[str] = Field(None, max_length=500)
    performed_by: Optional[str] = None
    notes: Optional[str] = Field(None, max_length=500)


# ── Helpers ──────────────────────────────────────────────────────

VALID_CATEGORIES = [
    'cnc_mill', 'cnc_lathe', 'grinder', 'edm_wire', 'edm_sink',
    'saw', 'press_mechanical', 'press_hydraulic', 'press_servo',
    'feeder', 'cmm', 'bench', 'other',
    'welder', 'degreaser', 'vibratory_finisher', 'tumbler', 'fixture'
]

VALID_STATUSES = ['available', 'in_use', 'maintenance', 'breakdown', 'retired', 'decommissioned']

VALID_MAINTENANCE_TYPES = ['preventive', 'corrective', 'predictive', 'calibration', 'inspection', 'upgrade']


@catch_api_errors
def _get_machine_or_404(db: Database, machine_id: UUID) -> dict:
    result = db.execute_query(
        "SELECT id, asset_code, name FROM master.machines WHERE id = ? AND is_active = 1",
        [str(machine_id)]
    )
    if not result:
        raise HTTPException(404, f"Maquina {machine_id} no encontrada")
    return result[0]


# ══════════════════════════════════════════════════════════════════
# 1. CRUD PRINCIPAL: master.machines
# ══════════════════════════════════════════════════════════════════

@router.get("/")
@catch_api_errors
def list_machines(
    category: Optional[str] = None,
    status: Optional[str] = None,
    search: Optional[str] = None,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista todas las maquinas activas desde v_machine_status con paginacion."""
    conditions = ["1=1"]
    params = []

    # RLS: filtro por company_id del JWT
    rls_sql, rls_params = rls_company_filter(current_user, "")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if category:
        conditions.append("machine_category = ?")
        params.append(category)
    if status:
        conditions.append("status = ?")
        params.append(status)
    if search:
        conditions.append("(asset_code LIKE ? OR name LIKE ? OR manufacturer LIKE ?)")
        params.extend([f"%{search}%"] * 3)

    where = " AND ".join(conditions)

    total = db.execute_scalar(
        f"SELECT COUNT(*) FROM master.v_machine_status WHERE {where}", params
    ) or 0

    query = f"""
        SELECT id, company_id, company_name, department_id, department_name,
               asset_code, name, machine_category,
               manufacturer, model, serial_number,
               status, machine_rate_eur_hour,
               location_name, work_cell_name,
               num_axes, max_dim_x_mm, max_dim_y_mm, max_dim_z_mm, max_spindle_rpm,
               positioning_accuracy_mm, repeatability_mm,
               total_hours_operated,
               maintenance_alert, days_to_maintenance,
               calibration_alert, days_to_calibration,
               target_oee_pct,
               assigned_phases,
               rated_power_kw, energy_class,
               purchase_cost_eur, annual_depreciation_eur,
               is_iot_connected,
               notes
        FROM master.v_machine_status
        WHERE {where}
        ORDER BY asset_code
        {pagination.sql_clause}
    """
    items = db.execute_query(query, params)
    return paginated_response(items, total, pagination)


@router.get("/categories/list")
@catch_api_errors
def list_categories(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista de categorias de maquina con conteo."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(
        f"""SELECT machine_category, COUNT(*) AS total,
                  SUM(CASE WHEN status='available' THEN 1 ELSE 0 END) AS available,
                  SUM(CASE WHEN status='in_use' THEN 1 ELSE 0 END) AS in_use,
                  SUM(CASE WHEN status='maintenance' THEN 1 ELSE 0 END) AS in_maintenance,
                  SUM(CASE WHEN status='breakdown' THEN 1 ELSE 0 END) AS breakdown
           FROM master.machines
           WHERE is_active = 1 AND {rls_sql}
           GROUP BY machine_category
           ORDER BY machine_category""",
        rls_params or None,
    )


@router.get("/alerts/dashboard")
@catch_api_errors
def machine_alerts(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Alertas activas: mantenimiento vencido + calibracion vencida."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(
        f"""SELECT asset_code, name, machine_category,
                  maintenance_alert, days_to_maintenance,
                  calibration_alert, days_to_calibration
           FROM master.v_machine_status
           WHERE {rls_sql} AND (maintenance_alert IN ('overdue', 'due_soon')
              OR calibration_alert IN ('expired', 'expiring_soon'))
           ORDER BY
             CASE maintenance_alert WHEN 'overdue' THEN 0 WHEN 'due_soon' THEN 1 ELSE 9 END,
             CASE calibration_alert WHEN 'expired' THEN 0 WHEN 'expiring_soon' THEN 1 ELSE 9 END""",
        rls_params or None,
    )


@router.get("/lookup/companies")
@catch_api_errors
def list_companies(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista empresas activas (para selectores).

    NOTA (2026-06-08): box00_adn.companies tiene PK `id` (NO `company_id`).
    El filtro RLS estandar inyecta `company_id = ?`, inexistente aqui; se aplica
    el filtro sobre la columna real `id`."""
    from app.api.dependencies import SecurityLevel
    level = current_user.get("security_level", 0)
    if level >= SecurityLevel.SOVEREIGN:
        return db.execute_query(
            "SELECT id AS company_id, name FROM box00_adn.companies WHERE is_active = 1 ORDER BY name"
        )
    return db.execute_query(
        "SELECT id AS company_id, name FROM box00_adn.companies WHERE is_active = 1 AND id = ? ORDER BY name",
        [current_user["company_id"]],
    )


@router.get("/lookup/departments")
@catch_api_errors
def list_departments(
    company_id: Optional[int] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista departamentos activos, filtrable por empresa."""
    rls_sql, rls_params = rls_company_filter(current_user)
    if company_id:
        return db.execute_query(
            f"SELECT id, name, company_id FROM box00_adn.departments WHERE company_id = ? AND is_active = 1 AND {rls_sql} ORDER BY name",
            [company_id] + rls_params
        )
    return db.execute_query(
        f"SELECT id, name, company_id FROM box00_adn.departments WHERE is_active = 1 AND {rls_sql} ORDER BY company_id, name",
        rls_params or None
    )


# ══════════════════════════════════════════════════════════════════
# 5. ESPECIFICACIONES POR CATEGORIA: machine_category_fields + field_values
# (Moved before /{machine_id} to avoid route shadowing)
# ══════════════════════════════════════════════════════════════════

@router.get("/specs/categories")
@catch_api_errors
def list_spec_categories(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista de categorias con sus campos especificos definidos."""
    return db.execute_query(
        """SELECT machine_category, COUNT(*) as field_count,
                  SUM(CASE WHEN is_required = 1 THEN 1 ELSE 0 END) as required_fields
           FROM master.machine_category_fields
           WHERE is_active = 1
           GROUP BY machine_category
           ORDER BY machine_category"""
    )


@router.get("/specs/fields/{category}")
@catch_api_errors
def get_category_fields(
    category: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener los campos especificos definidos para una categoria con agrupación y validación."""
    fields = db.execute_query(
        """SELECT id, field_name, field_label, field_type,
                  is_required, default_value, sort_order,
                  group_name, unit, min_value, max_value
           FROM master.machine_category_fields
           WHERE machine_category = ? AND is_active = 1
           ORDER BY group_name, sort_order""",
        [category]
    )
    if not fields:
        raise HTTPException(404, f"No hay campos definidos para categoria '{category}'")
    return fields


@router.get("/specs/completeness")
@catch_api_errors
def specs_completeness(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vista de completitud de especificaciones por maquina."""
    return db.execute_query(
        """SELECT asset_code, name, machine_category, manufacturer,
                  specs_count, total_fields, spec_completeness_pct
           FROM master.v_machine_specs
           WHERE is_active = 1
           ORDER BY spec_completeness_pct DESC, machine_category"""
    )


@router.get("/{machine_id}")
@catch_api_errors
def get_machine(
    machine_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle completo de una maquina desde v_machine_status."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    result = db.execute_query(
        f"SELECT * FROM master.v_machine_status WHERE id = ? AND {rls_sql}",
        [str(machine_id)] + rls_params,
    )
    if not result:
        raise HTTPException(404, f"Maquina {machine_id} no encontrada")
    # Obtener tech_specs por separado (no está en la vista)
    specs = db.execute_query(
        "SELECT tech_specs FROM master.machines WHERE id = ? AND is_active = 1",
        [str(machine_id)]
    )
    machine = result[0]
    machine["tech_specs"] = json.loads(specs[0]["tech_specs"]) if specs and specs[0]["tech_specs"] else None
    return machine


@router.post("/", status_code=201)
@catch_api_errors
async def create_machine(
    data: MachineCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crear nueva maquina herramienta."""
    if data.machine_category not in VALID_CATEGORIES:
        raise HTTPException(400, f"Categoria invalida: {data.machine_category}. Validas: {VALID_CATEGORIES}")
    if data.status not in VALID_STATUSES:
        raise HTTPException(400, f"Estado invalido: {data.status}. Validos: {VALID_STATUSES}")

    company_id = current_user["company_id"]

    # RLS: check uniqueness within user's company scope
    rls_sql, rls_params = rls_company_filter(current_user, "")
    existing = db.execute_query(
        f"SELECT id FROM master.machines WHERE asset_code = ? AND {rls_sql} AND is_active = 1",
        [data.asset_code] + rls_params
    )
    if existing:
        raise HTTPException(400, f"Ya existe una maquina con asset_code '{data.asset_code}'")

    async def perform_create_machine():
        tech_specs_json = json.dumps(data.tech_specs) if data.tech_specs else None
        db.execute_non_query(
            """INSERT INTO master.machines (
                company_id, department_id, asset_code, name, machine_category,
                manufacturer, model, serial_number, manufacture_year, purchase_date,
                location_id, work_cell_id,
                num_axes, max_dim_x_mm, max_dim_y_mm, max_dim_z_mm,
                max_workpiece_weight_kg, max_spindle_rpm,
                positioning_accuracy_mm, repeatability_mm,
                tech_specs,
                machine_rate_eur_hour, status,
                maintenance_interval_hours, total_hours_operated,
                calibration_required, calibration_interval_days,
                rated_power_kw, avg_power_kw, energy_class,
                target_oee_pct, target_availability_pct, target_performance_pct, target_quality_pct,
                purchase_cost_eur, depreciation_years, residual_value_eur, insurance_value_eur,
                maintenance_budget_eur_year,
                opcua_endpoint, iot_device_id, is_iot_connected,
                notes, created_by
            ) VALUES (
                ?, ?, ?, ?, ?,
                ?, ?, ?, ?, ?,
                ?, ?,
                ?, ?, ?, ?,
                ?, ?,
                ?, ?,
                ?,
                ?, ?,
                ?, ?,
                ?, ?,
                ?, ?, ?,
                ?, ?, ?, ?,
                ?, ?, ?, ?,
                ?,
                ?, ?, ?,
                ?, ?
            )""",
            [
                company_id, data.department_id, data.asset_code, data.name, data.machine_category,
                data.manufacturer, data.model, data.serial_number, data.manufacture_year, data.purchase_date,
                data.location_id, data.work_cell_id,
                data.num_axes, data.max_dim_x_mm, data.max_dim_y_mm, data.max_dim_z_mm,
                data.max_workpiece_weight_kg, data.max_spindle_rpm,
                data.positioning_accuracy_mm, data.repeatability_mm,
                tech_specs_json,
                data.machine_rate_eur_hour, data.status,
                data.maintenance_interval_hours, data.total_hours_operated,
                1 if data.calibration_required else 0, data.calibration_interval_days,
                data.rated_power_kw, data.avg_power_kw, data.energy_class,
                data.target_oee_pct, data.target_availability_pct, data.target_performance_pct, data.target_quality_pct,
                data.purchase_cost_eur, data.depreciation_years, data.residual_value_eur, data.insurance_value_eur,
                data.maintenance_budget_eur_year,
                data.opcua_endpoint, data.iot_device_id, 1 if data.is_iot_connected else 0,
                data.notes, current_user.get("staff_id"),
            ]
        )

        created = db.execute_query(
            "SELECT id, asset_code, name, machine_category, status FROM master.machines WHERE asset_code = ? AND company_id = ? AND is_active = 1",
            [data.asset_code, company_id]
        )
        # Audit trail
        if created:
            db.execute_non_query(
                """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
                   VALUES (?, ?, ?, ?, ?, ?, ?)""",
                ["machines", "master", "CREATE", str(created[0]["id"]), current_user.get("email", "system"),
                 current_user.get("staff_id"), f"Machine {data.asset_code} created"]
            )
        logger.info("Machine created: %s (%s)", data.asset_code, data.name)
        return created[0] if created else {"message": f"Maquina '{data.asset_code}' creada"}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_create_machine,
            operation_name="create_machine"
        )
    except DatabaseFailureError as e:
        logger.error(f"Machine creation failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


@router.put("/{machine_id}")
@catch_api_errors
async def update_machine(
    machine_id: UUID,
    data: MachineUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualizar campos de una maquina existente."""
    _get_machine_or_404(db, machine_id)

    if data.machine_category is not None and data.machine_category not in VALID_CATEGORIES:
        raise HTTPException(400, f"Categoria invalida: {data.machine_category}")
    if data.status is not None and data.status not in VALID_STATUSES:
        raise HTTPException(400, f"Estado invalido: {data.status}")

    async def perform_update_machine():
        updates = []
        params = []

        field_map = {
            "company_id": "company_id", "department_id": "department_id",
            "asset_code": "asset_code", "name": "name", "machine_category": "machine_category",
            "manufacturer": "manufacturer", "model": "model", "serial_number": "serial_number",
            "manufacture_year": "manufacture_year", "purchase_date": "purchase_date",
            "location_id": "location_id", "work_cell_id": "work_cell_id",
            "num_axes": "num_axes", "max_dim_x_mm": "max_dim_x_mm",
            "max_dim_y_mm": "max_dim_y_mm", "max_dim_z_mm": "max_dim_z_mm",
            "max_workpiece_weight_kg": "max_workpiece_weight_kg", "max_spindle_rpm": "max_spindle_rpm",
            "positioning_accuracy_mm": "positioning_accuracy_mm", "repeatability_mm": "repeatability_mm",
            "machine_rate_eur_hour": "machine_rate_eur_hour", "status": "status",
            "maintenance_interval_hours": "maintenance_interval_hours",
            "last_maintenance_date": "last_maintenance_date", "next_maintenance_date": "next_maintenance_date",
            "total_hours_operated": "total_hours_operated", "mtbf_hours": "mtbf_hours", "mttr_hours": "mttr_hours",
            "calibration_interval_days": "calibration_interval_days",
            "last_calibration_date": "last_calibration_date", "next_calibration_date": "next_calibration_date",
            "calibration_certificate_ref": "calibration_certificate_ref",
            "rated_power_kw": "rated_power_kw", "avg_power_kw": "avg_power_kw", "energy_class": "energy_class",
            "target_oee_pct": "target_oee_pct", "target_availability_pct": "target_availability_pct",
            "target_performance_pct": "target_performance_pct", "target_quality_pct": "target_quality_pct",
            "purchase_cost_eur": "purchase_cost_eur", "depreciation_years": "depreciation_years",
            "residual_value_eur": "residual_value_eur", "insurance_value_eur": "insurance_value_eur",
            "maintenance_budget_eur_year": "maintenance_budget_eur_year",
            "opcua_endpoint": "opcua_endpoint", "iot_device_id": "iot_device_id",
            "notes": "notes",
        }

        for py_field, sql_col in field_map.items():
            val = getattr(data, py_field, None)
            if val is not None:
                updates.append(f"{sql_col} = ?")
                params.append(val)

        # Boolean fields (explicit check for not None)
        if data.calibration_required is not None:
            updates.append("calibration_required = ?")
            params.append(1 if data.calibration_required else 0)
        if data.is_iot_connected is not None:
            updates.append("is_iot_connected = ?")
            params.append(1 if data.is_iot_connected else 0)

        # JSON field
        if data.tech_specs is not None:
            updates.append("tech_specs = ?")
            params.append(json.dumps(data.tech_specs))

        if not updates:
            raise HTTPException(400, "No hay campos para actualizar")

        updates.append("modified_at = SYSDATETIME()")
        updates.append("modified_by = ?")
        params.append(current_user.get("staff_id"))
        params.append(str(machine_id))

        db.execute_non_query(
            f"UPDATE master.machines SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
            params
        )
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["machines", "master", "UPDATE", str(machine_id), current_user.get("email", "system"),
             current_user.get("staff_id"), "Machine updated"]
        )
        logger.info("Machine updated: %s", machine_id)
        return {"message": "Maquina actualizada"}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_update_machine,
            operation_name="update_machine"
        )
    except DatabaseFailureError as e:
        logger.error(f"Machine update failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


@router.delete("/{machine_id}")
@catch_api_errors
def delete_machine(
    machine_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Soft-delete de una maquina."""
    machine = _get_machine_or_404(db, machine_id)

    # Verificar que no tiene fases activas asignadas
    in_use = db.execute_query(
        "SELECT COUNT(*) AS cnt FROM maintenance.of_component_phases WHERE machine_id = ? AND status = 'in_progress' AND is_active = 1",
        [str(machine_id)]
    )
    if in_use and in_use[0]["cnt"] > 0:
        raise HTTPException(400, f"No se puede eliminar: {in_use[0]['cnt']} fases activas asignadas")

    db.execute_non_query(
        "UPDATE master.machines SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ? WHERE id = ?",
        [current_user.get("staff_id"), str(machine_id)]
    )
    logger.info("Machine deleted: %s (%s)", machine["asset_code"], machine["name"])
    return {"message": f"Maquina '{machine['asset_code']}' eliminada"}



# ══════════════════════════════════════════════════════════════════
# 2. ASIGNACIÓN DE FASES: master.machine_phase_assignments
# ══════════════════════════════════════════════════════════════════

@router.get("/{machine_id}/phases")
@catch_api_errors
def list_machine_phases(
    machine_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar fases asignadas a una maquina."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "mpa.")
    _get_machine_or_404(db, machine_id)
    return db.execute_query(
        """SELECT mpa.machine_id, mpa.phase_type_id,
                  pt.code AS phase_code, pt.name AS phase_name,
                  pt.default_sequence,
                  mpa.machine_rate_override,
                  mpa.is_primary, mpa.notes, mpa.is_active
           FROM master.machine_phase_assignments mpa
           JOIN master.manufacturing_phase_types pt ON pt.id = mpa.phase_type_id
           WHERE mpa.machine_id = ? AND mpa.is_active = 1
           AND {rls_sql}
           ORDER BY pt.default_sequence""",
        [str(machine_id)]
    )


@router.post("/{machine_id}/phases", status_code=201)
@catch_api_errors
def assign_phase_to_machine(
    machine_id: UUID,
    data: PhaseAssignmentCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Asignar una fase a una maquina."""
    _get_machine_or_404(db, machine_id)

    existing = db.execute_query(
        "SELECT machine_id FROM master.machine_phase_assignments WHERE machine_id = ? AND phase_type_id = ? AND is_active = 1",
        [str(machine_id), data.phase_type_id]
    )
    if existing:
        raise HTTPException(400, "Esta fase ya esta asignada a esta maquina")

    db.execute_non_query(
        """INSERT INTO master.machine_phase_assignments (machine_id, phase_type_id, machine_rate_override, is_primary, notes, created_by)
           VALUES (?, ?, ?, ?, ?, ?)""",
        [str(machine_id), data.phase_type_id, data.machine_rate_override,
         1 if data.is_primary else 0, data.notes, current_user.get("staff_id")]
    )
    logger.info("Phase %s assigned to machine %s", data.phase_type_id, machine_id)
    return {"message": "Fase asignada a la maquina"}


@router.delete("/{machine_id}/phases/{phase_type_id}")
@catch_api_errors
def unassign_phase_from_machine(
    machine_id: UUID,
    phase_type_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Desasignar una fase de una maquina."""
    db.execute_non_query(
        "UPDATE master.machine_phase_assignments SET is_active = 0 WHERE machine_id = ? AND phase_type_id = ? AND is_active = 1",
        [str(machine_id), str(phase_type_id)]
    )
    return {"message": "Fase desasignada de la maquina"}


# ══════════════════════════════════════════════════════════════════
# 3. MANTENIMIENTO: maintenance.machine_maintenance_log
# ══════════════════════════════════════════════════════════════════

@router.get("/{machine_id}/maintenance")
@catch_api_errors
def list_maintenance_log(
    machine_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Historial de mantenimiento de una maquina con paginacion."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "mml.")
    _get_machine_or_404(db, machine_id)
    mid = str(machine_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.machine_maintenance_log WHERE machine_id = ? AND is_active = 1",
        [mid],
    ) or 0
    items = db.execute_query(
        f"""SELECT mml.id, mml.maintenance_type, mml.intervention_date,
                  st.first_name + ' ' + st.last_name AS technician_name,
                  mml.hours_at_intervention, mml.duration_hours, mml.machine_stopped_hours,
                  mml.description, mml.root_cause, mml.parts_replaced,
                  mml.total_cost_eur, mml.next_maintenance_date, mml.notes
           FROM maintenance.machine_maintenance_log mml
           LEFT JOIN box00_adn.staff st ON st.id = mml.technician_id
           WHERE mml.machine_id = ? AND mml.is_active = 1
           AND {rls_sql}
           ORDER BY mml.intervention_date DESC
           {pagination.sql_clause}""",
        [mid],
    )
    return paginated_response(items, total, pagination)


@router.post("/{machine_id}/maintenance", status_code=201)
@catch_api_errors
def create_maintenance_log(
    machine_id: UUID,
    data: MaintenanceLogCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Registrar una intervencion de mantenimiento y actualizar la maquina."""
    machine = _get_machine_or_404(db, machine_id)

    if data.maintenance_type not in VALID_MAINTENANCE_TYPES:
        raise HTTPException(400, f"Tipo invalido: {data.maintenance_type}. Validos: {VALID_MAINTENANCE_TYPES}")

    parts_json = json.dumps(data.parts_replaced) if data.parts_replaced else None

    with db.transaction() as tx:
        tx.execute(
            """INSERT INTO maintenance.machine_maintenance_log (
                machine_id, company_id, maintenance_type,
                intervention_date, technician_id,
                hours_at_intervention, duration_hours, machine_stopped_hours,
                description, root_cause, parts_replaced,
                total_cost_eur, next_maintenance_date, notes, created_by
            ) VALUES (?, ?, ?, ISNULL(?, CAST(SYSDATETIME() AS DATE)), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
            [
                str(machine_id), current_user.get("company_id", 20), data.maintenance_type,
                data.intervention_date, data.technician_id,
                data.hours_at_intervention, data.duration_hours, data.machine_stopped_hours,
                data.description, data.root_cause, parts_json,
                data.total_cost_eur, data.next_maintenance_date, data.notes,
                current_user.get("staff_id"),
            ]
        )

        # Actualizar maquina con datos del mantenimiento
        update_parts = ["modified_at = SYSDATETIME()"]
        update_params = []
        if data.intervention_date:
            update_parts.append("last_maintenance_date = ?")
            update_params.append(data.intervention_date)
        if data.next_maintenance_date:
            update_parts.append("next_maintenance_date = ?")
            update_params.append(data.next_maintenance_date)
        if data.hours_at_intervention:
            update_parts.append("total_hours_operated = ?")
            update_params.append(data.hours_at_intervention)

        if update_params:
            update_params.append(str(machine_id))
            tx.execute(
                f"UPDATE master.machines SET {', '.join(update_parts)} WHERE id = ? AND is_active = 1",
                update_params
            )

    logger.info("Maintenance logged for %s: %s", machine["asset_code"], data.maintenance_type)
    return {"message": f"Intervencion {data.maintenance_type} registrada para {machine['asset_code']}"}


# ══════════════════════════════════════════════════════════════════
# 4. CALIBRACIONES: maintenance.machine_calibrations
# ══════════════════════════════════════════════════════════════════

@router.get("/{machine_id}/calibrations")
@catch_api_errors
def list_calibrations(
    machine_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Historial de calibraciones de una maquina con paginacion."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "mc.")
    _get_machine_or_404(db, machine_id)
    mid = str(machine_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.machine_calibrations WHERE machine_id = ? AND is_active = 1",
        [mid],
    ) or 0
    items = db.execute_query(
        f"""SELECT mc.id, mc.calibration_date, mc.expiry_date,
                  mc.certificate_number, mc.calibration_body, mc.result,
                  mc.uncertainty_declared, mc.document_path,
                  st.first_name + ' ' + st.last_name AS performed_by_name,
                  mc.notes,
                  CASE WHEN mc.expiry_date < CAST(SYSDATETIME() AS DATE) THEN 'expired'
                       WHEN DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), mc.expiry_date) <= 30 THEN 'expiring_soon'
                       ELSE 'ok'
                  END AS validity_status
           FROM maintenance.machine_calibrations mc
           LEFT JOIN box00_adn.staff st ON st.id = mc.performed_by
           WHERE mc.machine_id = ? AND mc.is_active = 1
           AND {rls_sql}
           ORDER BY mc.calibration_date DESC
           {pagination.sql_clause}""",
        [mid],
    )
    return paginated_response(items, total, pagination)


@router.post("/{machine_id}/calibrations", status_code=201)
@catch_api_errors
def create_calibration(
    machine_id: UUID,
    data: CalibrationCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Registrar una calibracion y actualizar la maquina."""
    machine = _get_machine_or_404(db, machine_id)

    if data.result not in ('passed', 'conditional', 'failed'):
        raise HTTPException(400, f"Resultado invalido: {data.result}. Validos: passed, conditional, failed")

    with db.transaction() as tx:
        tx.execute(
            """INSERT INTO maintenance.machine_calibrations (
                machine_id, company_id, calibration_date, expiry_date,
                certificate_number, calibration_body, result,
                uncertainty_declared, document_path, performed_by, notes, created_by
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
            [
                str(machine_id), current_user.get("company_id", 20),
                data.calibration_date, data.expiry_date,
                data.certificate_number, data.calibration_body, data.result,
                data.uncertainty_declared, data.document_path, data.performed_by,
                data.notes, current_user.get("staff_id"),
            ]
        )

        # Actualizar la maquina con la nueva calibracion
        tx.execute(
            """UPDATE master.machines SET
                last_calibration_date = ?,
                next_calibration_date = ?,
                calibration_certificate_ref = ?,
                modified_at = SYSDATETIME()
               WHERE id = ? AND is_active = 1""",
            [data.calibration_date, data.expiry_date, data.certificate_number, str(machine_id)]
        )

    logger.info("Calibration %s registered for %s (result: %s)", data.certificate_number, machine["asset_code"], data.result)
    return {"message": f"Calibracion {data.certificate_number} registrada para {machine['asset_code']}"}


@router.get("/{machine_id}/specs")
@catch_api_errors
def get_machine_specs(
    machine_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener las especificaciones tecnicas de una maquina."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "cf.")
    machine = _get_machine_or_404(db, machine_id)
    specs = db.execute_query(
        """SELECT cf.field_name, cf.field_label, cf.field_type,
                  cf.is_required, fv.field_value, cf.sort_order
           FROM master.machine_category_fields cf
           LEFT JOIN master.machine_field_values fv
             ON fv.field_id = cf.id AND fv.machine_id = ?
           WHERE cf.machine_category = (
             SELECT machine_category FROM master.machines WHERE id = ?
           ) AND cf.is_active = 1
           AND {rls_sql}
           ORDER BY cf.sort_order""",
        [str(machine_id), str(machine_id)]
    )
    return {"machine_id": str(machine_id), "asset_code": machine["asset_code"], "specs": specs}


class SpecValueUpdate(BaseModel):
    field_name: str = Field(..., max_length=50)
    field_value: str = Field(..., max_length=200)


@router.put("/{machine_id}/specs")
@catch_api_errors
def update_machine_specs(
    machine_id: UUID,
    specs: List[SpecValueUpdate],
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualizar especificaciones de una maquina (upsert por field_name).

    Refactor ADR-010 V2 (cero N+1): pre-fetch fields + bulk MERGE via OPENJSON.
    """
    machine = _get_machine_or_404(db, machine_id)
    if not specs:
        return {"message": f"0 especificaciones actualizadas para {machine['asset_code']}"}

    cat = db.execute_query(
        "SELECT machine_category FROM master.machines WHERE id = ?", [str(machine_id)]
    )[0]["machine_category"]

    field_names = [s.field_name for s in specs]
    placeholders = ",".join(["?"] * len(field_names))
    fields_rows = db.execute_query(
        f"""SELECT field_name, id FROM master.machine_category_fields
            WHERE machine_category = ? AND field_name IN ({placeholders}) AND is_active = 1""",
        [cat] + field_names,
    )
    field_id_by_name = {row["field_name"]: str(row["id"]) for row in fields_rows}

    payload = [
        {"machine_id": str(machine_id), "field_id": field_id_by_name[s.field_name], "field_value": s.field_value}
        for s in specs if s.field_name in field_id_by_name
    ]
    if not payload:
        return {"message": f"0 especificaciones actualizadas para {machine['asset_code']}"}

    import json as _json
    db.execute_non_query(
        """MERGE master.machine_field_values AS tgt
           USING (
               SELECT
                   CAST(j.machine_id AS UNIQUEIDENTIFIER) AS machine_id,
                   CAST(j.field_id   AS UNIQUEIDENTIFIER) AS field_id,
                   j.field_value
               FROM OPENJSON(?) WITH (
                   machine_id  NVARCHAR(50)  '$.machine_id',
                   field_id    NVARCHAR(50)  '$.field_id',
                   field_value NVARCHAR(MAX) '$.field_value'
               ) j
           ) AS src
              ON tgt.machine_id = src.machine_id AND tgt.field_id = src.field_id
           WHEN MATCHED THEN UPDATE SET field_value = src.field_value
           WHEN NOT MATCHED THEN
               INSERT (id, machine_id, field_id, field_value)
               VALUES (NEWID(), src.machine_id, src.field_id, src.field_value);""",
        [_json.dumps(payload)],
    )

    updated = len(payload)
    logger.info("Machine %s specs updated: %d fields", machine["asset_code"], updated)
    return {"message": f"{updated} especificaciones actualizadas para {machine['asset_code']}"}
