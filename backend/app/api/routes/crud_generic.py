"""CRUD Genérico Seguro con RLS - PaverBD v27
Endpoints parametrizados para Create, Read, Update, Delete en tablas master
con Row-Level Security (RLS) por company_id, validaciones y audit trail automático.

Todos los cambios se registran en nexus.change_log (tabla audit existente).
"""

import json
import uuid
import logging
from typing import Optional, List, Dict, Any
from datetime import datetime
from fastapi import APIRouter, HTTPException, Depends, Query, status
from pydantic import BaseModel
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/crud", tags=["CRUD Master Data"])


# ── Pydantic Models ──────────────────────────────────────────────────────────

class CRUDCreateRequest(BaseModel):
    """Crear nuevo registro en tabla master"""
    data: Dict[str, Any]


class CRUDUpdateRequest(BaseModel):
    """Actualizar registro existente"""
    data: Dict[str, Any]


# ── Tablas permitidas para CRUD (whitelist de seguridad) ──────────────────
#
# Cada entidad define:
#   - table: nombre completo schema.table
#   - min_level: security level mínimo para LECTURA (L3 = operator, L4 = supervisor, L5 = admin)
#   - write_level: security level mínimo para ESCRITURA
#   - delete_level: security level mínimo para DELETE (soft)
#   - pk: columna primary key
#   - company_field: columna RLS (None si tabla es master global)
#   - name_field: columna usada para búsqueda y ordenación
#   - creatable_fields: whitelist de campos en POST (obligatorio)
#   - editable_fields: whitelist de campos en PUT (obligatorio)
#   - required_fields: campos obligatorios en POST
#   - defaults: valores por defecto para campos obligatorios del schema BD
#
ALLOWED_TABLES: Dict[str, Dict[str, Any]] = {
    # ─── master.suppliers (GLOBAL, sin company_id) ──────────────────
    'suppliers': {
        'table': 'master.suppliers',
        'min_level': 3,
        'write_level': 4,
        'delete_level': 5,
        'pk': 'id',
        'company_field': None,  # Master data global
        'name_field': 'name',
        'creatable_fields': [
            'name', 'code', 'supplier_type', 'country_code',
            'payment_terms_days', 'currency_code', 'contact_name',
            'contact_email', 'contact_phone', 'website', 'notes',
        ],
        'editable_fields': [
            'name', 'payment_terms_days', 'contact_name', 'contact_email',
            'contact_phone', 'website', 'notes', 'lead_time_days',
        ],
        'required_fields': ['name', 'code', 'supplier_type'],
        'defaults': {
            'currency_code': 'EUR',
            'payment_terms_days': 30,
            'is_active': 1,
            'is_homologated': 1,
            'homologation_status': 'homologado',
            'freight_included': 0,
            'cert_iso_9001': 0,
            'cert_iso_14001': 0,
            'cert_iatf_16949': 0,
            'cert_nadcap': 0,
        },
    },

    # ─── master.normalized_components (GLOBAL) ──────────────────────
    'components': {
        'table': 'master.normalized_components',
        'min_level': 3,
        'write_level': 4,
        'delete_level': 5,
        'pk': 'id',
        'company_field': None,
        'name_field': 'name',
        'creatable_fields': [
            'internal_code', 'name', 'description', 'component_category',
            'is_consumable', 'is_standard_market', 'min_stock_global',
            'reorder_quantity', 'barcode_format', 'notes',
        ],
        'editable_fields': [
            'name', 'description', 'min_stock_global', 'reorder_quantity',
            'notes', 'is_consumable',
        ],
        'required_fields': ['internal_code', 'name', 'component_category'],
        'defaults': {
            'is_consumable': 0,
            'is_standard_market': 0,
            'min_stock_global': 0,
            'reorder_quantity': 0,
            'barcode_format': 'CODE128',
        },
    },

    # ─── engineering.raw_materials (GLOBAL, pertenece a product_version) ─
    'raw_materials': {
        'table': 'engineering.raw_materials',
        'min_level': 3,
        'write_level': 4,
        'delete_level': 5,
        'pk': 'id',
        'company_field': None,  # Pertenece a product_version, no company
        'name_field': 'material_norm',
        'creatable_fields': [
            'product_version_id', 'material_norm', 'material_grade',
            'thickness_mm', 'width_mm', 'hardness_hrc', 'yield_strength_mpa',
        ],
        'editable_fields': [
            'material_grade', 'thickness_mm', 'width_mm', 'hardness_hrc',
            'yield_strength_mpa',
        ],
        'required_fields': ['material_norm'],
        'defaults': {},
    },

    # ─── engineering.customers (RLS por company_id) ──────────────────
    'customers': {
        'table': 'engineering.customers',
        'min_level': 3,
        'write_level': 4,
        'delete_level': 5,
        'pk': 'id',
        'company_field': 'company_id',
        'name_field': 'name',
        'creatable_fields': [
            'name', 'tax_id', 'country_code', 'contact_name',
            'contact_email', 'contact_phone', 'website', 'notes',
        ],
        'editable_fields': [
            'name', 'contact_name', 'contact_email', 'contact_phone',
            'website', 'notes',
        ],
        'required_fields': ['name'],
        'defaults': {},
    },

    # ─── engineering.dies (RLS por company_id) ───────────────────────
    'dies': {
        'table': 'engineering.dies',
        'min_level': 3,
        'write_level': 4,
        'delete_level': 5,
        'pk': 'id',
        'company_field': 'company_id',
        'name_field': 'die_number',
        'creatable_fields': [
            'die_number', 'part_uuid', 'process_type_id', 'press_line_id',
            'shut_height_mm', 'strip_width_mm', 'progression_mm',
            'num_stages', 'status', 'commissioning_date', 'notes',
        ],
        'editable_fields': [
            'status', 'shut_height_mm', 'strip_width_mm', 'progression_mm',
            'last_maintenance_date', 'next_maintenance_due', 'notes',
        ],
        'required_fields': ['die_number', 'process_type_id', 'num_stages'],
        'defaults': {
            'status': 'active',
            'num_stages': 1,
            'total_strokes_lifetime': 0,
            'current_strokes': 0,
        },
    },

    # ─── master.machines (RLS por company_id) ────────────────────────
    'machines': {
        'table': 'master.machines',
        'min_level': 3,
        'write_level': 4,
        'delete_level': 5,
        'pk': 'id',
        'company_field': 'company_id',
        'name_field': 'name',
        'creatable_fields': [
            'asset_code', 'name', 'machine_category', 'manufacturer',
            'model', 'serial_number', 'manufacture_year', 'purchase_date',
            'work_cell_id', 'num_axes', 'max_dim_x_mm', 'max_dim_y_mm',
            'max_dim_z_mm',
        ],
        'editable_fields': [
            'name', 'model', 'work_cell_id', 'num_axes', 'max_dim_x_mm',
            'max_dim_y_mm', 'max_dim_z_mm',
        ],
        'required_fields': ['asset_code', 'name', 'machine_category'],
        'defaults': {},
    },
}


# ── Helpers ──────────────────────────────────────────────────────────────

@catch_api_errors
def _get_table_config(entity: str) -> Dict[str, Any]:
    """Obtiene configuración de tabla o lanza 400."""
    if entity not in ALLOWED_TABLES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Entidad '{entity}' no permitida. "
                f"Entidades válidas: {list(ALLOWED_TABLES.keys())}"
            ),
        )
    return ALLOWED_TABLES[entity]


@catch_api_errors
def _audit_log(
    db: Database,
    action: str,
    config: Dict[str, Any],
    record_id: str,
    old_data: Optional[Dict],
    new_data: Dict,
    user_id: Optional[str],
    company_id: Optional[str],
) -> None:
    """Registra cambio en nexus.change_log (una fila por acción).

    Si action=UPDATE, guarda old/new values serializados como JSON en new_value.
    Si action=CREATE, old_value es NULL.
    Si action=DELETE, new_value es None + action=DELETE.
    """
    try:
        schema, table = config['table'].split('.', 1)
        old_json = json.dumps(old_data, default=str)[:4000] if old_data else None
        new_json = json.dumps(new_data, default=str)[:4000] if new_data else None

        db.execute_non_query(
            """
            INSERT INTO nexus.change_log
                (change_time, table_schema, table_name, pk_value,
                 action_type, column_name, old_value, new_value,
                 changed_by, company_id, created_at)
            VALUES (SYSDATETIME(), ?, ?, ?, ?, ?, ?, ?, ?, ?, SYSDATETIME())
            """,
            [
                schema,
                table,
                str(record_id)[:200],
                action.upper()[:10],
                None,  # column_name: no aplica para bulk
                old_json,
                new_json,
                user_id,
                company_id,
            ],
        )
    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("Audit log data error: %s", str(e))
    except Exception as e:
        # Audit NO debe romper la operación principal
        logger.error(f"Error en audit_log: {e}")


@catch_api_errors
def _build_rls_conditions(
    config: Dict[str, Any],
    current_user: dict,
    alias: str = "",
) -> tuple[List[str], List[Any]]:
    """Construye condiciones WHERE para RLS por company_id.

    Returns:
        (conditions_list, params_list)
    """
    conditions = []
    params = []

    if config['company_field']:
        field_ref = f"{alias}{config['company_field']}" if alias else config['company_field']
        user_company = current_user.get('company_id')
        if user_company:
            conditions.append(f"{field_ref} = ?")
            params.append(user_company)
        else:
            # Usuario sin company_id no puede ver nada
            conditions.append("1 = 0")

    return conditions, params


# ── Endpoints ────────────────────────────────────────────────────────────

@router.get("/_entities")
@catch_api_errors
def list_entities(
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista las entidades permitidas para CRUD con sus metadatos.

    Útil para el frontend: genera tabs/formularios dinámicamente.
    """
    return {
        entity: {
            'table': cfg['table'],
            'min_level': cfg['min_level'],
            'write_level': cfg['write_level'],
            'has_rls': cfg['company_field'] is not None,
            'editable_fields': cfg['editable_fields'],
            'creatable_fields': cfg['creatable_fields'],
            'required_fields': cfg['required_fields'],
        }
        for entity, cfg in ALLOWED_TABLES.items()
    }


@router.get("/{entity}")
@catch_api_errors
def list_records(
    entity: str,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    search: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista registros de una entidad con RLS y paginación.

    Ejemplo: GET /api/crud/suppliers?page=1&page_size=20&search=Meusburger
    """
    config = _get_table_config(entity)

    # Verificar nivel mínimo específico
    if current_user.get('security_level', 0) < config['min_level']:
        raise HTTPException(status_code=403, detail=f"Requiere nivel {config['min_level']}+")

    conditions = ["1 = 1"]
    params = []

    # RLS por company_id
    rls_conds, rls_params = _build_rls_conditions(config, current_user)
    conditions.extend(rls_conds)
    params.extend(rls_params)

    # Búsqueda por name_field
    if search:
        conditions.append(f"{config['name_field']} LIKE ?")
        params.append(f"%{search}%")

    where_clause = " AND ".join(conditions)

    # Count
    count_sql = f"SELECT COUNT(*) FROM {config['table']} WHERE {where_clause}"
    total = db.execute_scalar(count_sql, params) or 0

    # Data con paginación
    offset = (page - 1) * page_size
    data_sql = f"""
        SELECT * FROM {config['table']}
        WHERE {where_clause}
        ORDER BY {config['name_field']}
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params_data = params + [offset, page_size]
    rows = db.execute_query(data_sql, params_data)

    return {
        "data": rows,
        "total": total,
        "page": page,
        "page_size": page_size,
        "total_pages": (total + page_size - 1) // page_size if total else 0,
    }


@router.get("/{entity}/{record_id}")
@catch_api_errors
def get_record(
    entity: str,
    record_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Obtiene detalle de un registro (con RLS check).

    Ejemplo: GET /api/crud/suppliers/d2fc7bb6-fd2c-f111-bd9d-3ce9f7c1abeb
    """
    config = _get_table_config(entity)

    conditions = [f"{config['pk']} = ?"]
    params = [record_id]

    rls_conds, rls_params = _build_rls_conditions(config, current_user)
    conditions.extend(rls_conds)
    params.extend(rls_params)

    where_clause = " AND ".join(conditions)
    sql = f"SELECT * FROM {config['table']} WHERE {where_clause}"
    rows = db.execute_query(sql, params)

    if not rows:
        raise HTTPException(status_code=404, detail="Registro no encontrado o sin acceso")

    return rows[0]


@router.post("/{entity}", status_code=status.HTTP_201_CREATED)
@catch_api_errors
def create_record(
    entity: str,
    body: CRUDCreateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crea nuevo registro con validaciones y audit trail.

    Ejemplo POST /api/crud/suppliers:
    {
      "data": {
        "name": "Proveedor Nuevo",
        "code": "PROV001",
        "supplier_type": "manufacturer"
      }
    }
    """
    config = _get_table_config(entity)

    # Verificar nivel de escritura
    if current_user.get('security_level', 0) < config['write_level']:
        raise HTTPException(
            status_code=403,
            detail=f"Requiere nivel {config['write_level']}+ para crear",
        )

    # Validar campos requeridos
    for field in config['required_fields']:
        if field not in body.data or body.data[field] in (None, ""):
            raise HTTPException(
                status_code=400,
                detail=f"Campo requerido: {field}",
            )

    # Filtrar solo campos whitelist
    insert_data = {
        k: v for k, v in body.data.items()
        if k in config['creatable_fields']
    }

    # Aplicar defaults
    for field, default_val in config.get('defaults', {}).items():
        if field not in insert_data:
            insert_data[field] = default_val

    # Agregar company_id si la tabla tiene RLS
    if config['company_field']:
        user_company = current_user.get('company_id')
        if not user_company:
            raise HTTPException(
                status_code=400,
                detail="Usuario sin company_id asignada",
            )
        insert_data[config['company_field']] = user_company

    # Auto-generar PK (UUID)
    new_id = str(uuid.uuid4())
    insert_data[config['pk']] = new_id

    # Campos de auditoría
    user_id = current_user.get('staff_id') or current_user.get('user_id')
    now = datetime.now()
    insert_data['created_at'] = now
    insert_data['modified_at'] = now
    if user_id:
        insert_data['created_by'] = user_id
        insert_data['modified_by'] = user_id

    # Construir INSERT dinámico
    fields = list(insert_data.keys())
    placeholders = ", ".join(["?"] * len(fields))
    values = [insert_data[f] for f in fields]

    sql = f"INSERT INTO {config['table']} ({', '.join(fields)}) VALUES ({placeholders})"

    try:
        db.execute_non_query(sql, values)
    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("Create data structure error: %s", str(e))
        raise HTTPException(
            status_code=400,
            detail=f"Error al crear registro: datos inválidos",
        )
    except Exception as e:
        logger.error(f"Error creando {entity}: {e}")
        raise HTTPException(
            status_code=400,
            detail=f"Error al crear registro: {str(e)[:200]}",
        )

    # Audit log (no bloqueante)
    _audit_log(
        db, 'CREATE', config, new_id, None, insert_data,
        user_id, current_user.get('company_id'),
    )

    logger.info(f"{entity} creado (id={new_id}) por {user_id}")

    return {
        "id": new_id,
        "message": f"{entity.capitalize()} creado correctamente",
    }


@router.put("/{entity}/{record_id}")
@catch_api_errors
def update_record(
    entity: str,
    record_id: str,
    body: CRUDUpdateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualiza registro con RLS y audit trail.

    Solo permite actualizar campos en `editable_fields`.
    """
    config = _get_table_config(entity)

    # Verificar nivel de escritura
    if current_user.get('security_level', 0) < config['write_level']:
        raise HTTPException(
            status_code=403,
            detail=f"Requiere nivel {config['write_level']}+ para editar",
        )

    # Obtener registro actual con RLS check
    conditions = [f"{config['pk']} = ?"]
    params = [record_id]
    rls_conds, rls_params = _build_rls_conditions(config, current_user)
    conditions.extend(rls_conds)
    params.extend(rls_params)

    sql = f"SELECT * FROM {config['table']} WHERE {' AND '.join(conditions)}"
    rows = db.execute_query(sql, params)
    if not rows:
        raise HTTPException(status_code=404, detail="Registro no encontrado o sin acceso")

    old_data = rows[0]

    # Filtrar solo campos editables
    update_data = {
        k: v for k, v in body.data.items()
        if k in config['editable_fields']
    }

    if not update_data:
        raise HTTPException(
            status_code=400,
            detail=f"No hay campos editables válidos. Permitidos: {config['editable_fields']}",
        )

    # Agregar auditoría
    user_id = current_user.get('staff_id') or current_user.get('user_id')
    update_data['modified_at'] = datetime.now()
    if user_id:
        update_data['modified_by'] = user_id

    # Construir UPDATE
    set_clause = ", ".join([f"{k} = ?" for k in update_data.keys()])
    values = list(update_data.values()) + [record_id]

    sql = f"UPDATE {config['table']} SET {set_clause} WHERE {config['pk']} = ?"

    try:
        db.execute_non_query(sql, values)
    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("Update data structure error: %s", str(e))
        raise HTTPException(status_code=400, detail="Error al actualizar: datos inválidos")
    except Exception as e:
        logger.error(f"Error actualizando {entity} {record_id}: {e}")
        raise HTTPException(
            status_code=400,
            detail=f"Error al actualizar: {str(e)[:200]}",
        )

    # Audit log
    _audit_log(
        db, 'UPDATE', config, record_id, dict(old_data), update_data,
        user_id, current_user.get('company_id'),
    )

    logger.info(f"{entity} {record_id} actualizado por {user_id}")

    return {"message": f"{entity.capitalize()} actualizado correctamente"}


@router.delete("/{entity}/{record_id}")
@catch_api_errors
def soft_delete_record(
    entity: str,
    record_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Soft-delete: marca is_active=0 con RLS y audit trail.

    No borra físicamente los datos.
    """
    config = _get_table_config(entity)

    # Verificar nivel de delete (mayor que write)
    if current_user.get('security_level', 0) < config['delete_level']:
        raise HTTPException(
            status_code=403,
            detail=f"Requiere nivel {config['delete_level']}+ para eliminar",
        )

    # Obtener registro actual con RLS check
    conditions = [f"{config['pk']} = ?"]
    params = [record_id]
    rls_conds, rls_params = _build_rls_conditions(config, current_user)
    conditions.extend(rls_conds)
    params.extend(rls_params)

    sql = f"SELECT * FROM {config['table']} WHERE {' AND '.join(conditions)}"
    rows = db.execute_query(sql, params)
    if not rows:
        raise HTTPException(status_code=404, detail="Registro no encontrado o sin acceso")

    old_data = rows[0]

    # Soft-delete
    user_id = current_user.get('staff_id') or current_user.get('user_id')
    try:
        db.execute_non_query(
            f"""
            UPDATE {config['table']}
            SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
            WHERE {config['pk']} = ?
            """,
            [user_id, record_id],
        )
    except (KeyError, TypeError, IndexError, ValueError) as e:
        logger.debug("Delete data structure error: %s", str(e))
        raise HTTPException(status_code=400, detail="Error al eliminar: datos inválidos")
    except Exception as e:
        # Algunas tablas pueden no tener is_active — log y continuar
        logger.warning(f"Soft-delete fallback para {entity}: {e}")
        raise HTTPException(
            status_code=400,
            detail=f"Error al eliminar: {str(e)[:200]}",
        )

    _audit_log(
        db, 'DELETE', config, record_id, dict(old_data), {'is_active': 0},
        user_id, current_user.get('company_id'),
    )

    logger.info(f"{entity} {record_id} eliminado (soft) por {user_id}")

    return {"message": f"{entity.capitalize()} eliminado correctamente"}
