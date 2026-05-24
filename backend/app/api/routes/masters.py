"""Rutas API para Datos Maestros - PaverBD v27"""
from fastapi import APIRouter, Depends
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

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
