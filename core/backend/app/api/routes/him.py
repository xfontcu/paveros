"""Rutas API para HIM Interventions (Hoja de Intervención de Matricería) — PaverBD
Formulario digital HIM0003 v2.0: reemplaza el formulario en papel de los matriceros.

Endpoints:
  GET  /interventions            — Lista paginada con filtros
  GET  /interventions/{id}       — Detalle completo (tasks + approvals + verifications)
  POST /interventions            — Crear HIM (auto-fill desde die_id)
  PUT  /interventions/{id}       — Actualizar HIM
  POST /interventions/{id}/tasks — Añadir tarea matricería
  POST /interventions/{id}/approve   — Aprobar (matriceria/produccion/eficacia/calidad)
  POST /interventions/{id}/verify    — Añadir verificación
  GET  /interventions/die/{die_id}/history — Historial HIM de un troquel
  GET  /dropdowns                — Valores dropdown para el formulario
"""

import logging
from typing import Optional
from uuid import UUID, uuid4
from datetime import date, datetime
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ══════════════════════════════════════════════════════════════════════════════
# Schemas
# ══════════════════════════════════════════════════════════════════════════════

class HimCreate(BaseModel):
    die_id: str
    incident_date: Optional[str] = None
    incident_time: Optional[str] = None
    incident_type: str = "desgaste"
    incident_description: Optional[str] = None
    affected_module: Optional[str] = None
    frequency: Optional[str] = None
    times_occurred: Optional[int] = None
    production_stopped: bool = False
    pieces_affected: Optional[int] = None
    root_cause_category: Optional[str] = None
    root_cause_detail: Optional[str] = None
    ot_type: int = 3
    component_def_id: Optional[str] = None
    component_position: Optional[str] = None
    component_instance_id: Optional[str] = None
    component_smart_code: Optional[str] = None
    action_taken: Optional[str] = None
    action_detail: Optional[str] = None
    result: Optional[str] = None
    priority: Optional[str] = "normal"


class HimUpdate(BaseModel):
    incident_type: Optional[str] = None
    incident_description: Optional[str] = None
    affected_module: Optional[str] = None
    frequency: Optional[str] = None
    times_occurred: Optional[int] = None
    production_stopped: Optional[bool] = None
    pieces_affected: Optional[int] = None
    root_cause_category: Optional[str] = None
    root_cause_detail: Optional[str] = None
    ot_type: Optional[int] = None
    component_def_id: Optional[str] = None
    component_position: Optional[str] = None
    component_instance_id: Optional[str] = None
    component_smart_code: Optional[str] = None
    action_taken: Optional[str] = None
    action_detail: Optional[str] = None
    result: Optional[str] = None
    status: Optional[str] = None


class HimTaskCreate(BaseModel):
    task_type: str
    task_description: Optional[str] = None
    operator_id: str
    machine_id: Optional[str] = None
    component_def_id: Optional[str] = None
    component_position: Optional[str] = None
    new_instance_id: Optional[str] = None
    old_instance_id: Optional[str] = None
    started_at: Optional[str] = None
    ended_at: Optional[str] = None
    duration_minutes: Optional[float] = None
    notes: Optional[str] = None


class HimApproveRequest(BaseModel):
    step_name: str = Field(..., pattern="^(matriceria|produccion|eficacia|calidad)$")
    status: str = Field(..., pattern="^(aprobado|rechazado|con_observaciones)$")
    observations: Optional[str] = None


class HimVerifyRequest(BaseModel):
    result: str = Field(..., pattern="^(ok|nok|parcial)$")
    verification_of_number: Optional[str] = None
    pieces_checked: Optional[int] = None
    observations: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════════
# Helpers
# ══════════════════════════════════════════════════════════════════════════════

@catch_api_errors
def _generate_him_number(db: Database, company_id: int) -> str:
    """Genera el siguiente número HIM: HIM-YYYY-NNNN"""
    year = datetime.now().year
    sql = """
        SELECT COUNT(*) + 1
        FROM maintenance.him_interventions
        WHERE company_id = ? AND YEAR(created_at) = ?
    """
    seq = db.execute_scalar(sql, (company_id, year))
    return f"HIM-{year}-{seq:04d}"


@catch_api_errors
def _auto_fill_die_data(db: Database, die_id: str, company_id: int) -> dict:
    """Auto-rellena datos del troquel, producto, máquina y OF activa."""
    # Die base data
    die = db.execute_query("""
        SELECT d.die_number, d.notes AS die_description, d.current_strokes,
               d.storage_location AS location, d.press_line_id
        FROM engineering.dies d
        WHERE d.id = ? AND d.company_id = ? AND d.is_active = 1
    """, (die_id, company_id))

    if not die:
        raise HTTPException(status_code=404, detail=f"Troquel {die_id} no encontrado")

    die_data = die[0]
    result = {
        "die_number": die_data["die_number"],
        "die_description": die_data.get("die_description"),
        "strokes_at_intervention": die_data.get("current_strokes"),
        "location": die_data.get("location"),
        "machine_id": None,
        "machine_code": None,
        "production_order_id": None,
        "production_order_number": None,
        "product_reference": None,
    }

    # Product reference from die_production_map
    prod = db.execute_query("""
        SELECT TOP 1 p.product_code + ' - ' + p.product_name AS product_ref
        FROM engineering.die_production_map dpm
        JOIN engineering.products p ON p.id = dpm.product_id
        WHERE dpm.die_id = ? AND dpm.is_active = 1
    """, (die_id,))
    if prod:
        result["product_reference"] = prod[0]["product_ref"]

    # Machine from press_line_id or current assignment
    if die_data.get("press_line_id"):
        machine = db.execute_query("""
            SELECT m.id, m.asset_code
            FROM master.machines m
            WHERE m.id = ? AND m.is_active = 1
        """, (str(die_data["press_line_id"]),))
        if machine:
            result["machine_id"] = str(machine[0]["id"])
            result["machine_code"] = machine[0]["asset_code"]

    # Active production order
    po = db.execute_query("""
        SELECT TOP 1 po.id, po.po_number
        FROM production.production_orders po
        WHERE po.die_id = ? AND po.status IN ('in_progress', 'pending', 'ready')
              AND po.is_active = 1
        ORDER BY po.created_at DESC
    """, (die_id,))
    if po:
        result["production_order_id"] = str(po[0]["id"])
        result["production_order_number"] = po[0]["order_number"]

    return result


# ══════════════════════════════════════════════════════════════════════════════
# Endpoints
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/interventions")
@catch_api_errors
def list_interventions(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    die_id: Optional[UUID] = None,
    incident_type: Optional[str] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    search: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista paginada de intervenciones HIM con filtros."""
    conditions = ["h.is_active = 1"]
    params = []

    rls_sql, rls_params = rls_company_filter(current_user, "h.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status:
        conditions.append("h.status = ?")
        params.append(status)
    if die_id:
        conditions.append("h.die_id = ?")
        params.append(str(die_id))
    if incident_type:
        conditions.append("h.incident_type = ?")
        params.append(incident_type)
    if date_from:
        conditions.append("h.incident_date >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("h.incident_date <= ?")
        params.append(date_to)
    if search:
        conditions.append("(h.him_number LIKE ? OR h.die_number LIKE ? OR h.die_description LIKE ?)")
        params.extend([f"%{search}%"] * 3)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    # Count
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.him_interventions h WHERE " + where, tuple(params)
    )

    # Data
    rows = db.execute_query("""
        SELECT h.id, h.him_number, h.him_version, h.incident_date, h.die_number,
               h.die_description, h.incident_type, h.affected_module, h.status,
               h.ot_type, h.strokes_at_intervention, h.machine_code,
               h.production_order_number, h.product_reference,
               h.production_stopped, h.created_at,
               s.first_name + ' ' + s.last_name AS reported_by_name
        FROM maintenance.him_interventions h
        LEFT JOIN box00_adn.staff s ON s.id = h.reported_by
        WHERE """ + where + """
        ORDER BY h.incident_date DESC, h.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """, tuple(params + [offset, page_size]))

    return {
        "items": rows,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": (total + page_size - 1) // page_size if total else 0,
    }


@router.get("/dropdowns")
@catch_api_errors
def get_dropdowns(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Valores dropdown para el formulario HIM."""
    rls_dies, rls_dies_p = rls_company_filter(current_user, "")
    rls_staff, rls_staff_p = rls_company_filter(current_user, "")
    rls_mach, rls_mach_p = rls_company_filter(current_user, "")

    # Dies list
    dies_list = db.execute_query("""
        SELECT id, die_number, notes AS description
        FROM engineering.dies
        WHERE """ + rls_dies + """ AND is_active = 1
        ORDER BY die_number
    """, tuple(rls_dies_p))

    # Staff (operators)
    staff_list = db.execute_query("""
        SELECT id, first_name + ' ' + last_name AS full_name, employee_code
        FROM box00_adn.staff
        WHERE """ + rls_staff + """ AND is_active = 1
        ORDER BY first_name, last_name
    """, tuple(rls_staff_p))

    # Machines
    machines_list = db.execute_query("""
        SELECT id, asset_code AS machine_code, name AS machine_name
        FROM master.machines
        WHERE """ + rls_mach + """ AND is_active = 1
        ORDER BY asset_code
    """, tuple(rls_mach_p))

    return {
        "dies": dies_list,
        "staff": staff_list,
        "machines": machines_list,
        "incident_types": [
            {"value": "desgaste", "label": "Desgaste"},
            {"value": "rotura", "label": "Rotura"},
            {"value": "ajuste", "label": "Ajuste"},
            {"value": "defecto_pieza", "label": "Defecto pieza"},
            {"value": "atasco_banda", "label": "Atasco banda"},
            {"value": "fallo_expulsor", "label": "Fallo expulsor"},
            {"value": "cambio_modelo", "label": "Cambio modelo"},
            {"value": "fuga_aceite", "label": "Fuga aceite"},
            {"value": "fallo_sensor", "label": "Fallo sensor"},
            {"value": "ruido_anormal", "label": "Ruido anormal"},
            {"value": "fallo_alimentacion", "label": "Fallo alimentacion"},
            {"value": "otro", "label": "Otro"},
        ],
        "affected_modules": [
            {"value": "modulo_1", "label": "1er Modulo"},
            {"value": "modulo_2", "label": "2o Modulo"},
            {"value": "modulo_3", "label": "3er Modulo"},
            {"value": "modulo_4", "label": "4o Modulo"},
            {"value": "modulo_5", "label": "5o Modulo"},
            {"value": "alimentacion", "label": "Alimentacion"},
            {"value": "salida_pieza", "label": "Salida pieza"},
            {"value": "troquel_completo", "label": "General / Troquel completo"},
        ],
        "root_cause_categories": [
            {"value": "desgaste_normal", "label": "Desgaste normal"},
            {"value": "materia_prima_defectuosa", "label": "Material banda defectuoso"},
            {"value": "error_setup", "label": "Error de setup"},
            {"value": "diseno_deficiente", "label": "Diseno troquel"},
            {"value": "lubricacion_inadecuada", "label": "Lubricacion inadecuada"},
            {"value": "temperatura", "label": "Temperatura"},
            {"value": "fatiga_componente", "label": "Fatiga material"},
            {"value": "operario", "label": "Error operario"},
            {"value": "mantenimiento_insuficiente", "label": "Mantenimiento insuficiente"},
            {"value": "desconocida", "label": "Desconocida"},
        ],
        "ot_types": [
            {"value": 1, "label": "1. Construccion"},
            {"value": 2, "label": "2. Preventivo"},
            {"value": 3, "label": "3. Reparacion"},
            {"value": 4, "label": "4. Cambio modelo"},
            {"value": 5, "label": "5. Mejoras"},
            {"value": 6, "label": "6. Cambio diseno"},
            {"value": 7, "label": "7. Prototipos"},
            {"value": 8, "label": "8. Recambios"},
        ],
        "priorities": [
            {"value": "urgente", "label": "Urgente"},
            {"value": "alta", "label": "Alta"},
            {"value": "normal", "label": "Normal"},
            {"value": "baja", "label": "Baja"},
        ],
        "task_types": [
            {"value": "afilado", "label": "Afilado"},
            {"value": "cambio_componente", "label": "Cambio componente"},
            {"value": "ajuste_suplemento", "label": "Ajuste suplemento / galgas"},
            {"value": "cambio_muelle", "label": "Cambio muelle"},
            {"value": "limpieza", "label": "Limpieza"},
            {"value": "soldadura", "label": "Reparacion soldadura"},
            {"value": "montaje", "label": "Montaje"},
            {"value": "desmontaje", "label": "Desmontaje"},
            {"value": "recambio_normalizado", "label": "Recambio normalizado"},
            {"value": "tryout_prensa", "label": "Tryout en prensa"},
            {"value": "mecanizado_cnc", "label": "Mecanizado CNC"},
            {"value": "edm", "label": "Electroerosion (EDM)"},
            {"value": "suplementar_gruesos", "label": "Suplementar gruesos"},
            {"value": "verificacion_dimensional", "label": "Verificacion dimensional"},
            {"value": "otro", "label": "Otro"},
        ],
        "action_taken_options": [
            {"value": "afilado", "label": "Afilado"},
            {"value": "cambio_componente", "label": "Cambio componente"},
            {"value": "ajuste_suplemento", "label": "Ajuste suplemento"},
            {"value": "cambio_muelle", "label": "Cambio muelle"},
            {"value": "limpieza", "label": "Limpieza"},
            {"value": "reparacion_soldadura", "label": "Reparacion soldadura"},
            {"value": "recalibrado", "label": "Recalibrado"},
            {"value": "montaje_nuevo", "label": "Montaje nuevo"},
            {"value": "ajuste_alimentacion", "label": "Ajuste alimentacion"},
            {"value": "cambio_sensor", "label": "Cambio sensor"},
            {"value": "lubricacion", "label": "Lubricacion"},
            {"value": "otro", "label": "Otro"},
        ],
        "frequencies": [
            {"value": "primera_vez", "label": "Primera vez"},
            {"value": "recurrente", "label": "Recurrente"},
            {"value": "intermitente", "label": "Intermitente"},
        ],
        "verification_results": [
            {"value": "ok", "label": "OK"},
            {"value": "nok", "label": "NOK"},
            {"value": "parcial", "label": "Parcial"},
        ],
    }


@router.get("/interventions/die/{die_id}/history")
@catch_api_errors
def get_die_him_history(
    die_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Historial completo de HIMs de un troquel con golpes."""
    rls_sql, rls_params = rls_company_filter(current_user, "h.")

    rows = db.execute_query("""
        SELECT h.id, h.him_number, h.incident_date, h.incident_type,
               h.affected_module, h.status, h.strokes_at_intervention,
               h.action_taken, h.result, h.ot_type,
               h.production_stopped, h.created_at,
               s.first_name + ' ' + s.last_name AS reported_by_name
        FROM maintenance.him_interventions h
        LEFT JOIN box00_adn.staff s ON s.id = h.reported_by
        WHERE h.die_id = ? AND h.is_active = 1 AND """ + rls_sql + """
        ORDER BY h.strokes_at_intervention DESC, h.incident_date DESC
    """, (str(die_id), *rls_params))

    # Die summary
    die_info = db.execute_query("""
        SELECT die_number, current_strokes, total_strokes_lifetime,
               strokes_since_sharpen, sharpen_limit_strokes
        FROM engineering.dies WHERE id = ?
    """, (str(die_id),))

    return {
        "die": die_info[0] if die_info else None,
        "interventions": rows,
        "total": len(rows),
    }


@router.get("/interventions/{him_id}")
@catch_api_errors
def get_intervention_detail(
    him_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle completo de una HIM con tasks, approvals y verifications."""
    rls_sql, rls_params = rls_company_filter(current_user, "h.")

    rows = db.execute_query("""
        SELECT h.*, s.first_name + ' ' + s.last_name AS reported_by_name
        FROM maintenance.him_interventions h
        LEFT JOIN box00_adn.staff s ON s.id = h.reported_by
        WHERE h.id = ? AND h.is_active = 1 AND """ + rls_sql + """
    """, (str(him_id), *rls_params))

    if not rows:
        raise HTTPException(status_code=404, detail="HIM no encontrada")

    him = rows[0]

    # Tasks
    tasks = db.execute_query("""
        SELECT t.*, s.first_name + ' ' + s.last_name AS operator_name_full
        FROM maintenance.him_tasks t
        LEFT JOIN box00_adn.staff s ON s.id = t.operator_id
        WHERE t.him_id = ? AND t.is_active = 1
        ORDER BY t.task_order
    """, (str(him_id),))

    # Approvals
    approvals = db.execute_query("""
        SELECT a.*, s.first_name + ' ' + s.last_name AS approved_by_name
        FROM maintenance.him_approvals a
        LEFT JOIN box00_adn.staff s ON s.id = a.approved_by
        WHERE a.him_id = ? AND a.is_active = 1
        ORDER BY a.approval_step
    """, (str(him_id),))

    # Verifications
    verifications = db.execute_query("""
        SELECT v.*, s.first_name + ' ' + s.last_name AS verified_by_name
        FROM maintenance.him_verifications v
        LEFT JOIN box00_adn.staff s ON s.id = v.verified_by
        WHERE v.him_id = ? AND v.is_active = 1
        ORDER BY v.verification_date DESC
    """, (str(him_id),))

    # Components of this die (for dropdown in task form)
    die_components = db.execute_query("""
        SELECT dc.id, dc.component_code, dc.component_name, dc.position,
               ci.id AS instance_id, ci.serial_number, ci.total_strokes
        FROM engineering.die_components dc
        LEFT JOIN engineering.component_instances ci
            ON ci.component_def_id = dc.id AND ci.status = 'installed'
        WHERE dc.die_id = ? AND dc.is_active = 1
        ORDER BY dc.position, dc.component_code
    """, (str(him["die_id"]),))

    him["tasks"] = tasks
    him["approvals"] = approvals
    him["verifications"] = verifications
    him["die_components"] = die_components

    return him


@router.post("/interventions")
@catch_api_errors
def create_intervention(
    data: HimCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crear nueva HIM. Auto-rellena cabecera desde die_id."""
    company_id = current_user.get("company_id", 1)
    staff_id = current_user.get("staff_id")

    # Auto-fill
    auto = _auto_fill_die_data(db, data.die_id, company_id)
    him_number = _generate_him_number(db, company_id)
    him_id = str(uuid4())
    incident_date = data.incident_date or str(date.today())

    sql = """
        INSERT INTO maintenance.him_interventions (
            id, company_id, him_number, him_version, die_id, die_number,
            die_description, product_reference, machine_id, machine_code,
            production_order_id, production_order_number, location,
            strokes_at_intervention, incident_date, incident_time,
            incident_type, incident_description, affected_module,
            frequency, times_occurred, production_stopped, pieces_affected,
            root_cause_category, root_cause_detail, ot_type,
            component_def_id, component_position, component_instance_id,
            component_smart_code, action_taken, action_detail, result,
            status, reported_by, created_at, modified_at, is_active
        ) VALUES (
            ?, ?, ?, 'v2.0', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
            ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
            'abierta', ?, GETDATE(), GETDATE(), 1
        )
    """
    params = (
        him_id, company_id, him_number, data.die_id, auto["die_number"],
        auto["die_description"], auto["product_reference"],
        auto["machine_id"], auto["machine_code"],
        auto["production_order_id"], auto["production_order_number"],
        auto["location"], auto["strokes_at_intervention"],
        incident_date, data.incident_time,
        data.incident_type, data.incident_description, data.affected_module,
        data.frequency, data.times_occurred, data.production_stopped,
        data.pieces_affected, data.root_cause_category, data.root_cause_detail,
        data.ot_type, data.component_def_id, data.component_position,
        data.component_instance_id, data.component_smart_code,
        data.action_taken, data.action_detail, data.result,
        staff_id,
    )
    db.execute_non_query(sql, params)

    # Create 4 approval steps (all pending)
    steps = [
        (1, "matriceria"),
        (2, "produccion"),
        (3, "eficacia"),
        (4, "calidad"),
    ]
    for step_num, step_name in steps:
        approval_id = str(uuid4())
        db.execute_non_query("""
            INSERT INTO maintenance.him_approvals
                (id, him_id, approval_step, step_name, status, is_active)
            VALUES (?, ?, ?, ?, 'pendiente', 1)
        """, (approval_id, him_id, step_num, step_name))

    logger.info("HIM %s creada para troquel %s por %s", him_number, auto["die_number"], staff_id)

    return {
        "id": him_id,
        "him_number": him_number,
        "message": f"HIM {him_number} creada correctamente",
    }


@router.put("/interventions/{him_id}")
@catch_api_errors
def update_intervention(
    him_id: UUID,
    data: HimUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Actualizar campos de una HIM existente."""
    rls_sql, rls_params = rls_company_filter(current_user, "")

    # Check exists
    exists = db.execute_scalar(
        f"SELECT COUNT(*) FROM maintenance.him_interventions WHERE id = ? AND is_active = 1 AND {rls_sql}",
        (str(him_id), *rls_params)
    )
    if not exists:
        raise HTTPException(status_code=404, detail="HIM no encontrada")

    # Build dynamic UPDATE
    update_fields = {
        "incident_type": data.incident_type,
        "incident_description": data.incident_description,
        "affected_module": data.affected_module,
        "frequency": data.frequency,
        "times_occurred": data.times_occurred,
        "production_stopped": data.production_stopped,
        "pieces_affected": data.pieces_affected,
        "root_cause_category": data.root_cause_category,
        "root_cause_detail": data.root_cause_detail,
        "ot_type": data.ot_type,
        "component_def_id": data.component_def_id,
        "component_position": data.component_position,
        "component_instance_id": data.component_instance_id,
        "component_smart_code": data.component_smart_code,
        "action_taken": data.action_taken,
        "action_detail": data.action_detail,
        "result": data.result,
        "status": data.status,
    }

    sets = []
    params = []
    for field, value in update_fields.items():
        if value is not None:
            sets.append(f"{field} = ?")
            params.append(value)

    if not sets:
        raise HTTPException(status_code=400, detail="No se proporcionaron campos para actualizar")

    sets.append("modified_at = GETDATE()")
    sql = f"UPDATE maintenance.him_interventions SET {', '.join(sets)} WHERE id = ?"
    params.append(str(him_id))

    db.execute_non_query(sql, tuple(params))
    return {"message": "HIM actualizada correctamente"}


@router.post("/interventions/{him_id}/tasks")
@catch_api_errors
def add_task(
    him_id: UUID,
    data: HimTaskCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Anadir tarea de matriceria a una HIM."""
    # Check HIM exists
    him = db.execute_query(
        "SELECT id, die_id, status FROM maintenance.him_interventions WHERE id = ? AND is_active = 1",
        (str(him_id),)
    )
    if not him:
        raise HTTPException(status_code=404, detail="HIM no encontrada")

    # Next task order
    max_order = db.execute_scalar(
        "SELECT ISNULL(MAX(task_order), 0) FROM maintenance.him_tasks WHERE him_id = ? AND is_active = 1",
        (str(him_id),)
    )

    # Get operator name and CHR
    operator = db.execute_query("""
        SELECT first_name + ' ' + last_name AS full_name, hourly_cost_eur
        FROM box00_adn.staff WHERE id = ? AND is_active = 1
    """, (data.operator_id,))

    operator_name = operator[0]["full_name"] if operator else None
    operator_chr = operator[0].get("hourly_cost_eur") if operator else None

    # Get machine code
    machine_code = None
    if data.machine_id:
        mc = db.execute_scalar(
            "SELECT asset_code AS machine_code FROM master.machines WHERE id = ?",
            (data.machine_id,)
        )
        machine_code = mc

    task_id = str(uuid4())
    task_date = str(date.today())

    # Calculate labor cost
    labor_cost = None
    if data.duration_minutes and operator_chr:
        labor_cost = round((data.duration_minutes / 60.0) * float(operator_chr), 2)

    db.execute_non_query("""
        INSERT INTO maintenance.him_tasks (
            id, him_id, task_order, operator_id, operator_name, operator_chr_eur_h,
            machine_id, machine_code, task_date, started_at, ended_at,
            duration_minutes, task_type, task_description,
            component_def_id, component_position, new_instance_id, old_instance_id,
            labor_cost_eur, notes, created_at, is_active
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, GETDATE(), 1)
    """, (
        task_id, str(him_id), max_order + 1, data.operator_id, operator_name,
        operator_chr, data.machine_id, machine_code, task_date,
        data.started_at, data.ended_at, data.duration_minutes,
        data.task_type, data.task_description,
        data.component_def_id, data.component_position,
        data.new_instance_id, data.old_instance_id,
        labor_cost, data.notes,
    ))

    # Auto-transition to en_matriceria if still abierta
    if him[0]["status"] == "abierta":
        db.execute_non_query(
            "UPDATE maintenance.him_interventions SET status = 'en_matriceria', modified_at = GETDATE() WHERE id = ?",
            (str(him_id),)
        )

    return {"id": task_id, "task_order": max_order + 1, "message": "Tarea anadida"}


@router.post("/interventions/{him_id}/approve")
@catch_api_errors
def approve_intervention(
    him_id: UUID,
    data: HimApproveRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Aprobar un paso de la HIM (matriceria/produccion/eficacia/calidad)."""
    staff_id = current_user.get("staff_id")

    # Check HIM exists
    exists = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.him_interventions WHERE id = ? AND is_active = 1",
        (str(him_id),)
    )
    if not exists:
        raise HTTPException(status_code=404, detail="HIM no encontrada")

    # Update the approval step
    updated = db.execute_non_query("""
        UPDATE maintenance.him_approvals
        SET status = ?, approved_by = ?, approved_at = GETDATE(), observations = ?
        WHERE him_id = ? AND step_name = ? AND is_active = 1
    """, (data.status, staff_id, data.observations, str(him_id), data.step_name))

    if not updated:
        raise HTTPException(status_code=404, detail=f"Paso de aprobacion '{data.step_name}' no encontrado")

    # Check if all 4 steps are approved → transition to pendiente_verificacion
    all_approved = db.execute_scalar("""
        SELECT CASE WHEN COUNT(*) = 4 THEN 1 ELSE 0 END
        FROM maintenance.him_approvals
        WHERE him_id = ? AND status = 'aprobado' AND is_active = 1
    """, (str(him_id),))

    if all_approved:
        db.execute_non_query(
            "UPDATE maintenance.him_interventions SET status = 'pendiente_verificacion', modified_at = GETDATE() WHERE id = ?",
            (str(him_id),)
        )
    elif data.step_name == "matriceria" and data.status == "aprobado":
        # After matriceria approval, move to pendiente_aprobacion
        db.execute_non_query(
            "UPDATE maintenance.him_interventions SET status = 'pendiente_aprobacion', modified_at = GETDATE() WHERE id = ? AND status = 'en_matriceria'",
            (str(him_id),)
        )

    logger.info("HIM %s: paso '%s' → %s por %s", him_id, data.step_name, data.status, staff_id)

    return {"message": f"Paso '{data.step_name}' actualizado a '{data.status}'"}


@router.post("/interventions/{him_id}/verify")
@catch_api_errors
def verify_intervention(
    him_id: UUID,
    data: HimVerifyRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Anadir verificacion a una HIM."""
    staff_id = current_user.get("staff_id")

    # Check HIM exists
    exists = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.him_interventions WHERE id = ? AND is_active = 1",
        (str(him_id),)
    )
    if not exists:
        raise HTTPException(status_code=404, detail="HIM no encontrada")

    verification_id = str(uuid4())
    db.execute_non_query("""
        INSERT INTO maintenance.him_verifications (
            id, him_id, verification_of_number, verification_date,
            verified_by, result, pieces_checked, observations,
            is_active, created_at
        ) VALUES (?, ?, ?, GETDATE(), ?, ?, ?, ?, 1, GETDATE())
    """, (
        verification_id, str(him_id), data.verification_of_number,
        staff_id, data.result, data.pieces_checked, data.observations,
    ))

    # If OK → close the HIM
    if data.result == "ok":
        db.execute_non_query(
            "UPDATE maintenance.him_interventions SET status = 'cerrada', result = 'ok_primera_pieza', modified_at = GETDATE() WHERE id = ?",
            (str(him_id),)
        )

    return {"id": verification_id, "message": "Verificacion registrada"}
