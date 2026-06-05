"""Rutas API para Datos Maestros - PaverBD v27"""
import re
from fastapi import APIRouter, Depends, HTTPException, status, Query
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.schemas.masters import ProcessTypeCreate

router = APIRouter()


@router.get("/enum-values")
@catch_api_errors
def get_enum_values(
    table: str = Query(..., pattern=r"^[a-z_]+\.[a-z_]+$",
                       description="schema.tabla (lowercase, snake_case)"),
    column: str = Query(..., pattern=r"^[a-z_]+$",
                        description="columna (lowercase, snake_case)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lee CK_constraint de BD y devuelve valores válidos del enum.

    Single source of truth para dropdowns frontend: en lugar de hardcodear
    opciones en React, el frontend pregunta a BD qué valores acepta una
    columna con CHECK constraint. Evita drift como bug product_type 2026-05-29.
    Alineado arquitectura enjambre: misma respuesta en todas las cajas (réplica RO).
    """
    rows = db.execute_query(
        """
        SELECT cc.definition
        FROM sys.check_constraints cc
        INNER JOIN sys.columns c
            ON c.object_id = cc.parent_object_id
           AND c.column_id = cc.parent_column_id
        WHERE cc.parent_object_id = OBJECT_ID(?)
          AND c.name = ?
        """,
        [table, column]
    )
    if not rows:
        raise HTTPException(404, f"No CHECK constraint en {table}.{column}")

    definition = rows[0]["definition"] or ""
    matches = re.findall(r"'([^']+)'", definition)
    values = list(dict.fromkeys(matches))

    if not values:
        raise HTTPException(
            422,
            f"CHECK constraint en {table}.{column} no contiene valores literal "
            f"extraíbles. Definición: {definition[:200]}"
        )

    return {"table": table, "column": column, "values": values, "raw_definition": definition}


@router.get("/materials")
@catch_api_errors
def list_materials(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    return db.execute_query(
        "SELECT id, code, name, material_group, density_kg_m3, hardness_hrc, tensile_strength_mpa "
        "FROM master.materials WHERE is_active = 1 ORDER BY name"
    )


@router.get("/coatings")
@catch_api_errors
def list_coatings(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    return db.execute_query(
        "SELECT id, code, name, coating_type, max_temperature_c, friction_coefficient "
        "FROM master.coatings WHERE is_active = 1 ORDER BY name"
    )


@router.get("/suppliers")
@catch_api_errors
def list_suppliers(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    return db.execute_query(
        "SELECT id, code, name, supplier_type, country_code, is_homologated, lead_time_days "
        "FROM master.suppliers WHERE is_active = 1 ORDER BY name"
    )


@router.get("/locations")
@catch_api_errors
def list_locations(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    rls_sql, rls_params = rls_company_filter(current_user, "l.")
    return db.execute_query(
        f"SELECT l.id, l.company_id, l.code, l.name, l.location_type, l.parent_location_id "
        f"FROM master.locations l WHERE l.is_active = 1 AND {rls_sql} ORDER BY l.company_id, l.name",
        rls_params
    )


@router.get("/process-types")
@catch_api_errors
def list_process_types(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    return db.execute_query(
        "SELECT id, code, name, description FROM engineering.process_types WHERE is_active = 1 ORDER BY name"
    )


@router.post("/process-types", status_code=status.HTTP_201_CREATED)
@catch_api_errors
def create_process_type(
    payload: ProcessTypeCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Alta de nuevo tipo de proceso. Requiere permiso masters.write (ROL47 L7).

    Verifica:
    - Permiso 'masters.write' en los permisos del usuario actual.
    - Unicidad de code en engineering.process_types (case-insensitive).
    Inserta con NEWID() como PK y is_active = 1.
    """
    perms: list[str] = current_user.get("permissions", [])
    security_level: int = current_user.get("security_level", 0)
    if "masters.write" not in perms and security_level < 7:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Permiso insuficiente: se requiere masters.write (ROL47 L7).",
        )

    # Unicidad de code
    existing = db.execute_scalar(
        "SELECT COUNT(1) FROM engineering.process_types WHERE LOWER(code) = LOWER(?)",
        [payload.code],
    )
    if existing and int(existing) > 0:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Ya existe un tipo de proceso con code '{payload.code}'.",
        )

    db.execute_non_query(
        """
        INSERT INTO engineering.process_types (id, code, name, description, is_active, created_at)
        VALUES (NEWID(), ?, ?, ?, 1, GETUTCDATE())
        """,
        [payload.code, payload.name, payload.description],
    )

    created = db.execute_query(
        "SELECT id, code, name, description FROM engineering.process_types WHERE LOWER(code) = LOWER(?)",
        [payload.code],
    )
    return created[0] if created else {"code": payload.code, "name": payload.name}


@router.get("/milestone-delay-reasons")
@catch_api_errors
def list_milestone_delay_reasons(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Devuelve los motivos de retraso de hitos activos.

    Campo 'name' seleccionado segun locale del usuario (lang en staff o header Accept-Language).
    Usado por ExternalProjectDetail → DelayMilestoneModal (Zero-Typing).
    """
    locale = (current_user.get("lang") or "es").lower()[:2]
    col_map = {"es": "name_es", "ca": "name_ca", "en": "name_en", "pt": "name_pt"}
    name_col = col_map.get(locale, "name_es")
    # SEC-H01: name_col solo puede ser uno de los 4 valores del map — seguro usar en f-string
    rows = db.execute_query(
        f"SELECT id, code, {name_col} AS name, category "
        f"FROM master.milestone_delay_reasons WHERE is_active = 1 ORDER BY id",
    )
    return rows


@router.get("/press-lines")
@catch_api_errors
def list_press_lines(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    rls_sql, rls_params = rls_company_filter(current_user, "pl.")
    return db.execute_query("""
        SELECT pl.id, pl.company_id, pl.code, pl.name, pl.tonnage_tons,
               pl.table_length_mm, pl.table_width_mm, pl.strokes_per_minute,
               l.name AS location_name
        FROM engineering.press_lines pl
        LEFT JOIN master.locations l ON l.id = pl.location_id
        WHERE pl.is_active = 1 AND """ + rls_sql + """ ORDER BY pl.company_id, pl.name
    """, rls_params)
