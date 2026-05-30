"""Rutas API para Datos Maestros Genéricos - PaverBD
CRUD genérico con whitelist de tablas permitidas.
Solo accesible para usuarios L4+."""
import re
import logging
from typing import Any, Dict
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors


class MasterRecordData(BaseModel):
    """Datos genéricos para crear/actualizar registros maestros.
    Acepta cualquier campo; las columnas de sistema se filtran en el endpoint."""
    model_config = {"extra": "allow"}


# SEC-H01: Regex para validar nombres de columna (solo identificadores SQL seguros)
_SAFE_COL_RE = re.compile(r'^[a-zA-Z_][a-zA-Z0-9_]{0,63}$')


@catch_api_errors
def _validate_field_names(fields: dict) -> None:
    """Valida que todos los nombres de campo sean identificadores SQL seguros."""
    for k in fields.keys():
        if not _SAFE_COL_RE.match(k):
            raise HTTPException(400, f"Nombre de campo no permitido: {k!r}")

logger = logging.getLogger(__name__)
router = APIRouter()

# Whitelist: key -> (schema, table, id_column, display_columns)
# display_columns = None means SELECT * (all columns)
ALLOWED_TABLES: dict[str, tuple[str, str, str, list[str] | None]] = {
    'companies': ('box00_adn', 'companies', 'id', None),
    'departments': ('box00_adn', 'departments', 'id', None),
    'locations': ('master', 'locations', 'id', None),
    'materials': ('master', 'materials', 'id', None),
    'coatings': ('master', 'coatings', 'id', None),
    'phase_types': ('master', 'manufacturing_phase_types', 'id', None),
    'suppliers': ('master', 'suppliers', 'id', None),
    'supplier_services': ('master', 'supplier_services', 'id', None),
    'normalized_components': ('master', 'normalized_components', 'id', None),
    'units': ('master', 'units_of_measure', 'id', None),
    'currencies': ('master', 'currencies', 'id', None),
    'material_norms': ('engineering', 'material_norms', 'id', None),
    'stamping_materials': ('engineering', 'stamping_material_library', 'id', None),
    'emission_factors': ('sustainability', 'emission_factors', 'id', None),
    'standards': ('compliance', 'standards', 'id', None),
    'machines': ('master', 'machines', 'id', None),
    'press_lines': ('engineering', 'press_lines', 'id', None),
    'workcenters': ('production', 'workcenters', 'id', None),
    'calendars': ('rrhh', 'work_calendars', 'id', None),
    'calendar_days': ('rrhh', 'calendar_days', 'id', None),
    'iluo_qualifications': ('rrhh', 'iluo_qualifications', 'id', None),
    'doc_templates': ('maintenance', 'document_templates', 'id', None),
    'checklist_templates': ('maintenance', 'checklist_templates', 'id', None),
}


@catch_api_errors
def _check_level4(user: dict):
    """Verify user is L4+."""
    if user.get("security_level", 0) < 4:
        raise HTTPException(403, "Se requiere nivel de seguridad 4 o superior")


@catch_api_errors
def _get_table_info(table_key: str):
    """Get table info from whitelist or raise 404."""
    info = ALLOWED_TABLES.get(table_key)
    if not info:
        raise HTTPException(404, f"Tabla '{table_key}' no encontrada en el catálogo de datos maestros")
    return info


@catch_api_errors
def _get_searchable_columns(db: Database, schema: str, table: str) -> list[str]:
    """Detect text columns suitable for search in a table."""
    try:
        cols = db.execute_query("""
            SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
            WHERE TABLE_SCHEMA = ? AND TABLE_NAME = ?
              AND DATA_TYPE IN ('varchar', 'nvarchar', 'char', 'nchar', 'text', 'ntext')
              AND CHARACTER_MAXIMUM_LENGTH != -1
            ORDER BY ORDINAL_POSITION
        """, [schema, table])
        return [c['COLUMN_NAME'] for c in cols][:5]  # max 5 columns for search
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Master data: get searchable columns %s.%s — data error: %s", schema, table, e)
        return []
    except Exception as e:
        logger.exception("Master data: get searchable columns %s.%s — unexpected error", schema, table)
        return []


@router.get("/catalog")
@catch_api_errors
def list_catalog(current_user: dict = Depends(get_current_user)):
    """Return list of available master data tables."""
    _check_level4(current_user)
    return [
        {"key": k, "schema": v[0], "table": v[1]}
        for k, v in ALLOWED_TABLES.items()
    ]


# ── Clone company ──

class CompanyCloneRequest(BaseModel):
    """Datos para clonar una empresa del grupo."""
    name: str
    code: int = Field(..., ge=1, le=255, description="company_id numérico (TINYINT) para la nueva empresa")
    description: str = ""


@router.post("/companies/clone/{source_id}")
@catch_api_errors
def clone_company(
    source_id: str,
    req: CompanyCloneRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Clonar empresa + departamentos + cost_centers. L5 only.
    NO clona: staff, datos producción, OFs."""
    # 1. Verify source company exists
    source_rows = db.execute_query(
        "SELECT * FROM [box00_adn].[companies] WHERE [id] = ?", [source_id]
    )
    if not source_rows:
        raise HTTPException(404, "Empresa origen no encontrada")
    source = source_rows[0]

    # 2. Check company_id uniqueness
    existing = db.execute_query(
        "SELECT 1 FROM [box00_adn].[companies] WHERE [company_id] = ?", [req.code]
    )
    if existing:
        raise HTTPException(409, f"Ya existe una empresa con company_id={req.code}")

    # 3. Check name uniqueness
    existing_name = db.execute_query(
        "SELECT 1 FROM [box00_adn].[companies] WHERE [name] = ?", [req.name]
    )
    if existing_name:
        raise HTTPException(409, f"Ya existe una empresa con el nombre '{req.name}'")

    staff_id = current_user.get('staff_id', 'system')

    try:
        # 4. Insert new company
        new_company_id = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO [box00_adn].[companies]
                ([company_id], [name], [tax_id], [address], [is_headquarters], [is_active], [created_by])
            OUTPUT INSERTED.id INTO @tmp
            VALUES (?, ?, ?, ?, 0, 1, ?)
                    SELECT id FROM @tmp;
        """, [req.code, req.name, '', req.description, staff_id])

        if not new_company_id:
            raise HTTPException(500, "Error al crear la empresa")
        new_uuid = new_company_id[0]['id']

        # 5. Clone departments (without parent_department_id first, then update)
        source_depts = db.execute_query(
            "SELECT * FROM [box00_adn].[departments] WHERE [company_id] = ? AND [is_active] = 1",
            [source['company_id']]
        )

        # Map old dept id -> new dept id for parent references
        dept_id_map: Dict[str, str] = {}
        for dept in source_depts:
            new_dept = db.execute_query("""
                DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
                INSERT INTO [box00_adn].[departments]
                    ([company_id], [code], [name], [cost_center], [is_active], [created_by])
                OUTPUT INSERTED.id INTO @tmp
                VALUES (?, ?, ?, ?, 1, ?)
                        SELECT id FROM @tmp;
            """, [req.code, dept['code'], dept['name'],
                  dept.get('cost_center', ''), staff_id])
            if new_dept:
                dept_id_map[str(dept['id'])] = str(new_dept[0]['id'])

        # Update parent_department_id references
        for dept in source_depts:
            parent_id = dept.get('parent_department_id')
            if parent_id and str(parent_id) in dept_id_map:
                old_id = str(dept['id'])
                if old_id in dept_id_map:
                    db.execute_non_query("""
                        UPDATE [box00_adn].[departments]
                        SET [parent_department_id] = ?
                        WHERE [id] = ?
                    """, [dept_id_map[str(parent_id)], dept_id_map[old_id]])

        # 6. Clone cost_centers
        source_ccs = db.execute_query(
            "SELECT * FROM [costing].[cost_centers] WHERE [company_id] = ? AND [is_active] = 1",
            [source['company_id']]
        )
        cloned_ccs = 0
        for cc in source_ccs:
            # Map department_id to new department if possible
            new_dept_id = None
            if cc.get('department_id'):
                new_dept_id = dept_id_map.get(str(cc['department_id']))

            db.execute_non_query("""
                INSERT INTO [costing].[cost_centers]
                    ([center_code], [center_name], [center_type], [department_id], [company_id], [is_active])
                VALUES (?, ?, ?, ?, ?, 1)
            """, [cc['center_code'], cc['center_name'], cc.get('center_type', ''),
                  new_dept_id, req.code])
            cloned_ccs += 1

        return {
            "ok": True,
            "message": f"Empresa '{req.name}' clonada correctamente",
            "new_company_id": str(new_uuid),
            "new_company_code": req.code,
            "departments_cloned": len(dept_id_map),
            "cost_centers_cloned": cloned_ccs,
        }
    except HTTPException:
        raise
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Master data: clone company %s — data error: %s", source_id, e)
        raise HTTPException(500, "Error interno al clonar la empresa")
    except Exception as e:
        logger.exception("Master data: clone company %s — unexpected error", source_id)
        raise HTTPException(500, "Error interno al clonar la empresa")


# ── IMPORTANT: /columns/info MUST be defined BEFORE /{record_id} ──
# Otherwise FastAPI matches "columns" as a record_id parameter.
@router.get("/{table_key}/columns/info")
@catch_api_errors
def get_columns_info(
    table_key: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Return column metadata for a master table. L4+ only."""
    _check_level4(current_user)
    schema, table, _, _ = _get_table_info(table_key)
    rows = db.execute_query("""
        SELECT COLUMN_NAME as name, DATA_TYPE as type, IS_NULLABLE as nullable,
               CHARACTER_MAXIMUM_LENGTH as max_length, COLUMN_DEFAULT as default_value
        FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = ? AND TABLE_NAME = ?
        ORDER BY ORDINAL_POSITION
    """, [schema, table])
    return rows


@router.get("/{table_key}")
@catch_api_errors
def list_master_data(
    table_key: str,
    search: str = "",
    show_inactive: bool = False,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Generic list for master tables. L4+ only."""
    _check_level4(current_user)
    schema, table, id_col, cols = _get_table_info(table_key)
    fqn = f"[{schema}].[{table}]"

    # Build WHERE
    conditions = []
    params = []
    if not show_inactive:
        conditions.append("is_active = 1")

    if search:
        # Dynamically detect searchable text columns for this table
        text_cols = _get_searchable_columns(db, schema, table)
        search_parts = ["CAST(id AS NVARCHAR(50)) LIKE ?"]
        for col in text_cols:
            search_parts.append(f"[{col}] LIKE ?")
        conditions.append(f"({' OR '.join(search_parts)})")
        search_val = f"%{search}%"
        params.extend([search_val] * len(search_parts))

    where = " AND ".join(conditions) if conditions else "1=1"
    sql = f"SELECT TOP 500 * FROM {fqn} WHERE {where} ORDER BY 1 DESC"

    try:
        return db.execute_query(sql, params)
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Master data: list %s — query data error: %s", fqn, e)
        err = "Error interno del servidor"
        # If is_active or name column doesn't exist, retry without problematic conditions
        if "is_active" in err.lower() or "invalid column" in err.lower():
            conditions_retry = [c for c in conditions if "is_active" not in c]
            where_retry = " AND ".join(conditions_retry) if conditions_retry else "1=1"
            sql_retry = f"SELECT TOP 500 * FROM {fqn} WHERE {where_retry} ORDER BY 1 DESC"
            try:
                return db.execute_query(sql_retry, params)
            except (ValueError, KeyError, TypeError, IndexError) as e:
                logger.debug("Master data: list %s retry — query data error: %s", fqn, e)
                # Last resort: no conditions at all
                sql_fallback = f"SELECT TOP 500 * FROM {fqn} ORDER BY 1 DESC"
                return db.execute_query(sql_fallback, [])
            except Exception as e:
                logger.exception("Master data: list %s retry — unexpected error", fqn)
                # Last resort: no conditions at all
                sql_fallback = f"SELECT TOP 500 * FROM {fqn} ORDER BY 1 DESC"
                return db.execute_query(sql_fallback, [])
        logger.exception("Master data: list %s — unexpected error", fqn)
        raise HTTPException(500, "Error interno del servidor")
    except Exception as e:
        logger.exception("Master data: list %s — unexpected error", fqn)
        raise HTTPException(500, "Error interno del servidor")


@router.get("/{table_key}/{record_id}")
@catch_api_errors
def get_master_record(
    table_key: str,
    record_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Get single record by ID. L4+ only."""
    _check_level4(current_user)
    schema, table, id_col, _ = _get_table_info(table_key)
    fqn = f"[{schema}].[{table}]"
    rows = db.execute_query("SELECT * FROM " + fqn + " WHERE [" + id_col + "] = ?", [record_id])
    if not rows:
        raise HTTPException(404, "Registro no encontrado")
    return rows[0]


@router.put("/{table_key}/{record_id}")
@catch_api_errors
def update_master_record(
    table_key: str,
    record_id: str,
    data: MasterRecordData,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Generic update for master tables. L4+ only."""
    _check_level4(current_user)
    schema, table, id_col, _ = _get_table_info(table_key)
    fqn = f"[{schema}].[{table}]"

    # Filter out system columns
    excluded = {'id', 'created_at', 'updated_at', 'created_by', 'updated_by'}
    data_dict = data.model_dump(exclude_none=True)
    fields = {k: v for k, v in data_dict.items() if k not in excluded and v is not None}
    if not fields:
        raise HTTPException(400, "No hay campos para actualizar")

    # SEC-H01: Validar nombres de columna contra injection
    _validate_field_names(fields)

    # Add audit
    fields['updated_by'] = current_user.get('staff_id', 'system')

    set_clause = ", ".join(f"[{k}] = @p{i}" for i, k in enumerate(fields.keys()))
    params = list(fields.values())
    params.append(record_id)
    idx = len(params) - 1

    sql = f"UPDATE {fqn} SET {set_clause} WHERE [{id_col}] = @p{idx}"
    try:
        db.execute_non_query(sql, params)
        return {"ok": True, "message": "Registro actualizado"}
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Master data: update %s — data error: %s", fqn, e)
        err = "Error interno del servidor"
        # Retry without updated_by if column doesn't exist
        if "updated_by" in err.lower() or "invalid column" in err.lower():
            fields.pop('updated_by', None)
            if not fields:
                raise HTTPException(400, "No hay campos para actualizar")
            set_clause = ", ".join(f"[{k}] = @p{i}" for i, k in enumerate(fields.keys()))
            params = list(fields.values())
            params.append(record_id)
            idx = len(params) - 1
            sql = f"UPDATE {fqn} SET {set_clause} WHERE [{id_col}] = @p{idx}"
            db.execute_non_query(sql, params)
            return {"ok": True, "message": "Registro actualizado"}
        logger.exception("Master data: update %s — unexpected error", fqn)
        raise HTTPException(500, "Error interno del servidor")
    except Exception as e:
        logger.exception("Master data: update %s — unexpected error", fqn)
        err = "Error interno del servidor"
        # Retry without updated_by if column doesn't exist
        if "updated_by" in err.lower() or "invalid column" in err.lower():
            fields.pop('updated_by', None)
            if not fields:
                raise HTTPException(400, "No hay campos para actualizar")
            set_clause = ", ".join(f"[{k}] = @p{i}" for i, k in enumerate(fields.keys()))
            params = list(fields.values())
            params.append(record_id)
            idx = len(params) - 1
            sql = f"UPDATE {fqn} SET {set_clause} WHERE [{id_col}] = @p{idx}"
            db.execute_non_query(sql, params)
            return {"ok": True, "message": "Registro actualizado"}
        logger.exception("Master data: update %s — unexpected error", table)
        raise HTTPException(500, "Error interno del servidor")


@router.post("/{table_key}")
@catch_api_errors
def create_master_record(
    table_key: str,
    data: MasterRecordData,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Generic create for master tables. L4+ only."""
    _check_level4(current_user)
    schema, table, id_col, _ = _get_table_info(table_key)
    fqn = f"[{schema}].[{table}]"

    # Filter empty/null values and system columns
    excluded = {'id', 'created_at', 'updated_at'}
    data_dict = data.model_dump(exclude_none=True)
    fields = {k: v for k, v in data_dict.items() if k not in excluded and v is not None and v != ''}

    # SEC-H01: Validar nombres de columna contra injection
    _validate_field_names(fields)

    # Add audit
    fields['created_by'] = current_user.get('staff_id', 'system')

    columns = ", ".join(f"[{k}]" for k in fields.keys())
    placeholders = ", ".join(f"@p{i}" for i in range(len(fields)))
    params = list(fields.values())

    sql = f"INSERT INTO {fqn} ({columns}) VALUES ({placeholders}); SELECT SCOPE_IDENTITY() AS new_id;"
    try:
        result = db.execute_query(sql, params)
        new_id = result[0]['new_id'] if result else None
        return {"ok": True, "message": "Registro creado", "id": new_id}
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Master data: create %s — data error: %s", fqn, e)
        err = "Error interno del servidor"
        # Retry without created_by if column doesn't exist
        if "created_by" in err.lower() or "invalid column" in err.lower():
            fields.pop('created_by', None)
            columns = ", ".join(f"[{k}]" for k in fields.keys())
            placeholders = ", ".join(f"@p{i}" for i in range(len(fields)))
            params = list(fields.values())
            sql = f"INSERT INTO {fqn} ({columns}) VALUES ({placeholders}); SELECT SCOPE_IDENTITY() AS new_id;"
            result = db.execute_query(sql, params)
            new_id = result[0]['new_id'] if result else None
            return {"ok": True, "message": "Registro creado", "id": new_id}
        logger.exception("Master data: create %s — unexpected error", fqn)
        raise HTTPException(500, "Error interno del servidor")
    except Exception as e:
        logger.exception("Master data: create %s — unexpected error", fqn)
        err = "Error interno del servidor"
        # Retry without created_by if column doesn't exist
        if "created_by" in err.lower() or "invalid column" in err.lower():
            fields.pop('created_by', None)
            columns = ", ".join(f"[{k}]" for k in fields.keys())
            placeholders = ", ".join(f"@p{i}" for i in range(len(fields)))
            params = list(fields.values())
            sql = f"INSERT INTO {fqn} ({columns}) VALUES ({placeholders}); SELECT SCOPE_IDENTITY() AS new_id;"
            result = db.execute_query(sql, params)
            new_id = result[0]['new_id'] if result else None
            return {"ok": True, "message": "Registro creado", "id": new_id}
        logger.exception("Master data: create %s — unexpected error", table)
        raise HTTPException(500, "Error interno del servidor")


@router.patch("/{table_key}/{record_id}/deactivate")
@catch_api_errors
def deactivate_master_record(
    table_key: str,
    record_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Soft-delete: set is_active = 0. L4+ only. Never hard-delete."""
    _check_level4(current_user)
    schema, table, id_col, _ = _get_table_info(table_key)
    fqn = f"[{schema}].[{table}]"

    try:
        db.execute_non_query(
            f"UPDATE {fqn} SET is_active = 0 WHERE [{id_col}] = ?", [record_id]
        )
        return {"ok": True, "message": "Registro desactivado"}
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Master data: deactivate %s — data error: %s", fqn, e)
        err = "Error interno del servidor"
        if "is_active" in err.lower() or "invalid column" in err.lower():
            raise HTTPException(400, f"La tabla {table} no soporta desactivación (sin columna is_active)")
        logger.exception("Master data: deactivate %s — unexpected error", fqn)
        raise HTTPException(500, "Error al desactivar el registro")
    except Exception as e:
        err = "Error interno del servidor"
        if "is_active" in err.lower() or "invalid column" in err.lower():
            raise HTTPException(400, f"La tabla {table} no soporta desactivación (sin columna is_active)")
        logger.exception("Master data: deactivate %s — unexpected error", table)
        raise HTTPException(500, "Error al desactivar el registro")


@router.patch("/{table_key}/{record_id}/activate")
@catch_api_errors
def activate_master_record(
    table_key: str,
    record_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Re-activate a soft-deleted record. L4+ only."""
    _check_level4(current_user)
    schema, table, id_col, _ = _get_table_info(table_key)
    fqn = f"[{schema}].[{table}]"

    try:
        db.execute_non_query(
            f"UPDATE {fqn} SET is_active = 1 WHERE [{id_col}] = ?", [record_id]
        )
        return {"ok": True, "message": "Registro reactivado"}
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Master data: activate %s — data error: %s", fqn, e)
        err = "Error interno del servidor"
        if "is_active" in err.lower() or "invalid column" in err.lower():
            raise HTTPException(400, f"La tabla {table} no soporta activación (sin columna is_active)")
        logger.exception("Master data: activate %s — unexpected error", fqn)
        raise HTTPException(500, "Error al reactivar el registro")
    except Exception as e:
        err = "Error interno del servidor"
        if "is_active" in err.lower() or "invalid column" in err.lower():
            raise HTTPException(400, f"La tabla {table} no soporta activación (sin columna is_active)")
        logger.exception("Master data: activate %s — unexpected error", table)
        raise HTTPException(500, "Error al reactivar el registro")
