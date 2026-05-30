"""Rutas API para los 10 Motores de Cálculo — PaverBD Migración 152
Consenso 46 Expertos: excelencia total en automatización de cálculos.

Endpoints:
  GET  /engines                           — Dashboard motores (v_engine_dashboard)
  GET  /engines/{code}                    — Detalle motor
  GET  /engines/{code}/log                — Log ejecuciones motor
  GET  /engines/dependencies/dag          — Grafo DAG dependencias
  POST /engines/{code}/execute            — Ejecutar motor manualmente
  GET  /engines/tco/{die_id}              — TCO troquel completo
  GET  /engines/oee-per-die               — OEE por troquel
  GET  /engines/oee-per-die/{die_id}      — OEE detalle un troquel
  GET  /engines/budget-reconciliation     — Conciliación presupuesto
  GET  /engines/wear-prediction           — Predicción desgaste no lineal
  GET  /engines/wear-prediction/{die_id}  — Desgaste un troquel
  POST /engines/cpk-evaluate              — Ejecutar Cpk Rolling + WE rules
  POST /engines/autolearn                 — Ejecutar Auto-Learning rate factors
  POST /engines/predictive-reorder        — Ejecutar reaprovisionamiento predictivo
  POST /engines/tonnage-gate              — Verificar gate tonelaje
  GET  /engines/pipelines                 — Lista pipelines
  POST /engines/pipelines/{code}/execute  — Ejecutar pipeline
  GET  /engines/pipelines/{code}/log      — Log ejecuciones pipeline
  GET  /engines/wear-params               — Parámetros modelo desgaste
  PUT  /engines/wear-params/{id}          — Actualizar parámetros desgaste
"""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler import handle_api_error

logger = logging.getLogger(__name__)

router = APIRouter()

# SECURITY: Whitelist of allowed stored procedures and views that can be executed dynamically.
# eng['primary_object'] comes from the database (dome_core.calculation_engines table) but
# could be tampered with if an attacker gains DB write access. Defense-in-depth.
import re as _re_calc
from app.api.error_handler_fixed import catch_api_errors
_ALLOWED_ENGINE_OBJECTS = {
    # Stored procedures (engine_type = 'stored_procedure')
    'costing.sp_autolearn_rate_factors',
    'quality.sp_cpk_rolling_evaluation',
    'telemetry.sp_record_oee_shift',
    'maintenance.sp_predictive_reorder',
    'engineering.sp_tonnage_gate_check',
    'dome_core.sp_execute_pipeline',
    'costing.sp_budget_reconciliation',
    'engineering.sp_nonlinear_wear_calc',
    # Views (engine_type = 'view')
    'costing.v_die_tco',
    'costing.v_budget_reconciliation',
    'quality.v_cpk_rolling_status',
    'telemetry.v_oee_per_die',
    'engineering.v_nonlinear_wear_prediction',
    'dome_core.v_engine_dashboard',
}
_SQL_IDENTIFIER_RE_CALC = _re_calc.compile(r'^[a-zA-Z_][a-zA-Z0-9_.]*$')

@catch_api_errors
def _validate_engine_object(name: str) -> str:
    """Validate that a primary_object name is in the allowed whitelist.
    SECURITY: Strictly rejects any name not in the whitelist. New engines
    must be added to _ALLOWED_ENGINE_OBJECTS before they can be executed."""
    if not name:
        raise ValueError("Empty engine object name")
    if name not in _ALLOWED_ENGINE_OBJECTS:
        logger.error("SECURITY: Engine object '%s' rejected — not in whitelist", name)
        raise ValueError(f"Engine object not allowed: {name!r}. Must be registered in _ALLOWED_ENGINE_OBJECTS.")
    return name


# ── Schemas ──────────────────────────────────────────────────────────────────

class TonnageGateRequest(BaseModel):
    die_id: str
    machine_id: str
    safety_margin_pct: float = Field(15.0, ge=5.0, le=50.0)


class CpkEvalRequest(BaseModel):
    window_size: int = Field(25, ge=10, le=100)
    cpk_warning: float = Field(1.33, ge=0.5, le=3.0)
    cpk_critical: float = Field(1.00, ge=0.3, le=2.0)
    auto_block: bool = True


class AutoLearnRequest(BaseModel):
    learning_rate: float = Field(0.15, ge=0.01, le=0.50)
    min_samples: int = Field(3, ge=1, le=20)
    max_adjustment_pct: float = Field(25.0, ge=5.0, le=50.0)


class PredictiveReorderRequest(BaseModel):
    horizon_days: int = Field(90, ge=7, le=365)
    safety_factor: float = Field(1.3, ge=1.0, le=3.0)


class WearParamUpdate(BaseModel):
    weibull_beta: Optional[float] = None
    weibull_eta: Optional[float] = None
    temperature_factor: Optional[float] = None
    material_hardness_factor: Optional[float] = None
    lubrication_factor: Optional[float] = None
    speed_factor: Optional[float] = None
    intervention_threshold: Optional[float] = None
    replacement_threshold: Optional[float] = None


# ══════════════════════════════════════════════════════════════════════════════
# 1. ENGINE REGISTRY & DASHBOARD
# ══════════════════════════════════════════════════════════════════════════════

# SECURITY: Whitelist of allowed domain values for engine filtering.
# 'domain' is a query param from the user; it must be validated before use in SQL.
# The value goes as @domain parameter (not interpolated), but defense-in-depth
# ensures only valid domain strings are accepted.
_ALLOWED_ENGINE_DOMAINS = {
    'tco', 'oee', 'quality', 'wear', 'budget', 'reorder', 'tonnage', 'pipeline',
    'costing', 'predictive', 'maintenance', 'production', 'sustainability',
}

@router.get("/engines")
@handle_api_error
@catch_api_errors
def list_engines(
    domain: Optional[str] = Query(None),
    active_only: bool = Query(False),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Dashboard de todos los motores de cálculo."""
    conditions = []
    params = {}
    if domain:
        # SECURITY: Validate domain against whitelist before using in query parameter
        domain_lower = domain.lower().strip()
        if domain_lower not in _ALLOWED_ENGINE_DOMAINS:
            raise HTTPException(400, f"Dominio '{domain}' no permitido. Dominios válidos: {sorted(_ALLOWED_ENGINE_DOMAINS)}")
        conditions.append("domain = @domain")
        params["domain"] = domain_lower
    if active_only:
        conditions.append("is_active = 1")
    where = " AND ".join(conditions) if conditions else "1=1"
    sql = "SELECT * FROM dome_core.v_engine_dashboard WHERE {} ORDER BY id".format(where)
    rows = db.execute_query(sql, params)
    return {"items": rows, "total": len(rows)}


@router.get("/engines/dependencies/dag")
@handle_api_error
@catch_api_errors
def get_engine_dag(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Grafo DAG de dependencias entre motores."""
    nodes = db.execute_query(
        "SELECT id, engine_code, engine_name, domain, is_active FROM dome_core.calculation_engines ORDER BY id"
    )
    edges = db.execute_query(
        """SELECT ed.upstream_id, eu.engine_code AS upstream_code,
                  ed.downstream_id, ed2.engine_code AS downstream_code,
                  ed.dependency_type, ed.is_critical
           FROM dome_core.engine_dependencies ed
           JOIN dome_core.calculation_engines eu ON eu.id = ed.upstream_id
           JOIN dome_core.calculation_engines ed2 ON ed2.id = ed.downstream_id
           ORDER BY ed.upstream_id"""
    )
    return {"nodes": nodes, "edges": edges}


@router.get("/engines/{engine_code}")
@handle_api_error
@catch_api_errors
def get_engine_detail(
    engine_code: str,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Detalle completo de un motor."""
    rows = db.execute_query(
        "SELECT * FROM dome_core.v_engine_dashboard WHERE engine_code = @code",
        {"code": engine_code}
    )
    if not rows:
        raise HTTPException(404, f"Motor '{engine_code}' no encontrado")
    return rows[0]


@router.get("/engines/{engine_code}/log")
@handle_api_error
@catch_api_errors
def get_engine_log(
    engine_code: str,
    limit: int = Query(50, ge=1, le=500),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Log de ejecuciones de un motor."""
    rows = db.execute_query(
        """SELECT TOP (@limit) el.*, ce.engine_code, ce.engine_name
           FROM dome_core.engine_execution_log el
           JOIN dome_core.calculation_engines ce ON ce.id = el.engine_id
           WHERE ce.engine_code = @code
           ORDER BY el.executed_at DESC""",
        {"code": engine_code, "limit": limit}
    )
    return {"items": rows, "total": len(rows)}


@router.post("/engines/{engine_code}/execute")
@handle_api_error
@catch_api_errors
def execute_engine_manual(
    engine_code: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Ejecutar motor manualmente (L3+). Actualiza métricas."""
    engine = db.execute_query(
        "SELECT id, engine_type, primary_object FROM dome_core.calculation_engines WHERE engine_code = @code AND is_active = 1",
        {"code": engine_code}
    )
    if not engine:
        raise HTTPException(404, f"Motor '{engine_code}' no encontrado o inactivo")

    eng = engine[0]
    result = None

    # Ejecutar según tipo
    # SECURITY: Validate primary_object against whitelist to prevent SQL injection.
    # Even though the value comes from the DB, defense-in-depth protects against
    # DB tampering or accidental malicious data in the calculation_engines table.
    if eng["engine_type"] == "stored_procedure" and eng["primary_object"]:
        try:
            safe_object = _validate_engine_object(eng["primary_object"])
            result = db.execute_query("EXEC " + safe_object)
        except ValueError as ve:
            raise HTTPException(400, f"Objeto de motor no permitido: {str(ve)}")
        except (TypeError, KeyError, IndexError) as e:
            logger.debug("Error esperado ejecutando motor (tipo data): %s", str(e))
            db.execute_non_query(
                "UPDATE dome_core.calculation_engines SET last_error = @err, updated_at = SYSUTCDATETIME() WHERE id = @id",
                {"err": "Error interno del servidor"[:500], "id": eng["id"]}
            )
            raise HTTPException(500, "Error interno ejecutando motor de cálculo")
        except Exception as e:
            logger.exception("Error inesperado ejecutando motor de calculo %s", engine_code)
            db.execute_non_query(
                "UPDATE dome_core.calculation_engines SET last_error = @err, updated_at = SYSUTCDATETIME() WHERE id = @id",
                {"err": "Error interno del servidor"[:500], "id": eng["id"]}
            )
            raise HTTPException(500, "Error interno ejecutando motor de cálculo")
    elif eng["engine_type"] == "view" and eng["primary_object"]:
        try:
            safe_object = _validate_engine_object(eng["primary_object"])
        except ValueError as ve:
            raise HTTPException(400, f"Objeto de motor no permitido: {str(ve)}")
        result = db.execute_query("SELECT TOP 20 * FROM " + safe_object)

    # Actualizar métricas
    db.execute_non_query(
        """UPDATE dome_core.calculation_engines
           SET last_execution = SYSUTCDATETIME(), execution_count = execution_count + 1,
               last_error = NULL, updated_at = SYSUTCDATETIME()
           WHERE id = @id""",
        {"id": eng["id"]}
    )

    return {"engine": engine_code, "executed": True, "result_preview": result[:10] if result else []}


# ══════════════════════════════════════════════════════════════════════════════
# 2. TCO TROQUEL (Motor 1)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/engines/tco/{die_id}")
@handle_api_error
@catch_api_errors
def get_die_tco(
    die_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """TCO completo de un troquel: mecanizado+recambios+afilados+subcontratación+paradas."""
    rows = db.execute_query(
        "SELECT * FROM costing.v_die_tco WHERE die_id = @die_id",
        {"die_id": str(die_id)}
    )
    if not rows:
        raise HTTPException(404, "Troquel no encontrado en TCO")
    return rows[0]


# ══════════════════════════════════════════════════════════════════════════════
# 3. OEE POR TROQUEL (Motor 4)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/engines/oee-per-die")
@handle_api_error
@catch_api_errors
def get_oee_per_die(
    company_id: Optional[int] = Query(None),
    min_shifts: int = Query(5, ge=1),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """OEE agregado por troquel."""
    rls_sql, rls_params = rls_company_filter(user)
    sql = "SELECT * FROM telemetry.v_oee_per_die WHERE total_shifts >= @min_shifts"
    params = {"min_shifts": min_shifts}
    if rls_sql != "1=1":
        sql += " AND " + rls_sql
        params.update(dict(zip([f"rls_param_{i}" for i in range(len(rls_params))], rls_params)))
    elif company_id:
        sql += " AND company_id = @cid"
        params["cid"] = company_id
    sql += " ORDER BY avg_oee_pct ASC"
    rows = db.execute_query(sql, params)
    return {"items": rows, "total": len(rows)}


@router.get("/engines/oee-per-die/{die_id}")
@handle_api_error
@catch_api_errors
def get_oee_die_detail(
    die_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """OEE detalle de un troquel específico."""
    rows = db.execute_query(
        "SELECT * FROM telemetry.v_oee_per_die WHERE die_id = @die_id",
        {"die_id": str(die_id)}
    )
    if not rows:
        raise HTTPException(404, "Troquel sin datos OEE")
    return rows[0]


# ══════════════════════════════════════════════════════════════════════════════
# 4. CONCILIACIÓN PRESUPUESTO (Motor 7)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/engines/budget-reconciliation")
@handle_api_error
@catch_api_errors
def get_budget_reconciliation(
    company_id: Optional[int] = Query(None),
    status: Optional[str] = Query(None, description="green/yellow/orange/red/no_budget"),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Conciliación presupuesto vs coste real por troquel."""
    # SECURITY: Whitelist of allowed budget_status values
    _ALLOWED_BUDGET_STATUSES = {'green', 'yellow', 'orange', 'red', 'no_budget'}
    rls_sql, rls_params = rls_company_filter(user)
    conditions = []
    params = {}
    if status:
        if status.lower() not in _ALLOWED_BUDGET_STATUSES:
            raise HTTPException(400, f"Estado '{status}' no permitido. Estados válidos: green, yellow, orange, red, no_budget")
        conditions.append("budget_status = @status")
        params["status"] = status.lower()
    if rls_sql != "1=1":
        conditions.append(rls_sql)
    elif company_id:
        conditions.append("company_id = @cid")
        params["cid"] = company_id
    where = " AND ".join(conditions) if conditions else "1=1"
    rows = db.execute_query(
        f"SELECT * FROM costing.v_budget_reconciliation WHERE {where} ORDER BY dev_total_pct DESC",
        params
    )
    return {"items": rows, "total": len(rows)}


# ══════════════════════════════════════════════════════════════════════════════
# 5. DESGASTE NO LINEAL (Motor 10)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/engines/wear-prediction")
@handle_api_error
@catch_api_errors
def get_wear_predictions(
    level: Optional[str] = Query(None, description="ok/caution/warning/critical"),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Predicciones de desgaste no lineal (Weibull) para todos los troqueles."""
    # SECURITY: Whitelist of allowed wear_level values
    _ALLOWED_WEAR_LEVELS = {'ok', 'caution', 'warning', 'critical'}
    conditions = []
    params = {}
    if level:
        if level.lower() not in _ALLOWED_WEAR_LEVELS:
            raise HTTPException(400, f"Nivel '{level}' no permitido. Niveles válidos: ok, caution, warning, critical")
        conditions.append("wear_level = @level")
        params["level"] = level.lower()
    where = " AND ".join(conditions) if conditions else "1=1"
    rows = db.execute_query(
        f"SELECT * FROM engineering.v_nonlinear_wear_prediction WHERE {where} ORDER BY degradation_index DESC",
        params
    )
    return {"items": rows, "total": len(rows)}


@router.get("/engines/wear-prediction/{die_id}")
@handle_api_error
@catch_api_errors
def get_wear_prediction_detail(
    die_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Predicción desgaste detallada de un troquel."""
    rows = db.execute_query(
        "SELECT * FROM engineering.v_nonlinear_wear_prediction WHERE die_id = @die_id",
        {"die_id": str(die_id)}
    )
    if not rows:
        raise HTTPException(404, "Troquel sin datos de desgaste")
    return rows[0]


@router.get("/engines/wear-params")
@handle_api_error
@catch_api_errors
def get_wear_params(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Parámetros del modelo de desgaste Weibull por categoría."""
    rows = db.execute_query(
        """SELECT id, component_category, material_type, weibull_beta, weibull_eta,
               temperature_factor, material_hardness_factor, lubrication_factor, speed_factor,
               intervention_threshold, replacement_threshold, is_active, source, created_at
        FROM engineering.wear_model_params WHERE is_active = 1 ORDER BY component_category"""
    )
    return {"items": rows, "total": len(rows)}


@router.put("/engines/wear-params/{param_id}")
@handle_api_error
@catch_api_errors
def update_wear_params(
    param_id: int,
    body: WearParamUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(4)),
):
    """Actualizar parámetros modelo Weibull (L4+)."""
    # SECURITY: Whitelist of allowed column names for dynamic UPDATE SET clauses.
    # Pydantic field names are trusted, but defense-in-depth prevents injection
    # if the model is ever modified to accept arbitrary field names.
    _ALLOWED_WEAR_FIELDS = {
        'weibull_beta', 'weibull_eta', 'temperature_factor',
        'material_hardness_factor', 'lubrication_factor', 'speed_factor',
        'intervention_threshold', 'replacement_threshold',
    }
    updates = []
    params = {"id": param_id}
    for field, value in body.dict(exclude_none=True).items():
        if field not in _ALLOWED_WEAR_FIELDS:
            raise HTTPException(400, f"Campo no permitido: {field}")
        updates.append(f"{field} = @{field}")
        params[field] = value
    if not updates:
        raise HTTPException(400, "No fields to update")
    updates.append("created_at = SYSUTCDATETIME()")  # touch
    sql = f"UPDATE engineering.wear_model_params SET {', '.join(updates)} WHERE id = @id"
    db.execute_non_query(sql, params)
    row = db.execute_query("""SELECT id, component_category, material_type, weibull_beta, weibull_eta,
               temperature_factor, material_hardness_factor, lubrication_factor, speed_factor,
               intervention_threshold, replacement_threshold, is_active, source, created_at
        FROM engineering.wear_model_params WHERE id = @id""", {"id": param_id})
    return row[0] if row else {"error": "Not found"}


# ══════════════════════════════════════════════════════════════════════════════
# 6. CPK ROLLING + WESTERN ELECTRIC (Motor 3)
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/engines/cpk-evaluate")
@handle_api_error
@catch_api_errors
def run_cpk_evaluation(
    body: CpkEvalRequest = CpkEvalRequest(),
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Ejecutar evaluación Cpk Rolling con reglas Western Electric (L3+)."""
    rows = db.execute_query(
        "EXEC quality.sp_cpk_rolling_evaluation @window_size=@ws, @cpk_warning=@cw, @cpk_critical=@cc, @auto_block=@ab",
        {"ws": body.window_size, "cw": body.cpk_warning, "cc": body.cpk_critical, "ab": 1 if body.auto_block else 0}
    )
    return {
        "results": rows,
        "total": len(rows),
        "params": {"window_size": body.window_size, "cpk_warning": body.cpk_warning, "cpk_critical": body.cpk_critical}
    }


# ══════════════════════════════════════════════════════════════════════════════
# 7. AUTO-LEARNING RATE FACTORS (Motor 2)
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/engines/autolearn")
@handle_api_error
@catch_api_errors
def run_autolearn(
    body: AutoLearnRequest = AutoLearnRequest(),
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Ejecutar auto-learning de rate factors desde OTs completadas (L3+)."""
    rows = db.execute_query(
        "EXEC costing.sp_autolearn_rate_factors @learning_rate=@lr, @min_samples=@ms, @max_adjustment_pct=@ma",
        {"lr": body.learning_rate, "ms": body.min_samples, "ma": body.max_adjustment_pct}
    )
    # Historial feedback
    feedback = db.execute_query(
        "SELECT TOP 10 * FROM costing.rate_factor_feedback ORDER BY created_at DESC"
    )
    return {"result": rows[0] if rows else {}, "recent_feedback": feedback}


# ══════════════════════════════════════════════════════════════════════════════
# 8. REAPROVISIONAMIENTO PREDICTIVO (Motor 5)
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/engines/predictive-reorder")
@handle_api_error
@catch_api_errors
def run_predictive_reorder(
    body: PredictiveReorderRequest = PredictiveReorderRequest(),
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Calcular necesidades de reaprovisionamiento predictivo (L3+)."""
    rows = db.execute_query(
        "EXEC maintenance.sp_predictive_reorder @horizon_days=@hd, @safety_factor=@sf",
        {"hd": body.horizon_days, "sf": body.safety_factor}
    )
    return {
        "items": rows,
        "total": len(rows),
        "params": {"horizon_days": body.horizon_days, "safety_factor": body.safety_factor}
    }


# ══════════════════════════════════════════════════════════════════════════════
# 9. GATE FUERZA PRENSA (Motor 6)
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/engines/tonnage-gate")
@handle_api_error
@catch_api_errors
def check_tonnage_gate(
    body: TonnageGateRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Verificar gate de tonelaje troquel→prensa."""
    # SP con OUTPUT params → usamos SELECT en vez
    rows = db.execute_query(
        """DECLARE @ok BIT, @msg NVARCHAR(500);
           EXEC engineering.sp_tonnage_gate_check
               @die_id=@did, @machine_id=@mid, @safety_margin_pct=@sm,
               @result_ok=@ok OUTPUT, @result_message=@msg OUTPUT;
           SELECT @ok AS result_ok, @msg AS result_message;""",
        {"did": body.die_id, "mid": body.machine_id, "sm": body.safety_margin_pct}
    )
    if rows:
        return rows[0]
    return {"result_ok": False, "result_message": "Error ejecutando gate check"}


# ══════════════════════════════════════════════════════════════════════════════
# 10. PIPELINES (Motor 8)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/engines/pipelines")
@handle_api_error
@catch_api_errors
def list_pipelines(
    active_only: bool = Query(True),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Lista de pipelines de decisión."""
    cond = "is_active = 1" if active_only else "1=1"
    rows = db.execute_query(
        f"""SELECT id, pipeline_code, pipeline_name, description, engine_chain, trigger_event,
               trigger_schedule, stop_on_failure, notify_on_complete, is_active,
               execution_count, last_execution, avg_total_ms, created_at
        FROM dome_core.decision_pipelines WHERE {cond} ORDER BY id"""
    )
    return {"items": rows, "total": len(rows)}


@router.post("/engines/pipelines/{pipeline_code}/execute")
@handle_api_error
@catch_api_errors
def execute_pipeline(
    pipeline_code: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Ejecutar pipeline de decisión encadenado (L3+)."""
    rows = db.execute_query(
        "EXEC dome_core.sp_execute_pipeline @pipeline_code=@code",
        {"code": pipeline_code}
    )
    return {"pipeline": pipeline_code, "result": rows[0] if rows else {}}


@router.get("/engines/pipelines/{pipeline_code}/log")
@handle_api_error
@catch_api_errors
def get_pipeline_log(
    pipeline_code: str,
    limit: int = Query(20, ge=1, le=200),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Log de ejecuciones de un pipeline."""
    rows = db.execute_query(
        """SELECT TOP (@limit) pl.*, dp.pipeline_code, dp.pipeline_name
           FROM dome_core.pipeline_execution_log pl
           JOIN dome_core.decision_pipelines dp ON dp.id = pl.pipeline_id
           WHERE dp.pipeline_code = @code
           ORDER BY pl.executed_at DESC""",
        {"code": pipeline_code, "limit": limit}
    )
    return {"items": rows, "total": len(rows)}
