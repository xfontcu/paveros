"""Rutas API para Datos Maestros - PaverBD v27"""
from fastapi import APIRouter, Depends, HTTPException, status
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.schemas.masters import ProcessTypeCreate

router = APIRouter()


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


@router.get("/press-lines")
@catch_api_errors
def list_press_lines(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    rls_sql, rls_params = rls_company_filter(current_user, "pl.")
    return db.execute_query(f"""
        SELECT pl.id, pl.company_id, pl.code, pl.name, pl.tonnage_tons,
               pl.table_length_mm, pl.table_width_mm, pl.strokes_per_minute,
               l.name AS location_name
        FROM engineering.press_lines pl
        LEFT JOIN master.locations l ON l.id = pl.location_id
        WHERE pl.is_active = 1 AND {rls_sql} ORDER BY pl.company_id, pl.name
    """, rls_params)
