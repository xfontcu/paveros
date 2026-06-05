"""
History Router - PaverBD
System Versioning (Time-Travel) y Asset Hierarchy History.
Consultas temporales sobre tablas con SYSTEM_VERSIONING habilitado.
"""
import logging
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# Tablas con System Versioning habilitado y sus schemas/columnas principales
_TEMPORAL_TABLES = {
    "staff": {
        "schema": "box00_adn",
        "table": "staff",
        "rls_prefix": "t.",
        "select": """t.id, t.employee_code, t.first_name, t.last_name, t.job_title,
                     t.hire_date, t.is_external, t.is_active, t.company_id,
                     t.sys_start_time, t.sys_end_time""",
    },
    "dies": {
        "schema": "engineering",
        "table": "dies",
        "rls_prefix": "t.",
        "select": """t.id, t.die_number, t.description, t.status, t.die_type,
                     t.total_strokes, t.max_strokes, t.shut_height,
                     t.is_active, t.company_id,
                     t.sys_start_time, t.sys_end_time""",
    },
    "suppliers": {
        "schema": "master",
        "table": "suppliers",
        "rls_prefix": "t.",
        "select": """t.id, t.supplier_code, t.name, t.contact_email,
                     t.is_homologated, t.is_active, t.company_id,
                     t.sys_start_time, t.sys_end_time""",
    },
    "die_bom": {
        "schema": "engineering",
        "table": "die_bom",
        "rls_prefix": "t.",
        "select": """t.id, t.die_id, t.component_def_id, t.quantity, t.position_notes,
                     t.is_active, t.company_id,
                     t.sys_start_time, t.sys_end_time""",
    },
}


@catch_api_errors
def _require_history_access(current_user: dict = Depends(get_current_user)):
    """Nivel 3+ para consultas historicas."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(403, "Acceso a historico requiere nivel 3+")
    return current_user


@router.get("/{table_name}/at")
@catch_api_errors
def time_travel_at(
    table_name: str,
    date: str = Query(..., description="Fecha YYYY-MM-DD para consulta temporal"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_history_access),
):
    """Consulta temporal: estado de la tabla en una fecha especifica (FOR SYSTEM_TIME AS OF)."""
    if table_name not in _TEMPORAL_TABLES:
        raise HTTPException(400, f"Tabla no soportada. Validas: {', '.join(sorted(_TEMPORAL_TABLES.keys()))}")

    cfg = _TEMPORAL_TABLES[table_name]
    rls_sql, rls_params = rls_company_filter(user, cfg["rls_prefix"])

    sql = f"""
        SELECT {cfg['select']}
        FROM {cfg['schema']}.{cfg['table']}
        FOR SYSTEM_TIME AS OF ?
        t WHERE {rls_sql}
        ORDER BY t.id
    """
    # SQL Server requiere alias despues de FOR SYSTEM_TIME
    sql = sql.replace(f"FROM {cfg['schema']}.{cfg['table']}\n        FOR SYSTEM_TIME AS OF ?",
                      f"FROM {cfg['schema']}.{cfg['table']} FOR SYSTEM_TIME AS OF ? t")
    sql = sql.replace("        t WHERE", "        WHERE")

    items = db.execute_query(sql, [date] + rls_params)
    return {"table": table_name, "as_of": date, "count": len(items), "items": items}


@router.get("/{table_name}/changes")
@catch_api_errors
def get_record_history(
    table_name: str,
    id: str = Query(..., description="UUID del registro"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_history_access),
):
    """Historial completo de cambios de un registro especifico."""
    if table_name not in _TEMPORAL_TABLES:
        raise HTTPException(400, f"Tabla no soportada. Validas: {', '.join(sorted(_TEMPORAL_TABLES.keys()))}")

    cfg = _TEMPORAL_TABLES[table_name]

    sql = f"""
        SELECT {cfg['select']}
        FROM {cfg['schema']}.{cfg['table']}
        FOR SYSTEM_TIME ALL t
        WHERE t.id = ?
        ORDER BY t.sys_start_time DESC
    """
    # Fix syntax
    sql = sql.replace(f"FROM {cfg['schema']}.{cfg['table']}\n        FOR SYSTEM_TIME ALL t",
                      f"FROM {cfg['schema']}.{cfg['table']} FOR SYSTEM_TIME ALL AS t")

    items = db.execute_query(sql, [id])
    if not items:
        raise HTTPException(404, "Registro no encontrado en historial")

    return {"table": table_name, "record_id": id, "versions": len(items), "history": items}


# ══════════════════════════════════════════════════════════════
# ASSET HIERARCHY HISTORY (vista v_asset_hierarchy_history)
# ══════════════════════════════════════════════════════════════

@router.get("/asset-hierarchy")
@catch_api_errors
def list_asset_hierarchy(
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=200),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_history_access),
):
    """Historial de migracion de componentes entre troqueles."""
    rls_sql, rls_params = rls_company_filter(user, "h.")

    total = db.execute_scalar("""
        SELECT COUNT(*) FROM maintenance.v_asset_hierarchy_history h WHERE """ + rls_sql + """
    """, rls_params) or 0

    offset = (page - 1) * page_size
    items = db.execute_query("""
        SELECT h.* FROM maintenance.v_asset_hierarchy_history h
        WHERE """ + rls_sql + """
        ORDER BY h.installed_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """, rls_params + [offset, page_size])

    return {"items": items, "total": total, "page": page, "page_size": page_size}


@router.get("/asset-hierarchy/{instance_id}")
@catch_api_errors
def get_component_history(
    instance_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_history_access),
):
    """Historial de un componente especifico a traves de troqueles."""
    items = db.execute_query("""
        SELECT * FROM maintenance.v_asset_hierarchy_history
        WHERE component_instance_id = ?
        ORDER BY installed_at DESC
    """, [instance_id])

    if not items:
        raise HTTPException(404, "Sin historial para este componente")
    return items
