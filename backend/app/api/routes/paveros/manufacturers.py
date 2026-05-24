"""
paveros/manufacturers.py — Fabricantes y talleres internos (master.manufacturers).

Unifica proveedores externos e talleres internos Paver/Relem/Fontime en
una sola tabla maestra. manufacturer_id es NOT NULL en component_instances
(Decision 13, ADR-004).

Endpoints:
  GET  /paveros/manufacturers         — lista paginable por tipo
  POST /paveros/manufacturers         — alta nuevo fabricante (masters.write)
"""
import logging
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import ManufacturerCreateRequest, ManufacturerResponse

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/manufacturers",
    response_model=List[ManufacturerResponse],
    summary="Listar fabricantes PaverOS",
    description=(
        "Devuelve fabricantes externos y talleres internos registrados en master.manufacturers. "
        "Filtrable por manufacturer_type (external | internal_workshop). "
        "Usado en dropdowns Zero-Typing al crear component_instances."
    ),
)
@handle_api_error
@catch_api_errors
def list_manufacturers(
    manufacturer_type: Optional[str] = Query(None, description="Filtrar por tipo: external | internal_workshop"),
    search: Optional[str] = Query(None, description="Buscar por nombre o codigo"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista fabricantes activos, opcionalmente filtrados por tipo o busqueda de texto."""
    conds = ["is_active = 1"]
    params: list = []

    if manufacturer_type:
        conds.append("manufacturer_type = ?")
        params.append(manufacturer_type)

    if search:
        conds.append("(name LIKE ? OR code LIKE ?)")
        params.extend([f"%{search}%", f"%{search}%"])

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT id, code, name, manufacturer_type, country_code,
                   tax_id, contact_email, contact_phone, company_id,
                   is_active, created_at, modified_at
            FROM master.manufacturers
            WHERE {where}
            ORDER BY name ASC""",
        params,
    )


@router.post(
    "/manufacturers",
    status_code=201,
    response_model=ManufacturerResponse,
    summary="Crear fabricante PaverOS",
    description=(
        "Alta de nuevo fabricante externo o taller interno. "
        "Requiere permiso masters.write. "
        "El campo code debe ser unico en master.manufacturers."
    ),
)
@handle_api_error
@catch_api_errors
def create_manufacturer(
    data: ManufacturerCreateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("masters.write")),
):
    """Crea un fabricante/taller interno en master.manufacturers."""
    # Verificar unicidad de code antes de insertar
    existing = db.execute_query(
        "SELECT id FROM master.manufacturers WHERE code = ?",
        [data.code],
    )
    if existing:
        raise HTTPException(
            status_code=409,
            detail=f"Ya existe un fabricante con code='{data.code}'",
        )

    result = db.execute_query(
        """INSERT INTO master.manufacturers
               (code, name, manufacturer_type, country_code,
                tax_id, contact_email, contact_phone, company_id)
           OUTPUT inserted.id, inserted.code, inserted.name,
                  inserted.manufacturer_type, inserted.country_code,
                  inserted.tax_id, inserted.contact_email, inserted.contact_phone,
                  inserted.company_id, inserted.is_active,
                  inserted.created_at, inserted.modified_at
           VALUES (?,?,?,?,?,?,?,?)""",
        [
            data.code,
            data.name,
            data.manufacturer_type.value,
            data.country_code,
            data.tax_id,
            data.contact_email,
            data.contact_phone,
            data.company_id,
        ],
    )
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear fabricante")
    return result[0]
