"""Rutas API para Módulo Producción - PaverBD v27
Ordenes de producción, workcenters, imputación de tiempo corrido, paradas, OEE.
Basado en migración 007_modulo_produccion.sql."""
import logging
from typing import Optional, List
from uuid import UUID
import json
from fastapi import APIRouter, HTTPException, Query, Depends
from app.database import Database, get_db
from app.schemas.production import (
    ProductionOrderCreate, ProductionOrderUpdate,
    WorkcenterCreate, TimeEntryCreate, DowntimeCreate,
)
from app.api.dependencies import get_current_user, require_permission, rls_company_filter, require_security_level
from app.api._triple_check_gate import enforce_triple_check
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Constantes de validación ──────────────────────────────────────────────
_VALID_PO_STATUSES = {"planificada", "preparando", "en_produccion", "pausada", "completada", "cancelada"}
_VALID_WC_TYPES = {
    "prensa_estampacion", "cnc_fresa", "cnc_hilo", "cnc_penetracion",
    "rectificadora", "torno", "montaje", "inspeccion", "almacen", "otro",
}
_VALID_WC_STATUSES = {"activo", "inactivo", "mantenimiento"}
_VALID_ACTIVITY_TYPES = {
    "produccion", "mecanizado", "afilado", "montaje", "inspeccion",
    "mantenimiento", "limpieza", "reunion", "formacion", "espera",
    "descanso", "cambio_troquel", "preparacion", "transporte", "otro",
}
_VALID_DOWNTIME_TYPES = {"planificada", "no_planificada", "microparada"}
_VALID_DOWNTIME_CATEGORIES = {
    "averia", "cambio_troquel", "ajuste", "material", "calidad",
    "limpieza", "mantenimiento", "falta_operario", "falta_material",
    "reunion", "formacion", "otro",
}

# ── Schemas ───────────────────────────────────────────────────────────────

# ── Helpers ───────────────────────────────────────────────────────────────

@catch_api_errors
def _get_po_or_404(db: Database, po_id: UUID) -> dict:
    """Obtiene orden de producción activa o lanza 404."""
    result = db.execute_query(
        "SELECT id, company_id, status FROM production.production_orders WHERE id = ? AND is_active = 1",
        [str(po_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Orden de produccion no encontrada")
    return result[0]

# ── Ordenes de Producción ─────────────────────────────────────────────────

@router.get("/orders")
@catch_api_errors
def list_production_orders(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    workcenter_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar ordenes de producción."""
    conditions = ["po.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "po.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status:
        if status not in _VALID_PO_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no valido: {status}")
        conditions.append("po.status = ?")
        params.append(status)
    if workcenter_id:
        conditions.append("po.workcenter_id = ?")
        params.append(str(workcenter_id))

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT po.id, po.po_number, po.status,
               po.quantity_ordered, po.quantity_produced, po.quantity_scrap, po.quantity_good,
               po.oee_overall_pct, po.cost_per_piece_eur,
               po.planned_start, po.actual_start, po.actual_end,
               po.created_at,
               d.die_number,
               p.internal_code AS product_code,
               c.customer_name,
               wc.workcenter_name, wc.workcenter_code,
               sh.shift_name,
               CASE WHEN po.quantity_ordered > 0
                   THEN ROUND(CAST(po.quantity_good AS DECIMAL) / po.quantity_ordered * 100, 1)
                   ELSE NULL
               END AS completion_pct,
               comp.name AS empresa
        FROM production.production_orders po
        JOIN engineering.dies d ON d.id = po.die_id
        JOIN box00_adn.companies comp ON comp.id = po.company_id
        LEFT JOIN engineering.products p ON p.id = po.product_id
        LEFT JOIN engineering.customers c ON c.id = po.customer_id
        LEFT JOIN production.workcenters wc ON wc.id = po.workcenter_id
        LEFT JOIN production.shifts sh ON sh.id = po.shift_id
        WHERE {where}
        ORDER BY po.planned_start DESC, po.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.get("/orders/{po_id}")
@catch_api_errors
def get_production_order(
    po_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de orden de producción con runs."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "po.")
    sql = f"""
        SELECT po.*,
               d.die_number,
               p.internal_code AS product_code,
               c.customer_name,
               wc.workcenter_name, wc.workcenter_code,
               sh.shift_name,
               CONCAT(cr.first_name, ' ', cr.last_name) AS creado_por,
               comp.name AS empresa,
               CASE WHEN po.quantity_ordered > 0
                   THEN ROUND(CAST(po.quantity_good AS DECIMAL) / po.quantity_ordered * 100, 1)
                   ELSE NULL
               END AS completion_pct
        FROM production.production_orders po
        JOIN engineering.dies d ON d.id = po.die_id
        JOIN box00_adn.companies comp ON comp.id = po.company_id
        LEFT JOIN engineering.products p ON p.id = po.product_id
        LEFT JOIN engineering.customers c ON c.id = po.customer_id
        LEFT JOIN production.workcenters wc ON wc.id = po.workcenter_id
        LEFT JOIN production.shifts sh ON sh.id = po.shift_id
        LEFT JOIN box00_adn.staff cr ON cr.id = po.created_by
        WHERE po.id = ? AND po.is_active = 1
    AND {rls_sql}
    """
    result = db.execute_query(sql, [str(po_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Orden de produccion no encontrada")

    order = result[0]

    # Obtener runs
    runs_sql = """
        SELECT pr.id, pr.run_start, pr.run_end, pr.strokes,
               pr.pieces_produced, pr.pieces_scrap, pr.pieces_good,
               pr.strokes_per_minute,
               CONCAT(op.first_name, ' ', op.last_name) AS operario
        FROM production.production_runs pr
        JOIN box00_adn.staff op ON op.id = pr.operator_id
        WHERE pr.production_order_id = ? AND pr.is_active = 1
        ORDER BY pr.run_start DESC
    """
    order["runs"] = db.execute_query(runs_sql, [str(po_id)])
    return order

@router.post("/orders", status_code=201)
@catch_api_errors
def create_production_order(
    data: ProductionOrderCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("production.write")),
):
    """Crear orden de producción. Numero automatico con secuencia."""
    seq_val = db.execute_scalar("SELECT NEXT VALUE FOR production.seq_production_order")
    po_number = f"OP-{seq_val:05d}"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, po_number NVARCHAR(50));
        INSERT INTO production.production_orders
            (company_id, po_number, die_id, product_id, customer_id,
             workcenter_id, shift_id, quantity_ordered,
             material_spec, planned_start, planned_end,
             estimated_cost_eur, notes, created_by)
        OUTPUT INSERTED.id, INSERTED.po_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, po_number FROM @tmp;
    """
    params = [
        current_user["company_id"], po_number, str(data.die_id),
        str(data.product_id) if data.product_id else None,
        str(data.customer_id) if data.customer_id else None,
        str(data.workcenter_id) if data.workcenter_id else None,
        str(data.shift_id) if data.shift_id else None,
        data.quantity_ordered, data.material_spec,
        data.planned_start, data.planned_end,
        data.estimated_cost_eur, data.notes,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info("Orden produccion %s creada por %s", po_number, current_user["staff_id"])
    return {"id": result[0]["id"], "po_number": result[0]["po_number"]}

@router.put("/orders/{po_id}")
@catch_api_errors
def update_production_order(
    po_id: UUID,
    data: ProductionOrderUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("production.write")),
):
    """Actualizar orden de producción."""
    _get_po_or_404(db, po_id)

    updates = []
    params = []

    _simple_fields = {
        "quantity_ordered", "material_spec", "planned_start", "planned_end",
        "estimated_cost_eur", "notes",
    }
    _uuid_fields = {"workcenter_id", "shift_id"}

    for field, value in data.model_dump(exclude_unset=True).items():
        if field == "status":
            if value not in _VALID_PO_STATUSES:
                raise HTTPException(status_code=400, detail=f"Estado no valido: {value}")
            updates.append("status = ?")
            params.append(value)
        elif field in _uuid_fields:
            updates.append(f"{field} = ?")
            params.append(str(value) if value else None)
        elif field in _simple_fields:
            updates.append(f"{field} = ?")
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(po_id))

    sql = f"UPDATE production.production_orders SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Orden produccion %s actualizada por %s", po_id, current_user["staff_id"])
    return {"message": "Orden actualizada"}

@router.post("/orders/{po_id}/start")
@catch_api_errors
def start_production_order(
    po_id: UUID,
    db: Database = Depends(get_db),
    override_reason: Optional[str] = Query(None, max_length=500,
        description="Motivo de la desviacion L5 si el triple-check C7 falla (IATF 8.7)"),
    current_user: dict = Depends(require_permission("production.write")),
):
    """Iniciar orden de producción."""
    po = _get_po_or_404(db, po_id)
    if po["status"] not in ("planificada", "preparando", "pausada"):
        raise HTTPException(status_code=400, detail=f"No se puede iniciar desde estado '{po['status']}'")

    # ── C7 GATE fail-closed (IATF 8.6.4) — triple-check ANTES de iniciar ──
    # production_order: mantenimiento de troquel + materia prima aprobada + recambios.
    # Bloquea (409) si falla, salvo override documentado por supervisor L5+.
    gate = enforce_triple_check(
        db, current_user, entity_type="production_order", entity_id=po_id,
        override_reason=override_reason,
    )

    sql = """
        UPDATE production.production_orders
        SET status = 'en_produccion',
            actual_start = CASE WHEN actual_start IS NULL THEN SYSDATETIME() ELSE actual_start END,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(po_id)])
    logger.info("Orden produccion %s iniciada por %s (c7 override=%s)",
                po_id, current_user["staff_id"], gate.get("override", False))
    return {"message": "Orden iniciada", "status": "en_produccion",
            "triple_check": {
                "passed": gate.get("passed", False),
                "override": gate.get("override", False),
                "notary_id": gate.get("notary_id"),
                "reasons": gate.get("reasons", []),
            }}

@router.post("/orders/{po_id}/complete")
@catch_api_errors
def complete_production_order(
    po_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("production.write")),
):
    """Completar orden de producción. Calcula OEE si hay datos suficientes."""
    po = _get_po_or_404(db, po_id)
    if po["status"] not in ("en_produccion", "pausada"):
        raise HTTPException(status_code=400, detail=f"No se puede completar desde estado '{po['status']}'")

    # Calcular totales de runs
    runs = db.execute_query("""
        SELECT ISNULL(SUM(pieces_produced), 0) AS total_produced,
               ISNULL(SUM(pieces_scrap), 0) AS total_scrap,
               ISNULL(SUM(strokes), 0) AS total_strokes
        FROM production.production_runs
        WHERE production_order_id = ? AND is_active = 1
    """, [str(po_id)])

    total_produced = runs[0]["total_produced"] if runs else 0
    total_scrap = runs[0]["total_scrap"] if runs else 0

    # Calcular OEE simplificado
    oee_quality = round(((total_produced - total_scrap) / total_produced * 100), 2) if total_produced > 0 else 0

    sql = """
        UPDATE production.production_orders
        SET status = 'completada',
            actual_end = SYSDATETIME(),
            quantity_produced = ?,
            quantity_scrap = ?,
            oee_quality_pct = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        total_produced, total_scrap, oee_quality,
        current_user["staff_id"], str(po_id),
    ])
    logger.info("Orden produccion %s completada por %s (producido=%d, scrap=%d)",
                po_id, current_user["staff_id"], total_produced, total_scrap)
    return {"message": "Orden completada", "status": "completada",
            "quantity_produced": total_produced, "quantity_scrap": total_scrap}

# ── Workcenters ───────────────────────────────────────────────────────────

@router.get("/workcenters")
@catch_api_errors
def list_workcenters(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar workcenters."""
    conditions = ["wc.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "po.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    where = " AND ".join(conditions)

    sql = f"""
        SELECT wc.id, wc.workcenter_code, wc.workcenter_name,
               wc.workcenter_type, wc.status,
               wc.target_oee_pct, wc.target_strokes_per_hour, wc.cost_per_hour_eur,
               wc.created_at,
               m.name AS machine_name,
               dep.name AS department_name,
               comp.name AS empresa,
               (SELECT COUNT(*) FROM production.production_orders po
                WHERE po.workcenter_id = wc.id AND po.status = 'en_produccion') AS ordenes_activas
        FROM production.workcenters wc
        LEFT JOIN master.machines m ON m.id = wc.machine_id
        LEFT JOIN box00_adn.departments dep ON dep.id = wc.department_id
        JOIN box00_adn.companies comp ON comp.id = wc.company_id
        WHERE {where}
        ORDER BY wc.workcenter_code ASC
    """
    return db.execute_query(sql, params)

@router.post("/workcenters", status_code=201)
@catch_api_errors
def create_workcenter(
    data: WorkcenterCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("production.write")),
):
    """Crear workcenter."""
    if data.workcenter_type not in _VALID_WC_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de workcenter no valido: {data.workcenter_type}")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO production.workcenters
            (company_id, workcenter_code, workcenter_name, workcenter_type,
             department_id, machine_id, target_oee_pct, target_strokes_per_hour,
             cost_per_hour_eur, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        current_user["company_id"], data.workcenter_code, data.workcenter_name, data.workcenter_type,
        str(data.department_id) if data.department_id else None,
        str(data.machine_id) if data.machine_id else None,
        data.target_oee_pct, data.target_strokes_per_hour, data.cost_per_hour_eur,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info("Workcenter %s creado por %s", data.workcenter_code, current_user["staff_id"])
    return {"id": result[0]["id"], "message": "Workcenter creado"}

# ── Imputación de Tiempo ──────────────────────────────────────────────────

@router.get("/time-entries")
@catch_api_errors
def list_time_entries(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar imputaciones de tiempo del usuario actual hoy."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "te.")
    sql = f"""
        SELECT te.id, te.activity_type, te.activity_description,
               te.start_at, te.end_at, te.duration_minutes,
               te.auto_closed,
               CASE WHEN te.end_at IS NULL THEN 1 ELSE 0 END AS en_curso,
               wc.workcenter_name,
               po.po_number
        FROM production.time_entries te
        LEFT JOIN production.workcenters wc ON wc.id = te.workcenter_id
        LEFT JOIN production.production_orders po ON po.id = te.production_order_id
        WHERE te.staff_id = ? AND te.is_active = 1
          AND CAST(te.start_at AS DATE) = CAST(GETDATE() AS DATE)
        AND {rls_sql}
        ORDER BY te.start_at DESC
    """
    return db.execute_query(sql, [current_user["staff_id"]] + rls_params)

@router.post("/time-entries", status_code=201)
@catch_api_errors
def create_time_entry(
    data: TimeEntryCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crear entrada de tiempo. Cierra automaticamente la entrada activa anterior."""
    if data.activity_type not in _VALID_ACTIVITY_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de actividad no valido: {data.activity_type}")

    staff_id = current_user["staff_id"]

    # Cerrar entrada activa anterior (cierre automatico)
    active = db.execute_query(
        "SELECT id FROM production.time_entries WHERE staff_id = ? AND end_at IS NULL AND is_active = 1",
        [staff_id]
    )
    closed_entry_id = None
    if active:
        closed_entry_id = active[0]["id"]
        db.execute_non_query(
            "UPDATE production.time_entries SET end_at = SYSDATETIME(), auto_closed = 1 WHERE id = ?",
            [str(closed_entry_id)]
        )

    # Crear nueva entrada
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO production.time_entries
            (company_id, staff_id, shift_id, activity_type, activity_description,
             production_order_id, work_order_id, workcenter_id, machine_id,
             start_at, closed_by_entry_id)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, SYSDATETIME(), NULL)
                SELECT id FROM @tmp;
    """
    params = [
        current_user["company_id"], staff_id,
        str(data.shift_id) if data.shift_id else None,
        data.activity_type, data.activity_description,
        str(data.production_order_id) if data.production_order_id else None,
        str(data.work_order_id) if data.work_order_id else None,
        str(data.workcenter_id) if data.workcenter_id else None,
        str(data.machine_id) if data.machine_id else None,
    ]
    result = db.execute_query(sql, params)
    new_id = result[0]["id"]

    # Actualizar la entrada cerrada con referencia a la que la cerró
    if closed_entry_id:
        db.execute_non_query(
            "UPDATE production.time_entries SET closed_by_entry_id = ? WHERE id = ?",
            [str(new_id), str(closed_entry_id)]
        )

    logger.info("Entrada tiempo creada: %s=%s por %s (cerro=%s)",
                data.activity_type, new_id, staff_id, closed_entry_id)
    return {"id": new_id, "closed_previous": str(closed_entry_id) if closed_entry_id else None}

@router.get("/time-entries/active")
@catch_api_errors
def get_active_time_entry(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "te.")
    f"""Obtener la entrada de tiempo activa del usuario actual."""
    sql = f"""
        SELECT te.id, te.activity_type, te.activity_description,
               te.start_at, te.duration_minutes,
               wc.workcenter_name,
               po.po_number
        FROM production.time_entries te
        LEFT JOIN production.workcenters wc ON wc.id = te.workcenter_id
        LEFT JOIN production.production_orders po ON po.id = te.production_order_id
        WHERE te.staff_id = ? AND te.end_at IS NULL AND te.is_active = 1
    AND {rls_sql}
    """
    result = db.execute_query(sql, [current_user["staff_id"]] + rls_params)
    if not result:
        return None
    return result[0]

# ── Turnos ────────────────────────────────────────────────────────────────

@router.get("/shifts")
@catch_api_errors
def list_shifts(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar turnos activos."""
    conditions = ["s.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    where = " AND ".join(conditions)
    sql = f"""
        SELECT s.id, s.shift_code, s.shift_name,
               s.start_time, s.end_time, s.break_minutes, s.effective_minutes
        FROM production.shifts s
        WHERE {where}
        ORDER BY s.start_time ASC
    """
    return db.execute_query(sql, params)

# ── Paradas ───────────────────────────────────────────────────────────────

@router.get("/downtime")
@catch_api_errors
def list_downtime(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    workcenter_id: Optional[UUID] = None,
    machine_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar eventos de parada."""
    conditions = ["dt.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dt.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if workcenter_id:
        conditions.append("dt.workcenter_id = ?")
        params.append(str(workcenter_id))
    if machine_id:
        conditions.append("dt.machine_id = ?")
        params.append(str(machine_id))

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT dt.id, dt.downtime_type, dt.downtime_category,
               dt.description, dt.start_at, dt.end_at, dt.duration_minutes,
               dt.created_at,
               wc.workcenter_name,
               m.name AS machine_name,
               po.po_number,
               CONCAT(r.first_name, ' ', r.last_name) AS reportado_por
        FROM production.downtime_events dt
        LEFT JOIN production.workcenters wc ON wc.id = dt.workcenter_id
        LEFT JOIN master.machines m ON m.id = dt.machine_id
        LEFT JOIN production.production_orders po ON po.id = dt.production_order_id
        JOIN box00_adn.staff r ON r.id = dt.reported_by
        WHERE {where}
        ORDER BY dt.start_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.post("/downtime", status_code=201)
@catch_api_errors
def create_downtime(
    data: DowntimeCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Registrar evento de parada."""
    if data.downtime_type not in _VALID_DOWNTIME_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de parada no valido: {data.downtime_type}")
    if data.downtime_category not in _VALID_DOWNTIME_CATEGORIES:
        raise HTTPException(status_code=400, detail=f"Categoria no valida: {data.downtime_category}")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO production.downtime_events
            (production_order_id, workcenter_id, machine_id,
             downtime_type, downtime_category, description,
             start_at, end_at, reported_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(data.production_order_id) if data.production_order_id else None,
        str(data.workcenter_id) if data.workcenter_id else None,
        str(data.machine_id) if data.machine_id else None,
        data.downtime_type, data.downtime_category, data.description,
        data.start_at, data.end_at, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info("Parada %s/%s registrada por %s", data.downtime_type, data.downtime_category, current_user["staff_id"])
    return {"id": result[0]["id"], "message": "Parada registrada"}

# ── Dashboard Producción ──────────────────────────────────────────────────

@router.get("/dashboard")
@catch_api_errors
def get_production_dashboard(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vista resumen de producción (usa v_production_dashboard)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = f"""
        SELECT po_number, status,
               quantity_ordered, quantity_produced, quantity_scrap, quantity_good,
               oee_overall_pct, cost_per_piece_eur,
               planned_start, actual_start, actual_end,
               die_number, product_code, customer_name,
               workcenter_name, workcenter_code, shift_name,
               completion_pct, empresa
        FROM production.v_production_dashboard
        WHERE {rls_sql}
        ORDER BY
            CASE status WHEN 'en_produccion' THEN 0 WHEN 'preparando' THEN 1 WHEN 'planificada' THEN 2 ELSE 3 END,
            planned_start ASC
    """
    return db.execute_query(sql, rls_params)

# ── Validate Production Readiness ─────────────────────────────────────────

@router.post("/validate-readiness/{order_id}")
@handle_api_error
@catch_api_errors
def validate_production_readiness(
    order_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Valida la preparación para producción de una orden.
    El sistema PROPONE acciones pero NUNCA auto-crea — un humano DEBE aprobar.
    Ejecuta production.sp_validate_production_readiness."""
    rows = db.execute_query(
        "DECLARE @result NVARCHAR(MAX); "
        "EXEC production.sp_validate_production_readiness "
        "  @production_order_id = :order_id, "
        "  @result_json = @result OUTPUT; "
        "SELECT @result AS result_json;",
        {"order_id": str(order_id)},
    )
    if not rows or not rows[0].get("result_json"):
        raise HTTPException(status_code=404, detail="Orden no encontrada o sin troquel asignado")

    result = json.loads(rows[0]["result_json"])
    if "error" in result:
        raise HTTPException(status_code=404, detail=result["error"])
    return result

@router.get("/readiness-summary")
@handle_api_error
@catch_api_errors
def get_readiness_summary(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Resumen de preparación para todas las órdenes activas (dashboard batch).
    Ejecuta sp_validate_production_readiness por cada orden activa con troquel."""
    # Obtener todas las órdenes activas con troquel
    orders = db.execute_query(
        f"SELECT id, po_number, die_id, status "
        f"FROM production.production_orders "
        f"WHERE is_active = 1 AND die_id IS NOT NULL "
        f"  AND status IN ('planificada', 'preparando') "
        f"  AND {rls_sql} "
        f"ORDER BY planned_start ASC",
        rls_params
    )
    if not orders:
        return {"total": 0, "ready": 0, "blocked": 0, "with_warnings": 0, "orders": []}

    # ADR-010 V2 (V400, 2026-05-21): eliminar N+1. Antes: 1 EXEC sp_validate por
    # cada orden (200 round-trips Python<->SQL en hora punta). Ahora: 1 EXEC al
    # SP batch que itera internamente y devuelve resultset (order_id, result_json).
    order_ids_json = json.dumps([str(o["id"]) for o in orders])
    validations = db.execute_query(
        "EXEC production.sp_validate_production_readiness_batch @order_ids_json = :ids",
        {"ids": order_ids_json},
    )
    # Indexar validaciones por order_id para emparejar con orders
    validation_by_id = {
        str(row["order_id"]): json.loads(row["result_json"])
        for row in (validations or [])
        if row.get("result_json")
    }

    results = []
    ready_count = 0
    blocked_count = 0
    warning_count = 0

    for order in orders:
        validation = validation_by_id.get(str(order["id"]))
        if not validation:
            continue
        entry = {
            "order_id": str(order["id"]),
            "po_number": order["po_number"],
            "status": order["status"],
            "validation": validation,
        }
        results.append(entry)

        if validation.get("ready"):
            if validation.get("warnings"):
                warning_count += 1
            else:
                ready_count += 1
        else:
            blocked_count += 1

    return {
        "total": len(results),
        "ready": ready_count,
        "blocked": blocked_count,
        "with_warnings": warning_count,
        "orders": results,
    }

@router.get("/staff-time")
@catch_api_errors
def get_staff_time_today(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Tiempo del personal hoy (usa v_staff_time_today)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = f"""
        SELECT staff_id, nombre, activity_type, activity_description,
               start_at, end_at, duration_minutes, auto_closed, en_curso,
               workcenter_name, empresa
        FROM production.v_staff_time_today
        WHERE {rls_sql}
        ORDER BY start_at DESC
    """
    return db.execute_query(sql, rls_params)

# ── Approve Production Readiness Action ────────────────────────────────────
# V659 creó production.readiness_action_approvals.
# Frontend ProductionReadinessCheck.tsx llama: approveAction(orderId, checkId, action) →
#   POST /production/approve-action/{order_id} body: {check_id, action, check_category?, notes?}
# Cumplimiento IATF 16949 §8.5.1 + §8.5.6 trazabilidad decisiones humanas.

from pydantic import BaseModel, Field
from typing import Optional

class ApproveReadinessActionPayload(BaseModel):
    check_id: str = Field(..., min_length=1, max_length=80)
    action: str = Field(..., min_length=1, max_length=200)
    check_category: Optional[str] = Field(None, max_length=40)
    notes: Optional[str] = None

@router.post("/approve-action/{order_id}")
@catch_api_errors
def approve_production_action(
    order_id: UUID,
    body: ApproveReadinessActionPayload,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Aprueba una acción propuesta por ProductionReadinessCheck para una OT.

    Persiste en production.readiness_action_approvals (V659). Si ya existe
    aprobación activa para (order_id, check_id), devuelve la existente sin
    duplicar (idempotente).
    """
    po = _get_po_or_404(db, order_id)
    rls_sql, rls_params = rls_company_filter(current_user, "")

    # Idempotencia: si ya hay aprobación activa para (order_id, check_id), devolvérsela
    existing = db.execute_query(
        f"""
        SELECT TOP 1 id, approved_by, approved_at, proposed_action
        FROM production.readiness_action_approvals
        WHERE order_id = ? AND check_id = ? AND is_active = 1
          AND {rls_sql}
        ORDER BY approved_at DESC
        """,
        [str(order_id), body.check_id] + rls_params,
    )
    if existing:
        return {
            "id": existing[0]["id"],
            "approved_at": existing[0]["approved_at"],
            "status": "already_approved",
        }

    inserted = db.execute_query(
        """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, approved_at DATETIME2);
        INSERT INTO production.readiness_action_approvals
            (order_id, check_id, check_category, proposed_action, notes,
             approved_by, company_id)
        OUTPUT INSERTED.id, INSERTED.approved_at INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?);
        SELECT id, approved_at FROM @tmp;
        """,
        [
            str(order_id),
            body.check_id,
            body.check_category,
            body.action,
            body.notes,
            current_user["staff_id"],
            po["company_id"],
        ],
    )
    if not inserted:
        raise HTTPException(status_code=500, detail="No se pudo registrar la aprobación")

    logger.info(
        "Aprobación readiness OT=%s check=%s action=%r por staff=%s",
        order_id, body.check_id, body.action, current_user["staff_id"],
    )
    return {
        "id": inserted[0]["id"],
        "approved_at": inserted[0]["approved_at"],
        "status": "approved",
    }
