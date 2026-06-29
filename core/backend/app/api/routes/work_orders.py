"""Rutas API para Órdenes de Trabajo - PaverBD v27
Fase 3: Flujo operativo completo con transiciones validadas.
Incluye auto-carga de fases desde plantillas al crear OT con componentes."""
import logging
from decimal import Decimal
from typing import Literal, Optional, List
import uuid as _uuid_module
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, Request, Response
from starlette.responses import JSONResponse
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.config import settings
from app.schemas.work_orders import (
    WorkOrderCreate, WorkOrderUpdate, WOComponentAction, InstanceDestinationEnum,
)
from app.services.wo_number_generator import generate_wo_number
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.routes.work_order_operations import auto_load_phases_logic
from app.core.error_handler_unified import unified_error_handler, ResourceNotFoundError
from app.services.retry_patterns import DatabaseRecoveryStrategy
from app.exceptions import DatabaseFailureError
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for

logger = logging.getLogger(__name__)

router = APIRouter()
db_retry_strategy = DatabaseRecoveryStrategy()


@router.get("/iatf-check/{die_id}")
@unified_error_handler
def iatf_check(request: Request, 
    die_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Verifica pre-requisitos IATF 16949 antes de crear OT.

    Trigger BD `trg_require_engineer_signature_on_work_order` exige que el
    die tenga al menos un `engineering.die_drawings` is_active=1 con un
    `engineering.engineering_reviews` approval_status='APPROVED' + signature
    + signed_date. Sin esto, INSERT de work_order falla 50000.

    Concilio Jefe Calidad (Experto 4) + Auditor IATF (Experto 26):
    norma IATF §8.5.2 requiere trazabilidad del aprobador del plano antes
    de emitir OT manufacturing. Wizard frontend usa este endpoint para
    bloquear submit y guiar al Director al paso faltante.
    """
    die = db.execute_query(
        "SELECT id, die_number, company_id FROM engineering.dies WHERE id = ? AND is_active = 1",
        [str(die_id)]
    )
    if not die:
        return JSONResponse(status_code=404, content={"detail": f"Die not found (ID: {die_id})"})
    die_row = die[0]

    drawings = db.execute_query(
        """SELECT d.id, d.drawing_code, d.revision, d.status, d.engineer_signed_at,
                  (SELECT TOP 1 er.id FROM engineering.engineering_reviews er
                    WHERE er.drawing_id = d.id
                      AND er.approval_status = 'APPROVED'
                      AND er.signature IS NOT NULL
                      AND er.signed_date IS NOT NULL
                      AND er.is_active = 1) AS approved_review_id
           FROM engineering.die_drawings d
           WHERE d.die_id = ? AND d.is_active = 1
           ORDER BY d.created_at DESC""",
        [str(die_id)]
    )
    has_drawing = len(drawings) > 0
    approved = [d for d in drawings if d.get("approved_review_id")]
    has_approved_review = len(approved) > 0

    blockers = []
    if not has_drawing:
        blockers.append({
            "code": "NO_DRAWING",
            "message": "Troquel sin plano. Subir plano (engineering.die_drawings) antes de crear OT.",
            "action": "upload_drawing",
            "next_url": f"/dies/{die_id}",
        })
    elif not has_approved_review:
        blockers.append({
            "code": "NO_APPROVED_REVIEW",
            "message": "Plano(s) sin aprobación de ingeniero firmada (engineering_reviews APPROVED + signature + signed_date).",
            "action": "request_engineer_approval",
            "next_url": f"/dies/{die_id}",
            "pending_drawing_ids": [str(d["id"]) for d in drawings if not d.get("approved_review_id")],
        })

    return {
        "die_id": str(die_id),
        "die_number": die_row.get("die_number"),
        "can_create_wo": len(blockers) == 0,
        "drawings_count": len(drawings),
        "approved_drawings_count": len(approved),
        "blockers": blockers,
        "approved_drawings": [
            {"id": str(d["id"]), "drawing_code": d.get("drawing_code"),
             "revision": d.get("revision"), "engineer_signed_at": d.get("engineer_signed_at")}
            for d in approved
        ],
    }

# FIX 2.15: Exhaustive State Machine for Work Orders
# Mapa: estado_actual → set(estados_destino_permitidos)
# Estados flujo: draft → pending → assigned → in_progress ⇄ on_hold → completed OR cancelled (terminal)
_VALID_TRANSITIONS = {
    # draft: new OT, can be assigned or cancelled
    "draft": {"assigned", "cancelled"},

    # pending: awaiting assignment, can be assigned or cancelled
    "pending": {"assigned", "cancelled"},

    # assigned: assigned to technician, can start or cancel
    "assigned": {"in_progress", "cancelled"},

    # in_progress: actively being worked on, can complete, hold, or cancel
    "in_progress": {"completed", "on_hold", "cancelled"},

    # on_hold: paused maintenance, can resume or cancel (not complete directly)
    "on_hold": {"in_progress", "cancelled"},

    # completed: terminal state, no transitions allowed
    "completed": set(),

    # cancelled: terminal state, no transitions allowed
    "cancelled": set(),
}

# Campos permitidos en UPDATE para evitar inyección SQL
# NOTA: 'status' se quita de aquí — las transiciones se validan con endpoints dedicados
_WO_UPDATE_FIELDS = {
    "maintenance_type", "priority", "description", "assigned_to",
    "scheduled_date", "root_cause", "resolution", "total_labor_hours",
    "total_parts_cost",
}

# ── Schemas auxiliares ──────────────────────────────────────────────────────

class WOAssignRequest(BaseModel):
    assigned_to: UUID
    scheduled_date: Optional[str] = None

class WOCancelRequest(BaseModel):
    reason: str = Field(..., min_length=5, description="Motivo de cancelación (obligatorio)")

@router.get("/")
@unified_error_handler
def list_work_orders(request: Request, 
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    die_id: Optional[UUID] = None,
    assigned_to: Optional[UUID] = None,
    priority: Optional[int] = None,
    maintenance_type: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar órdenes de trabajo (RLS por company_id)"""
    conditions = ["wo.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "wo.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # RLS: filtro por company_id del JWT

    if status:
        conditions.append("wo.status = ?")
        params.append(status)
    if die_id:
        conditions.append("wo.die_id = ?")
        params.append(str(die_id))
    if assigned_to:
        conditions.append("wo.assigned_to = ?")
        params.append(str(assigned_to))
    if priority:
        conditions.append("wo.priority = ?")
        params.append(priority)
    if maintenance_type:
        conditions.append("wo.maintenance_type = ?")
        params.append(maintenance_type)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT wo.id, wo.wo_number, wo.maintenance_type, wo.status, wo.priority,
               wo.scheduled_date, wo.started_at, wo.completed_at,
               wo.total_labor_hours, wo.total_parts_cost, wo.total_cost,
               wo.description, wo.created_at,
               d.die_number,
               CONCAT(s.first_name, ' ', s.last_name) AS assigned_to_name
        FROM maintenance.work_orders wo
        JOIN engineering.dies d ON d.id = wo.die_id
        LEFT JOIN box00_adn.staff s ON s.id = wo.assigned_to
        WHERE {where}
        ORDER BY wo.priority ASC, wo.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

# ─── LOT SHEET BY INSTANCE (sin necesidad de wo_id) ─────────────────
@router.get("/lot-sheet-by-instance/{instance_id}")
@unified_error_handler
def get_lot_sheet_by_instance(request: Request, instance_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "wo.")
    f"""Busca la OT más reciente para la instancia y devuelve la hoja de lote completa."""
    iid = str(instance_id)

    # Find most recent WO that worked on this instance's component_def
    wo_rows = db.execute_query(f"""
        SELECT TOP 1 wo.id
        FROM maintenance.work_orders wo
        JOIN maintenance.of_components oc ON oc.of_id = wo.id
        JOIN engineering.component_instances ci ON ci.component_def_id = oc.component_def_id
        WHERE ci.id = ?
        AND {rls_sql}
        ORDER BY wo.created_at DESC
    """, [iid] + rls_params)

    if not wo_rows:
        # No WO found — return instance info only (sin fases)
        instance = db.execute_query(f"""
            SELECT ci.id, ci.barcode_id, ci.status, ci.current_length_mm,
                   ci.regrind_count, ci.total_strokes, ci.installed_at,
                   ci.manufacturing_batch, ci.serial_number, ci.installed_position,
                   ci.smart_code_instance, ci.supplier_batch_number,
                   ci.tuning_tolerance_mm, ci.certificate_number,
                   dc.position_code, dc.component_category, dc.nominal_length_mm,
                   dc.minimum_safe_length_mm, dc.max_regrind_cycles, dc.unit_cost_eur,
                   dc.material_id, dc.hardness_spec, dc.coating_id,
                   d.die_number, d.notes AS die_description,
                   CONCAT(s.first_name, ' ', s.last_name) AS installed_by_name
            FROM engineering.component_instances ci
            JOIN engineering.die_components dc ON dc.id = ci.component_def_id
            JOIN engineering.dies d ON d.id = dc.die_id
            LEFT JOIN box00_adn.staff s ON s.id = ci.installed_by
            WHERE ci.id = ?
            AND {rls_sql}
        """, [iid] + rls_params)
        if not instance:
            return JSONResponse(status_code=404, content={"detail": f"ComponentInstance not found (ID: {instance_id})"})
        return {
            "instance": instance[0],
            "work_order": None,
            "phases": [], "time_logs": [], "subcontracts": [],
            "inspections": [], "measurements": [], "images": [],
            "documents": [], "lifecycle": [], "consumables": [],
            "totals": {"total_phases": 0, "completed_phases": 0, "total_cost_eur": 0,
                       "total_minutes": 0, "subcontracted_phases": 0,
                       "inspection_result": None, "measurement_points": 0, "points_ok": 0},
        }

    # Delegate to the full lot-sheet endpoint logic
    wo_id_found = wo_rows[0]["id"]
    return get_lot_sheet(request, UUID(str(wo_id_found)), instance_id, db, current_user)

@router.get("/{wo_id}")
@unified_error_handler
def get_work_order(request: Request, 
    wo_id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de orden de trabajo. Incluye ETag para bloqueo optimista."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "wo.")
    sql = f"""
        SELECT wo.*, d.die_number,
               CONCAT(s.first_name, ' ', s.last_name) AS assigned_to_name,
               (SELECT COUNT(*) FROM maintenance.work_order_components wc
                WHERE wc.work_order_id = wo.id) AS components_count
        FROM maintenance.work_orders wo
        JOIN engineering.dies d ON d.id = wo.die_id
        LEFT JOIN box00_adn.staff s ON s.id = wo.assigned_to
        WHERE wo.id = ? AND wo.is_active = 1
    AND {rls_sql}
    """
    result = db.execute_query(sql, [str(wo_id)] + rls_params)
    if not result:
        return JSONResponse(status_code=404, content={"detail": f"WorkOrder not found (ID: {wo_id})"})
    return set_etag_from_row(response, result[0], lock_column="row_version")

@router.post("/", status_code=201)
@unified_error_handler
async def create_work_order(request: Request, data: WorkOrderCreate, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("maintenance.write"))):
    """Crear nueva orden de trabajo.

    Si se incluye el array 'components', auto-carga fases desde plantillas
    para cada componente, asignando máquinas y operadores óptimos.
    """
    async def perform_create_work_order():
        wo_number = generate_wo_number(db)
        sql = """
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, wo_number NVARCHAR(50));
            INSERT INTO maintenance.work_orders
                (company_id, wo_number, die_id, maintenance_type, status,
                 priority, description, scheduled_date, assigned_to, created_by)
            OUTPUT INSERTED.id, INSERTED.wo_number INTO @tmp
            VALUES (?, ?, ?, ?, 'draft', ?, ?, ?, ?, ?)
                    SELECT id, wo_number FROM @tmp;
        """
        params = [
            current_user["company_id"], wo_number, str(data.die_id),
            data.maintenance_type.value, data.priority, data.description,
            data.scheduled_date, str(data.assigned_to) if data.assigned_to else None,
            current_user["staff_id"],
        ]
        result = db.execute_query(sql, params)
        wo_id = result[0]["id"]
        wo_num = result[0]["wo_number"]

        # Auto-carga de fases si se proporcionan componentes
        auto_loaded = []
        if data.components:
            for comp in data.components:
                ops = auto_load_phases_logic(
                    db, wo_id, data.die_id,
                    comp.component_def_id, comp.quantity,
                    current_user["staff_id"]
                )
                auto_loaded.extend(ops)
            if auto_loaded:
                logger.info(
                    "WO %s creada con %d operaciones auto-cargadas desde %d componentes",
                    wo_num, len(auto_loaded), len(data.components),
                )

        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["work_orders", "maintenance", "CREATE", str(wo_id), current_user.get("email", "system"),
             current_user.get("staff_id"), f"Work order {wo_num} created"]
        )

        response = {"id": wo_id, "wo_number": wo_num}
        if auto_loaded:
            response["auto_loaded_operations"] = auto_loaded
            response["auto_loaded_count"] = len(auto_loaded)
        return response

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_create_work_order,
            operation_name="create_work_order"
        )
    except HTTPException:
        raise
    except Exception as e:
        # DatabaseFailureError esta duplicada en app.exceptions y retry_patterns:
        # capturamos por nombre de clase + contenido para evitar import ambiguo.
        exc_name = type(e).__name__
        detail_str = " ".join([
            str(getattr(e, "detail", "") or ""),
            str(getattr(e, "internal_detail", "") or ""),
            str(e),
        ])
        if "firma de ingeniero en plano aprobado" in detail_str:
            raise HTTPException(
                status_code=409,
                detail={
                    "code": "IATF_NO_APPROVED_DRAWING",
                    "message": "No se puede emitir la OT: el troquel requiere al menos un plano con firma de ingeniero aprobada (IATF 16949 §8.5.2). Use /work-orders/iatf-check/{die_id} para diagnosticar.",
                },
            )
        if exc_name in ("DatabaseFailureError", "DependencyFailureError"):
            logger.error(f"Work order creation failed: {detail_str[:300]}")
            raise HTTPException(status_code=503, detail="Database unavailable")
        raise

    return result

@router.put("/{wo_id}")
@unified_error_handler
async def update_work_order(
    wo_id: UUID,
    data: WorkOrderUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Actualizar orden de trabajo.

    Soporta bloqueo optimista via If-Match / ETag (ADR-014).
    Si se envia If-Match y no coincide con el token actual en BD, retorna 409.
    Si no se envia If-Match, se permite la actualizacion con warning en log.
    """
    # Bloqueo optimista: validar If-Match antes de ejecutar el UPDATE
    validate_if_match_for(request, db, "maintenance.work_orders", str(wo_id))

    async def perform_update_work_order():
        updates = []
        params = []
        for field, value in data.model_dump(exclude_unset=True).items():
            if field not in _WO_UPDATE_FIELDS:
                continue
            updates.append(f"{field} = ?")
            if hasattr(value, "value"):
                params.append(value.value)
            elif isinstance(value, UUID):
                params.append(str(value))
            else:
                params.append(value)

        if not updates:
            raise HTTPException(status_code=400, detail="Sin campos para actualizar")

        updates.append("modified_at = SYSDATETIME()")
        updates.append("modified_by = ?")
        params.append(current_user["staff_id"])
        params.append(str(wo_id))
        sql = f"UPDATE maintenance.work_orders SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
        db.execute_non_query(sql, params)
        # Audit trail — dbo.audit_ledger schema correcto (NOT NULL: table_name, schema_name, operation, user_name; identity audit_id)
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["work_orders", "maintenance", "UPDATE", str(wo_id), current_user.get("email", "system"),
             current_user.get("staff_id"), "Work order updated"]
        )
        return {"message": "Orden actualizada"}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_update_work_order,
            operation_name="update_work_order"
        )
    except DatabaseFailureError as e:
        logger.error(f"Work order update failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result

@router.get("/{wo_id}/maintenance-sheet")
@unified_error_handler
def get_maintenance_sheet(request: Request, wo_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "wo.")
    f"""Hoja de mantenimiento: todos los componentes del troquel con instancias
    instaladas, stock disponible y acciones ya registradas en esta OT."""
    # 1. Get WO + die info
    wo = db.execute_query(f"""
        SELECT wo.id, wo.wo_number, wo.status, wo.die_id, wo.company_id,
               d.die_number
        FROM maintenance.work_orders wo
        JOIN engineering.dies d ON d.id = wo.die_id
        WHERE wo.id = ? AND wo.is_active = 1
        AND {rls_sql}
    """, [str(wo_id)] + rls_params)
    if not wo:
        return JSONResponse(status_code=404, content={"detail": f"WorkOrder not found (ID: {wo_id})"})
    wo = wo[0]

    # 2. All die_components for this die (RLS via dc.company_id)
    dc_rls_sql, dc_rls_params = rls_company_filter(current_user, "dc.")
    comps = db.execute_query(f"""
        SELECT dc.id AS component_def_id, dc.position_code, dc.component_category,
               dc.nominal_length_mm, dc.minimum_safe_length_mm AS min_safe_length_mm,
               dc.max_regrind_cycles, dc.unit_cost_eur,
               ci.id AS instance_id, ci.barcode_id, ci.status AS instance_status,
               ci.current_length_mm, ci.regrind_count, ci.total_strokes,
               ci.manufacturing_batch, ci.serial_number,
               ci.installed_at, ci.tuning_tolerance_mm,
               ISNULL(sl.available_quantity, 0) AS stock_available
        FROM engineering.die_components dc
        LEFT JOIN engineering.component_instances ci
            ON ci.component_def_id = dc.id
            AND ci.current_die_id = ?
            AND ci.status = 'installed'
            AND ci.is_active = 1
        LEFT JOIN maintenance.stock_levels sl
            ON sl.component_def_id = dc.id
            AND sl.is_active = 1
        WHERE dc.die_id = ? AND dc.is_active = 1
        AND {dc_rls_sql}
        ORDER BY dc.position_code
    """, [str(wo["die_id"]), str(wo["die_id"])] + dc_rls_params)

    # 3. Actions already recorded in this WO
    # work_order_components has no company_id — filter by work_order_id is sufficient
    actions = db.execute_query("""
        SELECT wc.id, wc.component_def_id, wc.component_instance_id,
               wc.action_type, wc.quantity, wc.old_instance_id,
               wc.old_instance_destination, wc.stock_processed, wc.notes,
               wc.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS created_by_name
        FROM maintenance.work_order_components wc
        LEFT JOIN box00_adn.staff s ON s.id = wc.created_by
        WHERE wc.work_order_id = ?
        ORDER BY wc.created_at DESC
    """, [str(wo_id)])

    # 4. Group actions by component_def_id
    actions_by_def = {}
    for a in actions:
        def_id = str(a["component_def_id"])
        actions_by_def.setdefault(def_id, []).append(a)

    # 5. Build response
    result_comps = []
    for c in comps:
        def_id = str(c["component_def_id"])
        result_comps.append({
            **c,
            "actions": actions_by_def.get(def_id, []),
        })

    return {
        "wo_id": wo["id"],
        "wo_number": wo["wo_number"],
        "die_id": wo["die_id"],
        "die_number": wo["die_number"],
        "status": wo["status"],
        "components": result_comps,
    }

@router.get("/{wo_id}/available-replacements/{component_def_id}")
@unified_error_handler
def get_available_replacements(request: Request, 
    wo_id: UUID, component_def_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    f"""Instancias disponibles en stock para sustituir un componente."""
    # Verify WO exists
    wo = db.execute_query(
        "SELECT id FROM maintenance.work_orders WHERE id = ? AND is_active = 1",
        [str(wo_id)]
    )
    if not wo:
        return JSONResponse(status_code=404, content={"detail": "Orden de trabajo no encontrada"})

    return db.execute_query(f"""
        SELECT ci.id AS instance_id, ci.barcode_id, ci.status,
               ci.current_length_mm, ci.regrind_count, ci.total_strokes,
               l.name AS location_name
        FROM engineering.component_instances ci
        LEFT JOIN master.locations l ON l.id = ci.location_id
        WHERE ci.component_def_id = ?
          AND ci.status = 'in_stock'
          AND ci.is_active = 1
        AND {rls_sql}
        ORDER BY ci.regrind_count ASC, ci.current_length_mm DESC
    """, [str(component_def_id)] + rls_params)

@router.post("/{wo_id}/components", status_code=201)
@unified_error_handler
def add_component_action(request: Request, wo_id: UUID, data: WOComponentAction, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("maintenance.write"))):
    """Registrar acción sobre componente en la OT con gestión transaccional:
    - replaced/installed: descuenta stock de la nueva instancia, actualiza estados
    - removed: marca instancia como removed, registra destino (sharpening/scrapped)
    - ground/reconditioned: actualiza regrind_count de la instancia
    - inspected/adjusted: solo registra la acción

    Todo en una única transacción. Si falla, no se registra nada."""
    # ═══ POKA-YOKE: VALIDACIÓN ENUM BULLETPROOF ═══
    # Validar que old_instance_destination es REQUERIDO cuando action == "removed"
    if data.action_type.value == "removed":
        if not data.old_instance_destination:
            raise HTTPException(status_code=400, detail="Acción 'removed' requiere destino (sharpening/scrapped/rework/quality_hold)")
        # Validar que el destino es valor válido del enum
        valid_destinations = {"sharpening", "scrapped", "rework", "quality_hold"}
        if data.old_instance_destination.value not in valid_destinations:
            raise HTTPException(status_code=400, detail=f"Destino inválido: {data.old_instance_destination.value}. Válidos: {valid_destinations}")

    wo = db.execute_query("""
        SELECT status, die_id, company_id
        FROM maintenance.work_orders WHERE id = ? AND is_active = 1
    """, [str(wo_id)])
    if not wo:
        raise HTTPException(status_code=404, detail="Orden de trabajo no encontrada")
    if wo[0]["status"] != "in_progress":
        raise HTTPException(status_code=400, detail="Solo se pueden añadir acciones a OTs en curso (in_progress)")

    wo = wo[0]
    staff_id = current_user["staff_id"]
    wo_id_str = str(wo_id)
    action = data.action_type.value
    needs_stock = action in ("replaced", "installed")

    try:
        with db.transaction() as tx:
            # 1. Insert the work_order_component record
            # Nota: created_by referencia dome_iam.users (no box00_adn.staff).
            # El campo es nullable → se deja NULL para no violar FK cuando staff_id
            # es un UUID de box00_adn.staff (no existe en dome_iam.users).
            new_woc_id = str(_uuid_module.uuid4())
            tx.execute("""
                INSERT INTO maintenance.work_order_components
                    (id, work_order_id, component_instance_id, component_def_id,
                     action_type, quantity, old_instance_id,
                     old_instance_destination, stock_processed, notes)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """, [
                new_woc_id,
                wo_id_str,
                str(data.component_instance_id) if data.component_instance_id else None,
                str(data.component_def_id), action, data.quantity,
                str(data.old_instance_id) if data.old_instance_id else None,
                data.old_instance_destination.value if data.old_instance_destination else None,
                1 if needs_stock else 0,
                data.notes,
            ])
            woc_id = new_woc_id

            # 2. Handle REPLACED / INSTALLED: new instance goes to installed, stock deducted
            if needs_stock and data.component_instance_id:
                new_inst_str = str(data.component_instance_id)

                # Mark new instance as installed on this die
                tx.execute("""
                    UPDATE engineering.component_instances
                    SET status = 'installed', current_die_id = ?,
                        installed_at = SYSDATETIME(), installed_by = ?,
                        modified_at = SYSDATETIME(), modified_by = ?
                    WHERE id = ? AND is_active = 1
                """, [str(wo["die_id"]), staff_id, staff_id, new_inst_str])

                # Lifecycle log: installed
                # created_by → dome_iam.users (nullable), performed_by → box00_adn.staff
                tx.execute("""
                    INSERT INTO maintenance.component_lifecycle_log
                        (component_instance_id, event_type, die_id, work_order_id,
                         performed_by, event_notes)
                    VALUES (?, 'installed', ?, ?, ?, ?)
                """, [
                    new_inst_str, str(wo["die_id"]), wo_id_str,
                    staff_id, f"Instalado via OT (accion: {action})",
                ])

                # Deduct stock: find location of the instance
                tx.execute("""
                    SELECT location_id FROM engineering.component_instances
                    WHERE id = ?
                """, [new_inst_str])
                loc_row = tx.fetchone()
                if loc_row and loc_row[0]:
                    location_id = str(loc_row[0])
                    # Stock movement: issue
                    # created_by → dome_iam.users (nullable), performed_by → box00_adn.staff
                    tx.execute("""
                        INSERT INTO maintenance.stock_movements
                            (company_id, component_def_id, component_instance_id,
                             movement_type, quantity, from_location_id,
                             reference_document, performed_by)
                        VALUES (?, ?, ?, 'issue', ?, ?, ?, ?)
                    """, [
                        wo["company_id"], str(data.component_def_id), new_inst_str,
                        data.quantity, location_id,
                        f"WO:{wo_id_str[:8]}", staff_id,
                    ])

                    # Update stock_levels
                    # FIX 3.33: Add HOLDLOCK to prevent double-deduction in concurrent requests
                    tx.execute("""
                        UPDATE maintenance.stock_levels WITH (HOLDLOCK)
                        SET current_quantity = current_quantity - ?,
                            last_movement_at = SYSDATETIME(),
                            modified_at = SYSDATETIME()
                        WHERE component_def_id = ? AND location_id = ?
                    """, [data.quantity, str(data.component_def_id), location_id])

            # 3. Handle OLD INSTANCE: mark as removed, set destination status
            if data.old_instance_id and action in ("replaced", "removed"):
                old_inst_str = str(data.old_instance_id)
                dest = data.old_instance_destination
                # Map destination to instance status
                dest_status_map = {
                    InstanceDestinationEnum.SHARPENING: "in_rework",
                    InstanceDestinationEnum.SCRAPPED: "discarded",
                    InstanceDestinationEnum.REWORK: "in_rework",
                    InstanceDestinationEnum.QUALITY_HOLD: "quality_hold",
                }
                new_status = dest_status_map.get(dest, "in_maintenance")

                tx.execute("""
                    UPDATE engineering.component_instances
                    SET status = ?, current_die_id = NULL,
                        installed_at = NULL, installed_by = NULL,
                        modified_at = SYSDATETIME(), modified_by = ?
                    WHERE id = ? AND is_active = 1
                """, [new_status, staff_id, old_inst_str])

                # Lifecycle log: removed (con destination para trazabilidad completa)
                # created_by → dome_iam.users (nullable), performed_by → box00_adn.staff
                tx.execute("""
                    INSERT INTO maintenance.component_lifecycle_log
                        (component_instance_id, event_type, die_id, work_order_id,
                         destination, performed_by, event_notes)
                    VALUES (?, 'removed', ?, ?, ?, ?, ?)
                """, [
                    old_inst_str, str(wo["die_id"]), wo_id_str,
                    dest.value if dest else None,
                    staff_id,
                    f"Retirado → {dest.value if dest else 'mantenimiento'}",
                ])

            # 4. Handle GROUND: increment regrind_count
            if action == "ground" and data.component_instance_id:
                tx.execute("""
                    UPDATE engineering.component_instances
                    SET regrind_count = regrind_count + 1,
                        modified_at = SYSDATETIME(), modified_by = ?
                    WHERE id = ? AND is_active = 1
                """, [staff_id, str(data.component_instance_id)])

                # created_by → dome_iam.users (nullable)
                tx.execute("""
                    INSERT INTO maintenance.component_lifecycle_log
                        (component_instance_id, event_type, die_id, work_order_id,
                         performed_by, event_notes)
                    VALUES (?, 'ground', ?, ?, ?, 'Afilado registrado en OT')
                """, [
                    str(data.component_instance_id), str(wo["die_id"]),
                    wo_id_str, staff_id,
                ])

            # 5. Handle RECONDITIONED
            if action == "reconditioned" and data.component_instance_id:
                # created_by → dome_iam.users (nullable)
                tx.execute("""
                    INSERT INTO maintenance.component_lifecycle_log
                        (component_instance_id, event_type, die_id, work_order_id,
                         performed_by, event_notes)
                    VALUES (?, 'reconditioned', ?, ?, ?, 'Reacondicionado en OT')
                """, [
                    str(data.component_instance_id), str(wo["die_id"]),
                    wo_id_str, staff_id,
                ])

        # Transaction committed successfully
        return {"id": woc_id, "stock_processed": needs_stock}

    except HTTPException:
        raise
    except (TypeError, ValueError, KeyError, IndexError):
        logger.warning("WO component action: invalid data structure for WO %s", wo_id_str)
        raise HTTPException(status_code=400, detail="Datos invalidos para registrar acción")
    except Exception as e:
        logger.exception("WO component action: unexpected error registering action for WO %s", wo_id_str)
        raise HTTPException(status_code=500, detail="Error registrando acción: transacción revertida")

# ── Endpoints de flujo de estado ────────────────────────────────────────────

def _get_wo_or_404(db: Database, wo_id: UUID) -> dict:
    """Helper: obtiene OT activa o lanza 404."""
    result = db.execute_query(
        "SELECT id, status, company_id, die_id FROM maintenance.work_orders WHERE id = ? AND is_active = 1",
        [str(wo_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Orden de trabajo no encontrada")
    return result[0]

def _validate_transition(current_status: str, target_status: str, context: str = ""):
    """FIX 2.15: Exhaustive state machine validation with context.

    Args:
        current_status: Current work order status
        target_status: Target status for transition
        context: Optional endpoint context (e.g., 'resume', 'start') for detailed error messages
    """
    allowed = _VALID_TRANSITIONS.get(current_status, set())
    if target_status not in allowed:
        context_msg = f" ({context})" if context else ""
        raise HTTPException(
            status_code=400,
            detail=f"Transición no permitida{context_msg}: {current_status} → {target_status}. "
                   f"Transiciones válidas desde '{current_status}': {', '.join(sorted(allowed)) if allowed else 'ninguna (estado terminal)'}",
        )

@router.post("/{wo_id}/assign")
@unified_error_handler
async def assign_work_order(request: Request, wo_id: UUID, data: WOAssignRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("maintenance.write"))):
    """Asignar OT a un técnico (draft/pending → assigned)."""
    wo = _get_wo_or_404(db, wo_id)
    _validate_transition(wo["status"], "assigned")

    async def perform_assign_work_order():
        sql = """
            UPDATE maintenance.work_orders
            SET status = 'assigned', assigned_to = ?,
                scheduled_date = COALESCE(?, scheduled_date),
                modified_at = SYSDATETIME(), modified_by = ?
            WHERE id = ? AND is_active = 1
        """
        db.execute_non_query(sql, [
            str(data.assigned_to), data.scheduled_date,
            current_user["staff_id"], str(wo_id),
        ])
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["work_orders", "maintenance", "ASSIGN", str(wo_id), current_user.get("email", "system"),
             current_user.get("staff_id"), "Work order assigned"]
        )
        return {"message": "Orden asignada", "status": "assigned"}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_assign_work_order,
            operation_name="assign_work_order"
        )
    except DatabaseFailureError as e:
        logger.error(f"Work order assignment failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result

@router.post("/{wo_id}/start")
@unified_error_handler
def start_work_order(request: Request, wo_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("maintenance.write"))):
    """Iniciar OT (assigned → in_progress). Registra started_at."""
    wo = _get_wo_or_404(db, wo_id)
    _validate_transition(wo["status"], "in_progress")

    sql = """
        UPDATE maintenance.work_orders
        SET status = 'in_progress', started_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(wo_id)])
    return {"message": "Orden iniciada", "status": "in_progress"}

@router.post("/{wo_id}/hold")
@unified_error_handler
def hold_work_order(request: Request, wo_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("maintenance.write"))):
    """Pausar OT (in_progress → on_hold)."""
    wo = _get_wo_or_404(db, wo_id)
    _validate_transition(wo["status"], "on_hold")

    sql = """
        UPDATE maintenance.work_orders
        SET status = 'on_hold', modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(wo_id)])
    return {"message": "Orden en espera", "status": "on_hold"}

@router.post("/{wo_id}/resume")
@unified_error_handler
def resume_work_order(request: Request, wo_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("maintenance.write"))):
    """Reanudar OT (on_hold → in_progress)."""
    wo = _get_wo_or_404(db, wo_id)
    _validate_transition(wo["status"], "in_progress")

    sql = """
        UPDATE maintenance.work_orders
        SET status = 'in_progress', modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(wo_id)])
    return {"message": "Orden reanudada", "status": "in_progress"}

@router.post("/{wo_id}/cancel")
@unified_error_handler
def cancel_work_order(request: Request, wo_id: UUID, data: WOCancelRequest, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("maintenance.approve"))):
    """Cancelar OT con motivo obligatorio. Requiere permiso maintenance.approve."""
    wo = _get_wo_or_404(db, wo_id)
    _validate_transition(wo["status"], "cancelled")

    sql = """
        UPDATE maintenance.work_orders
        SET status = 'cancelled',
            resolution = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [data.reason, current_user["staff_id"], str(wo_id)])
    return {"message": "Orden cancelada", "status": "cancelled"}

@router.post("/{wo_id}/complete")
@unified_error_handler
async def complete_work_order(request: Request, wo_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(require_permission("maintenance.approve"))):
    """Completar OT: calcula costes, actualiza troquel (golpes, mantenimiento),
    consume reservaciones de stock, y genera movimientos de stock automáticos.

    Todo se ejecuta en una única transacción: si cualquier paso falla,
    la OT NO se marca como completada (rollback automático).
    """
    wo = _get_wo_or_404(db, wo_id)
    _validate_transition(wo["status"], "completed")

    async def perform_complete_work_order():
        wo_id_str = str(wo_id)
        die_id_str = str(wo["die_id"])
        staff_id = current_user["staff_id"]
        labor_rate = settings.LABOR_RATE_EUR_HOUR

        try:
            with db.transaction() as tx:
                # 1. Calcular coste piezas
                tx.execute("""
                    SELECT ISNULL(SUM(dc.unit_cost_eur * wc.quantity), 0)
                    FROM maintenance.work_order_components wc
                    JOIN engineering.die_components dc ON dc.id = wc.component_def_id
                    WHERE wc.work_order_id = ?
                """, [wo_id_str])
                row = tx.fetchone()
                parts_cost = row[0] if row else 0

                # 2. Completar la OT
                tx.execute("""
                    UPDATE maintenance.work_orders
                    SET status = 'completed', completed_at = SYSDATETIME(),
                        total_parts_cost = ?, total_cost = ISNULL(total_labor_hours, 0) * ? + ?,
                        modified_at = SYSDATETIME(), modified_by = ?
                    WHERE id = ? AND is_active = 1
                """, [parts_cost, labor_rate, parts_cost, staff_id, wo_id_str])
                if tx.rowcount == 0:
                    raise HTTPException(status_code=400, detail="No se puede completar esta OT")

                # 3. Actualizar troquel: golpes, mantenimiento, estado
                tx.execute("""
                    SELECT current_strokes, total_strokes_lifetime,
                           strokes_since_sharpen, sharpen_limit_strokes,
                           status
                    FROM engineering.dies
                    WHERE id = ?
                """, [die_id_str])
                die_cols = [desc[0] for desc in tx.description] if tx.description else []
                die_row = tx.fetchone()
                if die_row:
                    die_data = dict(zip(die_cols, die_row))
                    strokes_since = die_data.get("strokes_since_sharpen") or 0
                    sharpen_limit = die_data.get("sharpen_limit_strokes") or 0
                    die_status = die_data.get("status") or "active"

                    # Update die: record maintenance, reset strokes_since_sharpen,
                    # recalculate next_maintenance_due, restore status if in maintenance
                    tx.execute("""
                        UPDATE engineering.dies
                        SET last_maintenance_date = CAST(SYSDATETIME() AS DATE),
                            strokes_since_sharpen = 0,
                            next_maintenance_due = CASE
                                WHEN ISNULL(sharpen_limit_strokes, 0) > 0
                                THEN DATEADD(DAY,
                                    CASE
                                        WHEN total_strokes_lifetime > 0
                                             AND DATEDIFF(DAY, commissioning_date, SYSDATETIME()) > 0
                                        THEN CAST(sharpen_limit_strokes AS BIGINT)
                                             / NULLIF(total_strokes_lifetime
                                                      / NULLIF(DATEDIFF(DAY, commissioning_date, SYSDATETIME()), 0), 0)
                                        ELSE 90
                                    END,
                                    SYSDATETIME())
                                ELSE next_maintenance_due
                            END,
                            status = CASE
                                WHEN status = 'maintenance' THEN 'active'
                                ELSE status
                            END,
                            modified_at = SYSDATETIME(),
                            modified_by = ?
                        WHERE id = ?
                    """, [staff_id, die_id_str])

                # 4. Consumir reservaciones de stock activas para esta OT
                tx.execute("""
                    UPDATE maintenance.stock_reservations
                    SET status = 'consumed', consumed_at = SYSDATETIME()
                    WHERE work_order_id = ? AND status = 'active'
                """, [wo_id_str])

                # 5. Auto-generar movimientos de stock (issue) para piezas reemplazadas/instaladas
                tx.execute("""
                    SELECT wc.component_def_id, wc.quantity, ci.location_id
                    FROM maintenance.work_order_components wc
                    LEFT JOIN engineering.component_instances ci ON ci.id = wc.component_instance_id
                    WHERE wc.work_order_id = ?
                      AND wc.action_type IN ('replaced', 'installed')
                """, [wo_id_str])
                columns = [desc[0] for desc in tx.description] if tx.description else []
                replaced_components = [dict(zip(columns, r)) for r in tx.fetchall()]

                for comp in replaced_components:
                    if not comp.get("location_id"):
                        continue

                    # 5a. Insertar movimiento de stock
                    tx.execute("""
                        INSERT INTO maintenance.stock_movements
                            (company_id, component_def_id, component_instance_id, movement_type,
                             quantity, from_location_id, to_location_id, reference_document,
                             unit_cost_eur, performed_by)
                        VALUES (?, ?, NULL, 'issue', ?, ?, NULL, ?, NULL, ?)
                    """, [
                        wo["company_id"],
                        str(comp["component_def_id"]),
                        comp["quantity"],
                        str(comp["location_id"]),
                        f"WO-AUTO:{wo_id_str[:8]}",
                        staff_id,
                    ])

                    # 5b. Actualizar stock_levels (MERGE upsert con HOLDLOCK, restar cantidad)
                    tx.execute("""
                        MERGE INTO maintenance.stock_levels WITH (HOLDLOCK) AS target
                        USING (SELECT ? AS cdi, ? AS li) AS source (cdi, li)
                        ON target.component_def_id = source.cdi AND target.location_id = source.li
                        WHEN MATCHED THEN
                            UPDATE SET current_quantity = current_quantity + ?,
                                       last_movement_at = SYSDATETIME(),
                                       modified_at = SYSDATETIME()
                        WHEN NOT MATCHED THEN
                            INSERT (company_id, component_def_id, location_id, current_quantity, last_movement_at)
                            VALUES (?, ?, ?, 0, SYSDATETIME());
                    """, [
                        str(comp["component_def_id"]),
                        str(comp["location_id"]),
                        -comp["quantity"],
                        wo["company_id"],
                        str(comp["component_def_id"]),
                        str(comp["location_id"]),
                    ])

                # Audit trail
                db.execute_non_query(
                    """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
                       VALUES (?, ?, ?, ?, ?, ?, ?)""",
                    ["work_orders", "maintenance", "COMPLETE", wo_id_str, current_user.get("email", "system"),
                     staff_id, f"Work order completed with cost {parts_cost}"]
                )

                # Commit automático al salir del context manager sin error

        except HTTPException:
            raise  # Re-lanzar HTTPExceptions tal cual (ej: 400 de rowcount==0)
        except (TypeError, ValueError, KeyError, IndexError):
            logger.warning("WO completion: invalid data structure for WO %s", wo_id_str)
            raise HTTPException(status_code=400, detail="Datos invalidos para completar OT")
        except Exception as e:
            logger.exception("WO completion: unexpected error completing WO %s", wo_id_str)
            raise HTTPException(
                status_code=500,
                detail="Error al completar OT: transacción revertida. Contacte administrador.",
            )

        return {"message": "Orden completada", "status": "completed", "total_cost": float(parts_cost)}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_complete_work_order,
            operation_name="complete_work_order"
        )
    except DatabaseFailureError as e:
        logger.error(f"Work order completion failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result

@router.get("/{wo_id}/components")
@unified_error_handler
def list_wo_components(request: Request, wo_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Listar componentes/acciones registradas en la OT."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "wc.")
    sql = f"""
        SELECT wc.id, wc.action_type, wc.quantity, wc.notes, wc.created_at,
               dc.position_code, dc.component_category,
               ci.barcode_id, ci.smart_code_instance,
               d.die_number,
               CONCAT(s.first_name, ' ', s.last_name) AS created_by_name
        FROM maintenance.work_order_components wc
        JOIN engineering.die_components dc ON dc.id = wc.component_def_id
        LEFT JOIN engineering.component_instances ci ON ci.id = wc.component_instance_id
        LEFT JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN box00_adn.staff s ON s.id = wc.created_by
        WHERE wc.work_order_id = ?
        AND {rls_sql}
        ORDER BY wc.created_at DESC
    """
    return db.execute_query(sql, [str(wo_id)] + rls_params)

# ─── LOT SHEET ─────────────────────────────────────────────────────
@router.get("/{wo_id}/lot-sheet/{instance_id}")
@unified_error_handler
def get_lot_sheet(request: Request, wo_id: UUID, instance_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Hoja de Lote completa: info instancia + fases/tiempos + dimensional + subcontratación + imágenes + lifecycle."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    wid = str(wo_id)
    iid = str(instance_id)

    # 1. Instance + component def + die info
    instance = db.execute_query(f"""
        SELECT ci.id, ci.barcode_id, ci.status, ci.current_length_mm,
               ci.regrind_count, ci.total_strokes, ci.installed_at,
               ci.manufacturing_batch, ci.serial_number, ci.installed_position,
               ci.smart_code_instance, ci.supplier_batch_number,
               ci.tuning_tolerance_mm, ci.certificate_number,
               dc.position_code, dc.component_category, dc.nominal_length_mm,
               dc.minimum_safe_length_mm, dc.max_regrind_cycles, dc.unit_cost_eur,
               dc.material_id, dc.hardness_spec, dc.coating_id,
               d.die_number, d.notes AS die_description,
               CONCAT(s.first_name, ' ', s.last_name) AS installed_by_name
        FROM engineering.component_instances ci
        JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN box00_adn.staff s ON s.id = ci.installed_by
        WHERE ci.id = ?
        AND {rls_sql}
    """, [iid] + rls_params)
    if not instance:
        return JSONResponse(status_code=404, content={"detail": "Instancia no encontrada"})

    # 2. Work order info
    wo_info = db.execute_query(f"""
        SELECT wo.id, wo.wo_number, wo.status, wo.maintenance_type,
               wo.priority, wo.description, wo.scheduled_date,
               wo.started_at, wo.completed_at,
               CONCAT(sa.first_name, ' ', sa.last_name) AS assigned_to_name
        FROM maintenance.work_orders wo
        LEFT JOIN box00_adn.staff sa ON sa.id = wo.assigned_to
        WHERE wo.id = ?
        AND {rls_sql}
    """, [wid] + rls_params)

    # 3. Phases with time logs (fabrication times)
    phases = db.execute_query(f"""
        SELECT ocp.id AS phase_id, ocp.sequence_order, ocp.status AS phase_status,
               mpt.name AS phase_name, mpt.code AS phase_code,
               ocp.estimated_minutes, ocp.actual_minutes,
               ocp.started_at, ocp.completed_at,
               ocp.is_subcontracted, ocp.labor_cost_eur,
               ocp.machine_cost_eur, ocp.consumables_cost_eur, ocp.total_cost_eur,
               CONCAT(op.first_name, ' ', op.last_name) AS operator_name,
               sup.name AS supplier_name,
               ocp.subcontract_cost, ocp.subcontract_po_number,
               ocp.supplier_delivery_date, ocp.supplier_actual_delivery
        FROM maintenance.of_component_phases ocp
        JOIN master.manufacturing_phase_types mpt ON mpt.id = ocp.phase_type_id
        LEFT JOIN box00_adn.staff op ON op.id = ocp.operator_id
        LEFT JOIN master.suppliers sup ON sup.id = ocp.supplier_id
        WHERE ocp.of_component_id IN (
            SELECT oc.id FROM maintenance.of_components oc
            WHERE oc.of_id = ? AND oc.component_def_id = (
                SELECT component_def_id FROM engineering.component_instances WHERE id = ?
            )
        )
        AND {rls_sql}
        ORDER BY ocp.sequence_order
    """, [wid, iid] + rls_params)

    # 4. Time logs per phase
    phase_ids = [str(p["phase_id"]) for p in phases] if phases else []
    time_logs = []
    if phase_ids:
        placeholders = ",".join(["?" for _ in phase_ids])
        # FIX 3.24: Add rls_params to ensure RLS consistency
        time_logs = db.execute_query(f"""
            SELECT ptl.of_component_phase_id, ptl.started_at, ptl.ended_at,
                   ptl.duration_minutes, ptl.labor_cost_eur,
                   ptl.chr_snapshot_eur_hour,
                   CONCAT(s.first_name, ' ', s.last_name) AS operator_name
            FROM maintenance.phase_time_logs ptl
            LEFT JOIN box00_adn.staff s ON s.id = ptl.operator_id
            WHERE ptl.of_component_phase_id IN ({placeholders})
            AND {rls_sql}
            ORDER BY ptl.started_at
        """, phase_ids + rls_params)

    # 5. Subcontract orders (table may not exist in all environments)
    subcontracts = []
    if phase_ids:
        try:
            placeholders = ",".join(["?" for _ in phase_ids])
            subcontracts = db.execute_query(f"""
                SELECT so.of_component_phase_id, so.po_number, so.status,
                       so.sent_at, so.expected_at, so.received_at,
                       so.actual_cost_eur,
                       sup.name AS supplier_name
                FROM maintenance.subcontract_orders so
                LEFT JOIN master.suppliers sup ON sup.id = so.supplier_id
                WHERE so.of_component_phase_id IN ({placeholders})
                AND {rls_sql}
                ORDER BY so.sent_at
            """, phase_ids + rls_params)
        except Exception:
            subcontracts = []

    # 6. Dimensional inspections
    inspections = db.execute_query(f"""
        SELECT vi.id, vi.result, vi.total_points_checked,
               vi.points_in_tolerance, vi.points_out_tolerance,
               vi.max_deviation_mm, vi.avg_deviation_mm,
               vi.image_before_path, vi.image_result_path,
               vi.report_file_path, vi.disposition,
               vi.inspected_at, vi.reviewed_at,
               CONCAT(s.first_name, ' ', s.last_name) AS inspector_name
        FROM quality.vision_inspections vi
        LEFT JOIN box00_adn.staff s ON s.id = vi.inspected_by
        WHERE vi.component_instance_id = ? OR (vi.work_order_id = ? AND vi.component_def_id = (
            SELECT component_def_id FROM engineering.component_instances WHERE id = ?
        ))
        AND {rls_sql}
        ORDER BY vi.inspected_at DESC
    """, [iid, wid, iid] + rls_params)

    # 7. Measurement points (for first inspection)
    measurements = []
    if inspections:
        # FIX 3.24: Fix syntax error - was concatenating int with list, should be list concat
        measurements = db.execute_query(f"""
            SELECT point_number, point_name, characteristic_type,
                   nominal_value, upper_tolerance, lower_tolerance,
                   measured_value, deviation, is_in_tolerance
            FROM quality.vision_measurement_points
            WHERE inspection_id = ?
            AND {rls_sql}
            ORDER BY point_number
        """, [str(inspections[0]["id"])] + rls_params)

    # 8. Images
    images = db.execute_query(f"""
        SELECT id, image_type, file_path, file_name, is_primary, created_at
        FROM master.entity_images
        WHERE entity_id = ? AND entity_type IN ('instancia', 'componente') AND is_active = 1
        AND {rls_sql}
        ORDER BY is_primary DESC, created_at DESC
    """, [iid] + rls_params)

    # 9. Documents attached
    documents = db.execute_query(f"""
        SELECT id, file_name, document_type, file_extension, version, created_at
        FROM maintenance.documents
        WHERE entity_id = ? AND entity_type IN ('component_instance', 'of_component') AND is_active = 1
        AND {rls_sql}
        ORDER BY created_at DESC
    """, [iid] + rls_params)

    # 10. Lifecycle log
    lifecycle = db.execute_query(f"""
        SELECT cl.event_type, cl.strokes_at_event, cl.length_at_event_mm,
               cl.event_notes, cl.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS performed_by_name,
               d.die_number AS die_number,
               wo.wo_number AS work_order_number
        FROM maintenance.component_lifecycle_log cl
        LEFT JOIN box00_adn.staff s ON s.id = cl.performed_by
        LEFT JOIN engineering.dies d ON d.id = cl.die_id
        LEFT JOIN maintenance.work_orders wo ON wo.id = cl.work_order_id
        WHERE cl.component_instance_id = ?
        AND {rls_sql}
        ORDER BY cl.created_at DESC
    """, [iid] + rls_params)

    # 11. Consumables used
    consumables = []
    if phase_ids:
        placeholders = ",".join(["?" for _ in phase_ids])
        consumables = db.execute_query(f"""
            SELECT pc.of_component_phase_id, pc.description,
                   pc.quantity, pc.unit_cost_eur, pc.total_cost_eur
            FROM maintenance.phase_consumables pc
            WHERE pc.of_component_phase_id IN ({placeholders})
            AND {rls_sql}
            ORDER BY pc.of_component_phase_id
        """, phase_ids)

    # Build response
    return {
        "instance": instance[0],
        "work_order": wo_info[0] if wo_info else None,
        "phases": phases or [],
        "time_logs": time_logs,
        "subcontracts": subcontracts,
        "inspections": inspections or [],
        "measurements": measurements,
        "images": images or [],
        "documents": documents or [],
        "lifecycle": lifecycle or [],
        "consumables": consumables,
        "totals": {
            "total_phases": len(phases or []),
            "completed_phases": len([p for p in (phases or []) if p.get("phase_status") == "completed"]),
            "total_cost_eur": sum(float(p.get("total_cost_eur") or 0) for p in (phases or [])),
            "total_minutes": sum(int(p.get("actual_minutes") or 0) for p in (phases or [])),
            "subcontracted_phases": len([p for p in (phases or []) if p.get("is_subcontracted")]),
            "inspection_result": inspections[0].get("result") if inspections else None,
            "measurement_points": len(measurements),
            "points_ok": len([m for m in measurements if m.get("is_in_tolerance")]),
        },
    }


# ── Schemas: work_order_spare_parts ────────────────────────────────────────

class WorkOrderSparePartCreate(BaseModel):
    component_instance_id: UUID
    quantity: Decimal = Field(..., ge=0)
    imputed_cost_eur: Decimal = Field(Decimal("0"), ge=0)
    unit_cost_at_install: Optional[Decimal] = Field(None, ge=0)
    currency_code: str = Field("EUR", max_length=3)
    notes: Optional[str] = Field(None, max_length=600)


class WorkOrderSparePartUpdate(BaseModel):
    quantity: Optional[Decimal] = Field(None, ge=0)
    imputed_cost_eur: Optional[Decimal] = Field(None, ge=0)
    notes: Optional[str] = Field(None, max_length=600)


# ── Schemas: work_order_cost_summary ───────────────────────────────────────

class WorkOrderCostSummaryUpdate(BaseModel):
    total_components_cost: Optional[Decimal] = Field(None, ge=0)
    total_labor_cost: Optional[Decimal] = Field(None, ge=0)
    total_subcontract_cost: Optional[Decimal] = Field(None, ge=0)
    total_cost: Optional[Decimal] = Field(None, ge=0)
    calculation_status: Optional[Literal["pending", "calculated", "closed", "rejected"]] = None


# ── Endpoints: work_order_spare_parts ──────────────────────────────────────

@router.get("/{wo_id}/spare-parts")
@unified_error_handler
def list_wo_spare_parts(request: Request, 
    wo_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.read")),
):
    """Listado de imputaciones de recambios para una OT."""
    sql = """
        SELECT sp.id, sp.work_order_id, sp.component_instance_id,
               sp.quantity, sp.imputed_cost_eur, sp.unit_cost_at_install,
               sp.currency_code, sp.installed_at_utc, sp.notes,
               sp.created_at, sp.modified_at,
               ci.barcode_id AS instance_barcode
        FROM maintenance.work_order_spare_parts sp
        LEFT JOIN engineering.component_instances ci ON ci.id = sp.component_instance_id
        WHERE sp.work_order_id = ? AND sp.is_active = 1
        ORDER BY sp.installed_at_utc DESC
    """
    return db.execute_query(sql, [str(wo_id)])


@router.post("/{wo_id}/spare-parts", status_code=201)
@unified_error_handler
def create_wo_spare_part(request: Request, 
    wo_id: UUID,
    data: WorkOrderSparePartCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Crear nueva imputación de recambio para una OT."""
    # Verificar que la OT existe y está activa
    wo = db.execute_query(
        "SELECT id, company_id FROM maintenance.work_orders WHERE id = ? AND is_active = 1",
        [str(wo_id)],
    )
    if not wo:
        raise HTTPException(status_code=404, detail="Orden de trabajo no encontrada")

    staff_id = current_user["staff_id"]
    company_id = wo[0]["company_id"]

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.work_order_spare_parts
            (work_order_id, component_instance_id, quantity, imputed_cost_eur,
             unit_cost_at_install, currency_code, notes,
             installed_by, company_id, created_by, modified_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(wo_id),
        str(data.component_instance_id),
        data.quantity,
        data.imputed_cost_eur,
        data.unit_cost_at_install,
        data.currency_code,
        data.notes,
        staff_id,
        company_id,
        staff_id,
        staff_id,
    ]
    result = db.execute_query(sql, params)
    new_id = result[0]["id"]

    db.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["work_order_spare_parts", "maintenance", "CREATE", str(new_id), current_user.get("email", "system"),
         staff_id, f"Spare part imputation created for WO {wo_id}"],
    )
    return {"id": new_id}


@router.get("/spare-parts/{id}")
@unified_error_handler
def get_wo_spare_part(request: Request, 
    id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.read")),
):
    """Detalle de imputación de recambio con ETag (ADR-014)."""
    sql = """
        SELECT sp.id, sp.work_order_id, sp.component_instance_id,
               sp.quantity, sp.imputed_cost_eur, sp.unit_cost_at_install,
               sp.currency_code, sp.installed_at_utc, sp.installed_by,
               sp.notes, sp.created_at, sp.modified_at, sp.row_version,
               ci.barcode_id AS instance_barcode
        FROM maintenance.work_order_spare_parts sp
        LEFT JOIN engineering.component_instances ci ON ci.id = sp.component_instance_id
        WHERE sp.id = ? AND sp.is_active = 1
    """
    rows = db.execute_query(sql, [str(id)])
    if not rows:
        return JSONResponse(status_code=404, content={"detail": "Imputación de recambio no encontrada"})
    return set_etag_from_row(response, rows[0], lock_column="row_version")


@router.put("/spare-parts/{id}")
@unified_error_handler
def update_wo_spare_part(
    id: UUID,
    data: WorkOrderSparePartUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Actualizar imputación de recambio con bloqueo optimista (ADR-014)."""
    validate_if_match_for(request, db, "maintenance.work_order_spare_parts", str(id))

    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        updates.append(f"{field} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(id))

    db.execute_non_query(
        f"UPDATE maintenance.work_order_spare_parts SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
        params,
    )
    db.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["work_order_spare_parts", "maintenance", "UPDATE", str(id), current_user.get("email", "system"),
         current_user.get("staff_id"), "Spare part imputation updated"],
    )
    return {"message": "Imputación actualizada"}


@router.delete("/spare-parts/{id}", status_code=200)
@unified_error_handler
def delete_wo_spare_part(
    id: UUID,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Soft delete de imputación de recambio con bloqueo optimista (ADR-014)."""
    validate_if_match_for(request, db, "maintenance.work_order_spare_parts", str(id))

    rows = db.execute_query(
        "SELECT id FROM maintenance.work_order_spare_parts WHERE id = ? AND is_active = 1",
        [str(id)],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Imputación de recambio no encontrada")

    db.execute_non_query(
        """UPDATE maintenance.work_order_spare_parts
           SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
           WHERE id = ? AND is_active = 1""",
        [current_user["staff_id"], str(id)],
    )
    db.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["work_order_spare_parts", "maintenance", "DELETE", str(id), current_user.get("email", "system"),
         current_user.get("staff_id"), "Spare part imputation soft-deleted"],
    )
    return {"message": "Imputación eliminada"}


# ── Endpoints: work_order_cost_summary ─────────────────────────────────────

@router.get("/{wo_id}/cost-summary")
@unified_error_handler
def get_wo_cost_summary(request: Request, 
    wo_id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.read")),
):
    """Resumen de costes de una OT con ETag (ADR-014). Retorna 404 si aún no existe."""
    sql = """
        SELECT id, work_order_id,
               total_components_cost, total_labor_cost,
               total_subcontract_cost, total_cost,
               currency_code, last_calculated_at, calculation_status,
               created_at, modified_at, row_version
        FROM maintenance.work_order_cost_summary
        WHERE work_order_id = ? AND is_active = 1
    """
    rows = db.execute_query(sql, [str(wo_id)])
    if not rows:
        return JSONResponse(status_code=404, content={"detail": "Resumen de costes no encontrado para esta OT"})
    return set_etag_from_row(response, rows[0], lock_column="row_version")


@router.post("/{wo_id}/cost-summary", status_code=201)
@unified_error_handler
def create_wo_cost_summary(request: Request, 
    wo_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Crear resumen de costes inicial (status=pending, totales=0) para una OT.
    Rechaza con 409 si ya existe una entrada para esta OT (UNIQUE constraint)."""
    # Verificar que la OT existe
    wo = db.execute_query(
        "SELECT id, company_id FROM maintenance.work_orders WHERE id = ? AND is_active = 1",
        [str(wo_id)],
    )
    if not wo:
        raise HTTPException(status_code=404, detail="Orden de trabajo no encontrada")

    # Verificar unicidad manualmente para retornar 409 descriptivo
    existing = db.execute_query(
        "SELECT id FROM maintenance.work_order_cost_summary WHERE work_order_id = ? AND is_active = 1",
        [str(wo_id)],
    )
    if existing:
        raise HTTPException(
            status_code=409,
            detail=f"Ya existe un resumen de costes para la OT {wo_id}. Use PUT para actualizar.",
        )

    staff_id = current_user["staff_id"]
    company_id = wo[0]["company_id"]

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.work_order_cost_summary
            (work_order_id, total_components_cost, total_labor_cost,
             total_subcontract_cost, total_cost, currency_code,
             calculation_status, company_id, created_by, modified_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, 0, 0, 0, 0, 'EUR', 'pending', ?, ?, ?)
                SELECT id FROM @tmp;
    """
    result = db.execute_query(sql, [str(wo_id), company_id, staff_id, staff_id])
    new_id = result[0]["id"]

    db.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["work_order_cost_summary", "maintenance", "CREATE", str(new_id), current_user.get("email", "system"),
         staff_id, f"Cost summary created for WO {wo_id}"],
    )
    return {"id": new_id}


@router.put("/{wo_id}/cost-summary")
@unified_error_handler
def update_wo_cost_summary(
    wo_id: UUID,
    data: WorkOrderCostSummaryUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Actualizar totales/status del resumen de costes de una OT (ADR-014)."""
    # Obtener id del registro para validate_if_match_for
    existing = db.execute_query(
        "SELECT id FROM maintenance.work_order_cost_summary WHERE work_order_id = ? AND is_active = 1",
        [str(wo_id)],
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Resumen de costes no encontrado para esta OT")

    summary_id = str(existing[0]["id"])
    validate_if_match_for(request, db, "maintenance.work_order_cost_summary", summary_id)

    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        updates.append(f"{field} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("last_calculated_at = SYSDATETIME()")
    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(summary_id)

    db.execute_non_query(
        f"UPDATE maintenance.work_order_cost_summary SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
        params,
    )
    db.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["work_order_cost_summary", "maintenance", "UPDATE", summary_id, current_user.get("email", "system"),
         current_user.get("staff_id"), f"Cost summary updated for WO {wo_id}"],
    )
    return {"message": "Resumen de costes actualizado"}


@router.get("/{wo_id}/stock-movements", tags=["Work Orders", "Stock"], response_model=List[dict])
async def get_wo_stock_movements(
    wo_id: UUID,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.read")),
) -> List[dict]:
    """Audit trail: all stock movements associated with this work order."""
    movements = db.execute_query(
        """
        SELECT sm.id, sm.component_def_id, sm.movement_type, sm.quantity,
               sm.created_at, sm.performed_by,
               dc.name as component_name,
               woc.old_instance_destination
        FROM maintenance.stock_movements sm
        LEFT JOIN engineering.die_components dc ON sm.component_def_id = dc.id
        LEFT JOIN maintenance.work_order_components woc
            ON sm.reference_document LIKE CONCAT('WO:%', CAST(woc.id AS VARCHAR(36)))
        WHERE sm.reference_document LIKE CONCAT('WO:%', CAST(? AS VARCHAR(36)))
        ORDER BY sm.created_at DESC
        """,
        [str(wo_id)],
    )

    result = []
    for row in movements:
        result.append({
            "id": str(row[0]) if row[0] else None,
            "component_id": str(row[1]) if row[1] else None,
            "component_name": row[6] or "Unknown",
            "movement_type": row[2],
            "quantity": row[3],
            "destination": row[8],
            "created_at": row[4].isoformat() if row[4] else None,
            "performed_by": str(row[5]) if row[5] else None,
        })

    return result
