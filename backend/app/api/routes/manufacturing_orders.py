"""Rutas API para Ordenes de Fabricacion (OF) - PaverBD v27
Sistema Concilio: Gobernanza de fabricacion con costeo HERMES en tiempo real."""
import logging
from typing import Optional
from uuid import UUID
from datetime import datetime
from fastapi import APIRouter, HTTPException, status, Depends, Query
from app.database import Database, get_db
from app.schemas.production import (
    ManufacturingOrderCreate, ManufacturingOrderUpdate,
    CancelRequest, CompleteRequest, TimeSessionCreate,
    OFComponentCreate, OFComponentUpdate, OFComponentCompleteRequest,
)
from app.api.dependencies import get_current_user, require_security_level, require_permission, rls_company_filter
from app.api.pagination import PaginationParams, get_pagination, paginated_response
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# -- Campos permitidos en UPDATE (whitelist) ------------------------------------

_OF_UPDATE_FIELDS = {
    "notes", "batch_size", "priority", "planned_start", "planned_end",
    "estimated_cost", "estimated_hours", "press_line_id", "die_id",
}

_VALID_SESSION_TYPES = {
    "setup", "production", "idle", "breakdown", "quality_check", "changeover",
}

# -- Helpers --------------------------------------------------------------------

@catch_api_errors
def _get_of_or_404(db: Database, of_id: UUID) -> dict:
    """Obtiene OF activa o lanza 404."""
    result = db.execute_query(
        "SELECT id, status, company_id, die_id FROM maintenance.manufacturing_orders WHERE id = ? AND is_active = 1",
        [str(of_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Orden de fabricacion no encontrada")
    return result[0]

@catch_api_errors
def _close_open_sessions(db: Database, of_id: str, operator_id: str):
    """Cierra sesiones de tiempo abiertas para un operador en una OF."""
    db.execute_non_query("""
        UPDATE maintenance.of_time_sessions
        SET ended_at = SYSDATETIME(), modified_at = SYSDATETIME(), modified_by = ?
        WHERE of_id = ? AND operator_id = ? AND ended_at IS NULL
    """, [operator_id, of_id, operator_id])

# -- Endpoints: CRUD basico -----------------------------------------------------

@router.get("/")
@handle_api_error
@catch_api_errors
def list_manufacturing_orders(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status_filter: Optional[str] = Query(None, alias="status"),
    priority: Optional[int] = None,
    die_id: Optional[UUID] = None,
    press_line_id: Optional[UUID] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar ordenes de fabricacion con paginacion y filtros (RLS por company_id)."""
    conditions = ["o.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "o.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # RLS: company_id filter

    # RLS: filtro por company_id del JWT

    if status_filter:
        conditions.append("o.status = ?")
        params.append(status_filter)
    if priority:
        conditions.append("o.priority = ?")
        params.append(priority)
    if die_id:
        conditions.append("o.die_id = ?")
        params.append(str(die_id))
    if press_line_id:
        conditions.append("o.press_line_id = ?")
        params.append(str(press_line_id))
    if date_from:
        conditions.append("o.created_at >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("o.created_at <= ?")
        params.append(date_to)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT o.id, o.of_number, o.status, o.priority, o.batch_size,
               o.planned_start, o.planned_end, o.actual_start, o.actual_end,
               o.estimated_cost, o.estimated_hours, o.actual_cost,
               o.quality_score, o.notes, o.created_at,
               d.die_number,
               CONCAT(s.first_name, ' ', s.last_name) AS assigned_to_name,
               pl.name AS press_line_name
        FROM maintenance.manufacturing_orders o
        JOIN engineering.dies d ON d.id = o.die_id
        LEFT JOIN box00_adn.staff s ON s.id = o.assigned_to
        LEFT JOIN engineering.press_lines pl ON pl.id = o.press_line_id
        WHERE {where}
        ORDER BY o.priority ASC, o.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])

    # Total para paginacion
    count_sql = f"""
        SELECT COUNT(*) FROM maintenance.manufacturing_orders o
        JOIN engineering.dies d ON d.id = o.die_id
        WHERE {where}
    """
    count_params = params[:-2]  # sin offset/page_size
    total = db.execute_scalar(count_sql, count_params) or 0
    items = db.execute_query(sql, params)

    return {"items": items, "total": total, "page": page, "page_size": page_size}

@router.get("/{of_id}")
@handle_api_error
@catch_api_errors
def get_manufacturing_order(
    of_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de orden de fabricacion con resumen de sesiones, incidencias y componentes."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "o.")
    # RLS: company_id filter
    sql = f"""
        SELECT o.*, d.die_number,
               CONCAT(s.first_name, ' ', s.last_name) AS assigned_to_name,
               pl.name AS press_line_name,
               CONCAT(cr.first_name, ' ', cr.last_name) AS created_by_name
        FROM maintenance.manufacturing_orders o
        JOIN engineering.dies d ON d.id = o.die_id
        LEFT JOIN box00_adn.staff s ON s.id = o.assigned_to
        LEFT JOIN engineering.press_lines pl ON pl.id = o.press_line_id
        LEFT JOIN box00_adn.staff cr ON cr.id = o.created_by
        WHERE o.id = ? AND o.is_active = 1
    """
    result = db.execute_query(sql, [str(of_id)])
    if not result:
        raise HTTPException(status_code=404, detail="Orden de fabricacion no encontrada")

    of_data = result[0]

    # Resumen de sesiones de tiempo
    sessions_summary = db.execute_query("""
        SELECT session_type,
               COUNT(*) AS session_count,
               ISNULL(SUM(DATEDIFF(MINUTE, started_at, ISNULL(ended_at, SYSDATETIME()))), 0) AS total_minutes
        FROM maintenance.of_time_sessions
        WHERE of_id = ?
        AND """ + rls_sql + """
        AND """ + rls_sql + """
        GROUP BY session_type
    """, [str(of_id)] + rls_params)

    # Conteo de incidencias
    incident_count = db.execute_scalar("""
        SELECT COUNT(*) FROM maintenance.of_incidents
        WHERE of_id = ? AND is_active = 1
        AND """ + rls_sql + """
        AND """ + rls_sql + """
    """, [str(of_id)] + rls_params) or 0

    # Lista de componentes asociados
    components = db.execute_query("""
        SELECT woc.id, woc.component_def_id, woc.quantity, woc.notes,
               dc.position_code, dc.component_category
        FROM maintenance.work_order_components woc
        JOIN maintenance.work_orders wo ON wo.id = woc.work_order_id
        JOIN engineering.die_components dc ON dc.id = woc.component_def_id
        WHERE wo.of_id = ?
        AND """ + rls_sql + """
        AND """ + rls_sql + """
    """, [str(of_id)] + rls_params)

    # Coste real HERMES (horas totales de sesiones)
    hermes_cost = db.execute_scalar("""
        SELECT ISNULL(SUM(
            DATEDIFF(MINUTE, ts.started_at, ISNULL(ts.ended_at, SYSDATETIME())) / 60.0
        ), 0)
        FROM maintenance.of_time_sessions ts
        WHERE ts.of_id = ?
        AND """ + rls_sql + """
        AND """ + rls_sql + """
    """, [str(of_id)] + rls_params) or 0

    of_data["time_sessions_summary"] = sessions_summary
    of_data["incident_count"] = incident_count
    of_data["components"] = components
    of_data["hermes_labor_cost"] = float(hermes_cost)

    return of_data

@router.post("/", status_code=201)
@handle_api_error
@catch_api_errors
def create_manufacturing_order(
    data: ManufacturingOrderCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Crear nueva orden de fabricacion. Auto-genera of_number: OF-{YYYY}-{NNNNN}."""
    # FIX 2.14: FK Validation - Check all foreign key references exist before INSERT
    # This prevents FK constraint violations that would return 500 errors

    # Verify die exists
    die = db.execute_query(
        "SELECT id, die_number FROM engineering.dies WHERE id = ? AND is_active = 1",
        [str(data.die_id)]
    )
    if not die:
        raise HTTPException(status_code=404, detail="Troquel no encontrado")

    # Verify press_line exists (if provided)
    if data.press_line_id:
        press_line = db.execute_scalar(
            "SELECT COUNT(*) FROM engineering.press_lines WHERE id = ? AND is_active = 1",
            [str(data.press_line_id)]
        )
        if not press_line:
            raise HTTPException(status_code=400, detail="Línea de prensa no encontrada o no activa")

    # CRÍTICO: Generar numero secuencial ATÓMICAMENTE usando SQL Server SEQUENCE
    # (no SELECT MAX + 1, que es vulnerable a race conditions en concurrencia)
    current_year = datetime.now().year
    try:
        # Obtener siguiente valor de SEQUENCE (garantizado único y atómico)
        next_seq = db.execute_scalar("""
            SELECT NEXT VALUE FOR maintenance.seq_manufacturing_orders
        """)
        if not next_seq:
            raise ValueError("SEQUENCE seq_manufacturing_orders no existe o retornó NULL")
        of_number = f"OF-{current_year}-{next_seq:05d}"
    except (ValueError, TypeError):
        logger.debug("Manufacturing order SEQUENCE: invalid or unavailable")
        # Fallback seguro: usar UUID para garantizar unicidad (mejor que timestamp)
        from uuid import uuid4
        unique_suffix = str(uuid4())[:5].upper()
        of_number = f"OF-{current_year}-{unique_suffix}"
        logger.warning("Manufacturing order SEQUENCE fallback: UUID-based OF number: %s", of_number)
    except Exception as e:
        logger.exception("Manufacturing order SEQUENCE: unexpected error getting next OF number")
        # Fallback seguro: usar UUID para garantizar unicidad (mejor que timestamp)
        from uuid import uuid4
        unique_suffix = str(uuid4())[:5].upper()
        of_number = f"OF-{current_year}-{unique_suffix}"
        logger.warning("Manufacturing order SEQUENCE fallback: UUID-based OF number: %s", of_number)

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, of_number NVARCHAR(50));
        INSERT INTO maintenance.manufacturing_orders
            (company_id, of_number, die_id, notes, batch_size, priority,
             planned_start, planned_end, estimated_cost, estimated_hours,
             press_line_id, status, created_by)
        OUTPUT INSERTED.id, INSERTED.of_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'draft', ?)
                SELECT id, of_number FROM @tmp;
    """
    params = [
        current_user["company_id"], of_number, str(data.die_id),
        data.notes, data.batch_size or 1, data.priority or 3,
        data.planned_start, data.planned_end,
        data.estimated_cost, data.estimated_hours,
        str(data.press_line_id) if data.press_line_id else None,
        current_user["staff_id"],
    ]

    try:
        result = db.execute_query(sql, params)
    except (TypeError, ValueError, KeyError, IndexError):
        logger.warning("Manufacturing order INSERT: invalid data types in parameters")
        raise HTTPException(status_code=400, detail="Datos invalidos para crear orden")
    except Exception as e:
        # Handle FK constraint violations and other data integrity errors
        error_msg = str(e).lower()
        if "foreign key" in error_msg or "fk_" in error_msg or "referenced" in error_msg:
            logger.warning("Manufacturing order INSERT: FK validation error: %s", str(e))
            raise HTTPException(
                status_code=400,
                detail="Referencias inválidas en los datos proporcionados (troquel, línea, staff, etc.)"
            )
        # Other errors: re-raise wrapped as 500
        logger.exception("Manufacturing order INSERT: unexpected error creating order")
        raise HTTPException(status_code=500, detail="Error interno al crear la orden")

    logger.info("OF creada: %s por %s", of_number, current_user["email"])
    return {"id": result[0]["id"], "of_number": result[0]["of_number"]}

@router.put("/{of_id}")
@handle_api_error
@catch_api_errors
def update_manufacturing_order(
    of_id: UUID,
    data: ManufacturingOrderUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar OF. Solo permitido en estado draft o active."""
    of = _get_of_or_404(db, of_id)

    if of["status"] not in ("draft", "active"):
        raise HTTPException(
            status_code=400,
            detail=f"No se puede editar una OF en estado '{of['status']}'. Solo draft o active."
        )

    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _OF_UPDATE_FIELDS:
            continue
        updates.append(f"{field} = ?")
        if isinstance(value, UUID):
            params.append(str(value))
        else:
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(of_id))

    sql = f"UPDATE maintenance.manufacturing_orders SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    return {"message": "Orden de fabricacion actualizada"}

# -- Endpoints: Flujo de estado --------------------------------------------------

@router.post("/{of_id}/activate")
@handle_api_error
@catch_api_errors
def activate_manufacturing_order(
    of_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Activar OF (draft -> active). Registra actual_start."""
    of = _get_of_or_404(db, of_id)

    if of["status"] != "draft":
        raise HTTPException(
            status_code=400,
            detail=f"Solo se puede activar una OF en estado 'draft'. Estado actual: '{of['status']}'"
        )

    sql = """
        UPDATE maintenance.manufacturing_orders
        SET status = 'active', actual_start = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(of_id)])
    logger.info("OF %s activada por %s", of_id, current_user["email"])
    return {"message": "Orden de fabricacion activada", "status": "active"}

@router.post("/{of_id}/pause")
@handle_api_error
@catch_api_errors
def pause_manufacturing_order(
    of_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Pausar OF (active -> paused). Cierra sesiones de tiempo abiertas."""
    of = _get_of_or_404(db, of_id)

    if of["status"] != "active":
        raise HTTPException(
            status_code=400,
            detail=f"Solo se puede pausar una OF activa. Estado actual: '{of['status']}'"
        )

    # Cerrar todas las sesiones de tiempo abiertas de esta OF
    db.execute_non_query("""
        UPDATE maintenance.of_time_sessions
        SET ended_at = SYSDATETIME(), modified_at = SYSDATETIME(), modified_by = ?
        WHERE of_id = ? AND ended_at IS NULL
    """, [current_user["staff_id"], str(of_id)])

    sql = """
        UPDATE maintenance.manufacturing_orders
        SET status = 'paused', modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(of_id)])
    return {"message": "Orden de fabricacion pausada", "status": "paused"}

@router.post("/{of_id}/complete")
@handle_api_error
@catch_api_errors
def complete_manufacturing_order(
    of_id: UUID,
    data: CompleteRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Completar OF. Requiere quality_score, calcula ROI final."""
    of = _get_of_or_404(db, of_id)

    if of["status"] not in ("active", "paused"):
        raise HTTPException(
            status_code=400,
            detail=f"Solo se puede completar una OF activa o pausada. Estado actual: '{of['status']}'"
        )

    # Cerrar sesiones de tiempo abiertas
    db.execute_non_query("""
        UPDATE maintenance.of_time_sessions
        SET ended_at = SYSDATETIME(), modified_at = SYSDATETIME(), modified_by = ?
        WHERE of_id = ? AND ended_at IS NULL
    """, [current_user["staff_id"], str(of_id)])

    # Calcular coste real total desde sesiones (coste laboral)
    labor_cost = db.execute_scalar("""
        SELECT ISNULL(SUM(
            DATEDIFF(MINUTE, ts.started_at, ISNULL(ts.ended_at, SYSDATETIME())) / 60.0
        ), 0)
        FROM maintenance.of_time_sessions ts
        WHERE ts.of_id = ?
    """, [str(of_id)]) or 0

    # Coste de materiales
    material_cost = db.execute_scalar("""
        SELECT ISNULL(SUM(woc.quantity * dc.unit_cost_eur), 0)
        FROM maintenance.work_order_components woc
        JOIN maintenance.work_orders wo ON wo.id = woc.work_order_id
        JOIN engineering.die_components dc ON dc.id = woc.component_def_id
        WHERE wo.of_id = ?
    """, [str(of_id)]) or 0

    actual_cost = float(labor_cost) + float(material_cost)

    # Obtener datos de la OF para calcular ROI
    of_full = db.execute_query(
        "SELECT estimated_cost FROM maintenance.manufacturing_orders WHERE id = ?",
        [str(of_id)]
    )
    estimated = float(of_full[0].get("estimated_cost") or 0) if of_full else 0
    roi = ((estimated - actual_cost) / actual_cost * 100) if actual_cost > 0 else 0

    sql = """
        UPDATE maintenance.manufacturing_orders
        SET status = 'completed', actual_end = SYSDATETIME(),
            quality_score = ?, actual_cost = ?, roi_actual = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        data.quality_score, actual_cost, roi,
        current_user["staff_id"], str(of_id),
    ])

    logger.info("OF %s completada. Coste: %.2f, ROI: %.2f%%", of_id, actual_cost, roi)
    return {
        "message": "Orden de fabricacion completada",
        "status": "completed",
        "actual_cost": actual_cost,
        "roi": roi,
        "quality_score": data.quality_score,
    }

@router.post("/{of_id}/cancel")
@handle_api_error
@catch_api_errors
def cancel_manufacturing_order(
    of_id: UUID,
    data: CancelRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Cancelar OF con motivo obligatorio."""
    of = _get_of_or_404(db, of_id)

    if of["status"] in ("completed", "cancelled"):
        raise HTTPException(
            status_code=400,
            detail=f"No se puede cancelar una OF en estado terminal '{of['status']}'"
        )

    # Cerrar sesiones abiertas
    db.execute_non_query("""
        UPDATE maintenance.of_time_sessions
        SET ended_at = SYSDATETIME(), modified_at = SYSDATETIME(), modified_by = ?
        WHERE of_id = ? AND ended_at IS NULL
    """, [current_user["staff_id"], str(of_id)])

    sql = """
        UPDATE maintenance.manufacturing_orders
        SET status = 'cancelled', cancellation_reason = ?,
            actual_end = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [data.reason, current_user["staff_id"], str(of_id)])
    logger.info("OF %s cancelada: %s", of_id, data.reason)
    return {"message": "Orden de fabricacion cancelada", "status": "cancelled"}

# -- Endpoint: Costeo HERMES en tiempo real --------------------------------------

@router.get("/{of_id}/hermes")
@handle_api_error
@catch_api_errors
def get_hermes_costing(
    of_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ts.")
    f"""HERMES: Costeo en tiempo real de la OF. Compara planificado vs real."""
    of = _get_of_or_404(db, of_id)

    # Coste laboral desde sesiones de tiempo (horas * tarifa operador)
    labor_cost = db.execute_scalar("""
        SELECT ISNULL(SUM(
            DATEDIFF(MINUTE, ts.started_at, ISNULL(ts.ended_at, SYSDATETIME())) / 60.0
        ), 0)
        FROM maintenance.of_time_sessions ts
        WHERE ts.of_id = ?
        AND """ + rls_sql + """
        AND """ + rls_sql + """
    """, [str(of_id)] + rls_params) or 0

    # Coste de materiales
    material_cost = db.execute_scalar("""
        SELECT ISNULL(SUM(woc.quantity * dc.unit_cost_eur), 0)
        FROM maintenance.work_order_components woc
        JOIN maintenance.work_orders wo ON wo.id = woc.work_order_id
        JOIN engineering.die_components dc ON dc.id = woc.component_def_id
        WHERE wo.of_id = ?
        AND """ + rls_sql + """
        AND """ + rls_sql + """
    """, [str(of_id)] + rls_params) or 0

    # Coste overhead (placeholder — tabla press_lines no tiene overhead_rate aun)
    overhead_cost = 0

    total_cost = float(labor_cost) + float(material_cost) + float(overhead_cost)

    # Datos planificados
    of_data = db.execute_query("""
        SELECT estimated_cost, estimated_hours, actual_cost
        FROM maintenance.manufacturing_orders WHERE id = ?
        AND """ + rls_sql + """
        AND """ + rls_sql + """
    """, [str(of_id)] + rls_params)

    planned = of_data[0] if of_data else {}
    estimated_cost = float(planned.get("estimated_cost") or 0)

    # Calcular ROI y margen (basado en coste estimado vs real)
    roi_actual = ((estimated_cost - total_cost) / total_cost * 100) if total_cost > 0 else 0
    margin_pct = ((estimated_cost - total_cost) / estimated_cost * 100) if estimated_cost > 0 else 0

    # Desglose de horas por tipo de sesion
    hours_breakdown = db.execute_query("""
        SELECT session_type,
               ISNULL(SUM(DATEDIFF(MINUTE, started_at, ISNULL(ended_at, SYSDATETIME()))), 0) AS total_minutes
        FROM maintenance.of_time_sessions
        WHERE of_id = ?
        AND """ + rls_sql + """
        AND """ + rls_sql + """
        GROUP BY session_type
    """, [str(of_id)] + rls_params)

    return {
        "of_id": str(of_id),
        "labor_cost": float(labor_cost),
        "material_cost": float(material_cost),
        "overhead_cost": float(overhead_cost),
        "total_cost": total_cost,
        "estimated_cost": estimated_cost,
        "cost_variance": total_cost - estimated_cost,
        "roi_actual": round(roi_actual, 2),
        "margin_percentage": round(margin_pct, 2),
        "hours_breakdown": hours_breakdown,
    }

# -- Endpoints: Sesiones de tiempo -----------------------------------------------

@router.post("/{of_id}/time-sessions", status_code=201)
@handle_api_error
@catch_api_errors
def start_time_session(
    of_id: UUID,
    data: TimeSessionCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(1)),
):
    """Iniciar una sesion de tiempo en la OF. Cierra automaticamente la sesion abierta previa."""
    of = _get_of_or_404(db, of_id)

    if of["status"] != "active":
        raise HTTPException(
            status_code=400,
            detail=f"Solo se pueden registrar sesiones en OFs activas. Estado actual: '{of['status']}'"
        )

    if data.session_type not in _VALID_SESSION_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de sesion invalido: '{data.session_type}'. "
                   f"Tipos validos: {', '.join(sorted(_VALID_SESSION_TYPES))}"
        )

    # Cerrar sesion abierta previa del mismo operador en esta OF
    _close_open_sessions(db, str(of_id), current_user["staff_id"])

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.of_time_sessions
            (of_id, operator_id, session_type, started_at,
             press_line_id, notes, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, SYSDATETIME(), ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(of_id), current_user["staff_id"], data.session_type,
        str(data.press_line_id) if data.press_line_id else None,
        data.notes, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info("Sesion %s iniciada en OF %s por %s", data.session_type, of_id, current_user["email"])
    return {"id": result[0]["id"], "session_type": data.session_type, "message": "Sesion iniciada"}

@router.put("/{of_id}/time-sessions/{session_id}/close")
@handle_api_error
@catch_api_errors
def close_time_session(
    of_id: UUID,
    session_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(1)),
):
    """Cerrar una sesion de tiempo (ended_at = now)."""
    rows = db.execute_non_query("""
        UPDATE maintenance.of_time_sessions
        SET ended_at = SYSDATETIME(), modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND of_id = ? AND ended_at IS NULL
    """, [current_user["staff_id"], str(session_id), str(of_id)])

    if rows == 0:
        raise HTTPException(
            status_code=404,
            detail="Sesion de tiempo no encontrada o ya cerrada"
        )

    return {"message": "Sesion de tiempo cerrada"}

@router.get("/{of_id}/time-sessions")
@handle_api_error
@catch_api_errors
def list_time_sessions(
    of_id: UUID,
    session_type: Optional[str] = None,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar sesiones de tiempo de una OF con paginacion."""
    conditions = ["ts.of_id = ?"]
    params = [str(of_id)]

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ts.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # RLS: company_id filter

    if session_type:
        conditions.append("ts.session_type = ?")
        params.append(session_type)

    where = " AND ".join(conditions)

    total = db.execute_scalar(
        f"SELECT COUNT(*) FROM maintenance.of_time_sessions ts WHERE {where}", params
    ) or 0

    sql = f"""
        SELECT ts.id, ts.session_type, ts.started_at, ts.ended_at,
               ts.notes,
               DATEDIFF(MINUTE, ts.started_at, ISNULL(ts.ended_at, SYSDATETIME())) AS duration_minutes,
               CONCAT(s.first_name, ' ', s.last_name) AS operator_name,
               pl.name AS press_line_name
        FROM maintenance.of_time_sessions ts
        LEFT JOIN box00_adn.staff s ON s.id = ts.operator_id
        LEFT JOIN engineering.press_lines pl ON pl.id = ts.press_line_id
        WHERE {where}
        ORDER BY ts.started_at DESC
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, params)
    return paginated_response(items, total, pagination)

# -- Schemas: OF Components -------------------------------------------------------

# -- Helpers: OF Components --------------------------------------------------------

@catch_api_errors
def _generate_batch_number(of_number: str) -> str:
    """Genera batch number desde of_number: OF-2026-00042 → OF26-00042."""
    parts = of_number.split("-")
    if len(parts) >= 3:
        year = parts[1][2:]  # 2026 → 26
        seq = parts[2]
        return f"OF{year}-{seq}"
    return of_number[:10]

# -- Endpoints: OF Components CRUD -------------------------------------------------

@router.get("/{of_id}/components")
@handle_api_error
@catch_api_errors
def list_of_components(
    of_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "oc.")
    f"""Listar componentes asignados a una OF con paginacion."""
    oid = str(of_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.of_components WHERE of_id = ? AND is_active = 1", [oid]
    ) or 0
    sql = f"""
        SELECT oc.id, oc.of_id, oc.component_def_id,
               oc.quantity_planned, oc.quantity_completed,
               oc.manufacturing_method, oc.line_status,
               oc.supplier_id, oc.external_cost, oc.external_po_number,
               oc.delivery_date, oc.actual_delivery_date,
               oc.estimated_unit_cost, oc.actual_unit_cost, oc.internal_hours,
               oc.batch_number, oc.notes,
               dc.position_code, dc.revision_code, dc.component_category,
               dc.nominal_length_mm, dc.unit_cost_eur,
               d.die_number,
               m.name AS material_name,
               ct.name AS coating_name,
               s.name AS supplier_name
        FROM maintenance.of_components oc
        JOIN engineering.die_components dc ON dc.id = oc.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN master.materials m ON m.id = dc.material_id
        LEFT JOIN master.coatings ct ON ct.id = dc.coating_id
        LEFT JOIN master.suppliers s ON s.id = oc.supplier_id
        WHERE oc.of_id = ? AND oc.is_active = 1
        AND {rls_sql}
        ORDER BY dc.position_code
        {pagination.sql_clause}
    """
    items = db.execute_query(sql, [oid] + rls_params)
    return paginated_response(items, total, pagination)

@router.post("/{of_id}/components", status_code=201)
@handle_api_error
@catch_api_errors
def add_of_component(
    of_id: UUID,
    data: OFComponentCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Añadir componente a una OF. OF debe estar en draft o active."""
    # Verificar OF
    of = db.execute_query(
        "SELECT id, status, die_id, of_number FROM maintenance.manufacturing_orders WHERE id = ? AND is_active = 1",
        [str(of_id)]
    )
    if not of:
        raise HTTPException(404, "OF no encontrada")
    if of[0]["status"] not in ("draft", "active"):
        raise HTTPException(400, f"Solo se pueden añadir componentes a OFs en estado draft o active. Estado actual: '{of[0]['status']}'")

    # Verificar que el componente existe y pertenece al mismo troquel
    comp = db.execute_query(
        "SELECT id, die_id FROM engineering.die_components WHERE id = ? AND is_active = 1",
        [str(data.component_def_id)]
    )
    if not comp:
        raise HTTPException(404, "Componente no encontrado")
    if str(comp[0]["die_id"]) != str(of[0]["die_id"]):
        raise HTTPException(400, "El componente no pertenece al troquel de esta OF")

    # Validar subcontratación
    if data.manufacturing_method == "subcontract":
        if not data.supplier_id:
            raise HTTPException(400, "Subcontratación requiere supplier_id")
        if not data.external_cost:
            raise HTTPException(400, "Subcontratación requiere external_cost")
        # FIX 3.34: Validar FK supplier_id existe antes de INSERT
        supplier = db.execute_query(
            "SELECT id FROM master.suppliers WHERE id = ? AND is_active = 1",
            [str(data.supplier_id)]
        )
        if not supplier:
            raise HTTPException(400, "Supplier ID inválido o no existe")

    # Generar batch number
    batch_number = _generate_batch_number(of[0]["of_number"])

    sql = """
        INSERT INTO maintenance.of_components
            (of_id, component_def_id, quantity_planned, manufacturing_method,
             supplier_id, external_cost, external_po_number, delivery_date,
             estimated_unit_cost, batch_number, notes, company_id, created_by)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """
    company_id = current_user.get("company_id", 20)
    db.execute_non_query(sql, [
        str(of_id), str(data.component_def_id), data.quantity_planned,
        data.manufacturing_method,
        str(data.supplier_id) if data.supplier_id else None,
        data.external_cost, data.external_po_number, data.delivery_date,
        data.estimated_unit_cost, batch_number, data.notes,
        company_id, current_user["staff_id"],
    ])

    # Recuperar el registro creado
    created = db.execute_query(
        """SELECT TOP 1 id, batch_number FROM maintenance.of_components
           WHERE of_id = ? AND component_def_id = ? AND is_active = 1
           ORDER BY created_at DESC""",
        [str(of_id), str(data.component_def_id)]
    )

    # Copiar plantilla de fases del componente a la OF
    of_component_id = created[0]["id"] if created else None
    phases_copied = 0
    if of_component_id:
        # Mig 29: obtener CHR medio empresa para estimar coste de fase (MO + máquina)
        avg_chr_row = db.execute_query(
            """SELECT ISNULL(AVG(chr_eur_hour), 18.0) AS avg_chr
               FROM rrhh.v_staff_chr WHERE company_id = ? AND is_active = 1""",
            [company_id]
        )
        avg_chr = float(avg_chr_row[0]["avg_chr"]) if avg_chr_row else 18.0

        phase_templates = db.execute_query(
            """SELECT cpt.phase_type_id, cpt.sequence_order, cpt.estimated_minutes, cpt.notes,
                      cpt.is_subcontracted, cpt.default_supplier_id, cpt.material_provided_by_paver,
                      pt.machine_rate_eur_hour
               FROM engineering.component_phase_templates cpt
               INNER JOIN master.manufacturing_phase_types pt ON pt.id = cpt.phase_type_id
               WHERE cpt.component_def_id = ? AND cpt.is_active = 1
               ORDER BY cpt.sequence_order""",
            [str(data.component_def_id)]
        )
        import json as _json

        phases_payload = []
        for pt in phase_templates:
            est_cost = None
            est_min = pt["estimated_minutes"]
            machine_rate = float(pt["machine_rate_eur_hour"] or 0)
            if est_min and est_min > 0:
                est_cost = round((est_min / 60.0) * (machine_rate + avg_chr), 4)
            phases_payload.append({
                "of_component_id": str(of_component_id),
                "phase_type_id": str(pt["phase_type_id"]),
                "sequence_order": pt["sequence_order"],
                "estimated_minutes": est_min,
                "estimated_cost_eur": est_cost,
                "notes": pt["notes"],
                "is_subcontracted": 1 if pt["is_subcontracted"] else 0,
                "supplier_id": str(pt["default_supplier_id"]) if pt["default_supplier_id"] else None,
                "material_provided_by_paver": 1 if pt["material_provided_by_paver"] else 0,
                "company_id": company_id,
                "created_by": str(current_user["staff_id"]),
            })

        if phases_payload:
            db.execute_non_query(
                """INSERT INTO maintenance.of_component_phases
                       (of_component_id, phase_type_id, sequence_order, estimated_minutes,
                        estimated_cost_eur, notes, is_subcontracted, supplier_id,
                        material_provided_by_paver, company_id, created_by)
                   SELECT
                       CAST(j.of_component_id AS UNIQUEIDENTIFIER),
                       CAST(j.phase_type_id   AS UNIQUEIDENTIFIER),
                       j.sequence_order,
                       j.estimated_minutes,
                       j.estimated_cost_eur,
                       j.notes,
                       j.is_subcontracted,
                       CAST(j.supplier_id     AS UNIQUEIDENTIFIER),
                       j.material_provided_by_paver,
                       j.company_id,
                       CAST(j.created_by      AS UNIQUEIDENTIFIER)
                   FROM OPENJSON(?) WITH (
                       of_component_id        NVARCHAR(50)   '$.of_component_id',
                       phase_type_id          NVARCHAR(50)   '$.phase_type_id',
                       sequence_order         INT            '$.sequence_order',
                       estimated_minutes      INT            '$.estimated_minutes',
                       estimated_cost_eur     DECIMAL(18,4)  '$.estimated_cost_eur',
                       notes                  NVARCHAR(MAX)  '$.notes',
                       is_subcontracted       INT            '$.is_subcontracted',
                       supplier_id            NVARCHAR(50)   '$.supplier_id',
                       material_provided_by_paver INT        '$.material_provided_by_paver',
                       company_id             INT            '$.company_id',
                       created_by             NVARCHAR(50)   '$.created_by'
                   ) j""",
                [_json.dumps(phases_payload)],
            )
            phases_copied = len(phases_payload)
        if phases_copied:
            logger.info("Copiadas %d fases de plantilla para componente %s", phases_copied, data.component_def_id)

    logger.info("Componente %s añadido a OF %s (metodo: %s)", data.component_def_id, of_id, data.manufacturing_method)
    return {
        "id": of_component_id,
        "batch_number": batch_number,
        "phases_copied": phases_copied,
        "message": "Componente añadido a OF"
    }

@router.post("/{of_id}/preproduction-check")
@handle_api_error
@catch_api_errors
def preproduction_check(
    of_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Pre-Production Gate: GO / NO-GO antes de iniciar producción.
    Evalúa salud de máquina, troquel y trazabilidad. Migración 29."""
    of = _get_of_or_404(db, of_id)
    if of["status"] not in ("draft", "active", "paused"):
        raise HTTPException(400, f"Pre-production check solo disponible para OF draft/active/paused. Estado: '{of['status']}'")

    checks = []

    # ── 1. Troquel ──
    die_id = of.get("die_id")
    if die_id:
        die = db.execute_query(
            """SELECT die_number, status, current_strokes,
                      strokes_since_sharpen, sharpen_limit_strokes,
                      next_maintenance_due
               FROM engineering.dies WHERE id = ? AND is_active = 1""",
            [str(die_id)]
        )
        if die:
            d = die[0]
            die_num = d["die_number"]
            # Troquel operativo?
            if d["status"] not in ("production", "commissioning"):
                checks.append({
                    "category": "die", "item": f"Estado troquel {die_num}",
                    "status": "fail",
                    "detail": f"Troquel en estado '{d['status']}' — no operativo"
                })
            else:
                checks.append({
                    "category": "die", "item": f"Estado troquel {die_num}",
                    "status": "pass", "detail": f"Estado: {d['status']}"
                })

            # Afilado
            if d["sharpen_limit_strokes"] and d["strokes_since_sharpen"] >= d["sharpen_limit_strokes"]:
                checks.append({
                    "category": "die", "item": f"Afilado troquel {die_num}",
                    "status": "warning",
                    "detail": f"{d['strokes_since_sharpen']}/{d['sharpen_limit_strokes']} golpes — afilado requerido"
                })
            elif d["sharpen_limit_strokes"]:
                pct = d["strokes_since_sharpen"] / d["sharpen_limit_strokes"] * 100
                checks.append({
                    "category": "die", "item": f"Afilado troquel {die_num}",
                    "status": "pass", "detail": f"{d['strokes_since_sharpen']}/{d['sharpen_limit_strokes']} golpes ({pct:.0f}%)"
                })

            # Mantenimiento troquel
            if d["next_maintenance_due"]:
                from datetime import date
                today = date.today()
                maint_due = d["next_maintenance_due"] if isinstance(d["next_maintenance_due"], date) else d["next_maintenance_due"].date() if hasattr(d["next_maintenance_due"], 'date') else today
                if maint_due < today:
                    checks.append({
                        "category": "die", "item": f"Mantenimiento troquel {die_num}",
                        "status": "warning",
                        "detail": f"Mantenimiento vencido desde {maint_due}"
                    })

    # ── 2. Máquinas asignadas en fases ──
    machines = db.execute_query(
        """SELECT DISTINCT m.id, m.asset_code, m.name, m.status,
                  m.total_hours_operated, m.maintenance_interval_hours,
                  m.next_maintenance_date, m.calibration_required,
                  m.next_calibration_date
           FROM maintenance.of_component_phases ocp
           INNER JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
           INNER JOIN master.machines m ON m.id = ocp.machine_id
           WHERE oc.of_id = ? AND oc.is_active = 1 AND ocp.is_active = 1
             AND ocp.machine_id IS NOT NULL""",
        [str(of_id)]
    )
    for m in machines:
        mc = m["asset_code"]
        # Disponibilidad
        if m["status"] != "available":
            checks.append({
                "category": "machine", "item": f"Disponibilidad máq. {mc}",
                "status": "fail",
                "detail": f"Máquina en estado '{m['status']}' — no disponible"
            })
        else:
            checks.append({
                "category": "machine", "item": f"Disponibilidad máq. {mc}",
                "status": "pass", "detail": "Disponible"
            })

        # Calibración
        if m["calibration_required"]:
            from datetime import date
            today = date.today()
            cal_date = m.get("next_calibration_date")
            if cal_date:
                cal_d = cal_date if isinstance(cal_date, date) else cal_date.date() if hasattr(cal_date, 'date') else today
                if cal_d < today:
                    checks.append({
                        "category": "machine", "item": f"Calibración máq. {mc}",
                        "status": "fail",
                        "detail": f"Calibración expirada desde {cal_d}"
                    })
                else:
                    checks.append({
                        "category": "machine", "item": f"Calibración máq. {mc}",
                        "status": "pass", "detail": f"Válida hasta {cal_d}"
                    })

        # MTBF
        if m["maintenance_interval_hours"] and m["total_hours_operated"]:
            if m["total_hours_operated"] >= m["maintenance_interval_hours"]:
                checks.append({
                    "category": "machine", "item": f"MTBF máq. {mc}",
                    "status": "warning",
                    "detail": f"{m['total_hours_operated']:.0f}h operadas vs intervalo {m['maintenance_interval_hours']:.0f}h"
                })

        # Mantenimiento vencido
        if m.get("next_maintenance_date"):
            from datetime import date
            today = date.today()
            mnt = m["next_maintenance_date"]
            mnt_d = mnt if isinstance(mnt, date) else mnt.date() if hasattr(mnt, 'date') else today
            if mnt_d < today:
                checks.append({
                    "category": "machine", "item": f"Mantenimiento máq. {mc}",
                    "status": "warning",
                    "detail": f"Mantenimiento vencido desde {mnt_d}"
                })

    # ── Calcular resultado ──
    blockers = sum(1 for c in checks if c["status"] == "fail")
    warnings = sum(1 for c in checks if c["status"] == "warning")
    passes = sum(1 for c in checks if c["status"] == "pass")
    result = "NO-GO" if blockers > 0 else "GO"

    # Si no hay checks (ni máquina ni troquel asignados), pasa con nota
    if not checks:
        checks.append({
            "category": "info", "item": "Sin equipos asignados",
            "status": "pass",
            "detail": "No hay máquina ni troquel asignado — sin comprobaciones de equipo"
        })
        result = "GO"

    logger.info("Pre-production check OF %s: %s (blockers=%d warnings=%d)", of_id, result, blockers, warnings)
    return {
        "of_id": str(of_id),
        "of_number": of.get("of_number"),
        "result": result,
        "checks": checks,
        "blockers": blockers,
        "warnings": warnings,
        "passes": passes,
    }

@router.put("/{of_id}/components/{line_id}")
@handle_api_error
@catch_api_errors
def update_of_component(
    of_id: UUID,
    line_id: UUID,
    data: OFComponentUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar línea de componente en OF."""
    line = db.execute_query(
        "SELECT id, line_status FROM maintenance.of_components WHERE id = ? AND of_id = ? AND is_active = 1",
        [str(line_id), str(of_id)]
    )
    if not line:
        raise HTTPException(404, "Línea de componente no encontrada")

    fields_map = {
        "quantity_planned": "quantity_planned",
        "manufacturing_method": "manufacturing_method",
        "supplier_id": "supplier_id",
        "external_cost": "external_cost",
        "external_po_number": "external_po_number",
        "delivery_date": "delivery_date",
        "actual_delivery_date": "actual_delivery_date",
        "estimated_unit_cost": "estimated_unit_cost",
        "line_status": "line_status",
        "notes": "notes",
    }

    updates = []
    params = []
    for field, col in fields_map.items():
        val = getattr(data, field, None)
        if val is not None:
            updates.append(f"{col} = ?")
            params.append(str(val) if isinstance(val, UUID) else val)

    if not updates:
        raise HTTPException(400, "Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.extend([str(line_id), str(of_id)])

    sql = f"UPDATE maintenance.of_components SET {', '.join(updates)} WHERE id = ? AND of_id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    return {"message": "Línea actualizada"}

@router.delete("/{of_id}/components/{line_id}")
@handle_api_error
@catch_api_errors
def delete_of_component(
    of_id: UUID,
    line_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Soft-delete línea de componente."""
    db.execute_non_query(
        "UPDATE maintenance.of_components SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ? WHERE id = ? AND of_id = ? AND is_active = 1",
        [current_user["staff_id"], str(line_id), str(of_id)]
    )
    return {"message": "Línea eliminada"}

@router.post("/{of_id}/components/{line_id}/complete")
@handle_api_error
@catch_api_errors
def complete_of_component(
    of_id: UUID,
    line_id: UUID,
    data: OFComponentCompleteRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Completar línea de componente: actualiza cantidades y opcionalmente crea instancias."""
    # Verificar OF activa
    of = db.execute_query(
        "SELECT id, status, die_id FROM maintenance.manufacturing_orders WHERE id = ? AND is_active = 1",
        [str(of_id)]
    )
    if not of:
        raise HTTPException(404, "OF no encontrada")
    if of[0]["status"] not in ("active", "draft"):
        raise HTTPException(400, f"OF debe estar activa. Estado actual: '{of[0]['status']}'")

    # Verificar línea
    line = db.execute_query(
        """SELECT oc.id, oc.component_def_id, oc.batch_number, oc.quantity_planned,
                  oc.quantity_completed, oc.line_status,
                  dc.position_code, dc.revision_code, dc.nominal_length_mm,
                  d.die_number, d.id as die_id
           FROM maintenance.of_components oc
           JOIN engineering.die_components dc ON dc.id = oc.component_def_id
           JOIN engineering.dies d ON d.id = dc.die_id
           WHERE oc.id = ? AND oc.of_id = ? AND oc.is_active = 1""",
        [str(line_id), str(of_id)]
    )
    if not line:
        raise HTTPException(404, "Línea no encontrada")

    ln = line[0]

    # Wrap line update + instance creation in a single transaction
    new_completed = (ln["quantity_completed"] or 0) + data.quantity_completed
    instances_created = 0

    with db.transaction() as tx:
        # Actualizar línea
        tx.execute("""
            UPDATE maintenance.of_components
            SET quantity_completed = ?,
                line_status = CASE WHEN ? >= quantity_planned THEN 'completed' ELSE 'in_progress' END,
                actual_unit_cost = COALESCE(?, actual_unit_cost),
                internal_hours = COALESCE(?, internal_hours),
                modified_at = SYSDATETIME(), modified_by = ?
            WHERE id = ? AND is_active = 1
        """, [
            new_completed, new_completed,
            data.actual_unit_cost, data.internal_hours,
            current_user["staff_id"], str(line_id)
        ])

        if data.create_instances:
            # Contar instancias existentes para generar secuencia
            tx.execute(
                "SELECT COUNT(*) as cnt FROM engineering.component_instances WHERE component_def_id = ? AND is_active = 1",
                [str(ln["component_def_id"])]
            )
            row = tx.fetchone()
            start_seq = (row[0] or 0) + 1

            die_number = ln["die_number"]
            pos = ln["position_code"].strip()
            rev = ln["revision_code"].strip()
            batch = ln["batch_number"] or "01"

            for i in range(data.quantity_completed):
                seq = start_seq + i
                barcode = f"{die_number}-{pos}-{rev}-{seq:03d}"

                # Check barcode uniqueness
                tx.execute(
                    "SELECT id FROM engineering.component_instances WHERE barcode_id = ?", [barcode]
                )
                dup = tx.fetchone()
                if dup:
                    barcode = f"{die_number}-{pos}-{rev}-{seq:03d}-B{batch[-3:]}"

                tx.execute("""
                    INSERT INTO engineering.component_instances
                        (component_def_id, barcode_id, manufacturing_batch, status,
                         current_die_id, installed_position, current_length_mm, created_by)
                    VALUES (?, ?, ?, 'in_stock', ?, ?, ?, ?)
                """, [
                    str(ln["component_def_id"]), barcode, batch[:10],
                    str(ln["die_id"]), pos,
                    ln["nominal_length_mm"],
                    current_user["staff_id"]
                ])
                instances_created += 1

    final_status = "completed" if new_completed >= ln["quantity_planned"] else "in_progress"
    logger.info("OF %s componente %s: %d completados, %d instancias creadas", of_id, line_id, data.quantity_completed, instances_created)

    return {
        "message": f"Línea {'completada' if final_status == 'completed' else 'actualizada'}",
        "line_status": final_status,
        "quantity_completed": new_completed,
        "instances_created": instances_created,
        "batch_number": ln["batch_number"],
    }
