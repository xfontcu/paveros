"""
Simulations Router - PaverBD
Dedicated file for all simulation/what-if scenario endpoints.
Extracted from dome.py and enhanced with clone, templates, impact analysis.

Endpoints:
  GET    /simulations/               — List all scenarios
  GET    /simulations/templates      — Pre-built scenario templates
  GET    /simulations/{id}           — Detail with shadow data
  POST   /simulations/               — Create new scenario
  PUT    /simulations/{id}           — Update scenario metadata
  POST   /simulations/{id}/activate  — Activate scenario (shadow data in use)
  POST   /simulations/{id}/deactivate — Deactivate scenario (back to real data)
  DELETE /simulations/{id}           — Soft delete
  POST   /simulations/{id}/compare   — Compare vs production
  POST   /simulations/{id}/ask-ai    — Ask 32B with real BD data context
  GET    /simulations/{id}/impact    — Calculate 5-axis impact
  POST   /simulations/{id}/clone     — Clone scenario
"""
import logging
import json
import uuid
from decimal import Decimal
from datetime import datetime
from typing import Optional, List

import httpx
from fastapi import APIRouter, HTTPException, status, Depends, Query
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter(tags=["simulations"])

OLLAMA_BASE = "http://127.0.0.1:11434"

# ── Schemas ──────────────────────────────────────────────────────────────────

class ScenarioCreate(BaseModel):
    scenario_name: str
    description: Optional[str] = None

class ScenarioUpdate(BaseModel):
    scenario_name: Optional[str] = None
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

class ScenarioClone(BaseModel):
    new_name: str
    description: Optional[str] = None

# ── Helpers ──────────────────────────────────────────────────────────────────

@catch_api_errors
def _v(val, default=0):
    """Safe value: convierte None/Decimal a float."""
    if val is None:
        return default
    if isinstance(val, Decimal):
        return float(val)
    return val

@catch_api_errors
def _serialize(obj):
    """JSON serializer for Decimal/datetime."""
    if isinstance(obj, Decimal):
        return float(obj)
    if hasattr(obj, 'isoformat'):
        return obj.isoformat()
    return str(obj)

# ── Templates ────────────────────────────────────────────────────────────────

SCENARIO_TEMPLATES = [
    {
        "id": "capacity_increase",
        "name": "Aumento de capacidad +20%",
        "description": "Simula que pasaria si la demanda sube un 20%. Analiza si hay prensas, operarios y material suficiente.",
        "category": "capacity",
        "suggested_questions": [
            "Tenemos capacidad para 20% mas de produccion?",
            "Cuantas horas extra necesitariamos?",
            "Que prensas estan mas saturadas?",
        ],
    },
    {
        "id": "new_press_investment",
        "name": "Inversion en nueva prensa",
        "description": "Evalua el ROI de comprar una prensa nueva (200-600T). Amortizacion, OEE esperado, impacto en plazos.",
        "category": "investment",
        "suggested_questions": [
            "Cual es el ROI de una prensa de 400T?",
            "En cuantos meses se amortiza?",
            "Que productos podriamos fabricar con esta prensa?",
        ],
    },
    {
        "id": "material_cost_increase",
        "name": "Subida coste material +15%",
        "description": "Impacto de una subida del 15% en precio de acero. Efecto en margenes, precios, rentabilidad por pieza.",
        "category": "cost",
        "suggested_questions": [
            "Como afecta al margen por pieza?",
            "Que clientes deberiamos renegociar primero?",
            "Hay alternativas de material mas baratas?",
        ],
    },
    {
        "id": "new_shift",
        "name": "Apertura turno noche",
        "description": "Simula anadir un turno de noche completo. Coste personal, produccion adicional, ROI.",
        "category": "capacity",
        "suggested_questions": [
            "Cuanto cuesta un turno noche completo?",
            "Cuantas piezas adicionales produciriamos?",
            "Necesitamos contratar o podemos rotar?",
        ],
    },
    {
        "id": "die_failure",
        "name": "Rotura de troquel critico",
        "description": "Simula la rotura de un troquel clave. Impacto en pedidos, alternativas, tiempo de reparacion.",
        "category": "risk",
        "suggested_questions": [
            "Que pedidos se veran afectados?",
            "Hay troqueles alternativos?",
            "Cuanto tardariamos en reparar o fabricar uno nuevo?",
        ],
    },
    {
        "id": "quality_improvement",
        "name": "Reduccion scrap al 1%",
        "description": "Evalua inversiones necesarias para bajar el % de rechazo del nivel actual al 1%.",
        "category": "quality",
        "suggested_questions": [
            "Cual es nuestro scrap actual por maquina?",
            "Que inversiones en calidad necesitamos?",
            "Cuanto ahorrariamos al ano?",
        ],
    },
    {
        "id": "subcontract_internalize",
        "name": "Internalizar subcontratacion",
        "description": "Evalua internalizar tratamientos termicos u otros servicios subcontratados.",
        "category": "investment",
        "suggested_questions": [
            "Cuanto gastamos al ano en subcontratacion?",
            "Que equipo necesitamos para internalizar?",
            "En cuanto tiempo se amortiza la inversion?",
        ],
    },
    {
        "id": "new_customer_large",
        "name": "Nuevo cliente gran volumen",
        "description": "Simula la entrada de un cliente que pide 500K piezas/mes. Capacidad, plazos, inversion necesaria.",
        "category": "commercial",
        "suggested_questions": [
            "Podemos asumir 500K piezas/mes adicionales?",
            "Que inversiones serian necesarias?",
            "Cual seria el plazo de entrega realista?",
        ],
    },
]

# ── Endpoints ────────────────────────────────────────────────────────────────

@router.get("/templates")
@catch_api_errors
def get_scenario_templates():
    """Plantillas de escenarios pre-construidos para simulacion rapida."""
    return {"templates": SCENARIO_TEMPLATES, "total": len(SCENARIO_TEMPLATES)}

@router.get("/")
@catch_api_errors
def list_simulations(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
    status_filter: Optional[str] = Query(default=None, alias="status"),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ss.")
    f"""Lista escenarios de simulacion del usuario.
    status: active | completed | all (default: all)
    """
    staff_id = current_user["staff_id"]

    where = "ss.is_active = 1"
    params = []
    # RLS handled by rls_sql below (no manual company_id check needed)
    if status_filter and status_filter != "all":
        where += " AND ss.status = ?"
        params.append(status_filter)

    rows = db.execute_query(f"""
        SELECT ss.id, ss.scenario_name, ss.scenario_uuid, ss.description,
               ss.status, ss.simulation_enabled, ss.created_at,
               (SELECT COUNT(*) FROM dome_core.shadow_work_orders swo WHERE swo.scenario_id = ss.id) AS wo_count,
               (SELECT COUNT(*) FROM dome_core.shadow_stock_levels ssl WHERE ssl.scenario_id = ss.id) AS stock_count,
               (SELECT COUNT(*) FROM dome_core.shadow_component_instances sci WHERE sci.scenario_id = ss.id) AS ci_count
        FROM dome_core.simulation_scenarios ss
        WHERE {where}
               AND {rls_sql}
        ORDER BY ss.created_at DESC
    """, params + rls_params)

    return {"scenarios": rows, "total": len(rows)}

@router.get("/{scenario_id}")
@catch_api_errors
def get_simulation_detail(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "swo.")
    f"""Detalle de un escenario: shadow WOs, stock y componentes."""

    scenario = db.execute_query(f"""
        SELECT id, scenario_name, scenario_uuid, description, status,
               simulation_enabled, created_at, modified_at
        FROM dome_core.simulation_scenarios
        WHERE id = ? AND is_active = 1
        AND {rls_sql}
    """, [scenario_id] + rls_params)

    if not scenario:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")

    shadow_wos = db.execute_query(f"""
        SELECT swo.*, d.die_number
        FROM dome_core.shadow_work_orders swo
        LEFT JOIN engineering.dies d ON d.id = swo.die_id
        WHERE swo.scenario_id = ?
        AND {rls_sql}
        ORDER BY swo.wo_number
    """, [scenario_id] + rls_params)

    shadow_stock = db.execute_query(f"""
        SELECT ssl.*, ct.description AS component_type_name
        FROM dome_core.shadow_stock_levels ssl
        LEFT JOIN engineering.die_components ct ON ct.id = ssl.component_type_id
        WHERE ssl.scenario_id = ?
        AND {rls_sql}
    """, [scenario_id] + rls_params)

    shadow_components = db.execute_query(f"""
        SELECT sci.*, ct.description AS component_type_name
        FROM dome_core.shadow_component_instances sci
        LEFT JOIN engineering.die_components ct ON ct.id = sci.component_type_id
        WHERE sci.scenario_id = ?
        AND {rls_sql}
    """, [scenario_id] + rls_params)

    # Previous comparison results
    results = db.execute_query(f"""
        SELECT metric_name, metric_value, metric_unit, comparison_date
        FROM dome_core.scenario_results
        WHERE scenario_id = ?
        AND {rls_sql}
        ORDER BY comparison_date DESC
    """, [scenario_id] + rls_params)

    return {
        "scenario": scenario[0],
        "shadow_work_orders": shadow_wos,
        "shadow_stock": shadow_stock,
        "shadow_components": shadow_components,
        "comparison_results": results,
    }

@router.post("/")
@catch_api_errors
def create_simulation(
    data: ScenarioCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crea un escenario de simulacion y copia datos actuales a shadow tables.

    Proceso:
    1. Inserta registro en dome_core.simulation_scenarios
    2. Copia WOs activas a shadow_work_orders
    3. Copia stock a shadow_stock_levels
    4. Copia component_instances a shadow_component_instances
    """
    staff_id = current_user["staff_id"]
    company_id = current_user["company_id"]

    with db.connection() as conn:
        cur = conn.cursor()
        try:
            # 1. Crear escenario
            cur.execute("""
                INSERT INTO dome_core.simulation_scenarios
                    (scenario_name, description, created_by_staff, status, company_id, created_by)
                VALUES (?, ?, ?, 'active', ?, ?)
                SELECT SCOPE_IDENTITY()
            """, [data.scenario_name, data.description, staff_id, company_id, staff_id])
            row = cur.fetchone()
            scenario_id = str(row[0])

            # 2. Copiar WOs activas
            cur.execute("""
                INSERT INTO dome_core.shadow_work_orders
                    (scenario_id, source_wo_id, company_id, wo_number, die_id,
                     estimated_hours, actual_hours, estimated_cost, actual_cost, status, priority)
                SELECT ?, wo.id, wo.company_id, wo.wo_number, wo.die_id,
                       wo.estimated_hours, wo.actual_hours, wo.estimated_cost, wo.actual_cost,
                       wo.status, wo.priority
                FROM maintenance.work_orders wo
                WHERE wo.is_active = 1 AND wo.company_id = ?
            """, [scenario_id, company_id])
            wo_count = cur.rowcount

            # 3. Copiar stock
            cur.execute("""
                INSERT INTO dome_core.shadow_stock_levels
                    (scenario_id, source_stock_id, company_id, component_type_id,
                     current_quantity, minimum_quantity, reorder_point, unit_cost)
                SELECT ?, sl.id, sl.company_id, sl.component_type_id,
                       sl.current_quantity, sl.minimum_quantity, sl.reorder_point, sl.unit_cost
                FROM maintenance.stock_levels sl
                WHERE sl.is_active = 1 AND sl.company_id = ?
            """, [scenario_id, company_id])
            stock_count = cur.rowcount

            # 4. Copiar component_instances
            cur.execute("""
                INSERT INTO dome_core.shadow_component_instances
                    (scenario_id, source_instance_id, company_id, component_type_id,
                     die_id, status, current_strokes, max_strokes, position_in_die)
                SELECT ?, ci.id, ci.company_id, ci.component_type_id,
                       ci.die_id, ci.status, ci.current_strokes, ci.max_strokes,
                       ci.position_in_die
                FROM engineering.component_instances ci
                WHERE ci.is_active = 1 AND ci.company_id = ?
            """, [scenario_id, company_id])
            ci_count = cur.rowcount

        finally:
            cur.close()

    logger.info(
        "Escenario '%s' creado (id=%s): %d WOs, %d stock, %d componentes copiados",
        data.scenario_name, scenario_id, wo_count, stock_count, ci_count,
    )

    return {
        "scenario_id": scenario_id,
        "scenario_name": data.scenario_name,
        "wo_count": wo_count,
        "stock_count": stock_count,
        "component_count": ci_count,
        "message": "Escenario creado con datos snapshot copiados",
    }

@router.put("/{scenario_id}")
@catch_api_errors
def update_simulation(
    scenario_id: str,
    data: ScenarioUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualiza metadatos de un escenario (nombre, descripcion)."""
    staff_id = current_user["staff_id"]

    sets = []
    params = []
    if data.scenario_name is not None:
        sets.append("scenario_name = ?")
        params.append(data.scenario_name)
    if data.description is not None:
        sets.append("description = ?")
        params.append(data.description)

    if not sets:
        raise HTTPException(status_code=400, detail="Nada que actualizar")

    sets.append("modified_by = ?")
    params.append(staff_id)
    sets.append("modified_at = SYSDATETIME()")
    params.extend([scenario_id])

    affected = db.execute_non_query(
        f"UPDATE dome_core.simulation_scenarios SET {', '.join(sets)} WHERE id = ? AND is_active = 1",
        params,
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")

    return {"message": "Escenario actualizado", "scenario_id": scenario_id}

@router.post("/{scenario_id}/activate")
@catch_api_errors
def activate_simulation(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Activa un escenario de simulacion: marca fn_is_simulation_active en su scope.

    IMPORTANTE: Solo puede haber 1 escenario activo a la vez por empresa.
    Al activar, se desactivan los demas automaticamente.
    """
    staff_id = current_user["staff_id"]
    company_id = current_user["company_id"]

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

@router.post("/{scenario_id}/deactivate")
@catch_api_errors
def deactivate_simulation(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Desactiva un escenario de simulacion: vuelve a leer datos reales de produccion."""
    staff_id = current_user["staff_id"]
    company_id = current_user["company_id"]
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
    active_count = db.execute_scalar(f"""
        SELECT COUNT(*) FROM dome_core.simulation_scenarios
        WHERE simulation_enabled = 1 AND is_active = 1 AND {rls_sql}
    """, rls_params)

    if not active_count:
        # UPDATE writes: company_id is correct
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

@router.delete("/{scenario_id}")
@catch_api_errors
def delete_simulation(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Elimina (soft delete) un escenario de simulacion y sus datos shadow.

    No se puede eliminar un escenario que esta activado (simulation_enabled=1).
    """
    staff_id = current_user["staff_id"]

    scenario = db.execute_query("""
        SELECT id, simulation_enabled, status
        FROM dome_core.simulation_scenarios
        WHERE id = ? AND is_active = 1
    """, [scenario_id])
    if not scenario:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")
    if scenario[0].get("simulation_enabled"):
        raise HTTPException(status_code=400, detail="Desactiva el escenario antes de eliminarlo")

    affected = db.execute_non_query("""
        UPDATE dome_core.simulation_scenarios
        SET is_active = 0, status = 'deleted', modified_by = ?, modified_at = SYSDATETIME()
        WHERE id = ? AND is_active = 1
    """, [staff_id, scenario_id])

    if not affected:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")

    logger.info("Simulacion ELIMINADA (soft): scenario=%s by=%s", scenario_id, current_user.get("full_name"))
    return {"message": "Escenario eliminado", "scenario_id": scenario_id}

@router.post("/{scenario_id}/compare")
@catch_api_errors
def compare_scenario(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Compara un escenario de simulacion contra datos reales de produccion.

    Calcula deltas en horas, costes, stock y componentes,
    y guarda deltas en scenario_results.
    """
    # RLS: company_id filter for real-data SELECTs
    rls_sql, rls_params = rls_company_filter(current_user, "")

    scenario = db.execute_query(
        "SELECT id, scenario_name FROM dome_core.simulation_scenarios WHERE id = ? AND is_active = 1",
        [scenario_id],
    )
    if not scenario:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")

    metrics = []

    # Delta horas estimadas
    wo_hours = db.execute_query("""
        SELECT SUM(CAST(estimated_hours AS FLOAT)) AS sim_hours
        FROM dome_core.shadow_work_orders WHERE scenario_id = ?
    """, [scenario_id])
    real_hours = db.execute_query(f"""
        SELECT SUM(CAST(estimated_hours AS FLOAT)) AS real_hours
        FROM maintenance.work_orders WHERE is_active = 1 AND {rls_sql}
    """, rls_params)
    sim_h = _v(wo_hours[0].get("sim_hours")) if wo_hours else 0
    real_h = _v(real_hours[0].get("real_hours")) if real_hours else 0
    metrics.append({"metric_name": "delta_estimated_hours", "metric_value": sim_h - real_h, "metric_unit": "hours"})

    # Delta costes
    wo_cost = db.execute_query("""
        SELECT SUM(CAST(actual_cost AS FLOAT)) AS sim_cost
        FROM dome_core.shadow_work_orders WHERE scenario_id = ?
    """, [scenario_id])
    real_cost = db.execute_query(f"""
        SELECT SUM(CAST(actual_cost AS FLOAT)) AS real_cost
        FROM maintenance.work_orders WHERE is_active = 1 AND {rls_sql}
    """, rls_params)
    sim_c = _v(wo_cost[0].get("sim_cost")) if wo_cost else 0
    real_c = _v(real_cost[0].get("real_cost")) if real_cost else 0
    metrics.append({"metric_name": "delta_actual_cost", "metric_value": sim_c - real_c, "metric_unit": "EUR"})

    # Delta stock bajo minimo
    stock_below = db.execute_query("""
        SELECT SUM(CASE WHEN current_quantity < minimum_quantity THEN 1 ELSE 0 END) AS below
        FROM dome_core.shadow_stock_levels WHERE scenario_id = ?
    """, [scenario_id])
    real_below = db.execute_query(f"""
        SELECT SUM(CASE WHEN current_quantity < minimum_quantity THEN 1 ELSE 0 END) AS below
        FROM maintenance.stock_levels WHERE is_active = 1 AND {rls_sql}
    """, rls_params)
    sim_b = _v(stock_below[0].get("below")) if stock_below else 0
    real_b = _v(real_below[0].get("below")) if real_below else 0
    metrics.append({"metric_name": "delta_stock_below_min", "metric_value": sim_b - real_b, "metric_unit": "items"})

    # Delta golpes componentes
    comp_strokes = db.execute_query("""
        SELECT SUM(CAST(ISNULL(current_strokes, 0) AS BIGINT)) AS strokes
        FROM dome_core.shadow_component_instances WHERE scenario_id = ?
    """, [scenario_id])
    real_strokes = db.execute_query(f"""
        SELECT SUM(CAST(ISNULL(current_strokes, 0) AS BIGINT)) AS strokes
        FROM engineering.component_instances WHERE is_active = 1 AND {rls_sql}
    """, rls_params)
    sim_s = _v(comp_strokes[0].get("strokes")) if comp_strokes else 0
    real_s = _v(real_strokes[0].get("strokes")) if real_strokes else 0
    metrics.append({"metric_name": "delta_component_strokes", "metric_value": sim_s - real_s, "metric_unit": "strokes"})

    # Guardar resultados — bulk INSERT via OPENJSON (1 query vs N)
    import json as _json
    db.execute_non_query(
        "DELETE FROM dome_core.scenario_results WHERE scenario_id = ?",
        [scenario_id],
    )
    metrics_json = _json.dumps([
        {"metric_name": m["metric_name"], "metric_value": m["metric_value"], "metric_unit": m["metric_unit"]}
        for m in metrics
    ])
    db.execute_non_query("""
        INSERT INTO dome_core.scenario_results
            (scenario_id, metric_name, metric_value, metric_unit,
             comparison_date, created_by)
        SELECT CAST(? AS UNIQUEIDENTIFIER), j.metric_name, j.metric_value, j.metric_unit,
               SYSDATETIME(), ?
        FROM OPENJSON(?) WITH (
            metric_name  NVARCHAR(100) '$.metric_name',
            metric_value FLOAT         '$.metric_value',
            metric_unit  NVARCHAR(50)  '$.metric_unit'
        ) j
    """, [scenario_id, current_user["staff_id"], metrics_json])

    return {
        "scenario_id": scenario_id,
        "scenario_name": scenario[0]["scenario_name"],
        "metrics": metrics,
    }

@router.get("/{scenario_id}/impact")
@catch_api_errors
def calculate_impact(
    scenario_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Calcula impacto en 5 ejes: produccion, coste, plazo, personal, calidad.

    Retorna un analisis cuantitativo basado en los datos shadow vs reales.
    """
    scenario = db.execute_query(
        "SELECT id, scenario_name FROM dome_core.simulation_scenarios WHERE id = ? AND is_active = 1",
        [scenario_id],
    )
    if not scenario:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")

    impact = {}

    # 1. PRODUCCION — OFs y piezas
    try:
        sim_prod = db.execute_query(f"""
            SELECT COUNT(*) AS total_wos,
                   SUM(CASE WHEN status IN ('COMPLETADA','completed') THEN 1 ELSE 0 END) AS completed,
                   SUM(CAST(ISNULL(estimated_hours, 0) AS FLOAT)) AS hours
            FROM dome_core.shadow_work_orders WHERE scenario_id = ?
            AND {rls_sql}
        """, [scenario_id] + rls_params)
        real_prod = db.execute_query(f"""
            SELECT COUNT(*) AS total_wos,
                   SUM(CASE WHEN status IN ('COMPLETADA','completed') THEN 1 ELSE 0 END) AS completed,
                   SUM(CAST(ISNULL(estimated_hours, 0) AS FLOAT)) AS hours
            FROM maintenance.work_orders WHERE is_active = 1
            AND {rls_sql}
        """, rls_params)
        sp = sim_prod[0] if sim_prod else {}
        rp = real_prod[0] if real_prod else {}
        impact["produccion"] = {
            "sim_wos": _v(sp.get("total_wos")),
            "real_wos": _v(rp.get("total_wos")),
            "sim_hours": round(_v(sp.get("hours")), 1),
            "real_hours": round(_v(rp.get("hours")), 1),
            "delta_hours": round(_v(sp.get("hours")) - _v(rp.get("hours")), 1),
            "pct_change": round(
                ((_v(sp.get("hours")) - _v(rp.get("hours"))) / max(_v(rp.get("hours")), 1)) * 100, 1
            ),
        }
    except (KeyError, IndexError) as data_err:
        logger.debug("Simulation impacto produccion: key/index error: %s", data_err)
        impact["produccion"] = {"error": "Error interno", "code": "DATA_KEY_MISSING"}
    except (ValueError, TypeError) as type_err:
        logger.debug("Simulation impacto produccion: type error: %s", type_err)
        impact["produccion"] = {"error": "Error interno", "code": "DATA_TYPE_INVALID"}
    except Exception:
        logger.exception("Error calculando impacto produccion para escenario %s", scenario_id)
        impact["produccion"] = {"error": "Error interno", "code": "PRODUCTION_IMPACT_UNEXPECTED"}

    # 2. COSTE
    try:
        sim_cost = db.execute_query(f"""
            SELECT SUM(CAST(ISNULL(actual_cost, 0) AS FLOAT)) AS total_cost,
                   SUM(CAST(ISNULL(estimated_cost, 0) AS FLOAT)) AS est_cost
            FROM dome_core.shadow_work_orders WHERE scenario_id = ?
            AND {rls_sql}
        """, [scenario_id] + rls_params)
        real_cost = db.execute_query(f"""
            SELECT SUM(CAST(ISNULL(actual_cost, 0) AS FLOAT)) AS total_cost,
                   SUM(CAST(ISNULL(estimated_cost, 0) AS FLOAT)) AS est_cost
            FROM maintenance.work_orders WHERE is_active = 1
            AND {rls_sql}
        """, rls_params)
        sc = sim_cost[0] if sim_cost else {}
        rc = real_cost[0] if real_cost else {}
        impact["coste"] = {
            "sim_cost_eur": round(_v(sc.get("total_cost")), 2),
            "real_cost_eur": round(_v(rc.get("total_cost")), 2),
            "delta_eur": round(_v(sc.get("total_cost")) - _v(rc.get("total_cost")), 2),
            "pct_change": round(
                ((_v(sc.get("total_cost")) - _v(rc.get("total_cost"))) / max(_v(rc.get("total_cost")), 1)) * 100, 1
            ),
        }
    except (KeyError, IndexError) as data_err:
        logger.debug("Simulation impacto coste: key/index error: %s", data_err)
        impact["coste"] = {"error": "Error interno", "code": "DATA_KEY_MISSING"}
    except (ValueError, TypeError) as type_err:
        logger.debug("Simulation impacto coste: type error: %s", type_err)
        impact["coste"] = {"error": "Error interno", "code": "DATA_TYPE_INVALID"}
    except Exception:
        logger.exception("Error calculando impacto coste")
        impact["coste"] = {"error": "Error interno", "code": "COST_IMPACT_UNEXPECTED"}

    # 3. PLAZO — basado en horas pendientes
    try:
        sim_pending = db.execute_query(f"""
            SELECT SUM(CAST(ISNULL(estimated_hours, 0) AS FLOAT)) AS pending_hours
            FROM dome_core.shadow_work_orders
            WHERE scenario_id = ? AND status NOT IN ('COMPLETADA','completed')
            AND {rls_sql}
        """, [scenario_id] + rls_params)
        real_pending = db.execute_query(f"""
            SELECT SUM(CAST(ISNULL(estimated_hours, 0) AS FLOAT)) AS pending_hours
            FROM maintenance.work_orders
            WHERE is_active = 1 AND status NOT IN ('COMPLETADA','completed')
            AND {rls_sql}
        """, rls_params)
        sp_h = _v(sim_pending[0].get("pending_hours")) if sim_pending else 0
        rp_h = _v(real_pending[0].get("pending_hours")) if real_pending else 0
        impact["plazo"] = {
            "sim_pending_hours": round(sp_h, 1),
            "real_pending_hours": round(rp_h, 1),
            "delta_hours": round(sp_h - rp_h, 1),
            "estimated_extra_days": round((sp_h - rp_h) / 8, 1) if sp_h > rp_h else 0,
        }
    except (KeyError, IndexError) as data_err:
        logger.debug("Simulation impacto plazo: key/index error: %s", data_err)
        impact["plazo"] = {"error": "Error interno", "code": "DATA_KEY_MISSING"}
    except (ValueError, TypeError) as type_err:
        logger.debug("Simulation impacto plazo: type error: %s", type_err)
        impact["plazo"] = {"error": "Error interno", "code": "DATA_TYPE_INVALID"}
    except Exception:
        logger.exception("Error calculando impacto plazo")
        impact["plazo"] = {"error": "Error interno", "code": "PLAZO_IMPACT_UNEXPECTED"}

    # 4. PERSONAL — impacto en horas-hombre
    try:
        staff_count = db.execute_scalar(f"""
            SELECT COUNT(*) FROM box00_adn.staff WHERE is_active = 1
            AND {rls_sql}
        """, rls_params)
        delta_hours = impact.get("produccion", {}).get("delta_hours", 0)
        impact["personal"] = {
            "staff_activo": staff_count or 0,
            "horas_extra_necesarias": max(0, round(delta_hours, 1)) if isinstance(delta_hours, (int, float)) else 0,
            "fte_adicionales": round(max(0, delta_hours) / 1720, 2) if isinstance(delta_hours, (int, float)) else 0,
        }
    except (KeyError, IndexError, TypeError) as err:
        logger.debug("Simulation impacto personal: error: %s", err)
        impact["personal"] = {"error": "Error interno", "code": "DATA_PERSONAL_INVALID"}
    except Exception:
        logger.exception("Error calculando impacto personal")
        impact["personal"] = {"error": "Error interno", "code": "PERSONAL_IMPACT_UNEXPECTED"}

    # 5. CALIDAD — impacto en stock bajo minimo y componentes
    try:
        sim_below = db.execute_scalar(f"""
            SELECT COUNT(*) FROM dome_core.shadow_stock_levels
            WHERE scenario_id = ? AND current_quantity < minimum_quantity
            AND {rls_sql}
        """, [scenario_id] + rls_params)
        real_below = db.execute_scalar(f"""
            SELECT COUNT(*) FROM maintenance.stock_levels
            WHERE is_active = 1 AND current_quantity < minimum_quantity
            AND {rls_sql}
        """, rls_params)
        impact["calidad"] = {
            "sim_stock_below_min": sim_below or 0,
            "real_stock_below_min": real_below or 0,
            "delta_risk_items": (sim_below or 0) - (real_below or 0),
        }
    except (KeyError, IndexError) as data_err:
        logger.debug("Simulation impacto calidad: key/index error: %s", data_err)
        impact["calidad"] = {"error": "Error interno", "code": "DATA_KEY_MISSING"}
    except (ValueError, TypeError) as type_err:
        logger.debug("Simulation impacto calidad: type error: %s", type_err)
        impact["calidad"] = {"error": "Error interno", "code": "DATA_TYPE_INVALID"}
    except Exception:
        logger.exception("Error calculando impacto calidad")
        impact["calidad"] = {"error": "Error interno", "code": "CALIDAD_IMPACT_UNEXPECTED"}

    return {
        "scenario_id": scenario_id,
        "scenario_name": scenario[0]["scenario_name"],
        "impact_5_axes": impact,
    }

@router.post("/{scenario_id}/clone")
@catch_api_errors
def clone_simulation(
    scenario_id: str,
    data: ScenarioClone,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Clona un escenario existente con todos sus datos shadow."""
    staff_id = current_user["staff_id"]

    # Verificar origen
    source = db.execute_query(
        "SELECT id, scenario_name, company_id FROM dome_core.simulation_scenarios WHERE id = ? AND is_active = 1",
        [scenario_id],
    )
    if not source:
        raise HTTPException(status_code=404, detail="Escenario origen no encontrado")

    company_id = source[0]["company_id"]

    with db.connection() as conn:
        cur = conn.cursor()
        try:
            # Crear nuevo escenario
            cur.execute("""
                INSERT INTO dome_core.simulation_scenarios
                    (scenario_name, description, created_by_staff, status, company_id, created_by)
                VALUES (?, ?, ?, 'active', ?, ?)
                SELECT SCOPE_IDENTITY()
            """, [data.new_name, data.description or f"Clon de {source[0]['scenario_name']}", staff_id, company_id, staff_id])
            row = cur.fetchone()
            new_id = str(row[0])

            # Copiar shadow WOs
            cur.execute("""
                INSERT INTO dome_core.shadow_work_orders
                    (scenario_id, source_wo_id, company_id, wo_number, die_id,
                     estimated_hours, actual_hours, estimated_cost, actual_cost, status, priority, sim_notes)
                SELECT ?, source_wo_id, company_id, wo_number, die_id,
                       estimated_hours, actual_hours, estimated_cost, actual_cost, status, priority, sim_notes
                FROM dome_core.shadow_work_orders WHERE scenario_id = ?
            """, [new_id, scenario_id])
            wo_count = cur.rowcount

            # Copiar shadow stock
            cur.execute("""
                INSERT INTO dome_core.shadow_stock_levels
                    (scenario_id, source_stock_id, company_id, component_type_id,
                     current_quantity, minimum_quantity, reorder_point, unit_cost, sim_notes)
                SELECT ?, source_stock_id, company_id, component_type_id,
                       current_quantity, minimum_quantity, reorder_point, unit_cost, sim_notes
                FROM dome_core.shadow_stock_levels WHERE scenario_id = ?
            """, [new_id, scenario_id])
            stock_count = cur.rowcount

            # Copiar shadow components
            cur.execute("""
                INSERT INTO dome_core.shadow_component_instances
                    (scenario_id, source_instance_id, company_id, component_type_id,
                     die_id, status, current_strokes, max_strokes, position_in_die)
                SELECT ?, source_instance_id, company_id, component_type_id,
                       die_id, status, current_strokes, max_strokes, position_in_die
                FROM dome_core.shadow_component_instances WHERE scenario_id = ?
            """, [new_id, scenario_id])
            ci_count = cur.rowcount

        finally:
            cur.close()

    logger.info(
        "Escenario CLONADO: '%s' -> '%s' (id=%s): %d WOs, %d stock, %d comp",
        source[0]["scenario_name"], data.new_name, new_id, wo_count, stock_count, ci_count,
    )

    return {
        "source_id": scenario_id,
        "new_scenario_id": new_id,
        "new_name": data.new_name,
        "wo_count": wo_count,
        "stock_count": stock_count,
        "component_count": ci_count,
        "message": "Escenario clonado con todos los datos shadow",
    }

@router.post("/{scenario_id}/ask-ai")
@catch_api_errors
async def simulation_ask_ai(
    scenario_id: str,
    data: ScenarioAskAI,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Consulta a la IA 32B sobre un escenario de simulacion con datos REALES de la BD.

    Proceso:
    1. Obtiene metricas shadow del escenario
    2. Detecta keywords en la pregunta y recopila datos reales relevantes (9 topic groups)
    3. Envia contexto enriquecido al 32B para analisis con numeros concretos
    """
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

    # ── 3. Recopilar datos REALES de la BD segun keywords de la pregunta (9 topic groups) ──
    q_lower = data.question.lower()
    real_context = {}

    # --- GROUP 1: Produccion / Capacidad / Pedidos ---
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
        except (KeyError, IndexError, ValueError):
            logger.debug("Simulation context gather (produccion): data structure error")
        except Exception:
            logger.exception("Simulation context gather (produccion): unexpected error")

    # --- GROUP 2: Troqueles / Rotura / Recambios ---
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
        except (KeyError, IndexError, ValueError):
            logger.debug("Simulation context gather (troqueles): data structure error")
        except Exception:
            logger.exception("Simulation context gather (troqueles): unexpected error")

    # --- GROUP 3: Proveedores / Material / Coste / Precio ---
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
        except (KeyError, IndexError, ValueError):
            logger.debug("Simulation context gather (costes): data structure error")
        except Exception:
            logger.exception("Simulation context gather (costes): unexpected error")

    # --- GROUP 4: Operarios / RRHH / Contratacion ---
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
                FROM production.operator_machine_sessions
                WHERE is_active = 1
                GROUP BY operator_id HAVING COUNT(*) > 1
            """)
            real_context['rrhh']['operarios_multi_maquina'] = len(multi_machine) if multi_machine else 0
        except (KeyError, IndexError, ValueError, TypeError):
            logger.debug("Simulation context gather (rrhh): data structure error")
        except Exception:
            logger.exception("Simulation context gather (rrhh): unexpected error")

    # --- GROUP 5: OEE / Mejora / Kaizen ---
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
        except (KeyError, IndexError, ValueError):
            logger.debug("Simulation context gather (oee): data structure error")
        except Exception:
            logger.exception("Simulation context gather (oee): unexpected error")

    # --- GROUP 6: Inversion / Compra / Prensa / ROI ---
    if any(kw in q_lower for kw in ['compra', 'inversion', 'roi', 'prensa', 'amortiz']):
        try:
            real_context['inversiones'] = {}
            presses = db.execute_query("""
                SELECT m.name, m.machine_category, ms.tonnage,
                       m.status, m.location
                FROM master.machines m
                LEFT JOIN master.v_machine_specs ms ON ms.machine_id = m.id AND ms.spec_key = 'tonnage'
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
        except (KeyError, IndexError, ValueError):
            logger.debug("Simulation context gather (inversiones): data structure error")
        except Exception:
            logger.exception("Simulation context gather (inversiones): unexpected error")

    # --- GROUP 7: Calidad / CMM / Inspeccion ---
    if any(kw in q_lower for kw in ['calidad', 'cmm', 'inspeccion', 'dimensional', 'scrap', 'rechazo']):
        try:
            real_context['calidad'] = {}
            quality = db.execute_query("""
                SELECT COUNT(*) AS inspecciones_mes,
                       SUM(CASE WHEN result = 'rechazado' THEN 1 ELSE 0 END) AS no_conformes
                FROM quality.aql_inspections
                WHERE inspected_at > DATEADD(MONTH, -1, GETDATE())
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
        except (KeyError, IndexError, ValueError):
            logger.debug("Simulation context gather (calidad): data structure error")
        except Exception:
            logger.exception("Simulation context gather (calidad): unexpected error")

    # --- GROUP 8: Subcontratacion / TT / Retraso ---
    if any(kw in q_lower for kw in ['subcontrat', 'tratamiento', 'tt', 'retraso', 'externo']):
        try:
            real_context['subcontratacion'] = {}
            subcontracts = db.execute_query("""
                SELECT COUNT(*) AS total,
                       SUM(CASE WHEN status IN ('sent','in_progress') THEN 1 ELSE 0 END) AS en_curso,
                       SUM(CASE WHEN delivery_date_confirmed < GETDATE() AND status NOT IN ('completed','cancelled') THEN 1 ELSE 0 END) AS retrasadas
                FROM procurement.subcontract_orders WHERE is_active = 1
            """)
            if subcontracts:
                real_context['subcontratacion']['estado'] = subcontracts[0]
        except (KeyError, IndexError, ValueError):
            logger.debug("Simulation context gather (subcontratacion): data structure error")
        except Exception:
            logger.exception("Simulation context gather (subcontratacion): unexpected error")

    # --- GROUP 9: Clientes / Comercial ---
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
        except (KeyError, IndexError, ValueError):
            logger.debug("Simulation context gather (comercial): data structure error")
        except Exception:
            logger.exception("Simulation context gather (comercial): unexpected error")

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
7. Estructura la respuesta: Situacion Actual -> Impacto Simulado -> Alternativas -> Recomendacion.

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
    except httpx.TimeoutException:
        error_msg = "Timeout al esperar respuesta de la IA (180s)"
    except (httpx.ConnectError, httpx.HTTPError):
        error_msg = "Error de conexión o HTTP al consultar IA"
        logger.debug("Simulation ask-ai HTTP error")
    except (ValueError, KeyError):
        error_msg = "Error al procesar respuesta de la IA"
        logger.debug("Simulation ask-ai response parse error")
    except Exception:
        error_msg = "Error inesperado al consultar IA"
        logger.exception("Simulation ask-ai unexpected error")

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

# ── Shadow Data Update Endpoints ──────────────────────────────────────────

@router.put("/{scenario_id}/work-orders")
@catch_api_errors
def update_simulation_wo(
    scenario_id: str,
    data: ScenarioWOUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Modifica una WO shadow dentro de un escenario what-if."""
    check = db.execute_scalar(
        "SELECT COUNT(*) FROM dome_core.simulation_scenarios WHERE id = ? AND status = 'active'",
        [scenario_id],
    )
    if not check:
        raise HTTPException(status_code=404, detail="Escenario no encontrado o cerrado")

    sets = []
    params = []
    for field_name, col in [
        ("estimated_hours", "estimated_hours"), ("actual_hours", "actual_hours"),
        ("estimated_cost", "estimated_cost"), ("actual_cost", "actual_cost"),
        ("status", "status"), ("priority", "priority"), ("sim_notes", "sim_notes"),
    ]:
        val = getattr(data, field_name, None)
        if val is not None:
            sets.append(f"{col} = ?")
            params.append(val)

    if not sets:
        raise HTTPException(status_code=400, detail="Nada que modificar")

    params.extend([data.shadow_wo_id, scenario_id])
    affected = db.execute_non_query(
        f"UPDATE dome_core.shadow_work_orders SET {', '.join(sets)} WHERE id = ? AND scenario_id = ?",
        params,
    )
    if not affected:
        raise HTTPException(status_code=404, detail="WO shadow no encontrada en este escenario")

    return {"updated": True, "shadow_wo_id": data.shadow_wo_id}

@router.put("/{scenario_id}/stock")
@catch_api_errors
def update_simulation_stock(
    scenario_id: str,
    data: ScenarioStockUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Modifica stock shadow dentro de un escenario what-if."""
    check = db.execute_scalar(
        "SELECT COUNT(*) FROM dome_core.simulation_scenarios WHERE id = ? AND status = 'active'",
        [scenario_id],
    )
    if not check:
        raise HTTPException(status_code=404, detail="Escenario no encontrado o cerrado")

    sets = []
    params = []
    for field_name, col in [
        ("current_quantity", "current_quantity"), ("minimum_quantity", "minimum_quantity"),
        ("reorder_point", "reorder_point"), ("unit_cost", "unit_cost"),
        ("sim_notes", "sim_notes"),
    ]:
        val = getattr(data, field_name, None)
        if val is not None:
            sets.append(f"{col} = ?")
            params.append(val)

    if not sets:
        raise HTTPException(status_code=400, detail="Nada que modificar")

    params.extend([data.shadow_stock_id, scenario_id])
    affected = db.execute_non_query(
        f"UPDATE dome_core.shadow_stock_levels SET {', '.join(sets)} WHERE id = ? AND scenario_id = ?",
        params,
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Stock shadow no encontrado en este escenario")

    return {"updated": True, "shadow_stock_id": data.shadow_stock_id}


# ─── SimPy Discrete-Event Simulation ─────────────────────────


class SimPyParams(BaseModel):
    simulation_hours: float = Field(168.0, description="Horas a simular (168 = 1 semana)")
    seed: int = Field(42, description="Semilla para reproducibilidad")
    machine_ids: Optional[List[str]] = Field(None, description="IDs de maquinas a simular (None = todas)")
    include_timeline: bool = Field(True, description="Incluir timeline de eventos")


@router.post("/{scenario_id}/simulate")
@catch_api_errors
async def run_simpy_simulation(
    scenario_id: str,
    params: SimPyParams,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """
    Ejecuta simulacion de eventos discretos con SimPy v2.0 — 46 Expertos.
    Simula: produccion, SMED, averias Weibull, afilados, SPC/Cpk, Western Electric,
    operarios ILUO/fatiga, energia/CO2, costes/pieza, recambios, subcontratacion,
    5S, condiciones ambientales, mantenimiento predictivo.
    """
    # Verificar escenario existe
    scenario = db.execute_query(
        "SELECT id, scenario_name, company_id FROM dome_core.simulation_scenarios "
        "WHERE id = ? AND is_active = 1", [scenario_id]
    )
    if not scenario:
        raise HTTPException(status_code=404, detail="Escenario no encontrado")

    company_id = scenario[0].get("company_id", 20)

    # ── Maquinas con specs extendidas ──
    machine_filter = ""
    machine_params = [company_id]
    if params.machine_ids:
        placeholders = ",".join(["?" for _ in params.machine_ids])
        machine_filter = f" AND m.id IN ({placeholders})"
        machine_params.extend(params.machine_ids)

    machines_raw = db.execute_query(
        f"""SELECT m.id AS machine_id, m.name, m.max_press_force_tons,
               COALESCE(m.strokes_per_minute, 30) AS strokes_per_minute,
               COALESCE(m.mtbf_hours, 200) AS mtbf_hours,
               COALESCE(m.mttr_hours, 4) AS mttr_hours,
               COALESCE(m.machine_rate_eur_hour, 80) AS cost_per_hour_eur,
               COALESCE(m.target_oee_pct, 85) AS target_oee_pct,
               m.machine_category
        FROM master.machines m
        WHERE m.is_active = 1 AND m.company_id = ?
          AND m.max_press_force_tons IS NOT NULL
          AND m.max_press_force_tons > 0
          {machine_filter}
        ORDER BY m.max_press_force_tons""",
        machine_params
    )

    if not machines_raw:
        raise HTTPException(status_code=400, detail="No hay maquinas con datos de fuerza configurados")

    machines = [{
        'machine_id': str(m['machine_id']),
        'name': m['name'],
        'max_force_tons': float(m.get('max_press_force_tons', 100)),
        'strokes_per_minute': float(m.get('strokes_per_minute', 30)),
        'mtbf_hours': float(m.get('mtbf_hours', 200)),
        'mttr_hours': float(m.get('mttr_hours', 4)),
        'cost_per_hour_eur': float(m.get('cost_per_hour_eur', 80)),
        'target_oee_pct': float(m.get('target_oee_pct', 85)),
        'has_servo': 'servo' in str(m.get('machine_category', '')).lower(),
    } for m in machines_raw]

    # ── Troqueles con desgaste y longitud ──
    dies_raw = db.execute_query(
        """SELECT d.id AS die_id, d.die_number,
               COALESCE(d.press_force_tons, 50) AS press_force_tons,
               COALESCE(d.max_strokes, 50000) AS max_strokes,
               COALESCE(d.current_strokes, 0) AS current_strokes,
               COALESCE(d.regrind_count, 0) AS regrind_count,
               COALESCE(d.max_regrinds, 8) AS max_regrinds,
               d.num_stages
        FROM engineering.dies d
        WHERE d.is_active = 1 AND d.company_id = ?""",
        [company_id]
    )

    dies = [{
        'die_id': str(d['die_id']),
        'die_number': d['die_number'],
        'press_force_tons': float(d.get('press_force_tons', 50)),
        'max_strokes': int(d.get('max_strokes', 50000)),
        'current_strokes': int(d.get('current_strokes', 0)),
        'regrind_count': int(d.get('regrind_count', 0)),
        'max_regrinds': int(d.get('max_regrinds', 8)),
        'num_stages': int(d.get('num_stages', 4) or 4),
    } for d in dies_raw]

    if not dies:
        raise HTTPException(status_code=400, detail="No hay troqueles activos para simular")

    # ── Operarios con ILUO y CHR ──
    operators_raw = db.execute_query(
        """SELECT s.id AS operator_id, s.full_name AS name,
               COALESCE(iq.level, 'I') AS iluo_level,
               COALESCE(sg.group_code, 'GP4') AS salary_group
        FROM box00_adn.staff s
        LEFT JOIN rrhh.iluo_qualifications iq ON iq.staff_id = s.id AND iq.is_active = 1
        LEFT JOIN rrhh.salary_groups sg ON sg.id = s.salary_group_id
        WHERE s.is_active = 1 AND s.company_id = ?
        ORDER BY s.full_name""",
        [company_id]
    )
    operators = [{
        'operator_id': str(o['operator_id']),
        'name': o['name'] or f"Operario",
        'iluo_level': o.get('iluo_level', 'I') or 'I',
        'salary_group': o.get('salary_group', 'GP4') or 'GP4',
    } for o in operators_raw[:10]] if operators_raw else None  # Max 10 para rendimiento

    # ── Recambios con stock ──
    spares_raw = db.execute_query(
        """SELECT TOP 20 sp.id AS part_id, sp.spare_code AS name,
               CAST(sp.die_id AS VARCHAR(36)) AS die_id,
               COALESCE(sl.current_quantity, 0) AS current_stock,
               COALESCE(sm.minimum_qty, 2) AS min_stock,
               COALESCE(sm.reorder_point, 3) AS reorder_point,
               COALESCE(sp.fabrication_cost_eur, sp.purchase_cost_eur, 150) AS unit_cost_eur,
               COALESCE(sm.lead_time_days, 15) AS lead_time_days,
               sp.is_critical
        FROM maintenance.spare_part_inventory sp
        LEFT JOIN maintenance.stock_levels sl ON sl.component_def_id = sp.component_def_id
        LEFT JOIN maintenance.spare_part_minimum_stock sm ON sm.spare_part_id = sp.id
        WHERE sp.company_id = ?""",
        [company_id]
    )
    spare_parts = [{
        'part_id': str(s['part_id']),
        'name': s.get('name', 'Recambio') or 'Recambio',
        'die_id': str(s['die_id']) if s.get('die_id') else dies[0]['die_id'],
        'current_stock': int(s.get('current_stock', 3)),
        'min_stock': int(s.get('min_stock', 2)),
        'reorder_point': int(s.get('reorder_point', 3)),
        'unit_cost_eur': float(s.get('unit_cost_eur', 150)),
        'lead_time_days': float(s.get('lead_time_days', 15)),
        'is_critical': bool(s.get('is_critical', True)),
    } for s in spares_raw] if spares_raw else None

    # ── OFs pendientes (shadow o reales) ──
    orders_raw = db.execute_query(
        """SELECT wo.id AS order_id, wo.die_id, wo.estimated_hours,
               COALESCE(wo.priority, 'medium') AS priority
        FROM dome_core.shadow_work_orders wo
        WHERE wo.scenario_id = ? AND wo.status IN ('open', 'in_progress')""",
        [scenario_id]
    )

    if not orders_raw:
        orders_raw = db.execute_query(
            """SELECT wo.id AS order_id, wo.die_id, wo.estimated_hours,
                   COALESCE(wo.priority, 'medium') AS priority
            FROM maintenance.work_orders wo
            WHERE wo.is_active = 1 AND wo.company_id = ?
              AND wo.status IN ('open', 'in_progress')""",
            [company_id]
        )

    priority_map = {'critical': 1, 'high': 2, 'medium': 3, 'low': 4}
    orders = [{
        'order_id': str(o['order_id']),
        'die_id': str(o['die_id']) if o.get('die_id') else dies[0]['die_id'],
        'quantity': int(float(o.get('estimated_hours', 4)) * 30 * 60),
        'due_date_hours': params.simulation_hours * 0.8,
        'priority': priority_map.get(o.get('priority', 'medium'), 3),
    } for o in orders_raw if o.get('die_id')]

    if not orders:
        for i, die in enumerate(dies[:5]):
            orders.append({
                'order_id': f'synthetic-{i}',
                'die_id': die['die_id'],
                'quantity': 5000,
                'due_date_hours': params.simulation_hours * 0.8,
                'priority': 3,
            })

    # ── Ejecutar SimPy v2.0 — 46 Expertos ──
    try:
        from app.services.simpy_engine import run_production_simulation
        results = run_production_simulation(
            machines=machines,
            dies=dies,
            orders=orders,
            operators=operators,
            spare_parts=spare_parts,
            simulation_hours=params.simulation_hours,
            seed=params.seed,
        )
    except ImportError:
        logger.error("SimPy engine import not available")
        raise HTTPException(status_code=500, detail="Motor de simulacion no disponible")
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("SimPy invalid input data")
        raise HTTPException(status_code=400, detail="Parametros de simulacion invalidos")
    except Exception:
        logger.exception("SimPy engine unexpected error")
        raise HTTPException(status_code=500, detail="Error inesperado en simulacion")

    if not params.include_timeline:
        results.pop('timeline', None)

    return {
        "scenario_id": scenario_id,
        "scenario_name": scenario[0].get("scenario_name", ""),
        "simulation_params": {
            "hours": params.simulation_hours,
            "seed": params.seed,
            "machines_count": len(machines),
            "dies_count": len(dies),
            "orders_count": len(orders),
            "operators_count": len(operators) if operators else 0,
            "spare_parts_count": len(spare_parts) if spare_parts else 0,
        },
        "results": results,
    }
