"""Endpoints de la Cupula Cuantica - PaverBD v27

Gobernanza central: estado del sistema, roles, permisos, auditoria y simulacion.
"""
import logging
from decimal import Decimal
from fastapi import APIRouter, HTTPException, status, Depends, Query
from pydantic import BaseModel
from typing import Optional, List
from uuid import UUID
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.security.sql_safety import SafeQuery, WhereBuilder

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/dome", tags=["dome"])

# ── Schemas ──────────────────────────────────────────────────────────────────

class SystemStateResponse(BaseModel):
    state_mode: str
    activated_at: str
    activated_by_name: str
    reason: Optional[str] = None

class SystemStateUpdate(BaseModel):
    state_mode: str  # IMPLEMENTACION | SIMULACION | REAL
    reason: str

class RoleResponse(BaseModel):
    role_code: str
    role_name: str
    security_level: int
    description: Optional[str] = None
    num_permissions: int = 0

class ScenarioCreate(BaseModel):
    scenario_name: str
    description: Optional[str] = None

class ScenarioWOUpdate(BaseModel):
    """Modificacion de una WO dentro de un escenario."""
    shadow_wo_id: str
    estimated_hours: Optional[float] = None
    actual_hours: Optional[float] = None
    estimated_cost: Optional[float] = None
    actual_cost: Optional[float] = None
    status: Optional[str] = None
    priority: Optional[str] = None
    sim_notes: Optional[str] = None

class ScenarioStockUpdate(BaseModel):
    """Modificacion de stock dentro de un escenario."""
    shadow_stock_id: str
    current_quantity: Optional[int] = None
    minimum_quantity: Optional[int] = None
    reorder_point: Optional[int] = None
    unit_cost: Optional[float] = None
    sim_notes: Optional[str] = None

class ScenarioAskAI(BaseModel):
    """Pregunta a la IA 32B sobre un escenario de simulacion."""
    question: str
    context_type: Optional[str] = "general"  # general | cost | capacity | risk

# ── Endpoints ────────────────────────────────────────────────────────────────

@router.get("/system-state", response_model=SystemStateResponse)
@catch_api_errors
def get_system_state(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtiene el estado actual del sistema (modo de operacion).
    Accesible para cualquier usuario autenticado.
    Solo L3+ (supervisor) pueden ver el campo 'reason'.
    """

    rows = db.execute_query("""
        SELECT TOP 1 ss.state_mode, ss.activated_at, ss.reason,
               CONCAT(s.first_name, ' ', s.last_name) AS activated_by_name
        FROM dome_core.system_state ss
        JOIN box00_adn.staff s ON s.id = ss.activated_by
        WHERE ss.is_active = 1
        ORDER BY ss.activated_at DESC
    """)

    if not rows:
        # CRITICO: la tabla system_state no tiene ningun estado activo.
        # El sistema no deberia operar sin un estado definido.
        logger.critical(
            "CUPULA: dome_core.system_state sin estado activo — "
            "fallback a IMPLEMENTACION. Verificar integridad de la BD."
        )
        return SystemStateResponse(
            state_mode="IMPLEMENTACION",
            activated_at="",
            activated_by_name="Sistema",
            reason=None,  # No exponer detalle interno en fallback
        )

    row = rows[0]
    # Solo supervisores (L3+) ven el motivo del cambio de estado
    reason_visible = row["reason"] if current_user["security_level"] >= 3 else None

    return SystemStateResponse(
        state_mode=row["state_mode"],
        activated_at=str(row["activated_at"]),
        activated_by_name=row["activated_by_name"] or "Sistema",
        reason=reason_visible,
    )

@router.put("/system-state")
@catch_api_errors
def update_system_state(
    data: SystemStateUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Cambia el modo del sistema. Solo security_level >= 5 (Soberano/Admin).

    Modos validos: IMPLEMENTACION, REAL. (2026-06-07: SIMULACION NO es un state_mode;
    es la herramienta de escenarios what-if dentro de REAL — ver simulations.py.)
    """
    valid_modes = ("IMPLEMENTACION", "REAL")
    if data.state_mode not in valid_modes:
        raise HTTPException(
            status_code=400,
            detail=f"Modo invalido. Valores permitidos: {', '.join(valid_modes)}",
        )

    # Transaccion atomica: desactivar estado anterior + insertar nuevo
    with db.connection() as conn:
        cur = conn.cursor()
        try:
            # Desactivar estado anterior
            cur.execute("""
                UPDATE dome_core.system_state
                SET is_active = 0, modified_by = ?, modified_at = SYSDATETIME()
                WHERE is_active = 1
            """, [current_user["staff_id"]])

            # Insertar nuevo estado
            cur.execute("""
                INSERT INTO dome_core.system_state
                    (state_mode, activated_by, activated_at, reason, created_by)
                VALUES (?, ?, SYSDATETIME(), ?, ?)
            """, [
                data.state_mode,
                current_user["staff_id"],
                data.reason,
                current_user["staff_id"],
            ])
        finally:
            cur.close()

    return {
        "message": f"Estado del sistema cambiado a {data.state_mode}",
        "state_mode": data.state_mode,
        "activated_by": current_user["full_name"],
    }

@router.get("/roles")
@catch_api_errors
def list_roles(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista todos los roles del sistema con conteo de permisos.
    Requiere security_level >= 3 (supervisor)."""

    rows = db.execute_query("""
        SELECT r.role_code, r.role_name, r.security_level, r.description,
               COUNT(rp.id) AS num_permissions
        FROM dome_iam.roles r
        LEFT JOIN dome_iam.role_permissions rp ON rp.role_id = r.id AND rp.is_active = 1
        WHERE r.is_active = 1
        GROUP BY r.role_code, r.role_name, r.security_level, r.description
        ORDER BY r.security_level, r.role_code
    """)

    return {"roles": rows, "total": len(rows)}

@router.get("/my-permissions")
@catch_api_errors
def get_my_permissions(
    current_user: dict = Depends(get_current_user),
):
    """Retorna el rol y permisos del usuario autenticado (desde JWT)."""

    return {
        "staff_id": current_user["staff_id"],
        "full_name": current_user["full_name"],
        "company_id": current_user["company_id"],
        "role_code": current_user["role_code"],
        "security_level": current_user["security_level"],
        "permissions": current_user["permissions"],
    }

@router.get("/audit-ledger")
@catch_api_errors
def get_audit_ledger(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=50, ge=10, le=200),
    table_name: Optional[str] = Query(default=None),
    action: Optional[str] = Query(default=None),
):
    """Consulta paginada del registro de auditoria.
    Requiere security_level >= 4 (gerente).

    Filtros opcionales: table_name, action (INSERT/UPDATE/SOFT_DELETE)
    """
    offset = (page - 1) * page_size

    # SafeQuery con WhereBuilder para RLS + filtros dinámicos
    builder = WhereBuilder()
    builder.add_required("al.company_id = :co", co=current_user['company_id'])

    if table_name:
        builder.add_optional("al.table_name = :tn", table_name, tn=table_name)
    if action:
        builder.add_optional("al.action = :act", action, act=action)

    # Contar total
    total = SafeQuery("""
        SELECT COUNT(*) FROM maintenance.audit_ledger al
        WHERE {builder}
    """, builder=builder).fetch_scalar()

    # Obtener pagina
    rows = SafeQuery("""
        SELECT al.id, al.company_id, al.table_name, al.record_id,
               al.action, al.new_values, al.performed_at, al.ip_address,
               CONCAT(s.first_name, ' ', s.last_name) AS performed_by_name
        FROM maintenance.audit_ledger al
        LEFT JOIN box00_adn.staff s ON s.id = al.performed_by
        WHERE {builder}
        ORDER BY al.performed_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """, builder=builder, params=[offset, page_size]).fetch()

    return {
        "items": rows,
        "total": total or 0,
        "page": page,
        "page_size": page_size,
        "total_pages": max(1, ((total or 0) + page_size - 1) // page_size),
    }

# ══════════════════════════════════════════════════════════════════════════════
# SIMULACION — Escenarios What-If
# ══════════════════════════════════════════════════════════════════════════════

@catch_api_errors
def _v(val, default=0):
    """Safe value: convierte None/Decimal a float."""
    if val is None:
        return default
    if isinstance(val, Decimal):
        return float(val)
    return val

@router.post("/simulations")
@catch_api_errors
def create_simulation(
    data: ScenarioCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crea un escenario de simulacion y copia datos actuales a shadow tables.

    Proceso:
    1. Inserta registro en dome_core.simulation_scenarios
    2. Copia WOs activas del company_id a shadow_work_orders
    3. Copia stock_levels a shadow_stock_levels
    4. Copia component_instances a shadow_component_instances

    Requiere security_level >= 3 (supervisor).
    """
    company_id = current_user["company_id"]
    staff_id = current_user["staff_id"]

    with db.connection() as conn:
        cur = conn.cursor()
        try:
            # 1. Crear escenario
            cur.execute("""
                DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
                INSERT INTO dome_core.simulation_scenarios
                    (scenario_name, description, created_by_staff, status, created_by)
                OUTPUT INSERTED.id INTO @tmp
                VALUES (?, ?, ?, 'active', ?)
                        SELECT id FROM @tmp;
            """, [data.scenario_name, data.description, staff_id, staff_id])
            row = cur.fetchone()
            scenario_id = str(row[0])

            # 2. Copiar WOs activas
            try:
                cur.execute("""
                    INSERT INTO dome_core.shadow_work_orders
                        (scenario_id, source_wo_id, company_id, wo_number, die_id,
                         wo_type, priority, status, description,
                         estimated_hours, actual_cost,
                         scheduled_date, completed_date)
                    SELECT ?, wo.id, wo.company_id, wo.wo_number, wo.die_id,
                           wo.maintenance_type, CAST(wo.priority AS VARCHAR(10)), wo.status, LEFT(wo.description, 500),
                           ISNULL(wo.total_labor_hours, 0), ISNULL(wo.total_cost, 0),
                           CAST(wo.scheduled_date AS DATE), CAST(wo.completed_at AS DATE)
                    FROM maintenance.work_orders wo
                    WHERE wo.company_id = ? AND wo.is_active = 1
                """, [scenario_id, company_id])
            except (ValueError, TypeError) as type_err:
                logger.warning("Shadow WO copy type error: %s", type_err)
            except Exception as _e:
                logger.warning("Shadow WO copy failed: %s", _e)
            wo_count = cur.rowcount

            # 3. Copiar stock levels
            try:
                cur.execute("""
                    INSERT INTO dome_core.shadow_stock_levels
                        (scenario_id, source_stock_id, company_id, component_type_id,
                         current_quantity)
                    SELECT ?, sl.id, sl.company_id, sl.component_def_id,
                           sl.current_quantity
                    FROM maintenance.stock_levels sl
                    WHERE sl.company_id = ?
                """, [scenario_id, company_id])
                stock_count = cur.rowcount
            except (ValueError, TypeError) as type_err:
                logger.warning("Shadow stock copy type error: %s", type_err)
                stock_count = 0
            except Exception as _e:
                logger.warning("Shadow stock copy failed: %s", _e)
                stock_count = 0

            # 4. Copiar component instances
            try:
                cur.execute("""
                    INSERT INTO dome_core.shadow_component_instances
                        (scenario_id, source_instance_id, company_id, component_type_id,
                         die_id, serial_number, status, current_strokes)
                    SELECT ?, ci.id, d.company_id, ci.component_def_id,
                           ci.current_die_id, ci.barcode_id, ci.status,
                           ci.total_strokes
                    FROM engineering.component_instances ci
                    LEFT JOIN engineering.dies d ON d.id = ci.current_die_id
                    WHERE ci.is_active = 1
                      AND (d.company_id = ? OR ci.current_die_id IS NULL)
                """, [scenario_id, company_id])
                ci_count = cur.rowcount
            except (ValueError, TypeError) as type_err:
                logger.warning("Shadow component copy type error: %s", type_err)
                ci_count = 0
            except Exception as _e:
                logger.warning("Shadow component copy failed: %s", _e)
                ci_count = 0

        finally:
            cur.close()

    logger.info(
        "Escenario '%s' creado (id=%s): %d WOs, %d stock, %d componentes copiados",
        data.scenario_name, scenario_id, wo_count, stock_count, ci_count,
    )

    return {
        "scenario_id": scenario_id,
        "scenario_name": data.scenario_name,
        "shadow_data": {
            "work_orders": wo_count,
            "stock_levels": stock_count,
            "component_instances": ci_count,
        },
        "message": "Escenario creado con datos snapshot copiados",
    }

@router.get("/simulations")
@catch_api_errors
def list_simulations(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
    status_filter: Optional[str] = Query(default=None, alias="status"),
):
    """Lista escenarios de simulacion del usuario.
    Requiere security_level >= 3."""
    # SafeQuery con WhereBuilder para RLS + filtros dinámicos
    builder = WhereBuilder()
    builder.add_required("ss.is_active = :active", active=1)
    builder.add_required("ss.created_by_staff = :staff_id", staff_id=current_user["staff_id"])
    builder.add_required("ss.company_id = :co", co=current_user['company_id'])

    if status_filter:
        builder.add_optional("ss.status = :status", status_filter, status=status_filter)

    rows = SafeQuery("""
        SELECT ss.id, ss.scenario_name, ss.scenario_uuid, ss.description,
               ss.status, ss.created_at,
               (SELECT COUNT(*) FROM dome_core.shadow_work_orders swo WHERE swo.scenario_id = ss.id) AS wo_count,
               (SELECT COUNT(*) FROM dome_core.shadow_stock_levels ssl WHERE ssl.scenario_id = ss.id) AS stock_count,
               (SELECT COUNT(*) FROM dome_core.shadow_component_instances sci WHERE sci.scenario_id = ss.id) AS ci_count
        FROM dome_core.simulation_scenarios ss
        WHERE {builder}
        ORDER BY ss.created_at DESC
    """, builder=builder).fetch()

    return {"scenarios": rows, "total": len(rows)}

@router.get("/simulations/{scenario_id}")
@catch_api_errors
def get_simulation_detail(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Detalle de un escenario: shadow WOs, stock y componentes."""
    # SafeQuery con WhereBuilder para RLS
    builder = WhereBuilder()
    builder.add_required("ss.company_id = :co", co=current_user['company_id'])

    # Verificar propiedad
    scenario = SafeQuery("""
        SELECT id, scenario_name, description, status, created_at
        FROM dome_core.simulation_scenarios ss
        WHERE ss.id = :scenario_id AND ss.is_active = 1 AND {builder}
    """, scenario_id=scenario_id, builder=builder).fetch()

    if not scenario:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")

    # Shadow WOs - builder reutilizable para scenario_id
    builder_wo = WhereBuilder()
    builder_wo.add_required("swo.scenario_id = :sid", sid=scenario_id)
    builder_wo.add_required("swo.company_id = :co", co=current_user['company_id'])

    shadow_wos = SafeQuery("""
        SELECT swo.id, swo.wo_number, swo.wo_type, swo.priority, swo.status,
               swo.estimated_hours, swo.actual_hours, swo.estimated_cost, swo.actual_cost,
               swo.scheduled_date, swo.completed_date, swo.sim_notes
        FROM dome_core.shadow_work_orders swo
        WHERE {builder}
        ORDER BY swo.wo_number
    """, builder=builder_wo).fetch()

    # Shadow stock
    builder_stock = WhereBuilder()
    builder_stock.add_required("ssl.scenario_id = :sid", sid=scenario_id)
    builder_stock.add_required("ssl.company_id = :co", co=current_user['company_id'])

    shadow_stock = SafeQuery("""
        SELECT ssl.id, ssl.component_type_id, ssl.current_quantity,
               ssl.minimum_quantity, ssl.reorder_point, ssl.unit_cost, ssl.sim_notes,
               dc.position_code AS component_name
        FROM dome_core.shadow_stock_levels ssl
        LEFT JOIN engineering.die_components dc ON dc.id = ssl.component_type_id
        WHERE {builder}
    """, builder=builder_stock).fetch()

    # Shadow components
    builder_ci = WhereBuilder()
    builder_ci.add_required("sci.scenario_id = :sid", sid=scenario_id)
    builder_ci.add_required("sci.company_id = :co", co=current_user['company_id'])

    shadow_ci = SafeQuery("""
        SELECT sci.id, sci.serial_number, sci.status, sci.current_strokes,
               sci.max_strokes, sci.wear_percentage, sci.sim_notes,
               dc.position_code AS component_name
        FROM dome_core.shadow_component_instances sci
        LEFT JOIN engineering.die_components dc ON dc.id = sci.component_type_id
        WHERE {builder}
    """, builder=builder_ci).fetch()

    return {
        "scenario": scenario[0],
        "work_orders": shadow_wos,
        "stock_levels": shadow_stock,
        "component_instances": shadow_ci,
    }

@router.put("/simulations/{scenario_id}/work-orders")
@catch_api_errors
def update_simulation_wo(
    scenario_id: str,
    data: ScenarioWOUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Modifica una WO shadow dentro de un escenario what-if."""

    # Verificar que el escenario existe y esta activo
    sc = db.execute_scalar(
        "SELECT COUNT(*) FROM dome_core.simulation_scenarios WHERE id = ? AND status = 'active'",
        [scenario_id],
    )
    if not sc:
        raise HTTPException(status_code=404, detail="Escenario no encontrado o cerrado")

    # Construir SET dinamico
    sets = []
    params = []
    if data.estimated_hours is not None:
        sets.append("estimated_hours = ?"); params.append(data.estimated_hours)
    if data.actual_hours is not None:
        sets.append("actual_hours = ?"); params.append(data.actual_hours)
    if data.estimated_cost is not None:
        sets.append("estimated_cost = ?"); params.append(data.estimated_cost)
    if data.actual_cost is not None:
        sets.append("actual_cost = ?"); params.append(data.actual_cost)
    if data.status is not None:
        sets.append("status = ?"); params.append(data.status)
    if data.priority is not None:
        sets.append("priority = ?"); params.append(data.priority)
    if data.sim_notes is not None:
        sets.append("sim_notes = ?"); params.append(data.sim_notes)

    if not sets:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")

    params.extend([data.shadow_wo_id, scenario_id])
    affected = db.execute_non_query(
        f"UPDATE dome_core.shadow_work_orders SET {', '.join(sets)} WHERE id = ? AND scenario_id = ?",
        params,
    )

    if not affected:
        raise HTTPException(status_code=404, detail="WO shadow no encontrada en este escenario")

    return {"message": "WO shadow actualizada", "shadow_wo_id": data.shadow_wo_id}

@router.put("/simulations/{scenario_id}/stock")
@catch_api_errors
def update_simulation_stock(
    scenario_id: str,
    data: ScenarioStockUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Modifica stock shadow dentro de un escenario what-if."""

    sc = db.execute_scalar(
        "SELECT COUNT(*) FROM dome_core.simulation_scenarios WHERE id = ? AND status = 'active'",
        [scenario_id],
    )
    if not sc:
        raise HTTPException(status_code=404, detail="Escenario no encontrado o cerrado")

    sets = []
    params = []
    if data.current_quantity is not None:
        sets.append("current_quantity = ?"); params.append(data.current_quantity)
    if data.minimum_quantity is not None:
        sets.append("minimum_quantity = ?"); params.append(data.minimum_quantity)
    if data.reorder_point is not None:
        sets.append("reorder_point = ?"); params.append(data.reorder_point)
    if data.unit_cost is not None:
        sets.append("unit_cost = ?"); params.append(data.unit_cost)
    if data.sim_notes is not None:
        sets.append("sim_notes = ?"); params.append(data.sim_notes)

    if not sets:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")

    params.extend([data.shadow_stock_id, scenario_id])
    affected = db.execute_non_query(
        f"UPDATE dome_core.shadow_stock_levels SET {', '.join(sets)} WHERE id = ? AND scenario_id = ?",
        params,
    )

    if not affected:
        raise HTTPException(status_code=404, detail="Stock shadow no encontrado en este escenario")

    return {"message": "Stock shadow actualizado", "shadow_stock_id": data.shadow_stock_id}

@router.post("/simulations/{scenario_id}/compare")
@catch_api_errors
def compare_scenario(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Compara un escenario de simulacion contra datos reales de produccion.

    Calcula metricas: coste total WOs, horas totales, stock invertido,
    y guarda deltas en scenario_results.
    """
    # RLS: company_id filter for real-data SELECTs
    rls_wo, rls_wo_params = rls_company_filter(current_user, "")

    # Verificar escenario
    scenario = db.execute_query(
        "SELECT id, scenario_name FROM dome_core.simulation_scenarios WHERE id = ? AND is_active = 1",
        [scenario_id],
    )
    if not scenario:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")

    results = []

    # ── Metrica 1: Coste total WOs ──
    sim_cost = db.execute_scalar("""
        SELECT ISNULL(SUM(ISNULL(actual_cost, estimated_cost)), 0)
        FROM dome_core.shadow_work_orders WHERE scenario_id = ?
    """, [scenario_id])
    builder_wo = WhereBuilder()
    builder_wo.add_required("wo.company_id = :co", co=current_user['company_id'])
    builder_wo.add_required("wo.is_active = :active", active=1)
    real_cost = SafeQuery("""
        SELECT ISNULL(SUM(ISNULL(total_cost, 0)), 0)
        FROM maintenance.work_orders wo WHERE {builder}
    """, builder=builder_wo).fetch_scalar()
    results.append(_build_metric("TOTAL_COST_WO", "EUR", sim_cost, real_cost))

    # ── Metrica 2: Horas totales WOs ──
    sim_hours = db.execute_scalar("""
        SELECT ISNULL(SUM(ISNULL(actual_hours, estimated_hours)), 0)
        FROM dome_core.shadow_work_orders WHERE scenario_id = ?
    """, [scenario_id])
    real_hours = SafeQuery("""
        SELECT ISNULL(SUM(ISNULL(total_labor_hours, 0)), 0)
        FROM maintenance.work_orders wo WHERE {builder}
    """, builder=builder_wo).fetch_scalar()
    results.append(_build_metric("TOTAL_HOURS_WO", "hours", sim_hours, real_hours))

    # ── Metrica 3: Stock total (cantidades) ──
    sim_stock_val = db.execute_scalar("""
        SELECT ISNULL(SUM(current_quantity), 0)
        FROM dome_core.shadow_stock_levels WHERE scenario_id = ?
    """, [scenario_id])
    builder_stock = WhereBuilder()
    builder_stock.add_required("sl.company_id = :co", co=current_user['company_id'])
    real_stock_val = SafeQuery("""
        SELECT ISNULL(SUM(current_quantity), 0)
        FROM maintenance.stock_levels sl WHERE {builder}
    """, builder=builder_stock).fetch_scalar()
    results.append(_build_metric("STOCK_TOTAL_QTY", "units", sim_stock_val, real_stock_val))

    # ── Metrica 4: Total golpes componentes ──
    sim_strokes = db.execute_scalar("""
        SELECT ISNULL(SUM(current_strokes), 0)
        FROM dome_core.shadow_component_instances WHERE scenario_id = ?
    """, [scenario_id])
    builder_ci = WhereBuilder()
    builder_ci.add_required("ci.company_id = :co", co=current_user['company_id'])
    builder_ci.add_required("ci.is_active = :active", active=1)
    real_strokes = SafeQuery("""
        SELECT ISNULL(SUM(total_strokes), 0)
        FROM engineering.component_instances ci WHERE {builder}
    """, builder=builder_ci).fetch_scalar()
    results.append(_build_metric("TOTAL_STROKES", "strokes", sim_strokes, real_strokes))

    # Guardar resultados en scenario_results (limpiar anteriores primero)
    db.execute_non_query(
        "DELETE FROM dome_core.scenario_results WHERE scenario_id = ?",
        [scenario_id],
    )
    for m in results:
        db.execute_non_query("""
            INSERT INTO dome_core.scenario_results
                (scenario_id, metric_name, metric_value, metric_unit,
                 baseline_value, delta_value, delta_percentage)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        """, [
            scenario_id, m["metric_name"], m["metric_value"], m["metric_unit"],
            m["baseline_value"], m["delta_value"], m["delta_percentage"],
        ])

    return {
        "scenario_id": scenario_id,
        "scenario_name": scenario[0]["scenario_name"],
        "comparison": results,
    }

@router.put("/simulations/{scenario_id}/close")
@catch_api_errors
def close_simulation(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Cierra un escenario de simulacion (status → completed).
    Los datos shadow se preservan para referencia historica."""

    affected = db.execute_non_query("""
        UPDATE dome_core.simulation_scenarios
        SET status = 'completed', modified_by = ?, modified_at = SYSDATETIME()
        WHERE id = ? AND status = 'active' AND is_active = 1
    """, [current_user["staff_id"], scenario_id])

    if not affected:
        raise HTTPException(status_code=404, detail="Escenario no encontrado o ya cerrado")

    return {"message": "Escenario cerrado", "scenario_id": scenario_id}

@router.post("/simulations/{scenario_id}/activate")
@catch_api_errors
def activate_simulation(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Activa un escenario de simulacion: marca fn_is_simulation_active en su scope.

    Esto hace que las consultas en ese scope lean datos shadow en lugar de produccion.
    Solo puede haber 1 escenario activo a la vez por empresa.
    """
    company_id = current_user["company_id"]
    staff_id = current_user["staff_id"]

    # Verificar escenario
    scenario = db.execute_query("""
        SELECT id, scenario_name, status
        FROM dome_core.simulation_scenarios
        WHERE id = ? AND is_active = 1
    """, [scenario_id])
    if not scenario:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")
    if scenario[0]["status"] != "active":
        raise HTTPException(status_code=400, detail="Solo se pueden activar escenarios con status 'active'")

    # Desactivar otros escenarios activados de esta empresa
    db.execute_non_query("""
        UPDATE dome_core.simulation_scenarios
        SET simulation_enabled = 0, modified_by = ?, modified_at = SYSDATETIME()
        WHERE simulation_enabled = 1 AND is_active = 1
    """, [staff_id])

    # Activar este escenario
    db.execute_non_query("""
        UPDATE dome_core.simulation_scenarios
        SET simulation_enabled = 1, modified_by = ?, modified_at = SYSDATETIME()
        WHERE id = ?
    """, [staff_id, scenario_id])

    # Activar simulation_active en el scope de la empresa
    db.execute_non_query("""
        UPDATE dome_core.cupula_scopes
        SET simulation_active = 1, modified_by = ?, modified_at = SYSDATETIME()
        WHERE company_id = ? AND is_active = 1
    """, [staff_id, company_id])

    logger.info("Simulacion ACTIVADA: scenario=%s by=%s", scenario_id, current_user.get("full_name"))
    return {
        "message": "Escenario activado — datos shadow en uso",
        "scenario_id": scenario_id,
        "scenario_name": scenario[0]["scenario_name"],
        "simulation_enabled": True,
    }

@router.post("/simulations/{scenario_id}/deactivate")
@catch_api_errors
def deactivate_simulation(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Desactiva un escenario de simulacion: vuelve a leer datos reales de produccion."""
    company_id = current_user["company_id"]
    staff_id = current_user["staff_id"]
    # RLS: company_id filter for SELECT queries
    rls_sql, rls_params = rls_company_filter(current_user, "")

    affected = db.execute_non_query("""
        UPDATE dome_core.simulation_scenarios
        SET simulation_enabled = 0, modified_by = ?, modified_at = SYSDATETIME()
        WHERE id = ? AND simulation_enabled = 1 AND is_active = 1
    """, [staff_id, scenario_id])

    if not affected:
        raise HTTPException(status_code=404, detail="Escenario no encontrado o ya desactivado")

    # Desactivar simulation_active en el scope si no quedan escenarios activos
    builder_remaining = WhereBuilder()
    builder_remaining.add_required("ss.simulation_enabled = :enabled", enabled=1)
    builder_remaining.add_required("ss.is_active = :active", active=1)
    builder_remaining.add_required("ss.company_id = :co", co=company_id)

    remaining = SafeQuery("""
        SELECT COUNT(*) FROM dome_core.simulation_scenarios ss
        WHERE {builder}
    """, builder=builder_remaining).fetch_scalar()
    if not remaining:
        db.execute_non_query("""
            UPDATE dome_core.cupula_scopes
            SET simulation_active = 0, modified_by = ?, modified_at = SYSDATETIME()
            WHERE company_id = ? AND is_active = 1
        """, [staff_id, company_id])

    logger.info("Simulacion DESACTIVADA: scenario=%s by=%s", scenario_id, current_user.get("full_name"))
    return {
        "message": "Escenario desactivado — datos reales de produccion restaurados",
        "scenario_id": scenario_id,
        "simulation_enabled": False,
    }

@router.delete("/simulations/{scenario_id}")
@catch_api_errors
def delete_simulation(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Elimina (soft delete) un escenario de simulacion y sus datos shadow.

    Requiere security_level >= 4 (jefe de seccion).
    """
    staff_id = current_user["staff_id"]

    # Verificar que existe y no esta habilitado
    scenario = db.execute_query("""
        SELECT id, simulation_enabled, status
        FROM dome_core.simulation_scenarios
        WHERE id = ? AND is_active = 1
    """, [scenario_id])
    if not scenario:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")
    if scenario[0].get("simulation_enabled"):
        raise HTTPException(status_code=400, detail="Desactiva el escenario antes de eliminarlo")

    # Soft delete
    affected = db.execute_non_query("""
        UPDATE dome_core.simulation_scenarios
        SET is_active = 0, status = 'cancelled', modified_by = ?, modified_at = SYSDATETIME()
        WHERE id = ? AND is_active = 1
    """, [staff_id, scenario_id])

    if not affected:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")

    logger.info("Simulacion ELIMINADA (soft): scenario=%s by=%s", scenario_id, current_user.get("full_name"))
    return {"message": "Escenario eliminado", "scenario_id": scenario_id}

@router.post("/simulations/{scenario_id}/ask-ai")
@catch_api_errors
async def simulation_ask_ai(
    scenario_id: str,
    data: ScenarioAskAI,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Consulta a la IA 32B sobre un escenario de simulacion con datos REALES de la BD.

    1. Obtiene metricas shadow del escenario
    2. Detecta keywords en la pregunta y recopila datos reales relevantes
    3. Envia contexto enriquecido al 32B para analisis con numeros concretos
    """
    import httpx
    import json

    OLLAMA_BASE = "http://127.0.0.1:11434"

    # 1. Obtener escenario
    scenario = db.execute_query("""
        SELECT id, scenario_name, description, status, created_at
        FROM dome_core.simulation_scenarios
        WHERE id = ? AND is_active = 1
    """, [scenario_id])
    if not scenario:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")
    sc = scenario[0]

    # 2. Obtener metricas shadow del escenario
    wo_stats = db.execute_query("""
        SELECT COUNT(*) AS total_wos,
               SUM(CAST(estimated_hours AS FLOAT)) AS total_hours,
               SUM(CAST(actual_cost AS FLOAT)) AS total_cost,
               SUM(CASE WHEN status = 'COMPLETADA' THEN 1 ELSE 0 END) AS completed
        FROM dome_core.shadow_work_orders
        WHERE scenario_id = ?
    """, [scenario_id])

    stock_stats = db.execute_query("""
        SELECT COUNT(*) AS total_items,
               SUM(current_quantity) AS total_qty,
               SUM(CASE WHEN current_quantity < minimum_quantity THEN 1 ELSE 0 END) AS below_min
        FROM dome_core.shadow_stock_levels
        WHERE scenario_id = ?
    """, [scenario_id])

    comp_stats = db.execute_query("""
        SELECT COUNT(*) AS total_components,
               SUM(CAST(ISNULL(current_strokes, 0) AS BIGINT)) AS total_strokes
        FROM dome_core.shadow_component_instances
        WHERE scenario_id = ?
    """, [scenario_id])

    wo = wo_stats[0] if wo_stats else {}
    st = stock_stats[0] if stock_stats else {}
    cp = comp_stats[0] if comp_stats else {}

    # ── 3. Recopilar datos REALES de la BD segun keywords de la pregunta ──
    q_lower = data.question.lower()
    real_context = {}

    # --- Produccion / Capacidad / Pedidos ---
    if any(kw in q_lower for kw in ['pedido', 'piezas', 'produccion', 'capacidad', 'turno', 'demanda']):
        try:
            real_context['produccion'] = {}
            ofs = db.execute_query("""
                SELECT COUNT(*) AS total_ofs,
                       SUM(CASE WHEN status = 'in_progress' THEN 1 ELSE 0 END) AS en_curso,
                       SUM(CASE WHEN status = 'planned' THEN 1 ELSE 0 END) AS planificadas,
                       SUM(CAST(ISNULL(quantity, 0) AS BIGINT)) AS piezas_totales_pendientes
                FROM maintenance.manufacturing_orders WHERE is_active = 1
            """)
            if ofs:
                real_context['produccion']['ofs_activas'] = ofs[0]

            oee = db.execute_query("""
                SELECT AVG(oee_pct) AS oee_medio_pct,
                       SUM(good_parts) AS piezas_buenas_mes,
                       SUM(total_strokes) AS golpes_mes,
                       COUNT(DISTINCT machine_id) AS maquinas_con_datos
                FROM telemetry.oee_shifts
                WHERE shift_date > DATEADD(MONTH, -1, GETDATE())
            """)
            if oee:
                real_context['produccion']['oee_ultimo_mes'] = oee[0]

            machines = db.execute_query("""
                SELECT COUNT(*) AS total_maquinas,
                       SUM(CASE WHEN status = 'active' THEN 1 ELSE 0 END) AS activas,
                       SUM(CASE WHEN status = 'maintenance' THEN 1 ELSE 0 END) AS en_mantenimiento
                FROM master.machines WHERE is_active = 1
            """)
            if machines:
                real_context['produccion']['maquinas'] = machines[0]
        except (KeyError, IndexError) as data_err:
            logger.debug("Simulation context produccion: key/index error: %s", data_err)
        except ValueError as val_err:
            logger.debug("Simulation context produccion: value error: %s", val_err)
        except Exception as e:
            logger.debug("Simulation context gather (produccion): %s", e)

    # --- Troqueles / Rotura / Recambios ---
    if any(kw in q_lower for kw in ['troquel', 'die', 'rompe', 'rotura', 'recambio', 'desgaste', 'afilado']):
        try:
            real_context['troqueles'] = {}
            dies = db.execute_query("""
                SELECT COUNT(*) AS total_troqueles,
                       SUM(CASE WHEN status = 'active' THEN 1 ELSE 0 END) AS activos,
                       SUM(CASE WHEN status = 'maintenance' THEN 1 ELSE 0 END) AS en_mto,
                       AVG(CAST(current_strokes AS FLOAT)) AS golpes_medio
                FROM engineering.dies WHERE is_active = 1
            """)
            if dies:
                real_context['troqueles']['estado'] = dies[0]

            spares = db.execute_query("""
                SELECT COUNT(*) AS total_recambios,
                       SUM(CASE WHEN status = 'disponible' THEN 1 ELSE 0 END) AS disponibles,
                       SUM(CASE WHEN status = 'agotado' THEN 1 ELSE 0 END) AS agotados
                FROM maintenance.spare_part_inventory WHERE is_active = 1
            """)
            if spares:
                real_context['troqueles']['recambios'] = spares[0]

            wear = db.execute_query("""
                SELECT TOP 5 d.die_number, dw.total_hits, dw.hits_since_sharpen,
                       dw.total_sharpens, dw.max_sharpens, dw.status AS wear_status
                FROM engineering.die_wear_counters dw
                JOIN engineering.dies d ON d.id = dw.die_id
                ORDER BY dw.wear_index DESC
            """)
            if wear:
                real_context['troqueles']['top5_desgaste'] = wear
        except (KeyError, TypeError, IndexError) as e:
            logger.debug("Simulation context gather (troqueles) - data error: %s", str(e))
        except Exception as e:
            logger.debug("Simulation context gather (troqueles): %s", str(e))

    # --- Proveedores / Material / Coste / Precio ---
    if any(kw in q_lower for kw in ['proveedor', 'material', 'coste', 'precio', 'margen', 'subida']):
        try:
            real_context['costes'] = {}
            suppliers = db.execute_query("""
                SELECT COUNT(*) AS total_proveedores,
                       SUM(CASE WHEN is_homologated = 1 THEN 1 ELSE 0 END) AS homologados,
                       AVG(lead_time_days) AS lead_time_medio_dias
                FROM master.suppliers WHERE is_active = 1
            """)
            if suppliers:
                real_context['costes']['proveedores'] = suppliers[0]

            materials = db.execute_query("""
                SELECT COUNT(*) AS total_materiales,
                       AVG(cost_per_kg_eur) AS coste_medio_kg,
                       MAX(cost_per_kg_eur) AS coste_max_kg,
                       MIN(cost_per_kg_eur) AS coste_min_kg
                FROM engineering.raw_materials WHERE is_active = 1
            """)
            if materials:
                real_context['costes']['materiales'] = materials[0]
        except (KeyError, TypeError, IndexError) as e:
            logger.debug("Simulation context gather (costes) - data error: %s", str(e))
        except Exception as e:
            logger.debug("Simulation context gather (costes): %s", str(e))

    # --- Operarios / RRHH / Contratacion ---
    if any(kw in q_lower for kw in ['operario', 'contratar', 'personal', 'turno', 'noche', 'plantilla']):
        try:
            real_context['rrhh'] = {}
            staff = db.execute_query("""
                SELECT COUNT(*) AS total_staff,
                       SUM(CASE WHEN is_active = 1 THEN 1 ELSE 0 END) AS activos
                FROM box00_adn.staff
            """)
            if staff:
                real_context['rrhh']['plantilla'] = staff[0]

            chr_data = db.execute_query("""
                SELECT AVG(chr_eur_hour) AS chr_medio_eur,
                       MIN(chr_eur_hour) AS chr_min_eur,
                       MAX(chr_eur_hour) AS chr_max_eur
                FROM rrhh.chr_snapshots
                WHERE snapshot_date > DATEADD(MONTH, -3, GETDATE())
            """)
            if chr_data:
                real_context['rrhh']['chr'] = chr_data[0]

            multi_machine = db.execute_query("""
                SELECT COUNT(DISTINCT operator_id) AS operarios_multi_maquina
                FROM production.operator_machine_assignments
                WHERE is_active = 1
                GROUP BY operator_id HAVING COUNT(*) > 1
            """)
            real_context['rrhh']['operarios_multi_maquina'] = len(multi_machine) if multi_machine else 0
        except (KeyError, TypeError, IndexError) as e:
            logger.debug("Simulation context gather (rrhh) - data error: %s", str(e))
        except Exception as e:
            logger.debug("Simulation context gather (rrhh): %s", str(e))

    # --- OEE / Mejora / Kaizen ---
    if any(kw in q_lower for kw in ['oee', 'rendimiento', 'mejora', 'kaizen', 'eficiencia']):
        try:
            real_context['oee_detalle'] = {}
            oee_by_machine = db.execute_query("""
                SELECT TOP 10 m.name AS maquina,
                       AVG(os.oee_pct) AS oee_medio,
                       SUM(os.good_parts) AS piezas_buenas,
                       SUM(os.reject_parts) AS rechazos,
                       COUNT(*) AS turnos_registrados
                FROM telemetry.oee_shifts os
                JOIN master.machines m ON m.id = os.machine_id
                WHERE os.shift_date > DATEADD(MONTH, -1, GETDATE())
                GROUP BY m.name ORDER BY oee_medio
            """)
            if oee_by_machine:
                real_context['oee_detalle']['por_maquina'] = oee_by_machine

            oee_trend = db.execute_query("""
                SELECT FORMAT(shift_date, 'yyyy-MM') AS mes,
                       AVG(oee_pct) AS oee_medio,
                       SUM(good_parts) AS piezas_buenas
                FROM telemetry.oee_shifts
                WHERE shift_date > DATEADD(MONTH, -6, GETDATE())
                GROUP BY FORMAT(shift_date, 'yyyy-MM')
                ORDER BY mes
            """)
            if oee_trend:
                real_context['oee_detalle']['tendencia_6m'] = oee_trend
        except (KeyError, TypeError, IndexError) as e:
            logger.debug("Simulation context gather (oee) - data error: %s", str(e))
        except Exception as e:
            logger.debug("Simulation context gather (oee): %s", str(e))

    # --- Inversion / Compra / Prensa / ROI ---
    if any(kw in q_lower for kw in ['compra', 'inversion', 'roi', 'prensa', 'amortiz']):
        try:
            real_context['inversiones'] = {}
            presses = db.execute_query("""
                SELECT m.name, m.machine_category, ms.tonnage,
                       m.status, m.location
                FROM master.machines m
                LEFT JOIN master.machine_specs ms ON ms.machine_id = m.id AND ms.spec_key = 'tonnage'
                WHERE m.is_active = 1 AND m.machine_category LIKE '%press%'
            """)
            if presses:
                real_context['inversiones']['prensas_actuales'] = presses

            utilization = db.execute_query("""
                SELECT m.name,
                       COUNT(os.id) AS turnos_mes,
                       AVG(os.oee_pct) AS oee_medio
                FROM master.machines m
                JOIN telemetry.oee_shifts os ON os.machine_id = m.id
                WHERE os.shift_date > DATEADD(MONTH, -1, GETDATE())
                  AND m.machine_category LIKE '%press%'
                GROUP BY m.name ORDER BY oee_medio DESC
            """)
            if utilization:
                real_context['inversiones']['utilizacion_prensas'] = utilization
        except (KeyError, TypeError, IndexError) as e:
            logger.debug("Simulation context gather (inversiones) - data error: %s", str(e))
        except Exception as e:
            logger.debug("Simulation context gather (inversiones): %s", str(e))

    # --- Calidad / CMM / Inspeccion ---
    if any(kw in q_lower for kw in ['calidad', 'cmm', 'inspeccion', 'dimensional', 'scrap', 'rechazo']):
        try:
            real_context['calidad'] = {}
            quality = db.execute_query("""
                SELECT COUNT(*) AS inspecciones_mes,
                       SUM(CASE WHEN result = 'NOK' THEN 1 ELSE 0 END) AS no_conformes
                FROM quality.inspection_records
                WHERE created_at > DATEADD(MONTH, -1, GETDATE())
            """)
            if quality:
                real_context['calidad']['inspecciones'] = quality[0]

            scrap = db.execute_query("""
                SELECT SUM(reject_parts) AS rechazos_mes,
                       SUM(good_parts) AS buenas_mes,
                       CASE WHEN SUM(good_parts + reject_parts) > 0
                            THEN CAST(SUM(reject_parts) AS FLOAT) / SUM(good_parts + reject_parts) * 100
                            ELSE 0 END AS pct_rechazo
                FROM telemetry.oee_shifts
                WHERE shift_date > DATEADD(MONTH, -1, GETDATE())
            """)
            if scrap:
                real_context['calidad']['scrap'] = scrap[0]
        except (KeyError, TypeError, IndexError) as e:
            logger.debug("Simulation context gather (calidad) - data error: %s", str(e))
        except Exception as e:
            logger.debug("Simulation context gather (calidad): %s", str(e))

    # --- Subcontratacion / TT / Retraso ---
    if any(kw in q_lower for kw in ['subcontrat', 'tratamiento', 'tt', 'retraso', 'externo']):
        try:
            real_context['subcontratacion'] = {}
            subcontracts = db.execute_query("""
                SELECT COUNT(*) AS total,
                       SUM(CASE WHEN status IN ('sent','in_progress') THEN 1 ELSE 0 END) AS en_curso,
                       SUM(CASE WHEN planned_return_date < GETDATE() AND status NOT IN ('completed','cancelled') THEN 1 ELSE 0 END) AS retrasadas
                FROM supply.subcontracts WHERE is_active = 1
            """)
            if subcontracts:
                real_context['subcontratacion']['estado'] = subcontracts[0]
        except (KeyError, TypeError, IndexError) as e:
            logger.debug("Simulation context gather (subcontratacion) - data error: %s", str(e))
        except Exception as e:
            logger.debug("Simulation context gather (subcontratacion): %s", str(e))

    # --- Clientes / Comercial ---
    if any(kw in q_lower for kw in ['cliente', 'comercial', 'ventas', 'facturac', 'cotizac']):
        try:
            real_context['comercial'] = {}
            clients = db.execute_query("""
                SELECT COUNT(*) AS total_clientes,
                       SUM(CASE WHEN is_active = 1 THEN 1 ELSE 0 END) AS activos
                FROM engineering.customers
            """)
            if clients:
                real_context['comercial']['clientes'] = clients[0]

            quotations = db.execute_query("""
                SELECT COUNT(*) AS cotizaciones_12m,
                       SUM(CASE WHEN status = 'accepted' THEN 1 ELSE 0 END) AS aceptadas,
                       AVG(margin_pct) AS margen_medio_pct,
                       SUM(total_amount_eur) AS facturacion_total
                FROM commercial.quotations
                WHERE created_at > DATEADD(YEAR, -1, GETDATE())
            """)
            if quotations:
                real_context['comercial']['cotizaciones'] = quotations[0]
        except (KeyError, TypeError, IndexError) as e:
            logger.debug("Simulation context gather (comercial) - data error: %s", str(e))
        except Exception as e:
            logger.debug("Simulation context gather (comercial): %s", str(e))

    # ── 4. Construir contexto enriquecido ──
    shadow_context = f"""## Escenario de Simulacion: {sc['scenario_name']}
Descripcion: {sc.get('description') or 'Sin descripcion'}
Estado: {sc['status']}
Creado: {sc['created_at']}

### Metricas Shadow del Escenario:
- OTs: {_v(wo.get('total_wos'))} totales, {_v(wo.get('completed'))} completadas
- Horas estimadas: {_v(wo.get('total_hours')):.1f}h
- Coste total OTs: {_v(wo.get('total_cost')):.0f} EUR
- Stock: {_v(st.get('total_items'))} items, {_v(st.get('total_qty'))} uds totales, {_v(st.get('below_min'))} bajo minimo
- Componentes: {_v(cp.get('total_components'))}, golpes totales: {_v(cp.get('total_strokes'))}
"""

    # Serializar datos reales (safe for Decimal/datetime)
    @catch_api_errors
    def _serialize(obj):
        if isinstance(obj, Decimal):
            return float(obj)
        if hasattr(obj, 'isoformat'):
            return obj.isoformat()
        return str(obj)

    real_data_str = ""
    if real_context:
        real_data_str = "\n### DATOS REALES DE LA BD (NO inventar — usar estos numeros):\n"
        real_data_str += json.dumps(real_context, indent=2, default=_serialize, ensure_ascii=False)

    system_prompt = f"""Eres el simulador estrategico what-if de PaverBD (Grupo Paver — fabricante de troqueles y piezas estampadas).

REGLAS ESTRICTAS:
1. Usa SOLO los datos reales proporcionados. NO inventes cifras.
2. Si necesitas un dato que no esta en el contexto, PREGUNTA al usuario.
3. Da numeros CONCRETOS: EUR, dias, piezas, porcentajes.
4. Calcula impacto en 5 ejes: produccion, coste, plazo, personal, calidad.
5. Proppon alternativas si el escenario tiene riesgos.
6. Responde en espanol con filosofia PGO (Pasion, Grupo, Obsesion).
7. Estructura la respuesta: Situacion Actual → Impacto Simulado → Alternativas → Recomendacion.

### Tipo de analisis: {data.context_type}
"""

    user_content = f"{shadow_context}{real_data_str}\n\n### Pregunta del usuario:\n{data.question}"

    ollama_messages = [
        {"role": "system", "content": system_prompt},
        {"role": "user", "content": user_content},
    ]

    # 5. Llamar a Ollama 72B preferido, fallback a 7B
    model_name = "paverbd-unified:72b"
    ai_response = ""
    error_msg = None

    try:
        async with httpx.AsyncClient(timeout=httpx.Timeout(180.0)) as client:
            # Intentar paverbd-unified:72b primero
            resp = await client.post(
                f"{OLLAMA_BASE}/api/chat",
                json={
                    "model": model_name,
                    "messages": ollama_messages,
                    "stream": False,
                    "options": {"temperature": 0.4, "num_predict": 2048},
                },
            )
            if resp.status_code != 200:
                # Fallback a paverbd-experts:7b
                model_name = "paverbd-experts:7b"
                resp = await client.post(
                    f"{OLLAMA_BASE}/api/chat",
                    json={
                        "model": model_name,
                        "messages": ollama_messages,
                        "stream": False,
                        "options": {"temperature": 0.4, "num_predict": 2048},
                    },
                )
            if resp.status_code != 200:
                # Fallback final a 7B
                model_name = "paverbd-experts:7b"
                resp = await client.post(
                    f"{OLLAMA_BASE}/api/chat",
                    json={
                        "model": model_name,
                        "messages": ollama_messages,
                        "stream": False,
                        "options": {"temperature": 0.5, "num_predict": 1024},
                    },
                )
            resp.raise_for_status()
            result = resp.json()
            ai_response = result.get("message", {}).get("content", "")
    except httpx.TimeoutException as timeout_err:
        error_msg = "Timeout al esperar respuesta de la IA (180s)"
        logger.warning("Ollama timeout in ask-ai: %s", timeout_err)
    except httpx.HTTPStatusError as http_err:
        error_msg = f"Error HTTP {http_err.response.status_code} al consultar IA"
        logger.error("Ollama HTTP error in ask-ai: %s", http_err)
    except (ValueError, KeyError) as parse_err:
        error_msg = "Error al procesar respuesta de IA"
        logger.error("Ask-ai response parsing error: %s", parse_err)
    except Exception as e:
        error_msg = "Error al consultar IA"
        logger.exception("Simulation ask-ai error")

    if error_msg:
        return {
            "scenario_id": scenario_id,
            "question": data.question,
            "answer": None,
            "error": error_msg,
            "model": model_name,
        }

    return {
        "scenario_id": scenario_id,
        "scenario_name": sc["scenario_name"],
        "question": data.question,
        "answer": ai_response,
        "model": model_name,
        "context_type": data.context_type,
        "real_data_gathered": list(real_context.keys()) if real_context else [],
    }

@router.get("/portal-data")
@catch_api_errors
def get_portal_data(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Datos del portal de inicio — pasa por la Cupula Cuantica.

    Agrega contadores reales de todos los modulos, filtrados por RLS y scope del usuario.
    Incluye: estado del sistema, scope de la cupula, contadores GMAO, Nexus, RRHH.
    """
    staff_id = current_user["staff_id"]
    company_id = current_user["company_id"]
    security_level = current_user["security_level"]
    rls_wo, rls_wo_params = rls_company_filter(current_user, "wo.")
    rls_plain, rls_plain_params = rls_company_filter(current_user, "")
    rls_sql, rls_params = rls_company_filter(current_user, "d.")

    # ── 1. Estado del sistema (Cupula) ──
    state_row = db.execute_query("""
        SELECT TOP 1 ss.state_mode, ss.activated_at,
               CONCAT(s.first_name, ' ', s.last_name) AS activated_by_name
        FROM dome_core.system_state ss
        JOIN box00_adn.staff s ON s.id = ss.activated_by
        WHERE ss.is_active = 1
        ORDER BY ss.activated_at DESC
    """)
    system_state = state_row[0] if state_row else {"state_mode": "IMPLEMENTACION", "activated_by_name": "Sistema"}

    # ── 2. Scope de la Cupula del usuario ──
    # Determinar el scope: L5 ve grupo, L4 ve empresa, L1-L3 ven departamento
    if security_level >= 5:
        scope_type = "group"
        scope_name = "Grupo Paver"
    elif security_level >= 4:
        company_row = db.execute_query(
            "SELECT name FROM box00_adn.companies WHERE id = ?", [company_id]
        )
        scope_name = company_row[0]["name"] if company_row else "Empresa"
        scope_type = "company"
    else:
        # Buscar departamento asignado
        dept_row = db.execute_query("""
            SELECT TOP 1 dep.name
            FROM box00_adn.staff_assignments sa
            JOIN box00_adn.departments dep ON dep.id = sa.department_id
            WHERE sa.staff_id = ? AND sa.is_active = 1
        """, [staff_id])
        scope_name = dept_row[0]["name"] if dept_row else "Sin departamento"
        scope_type = "department"

    # Cupula scope info (simulacion local activa?)
    cupula_scope = db.execute_query("""
        SELECT TOP 1 cs.scope_type, cs.scope_id, cs.simulation_active,
               cs.scope_name
        FROM dome_core.cupula_scopes cs
        WHERE cs.scope_type = ? AND cs.is_active = 1
        ORDER BY cs.created_at DESC
    """, [scope_type])
    simulation_active = cupula_scope[0]["simulation_active"] if cupula_scope else False

    # ── 3. Empresas y departamentos del scope ──
    if security_level >= 5:
        companies = db.execute_query("""
            SELECT id, name AS company_name, tax_id AS company_code FROM box00_adn.companies
            WHERE is_active = 1 ORDER BY id
        """)
        total_departments = db.execute_scalar(
            "SELECT COUNT(*) FROM box00_adn.departments WHERE is_active = 1"
        )
        total_staff = db.execute_scalar(
            "SELECT COUNT(*) FROM box00_adn.staff WHERE is_active = 1"
        )
    else:
        companies = db.execute_query(
            "SELECT id, name AS company_name, tax_id AS company_code FROM box00_adn.companies WHERE id = ? AND is_active = 1",
            [company_id]
        )
        total_departments = db.execute_scalar(
            "SELECT COUNT(*) FROM box00_adn.departments WHERE company_id = ? AND is_active = 1",
            [company_id]
        )
        total_staff = db.execute_scalar(
            "SELECT COUNT(*) FROM box00_adn.staff WHERE company_id = ? AND is_active = 1",
            [company_id]
        )

    # ── 4. Contadores GMAO ──
    # RLS builders para múltiples tablas
    builder_dies = WhereBuilder()
    builder_dies.add_required("d.company_id = :co", co=company_id)

    builder_wos = WhereBuilder()
    builder_wos.add_required("wo.company_id = :co", co=company_id)

    builder_mo = WhereBuilder()
    builder_mo.add_required("mo.company_id = :co", co=company_id)

    builder_sl = WhereBuilder()
    builder_sl.add_required("sl.company_id = :co", co=company_id)

    builder_inc = WhereBuilder()
    builder_inc.add_required("oi.company_id = :co", co=company_id)

    active_dies = SafeQuery(
        "SELECT COUNT(*) FROM engineering.dies d WHERE d.status = 'active' AND d.is_active = 1 AND {builder}",
        builder=builder_dies
    ).fetch_scalar()

    total_dies = SafeQuery(
        "SELECT COUNT(*) FROM engineering.dies d WHERE d.is_active = 1 AND {builder}",
        builder=builder_dies
    ).fetch_scalar()

    open_wos = SafeQuery(
        "SELECT COUNT(*) FROM maintenance.work_orders wo WHERE wo.status NOT IN ('completed','cancelled') AND wo.is_active = 1 AND {builder}",
        builder=builder_wos
    ).fetch_scalar()

    urgent_wos = SafeQuery(
        "SELECT COUNT(*) FROM maintenance.work_orders wo WHERE wo.priority <= 2 AND wo.status NOT IN ('completed','cancelled') AND wo.is_active = 1 AND {builder}",
        builder=builder_wos
    ).fetch_scalar()

    active_ofs = SafeQuery(
        "SELECT COUNT(*) FROM maintenance.manufacturing_orders mo WHERE mo.status IN ('active','in_progress') AND mo.is_active = 1 AND {builder}",
        builder=builder_mo
    ).fetch_scalar()

    low_stock = SafeQuery("""
        SELECT COUNT(*) FROM maintenance.stock_levels sl
        JOIN engineering.die_components dc ON dc.id = sl.component_def_id
        WHERE dc.min_stock_level > 0 AND sl.available_quantity < dc.min_stock_level AND {builder}
    """, builder=builder_sl).fetch_scalar()

    overdue_maint = SafeQuery(
        "SELECT COUNT(*) FROM engineering.dies d WHERE d.next_maintenance_due < CAST(SYSDATETIME() AS DATE) AND d.status = 'active' AND d.is_active = 1 AND {builder}",
        builder=builder_dies
    ).fetch_scalar()

    open_incidents = SafeQuery(
        "SELECT COUNT(*) FROM maintenance.of_incidents oi WHERE oi.status NOT IN ('closed','resolved') AND oi.is_active = 1 AND {builder}",
        builder=builder_inc
    ).fetch_scalar()

    # ── 5. Contadores Nexus ──
    try:
        pending_events = db.execute_scalar(
            "SELECT COUNT(*) FROM nexus.event_bus WHERE status = 'pending'"
        )
        active_workflows = db.execute_scalar(
            "SELECT COUNT(*) FROM nexus.workflow_instances WHERE status IN ('pending','in_progress')"
        )
        inbox_count = db.execute_scalar("""
            SELECT COUNT(*) FROM nexus.inbox
            WHERE status = 'pending' AND is_active = 1
        """)
        active_service_orders = db.execute_scalar(
            "SELECT COUNT(*) FROM nexus.internal_service_orders WHERE status IN ('draft','in_progress') AND is_active = 1"
        )
    except (KeyError, IndexError) as data_err:
        logger.debug("Nexus counters: key/index error: %s", data_err)
        pending_events = 0
        active_workflows = 0
        inbox_count = 0
        active_service_orders = 0
    except ValueError as val_err:
        logger.debug("Nexus counters: value error: %s", val_err)
        pending_events = 0
        active_workflows = 0
        inbox_count = 0
        active_service_orders = 0
    except Exception as _e:
        logger.debug("Nexus counters unavailable: %s", _e)
        pending_events = 0
        active_workflows = 0
        inbox_count = 0
        active_service_orders = 0

    # ── 6. Contadores RRHH ──
    try:
        chr_value = db.execute_scalar(
            "SELECT precio_hora FROM rrhh.v_gct_precio_hora"
        )
        skills_count = db.execute_scalar(
            "SELECT COUNT(*) FROM rrhh.skill_categories WHERE is_active = 1"
        )
    except (KeyError, IndexError) as data_err:
        logger.debug("RRHH counters: key/index error: %s", data_err)
        chr_value = None
        skills_count = 0
    except ValueError as val_err:
        logger.debug("RRHH counters: value error: %s", val_err)
        chr_value = None
        skills_count = 0
    except Exception as _e:
        logger.debug("RRHH counters unavailable: %s", _e)
        chr_value = None
        skills_count = 0

    # ── 7. Simulaciones activas ──
    active_sims = db.execute_scalar(
        "SELECT COUNT(*) FROM dome_core.simulation_scenarios WHERE status = 'active' AND is_active = 1"
    )

    # ── 8. OEE promedio reciente ──
    try:
        oee_avg = db.execute_scalar("""
            SELECT AVG(oee_pct) FROM (
                SELECT TOP 10 oee_pct FROM maintenance.oee_snapshots
                ORDER BY snapshot_date DESC
            ) t
        """)
    except (KeyError, IndexError) as data_err:
        logger.debug("OEE avg: key/index error: %s", data_err)
        oee_avg = None
    except ValueError as val_err:
        logger.debug("OEE avg: value error: %s", val_err)
        oee_avg = None
    except Exception as _e:
        logger.debug("OEE avg unavailable: %s", _e)
        oee_avg = None

    # ── 9. CNC programas activos ──
    active_cnc = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.cnc_programs WHERE status = 'active' AND is_active = 1"
    )

    return {
        "cupula": {
            "system_state": system_state,
            "scope_type": scope_type,
            "scope_name": scope_name,
            "simulation_active": simulation_active,
            "security_level": security_level,
            "role_code": current_user["role_code"],
            "permissions_count": len(current_user.get("permissions", [])),
        },
        "organization": {
            "companies": companies,
            "total_departments": total_departments or 0,
            "total_staff": total_staff or 0,
        },
        "gmao": {
            "active_dies": active_dies or 0,
            "total_dies": total_dies or 0,
            "open_work_orders": open_wos or 0,
            "urgent_work_orders": urgent_wos or 0,
            "active_manufacturing_orders": active_ofs or 0,
            "low_stock_alerts": low_stock or 0,
            "overdue_maintenance": overdue_maint or 0,
            "open_incidents": open_incidents or 0,
            "oee_avg": round(float(oee_avg), 1) if oee_avg else None,
            "active_cnc_programs": active_cnc or 0,
        },
        "nexus": {
            "pending_events": pending_events or 0,
            "active_workflows": active_workflows or 0,
            "inbox_pending": inbox_count or 0,
            "active_service_orders": active_service_orders or 0,
        },
        "rrhh": {
            "chr_value": float(chr_value) if chr_value else None,
            "skills_count": skills_count or 0,
            "total_staff": total_staff or 0,
        },
        "simulations": {
            "active_count": active_sims or 0,
        },
    }

# ══════════════════════════════════════════════════════════════════════════════
# CUPULA SCOPES — Toggle simulacion local por scope
# ══════════════════════════════════════════════════════════════════════════════

class ScopeSimulationToggle(BaseModel):
    reason: str

class ScopeResponse(BaseModel):
    scope_id: str
    scope_type: str
    scope_name: Optional[str] = None
    simulation_active: bool
    company_id: Optional[int] = None

@router.post("/scopes/{scope_id}/toggle-simulation")
@catch_api_errors
def toggle_scope_simulation(
    scope_id: str,
    data: ScopeSimulationToggle,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Activa o desactiva la simulacion local de un scope de la Cupula.

    Jerarquia de simulacion (fn_is_simulation_active):
      scope departamento → scope empresa → estado global system_state

    - Requiere security_level >= 3 (supervisor).
    - L3/L4 solo pueden tocar scopes de su propia company_id.
    - L5 puede tocar cualquier scope.
    - Emite evento 'cupula.scope_simulation_toggled' al nexus.event_bus.
    - Registra en dome_core.cupula_audit_log.
    """
    staff_id = current_user["staff_id"]
    company_id = current_user["company_id"]
    security_level = current_user["security_level"]

    # Obtener scope actual
    scope_rows = db.execute_query("""
        SELECT id, scope_type, scope_name, simulation_active, company_id
        FROM dome_core.cupula_scopes
        WHERE id = ? AND is_active = 1
    """, [scope_id])

    if not scope_rows:
        raise HTTPException(status_code=404, detail="Scope no encontrado")

    scope = scope_rows[0]

    # RLS: L3/L4 solo pueden actuar sobre su propia empresa
    if security_level < 5 and scope["company_id"] != company_id:
        raise HTTPException(
            status_code=403,
            detail="No tienes permiso para modificar scopes de otra empresa",
        )

    # Calcular nuevo estado (toggle)
    new_simulation_active = not bool(scope["simulation_active"])
    action_label = "SIMULATION_ENABLED" if new_simulation_active else "SIMULATION_DISABLED"

    with db.connection() as conn:
        cur = conn.cursor()
        try:
            # 1. Actualizar simulation_active en cupula_scopes
            cur.execute("""
                UPDATE dome_core.cupula_scopes
                SET simulation_active = ?, modified_by = ?, modified_at = SYSDATETIME()
                WHERE id = ?
            """, [1 if new_simulation_active else 0, staff_id, scope_id])

            # 2. Registrar en cupula_audit_log
            cur.execute("""
                INSERT INTO dome_core.cupula_audit_log
                    (cupula_scope_id, action_type, performed_by, performed_at,
                     action_detail, ip_address)
                VALUES (?, ?, ?, SYSDATETIME(), ?, '0.0.0.0')
            """, [
                scope_id,
                action_label,
                staff_id,
                data.reason,
            ])

            # 3. Emitir evento al nexus.event_bus (belt+suspenders ademas del trigger DB)
            # Columnas reales: event_type, event_category, source_scope_type,
            #                  source_scope_id, payload_json, emitted_by, status
            import json as _json
            payload = _json.dumps({
                "scope_id": scope_id,
                "scope_type": scope["scope_type"],
                "scope_name": scope["scope_name"],
                "simulation_active": new_simulation_active,
                "reason": data.reason,
                "triggered_by": current_user["full_name"],
            })
            cur.execute("""
                INSERT INTO nexus.event_bus
                    (event_type, event_category,
                     source_scope_type, source_scope_id,
                     payload_json, emitted_by, status)
                VALUES ('cupula.scope_simulation_toggled', 'system',
                        ?, ?, ?, ?, 'pending')
            """, [
                scope["scope_type"],  # source_scope_type
                scope_id,             # source_scope_id
                payload,
                staff_id,             # emitted_by
            ])

        finally:
            cur.close()

    logger.info(
        "CUPULA scope '%s' (%s): simulation_active → %s | by=%s | reason=%s",
        scope["scope_name"], scope["scope_type"], new_simulation_active,
        current_user["full_name"], data.reason,
    )

    return {
        "scope_id": scope_id,
        "scope_type": scope["scope_type"],
        "scope_name": scope["scope_name"],
        "simulation_active": new_simulation_active,
        "action": action_label,
        "message": f"Simulacion {'activada' if new_simulation_active else 'desactivada'} para el scope '{scope['scope_name']}'",
    }

@router.get("/scopes")
@catch_api_errors
def list_cupula_scopes(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
    scope_type: Optional[str] = Query(default=None),
):
    """Lista todos los scopes de la Cupula Cuantica con estado de simulacion.

    - L3/L4 solo ven scopes de su company_id.
    - L5 ve todos los scopes (grupo + todas las empresas + todos los departamentos).
    - Requiere security_level >= 3.
    """
    # SafeQuery con WhereBuilder, manejando RLS + OR logic para grupo
    security_level = current_user['security_level']
    company_id = current_user['company_id']

    if security_level >= 5:
        # L5 ve todos los scopes
        builder = WhereBuilder()
        builder.add_required("cs.is_active = :active", active=1)
    else:
        # L3/L4 ve su company O scopes tipo 'group'
        # Construcción manual: (company_id = ? OR scope_type = 'group') AND is_active = 1
        builder = WhereBuilder()
        builder.add_required("cs.is_active = :active", active=1)
        # Para OR, construimos manualmente pero parametrizado
        # La lógica final será: (cs.company_id = :co OR cs.scope_type = 'group')
        builder._add_raw_or("cs.company_id = :co OR cs.scope_type = 'group'", co=company_id)

    if scope_type:
        builder.add_optional("cs.scope_type = :scope_type", scope_type, scope_type=scope_type)

    rows = SafeQuery("""
        SELECT cs.id, cs.scope_type, cs.scope_name, cs.scope_id AS linked_entity_id,
               cs.simulation_active, cs.company_id,
               CONCAT(s.first_name, ' ', s.last_name) AS modified_by_name,
               cs.modified_at, cs.created_at
        FROM dome_core.cupula_scopes cs
        LEFT JOIN box00_adn.staff s ON s.id = cs.modified_by
        WHERE {builder}
        ORDER BY cs.scope_type, cs.scope_name
    """, builder=builder).fetch()

    return {"scopes": rows, "total": len(rows)}

# ══════════════════════════════════════════════════════════════════════════════
# NEXUS EVENT BUS — Eventos atascados (pending > 1h)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/events/pending")
@catch_api_errors
def get_pending_events(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
    limit: int = Query(default=50, ge=1, le=200),
):
    """Muestra eventos del nexus.event_bus atascados (pending/failed > 1 hora).

    Usa la vista nexus.v_event_bus_stuck (Migration 24).
    Columnas: id, event_type, event_category, status, retry_count,
              emitted_at, error_message, minutes_pending.
    Requiere security_level >= 4 (gerente).
    """
    try:
        sql_stuck_view = (
            "SELECT TOP " + str(int(limit)) +
            " id, event_type, event_category,"
            " status, retry_count,"
            " emitted_at, error_message, minutes_pending"
            " FROM nexus.v_event_bus_stuck"
            " ORDER BY minutes_pending DESC"
        )
        rows = db.execute_query(sql_stuck_view)
    except (KeyError, IndexError) as data_err:
        logger.debug("Event bus stuck view: key/index error, using fallback: %s", data_err)
        # Fallback si la vista aún no existe (pre-Migration-24)
        sql_stuck_fallback = (
            "SELECT TOP " + str(int(limit)) +
            " id, event_type, event_category,"
            " status, retry_count,"
            " emitted_at, error_message,"
            " DATEDIFF(MINUTE, emitted_at, SYSDATETIME()) AS minutes_pending"
            " FROM nexus.event_bus"
            " WHERE status IN ('pending', 'failed')"
            " AND emitted_at < DATEADD(HOUR, -1, SYSDATETIME())"
            " ORDER BY emitted_at ASC"
        )
        rows = db.execute_query(sql_stuck_fallback)
    except Exception as e:  # SAFE: admin L4+/L5 endpoint — fallback if view doesn't exist
        # Fallback directo si la vista aún no existe (pre-Migration-24)
        logger.warning("v_event_bus_stuck no disponible, using fallback: %s", str(e))
        sql_stuck_fallback2 = (
            "SELECT TOP " + str(int(limit)) +
            " id, event_type, event_category,"
            " status, retry_count,"
            " emitted_at, error_message,"
            " DATEDIFF(MINUTE, emitted_at, SYSDATETIME()) AS minutes_pending"
            " FROM nexus.event_bus"
            " WHERE status IN ('pending', 'failed')"
            " AND emitted_at < DATEADD(HOUR, -1, SYSDATETIME())"
            " ORDER BY emitted_at ASC"
        )
        rows = db.execute_query(sql_stuck_fallback2)

    return {
        "stuck_events": rows,
        "total": len(rows),
        "threshold_minutes": 60,
        "message": (
            f"{len(rows)} evento(s) atascados (pending/failed > 1h)"
            if rows else "No hay eventos atascados"
        ),
    }

@router.post("/events/process", status_code=200)
@catch_api_errors
def trigger_event_processing(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
    batch_size: int = Query(default=50, ge=1, le=500),
):
    """Dispara manualmente un ciclo del event worker (L5 — superadmin).

    Llama a nexus.sp_process_pending_events sincrónicamente y devuelve
    cuántos eventos fueron despachados. Útil para forzar el vaciado
    de la cola sin esperar el ciclo automático de 30 segundos.
    """
    try:
        processed = db.execute_scalar(
            """
            DECLARE @n INT = 0;
            EXEC nexus.sp_process_pending_events
                @batch_size      = ?,
                @processed_count = @n OUTPUT;
            SELECT @n;
            """,
            (batch_size,),
        )
        processed = int(processed) if processed is not None else 0
    except ValueError as val_err:
        logger.error("Event processing: value conversion error: %s", val_err)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Error al procesar el resultado del stored procedure",
        ) from val_err
    except (KeyError, IndexError, TypeError) as type_err:
        logger.error("Event processing: type/data structure error: %s", type_err)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error en estructura de datos del evento worker",
        ) from type_err
    except Exception as e:  # SAFE: admin L4+/L5 endpoint
        logger.error("Error al ejecutar sp_process_pending_events manualmente: %s", e, exc_info=True)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Error ejecutando el worker de eventos",
        ) from e

    return {
        "processed": processed,
        "batch_size": batch_size,
        "message": (
            f"{processed} evento(s) despachados manualmente."
            if processed > 0 else "Cola vacía — no había eventos pendientes."
        ),
    }

@catch_api_errors
def _build_metric(name: str, unit: str, sim_val, real_val) -> dict:
    """Construye dict de metrica con delta y porcentaje."""
    sv = _v(sim_val)
    rv = _v(real_val)
    delta = sv - rv
    pct = (delta / rv * 100) if rv != 0 else 0.0
    return {
        "metric_name": name,
        "metric_unit": unit,
        "metric_value": round(sv, 4),
        "baseline_value": round(rv, 4),
        "delta_value": round(delta, 4),
        "delta_percentage": round(pct, 2),
    }
