"""Rutas API para Motor de Automatización 5S — PaverBD
Rol 46: Experto en 5S y Gestión Visual.

Endpoints:
- GET  /automation/5s-health          — Score 5S en tiempo real
- GET  /automation/table-registry     — Registro de tablas con estado
- GET  /automation/rules              — Reglas de automatización
- POST /automation/rules/{id}/toggle  — Activar/desactivar regla
- POST /automation/evaluate           — Ejecutar evaluador de reglas
- POST /automation/5s-audit           — Ejecutar auditoría 5S
- GET  /automation/rule-log           — Log de ejecuciones
"""
from fastapi import APIRouter, Depends, Query
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()


@router.get("/5s-health")
@handle_api_error
@catch_api_errors
def get_5s_health(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Score 5S en tiempo real (vista v_5s_health)."""
    row = db.execute_query("SELECT * FROM dome_core.v_5s_health")
    if row:
        return row[0]
    return {"health_score_5s": 0}


@router.get("/table-registry")
@handle_api_error
@catch_api_errors
def get_table_registry(
    status: str = Query(None, description="Filter: active, placeholder, deprecated, history"),
    schema: str = Query(None),
    limit: int = Query(100, ge=1, le=1000),
    offset: int = Query(0, ge=0),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Registro completo de tablas con estado 5S."""
    conditions = []
    filter_params = []  # params for WHERE clause only (reused in COUNT)
    if status:
        conditions.append("lifecycle_status = ?")
        filter_params.append(status)
    if schema:
        conditions.append("schema_name = ?")
        filter_params.append(schema)
    where = " AND ".join(conditions) if conditions else "1=1"
    rows = db.execute_query(
        f"""SELECT id, schema_name, table_name, purpose, lifecycle_status, owner_role,
               has_data, row_count_approx, last_5s_audit, audit_notes, created_at
        FROM dome_core.table_registry
        WHERE {where}
        ORDER BY schema_name, table_name
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY""",
        filter_params + [offset, limit]
    )
    total = db.execute_scalar(
        f"SELECT COUNT(*) FROM dome_core.table_registry WHERE {where}",
        filter_params if filter_params else None
    )
    return {"items": rows, "total": total}


@router.get("/rules")
@handle_api_error
@catch_api_errors
def get_automation_rules(
    domain: str = Query(None),
    active_only: bool = Query(True),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Lista de reglas de automatización con estadísticas."""
    conditions = []
    params = {}
    if domain:
        conditions.append("domain = @domain")
        params["domain"] = domain
    if active_only:
        conditions.append("is_active = 1")
    where = " AND ".join(conditions) if conditions else "1=1"
    rows = db.execute_query(
        "SELECT * FROM dome_core.v_automation_dashboard WHERE {} ORDER BY priority DESC".format(where),
        params
    )
    return {"items": rows, "total": len(rows)}


@router.post("/rules/{rule_id}/toggle")
@handle_api_error
@catch_api_errors
def toggle_rule(
    rule_id: int,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4))
):
    """Activar/desactivar una regla (requiere L4+)."""
    db.execute_non_query(
        "UPDATE dome_core.automation_rules SET is_active = CASE WHEN is_active=1 THEN 0 ELSE 1 END, updated_at = SYSUTCDATETIME() WHERE id = @id",
        {"id": rule_id}
    )
    row = db.execute_query("SELECT id, rule_code, rule_name, is_active FROM dome_core.automation_rules WHERE id = @id", {"id": rule_id})
    return row[0] if row else {"error": "Rule not found"}


@router.post("/evaluate")
@handle_api_error
@catch_api_errors
def evaluate_rules(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3))
):
    """Ejecutar evaluador de reglas de automatización (requiere L3+)."""
    db.execute_non_query("EXEC dome_core.sp_evaluate_automation_rules")
    rows = db.execute_query("SELECT * FROM dome_core.v_automation_dashboard ORDER BY priority DESC")
    return {"evaluated": len(rows), "rules": rows}


@router.post("/5s-audit")
@handle_api_error
@catch_api_errors
def run_5s_audit(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3))
):
    """Ejecutar auditoría 5S completa (requiere L3+)."""
    results = db.execute_query("EXEC dome_core.sp_5s_audit")
    health = db.execute_query("SELECT * FROM dome_core.v_5s_health")
    return {
        "audit": results[0] if results else {},
        "health": health[0] if health else {}
    }


@router.get("/rule-log")
@handle_api_error
@catch_api_errors
def get_rule_log(
    rule_id: int = Query(None),
    limit: int = Query(50, ge=1, le=500),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Log de ejecuciones de reglas."""
    conditions = []
    params = [limit]  # TOP ? — first positional
    if rule_id:
        conditions.append("rl.rule_id = ?")
        params.append(rule_id)
    where = " AND ".join(conditions) if conditions else "1=1"
    rows = db.execute_query(
        f"""SELECT TOP (?) rl.id, rl.rule_id, r.rule_code, r.rule_name,
               rl.triggered_at, rl.condition_result, rl.action_executed,
               rl.action_result, rl.error_message, rl.execution_ms
        FROM dome_core.automation_rule_log rl
        JOIN dome_core.automation_rules r ON rl.rule_id = r.id
        WHERE {where}
        ORDER BY rl.triggered_at DESC""",
        params
    )
    return {"items": rows, "total": len(rows)}
