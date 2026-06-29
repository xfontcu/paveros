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
    """Lista fabricantes activos, opcionalmente filtrados por tipo o busqueda de texto.

    Esquema real STAGING (master.manufacturers):
      manufacturer_id (uniqueidentifier), manufacturer_code (nvarchar),
      manufacturer_type (nvarchar libre), company_id (uniqueidentifier),
      legal_name (nvarchar), country_code (nchar), is_active (bit),
      created_at/updated_at (datetime2).
    Los campos del response_model sin columna real (tax_id, contact_email,
    contact_phone, company_id:int) se sirven como NULL/CAST seguro. El enum
    manufacturer_type se normaliza (LOWER + CASE) a 'external'/'internal_workshop'.
    """
    conds = ["is_active = 1"]
    params: list = []

    if manufacturer_type:
        # Filtra sobre el tipo normalizado a los miembros validos del enum.
        conds.append(
            "(CASE LOWER(LTRIM(RTRIM(manufacturer_type))) "
            " WHEN 'internal_workshop' THEN 'internal_workshop' "
            " WHEN 'internal' THEN 'internal_workshop' "
            " WHEN 'workshop' THEN 'internal_workshop' "
            " ELSE 'external' END) = ?"
        )
        params.append(manufacturer_type)

    if search:
        conds.append("(manufacturer_code LIKE ? OR legal_name LIKE ?)")
        params.extend([f"%{search}%", f"%{search}%"])

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT manufacturer_id AS id,
                   manufacturer_code AS code,
                   legal_name AS name,
                   CASE LOWER(LTRIM(RTRIM(manufacturer_type)))
                        WHEN 'internal_workshop' THEN 'internal_workshop'
                        WHEN 'internal' THEN 'internal_workshop'
                        WHEN 'workshop' THEN 'internal_workshop'
                        ELSE 'external'
                   END AS manufacturer_type,
                   country_code,
                   CAST(NULL AS NVARCHAR(30))  AS tax_id,
                   CAST(NULL AS NVARCHAR(120)) AS contact_email,
                   CAST(NULL AS NVARCHAR(30))  AS contact_phone,
                   CAST(NULL AS INT)           AS company_id,
                   is_active,
                   created_at,
                   updated_at AS modified_at
            FROM master.manufacturers
            WHERE {where}
            ORDER BY legal_name ASC""",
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
    """Crea un fabricante/taller interno en master.manufacturers.

    Esquema real STAGING (verificado en sys.check_constraints):
      - CK_manufacturers_type: manufacturer_type IN ('external','internal').
      - CK_manufacturers_type_refs:
          internal -> company_id (uniqueidentifier) NOT NULL, supplier_id NULL
          external -> supplier_id (uniqueidentifier) NOT NULL, company_id NULL

    El contrato (ManufacturerCreateRequest) expone manufacturer_type como
    external|internal_workshop y company_id:int (sin mapeo real a empresa). Por eso:
      - internal_workshop -> se inserta type 'internal' con la empresa del usuario
        autenticado (current_user['company_id'] = GUID de empresa del JWT).
      - external -> exige supplier_id que el contrato NO provee -> 422 (no 5xx).
    Las columnas tax_id/contact_email/contact_phone no existen en la tabla -> se
    sirven como NULL en la respuesta; company_id real es uniqueidentifier (no int).
    """
    # Verificar unicidad de code antes de insertar (columna real: manufacturer_code)
    existing = db.execute_query(
        "SELECT manufacturer_id FROM master.manufacturers WHERE manufacturer_code = ?",
        [data.code],
    )
    if existing:
        raise HTTPException(
            status_code=409,
            detail=f"Ya existe un fabricante con code='{data.code}'",
        )

    # Mapear el enum del contrato al valor real del CHECK + resolver refs obligatorias.
    if data.manufacturer_type == ManufacturerTypeEnum.INTERNAL_WORKSHOP:
        db_type = "internal"
        company_val = current_user.get("company_id")
        supplier_val = None
        if not company_val:
            raise HTTPException(
                status_code=422,
                detail=(
                    "No se puede determinar la empresa del taller interno "
                    "(falta company_id en el usuario autenticado)."
                ),
            )
    else:  # ManufacturerTypeEnum.EXTERNAL
        # CK_manufacturers_type_refs exige supplier_id para externos; el contrato
        # actual no lo expone -> error de cliente explicito, nunca 5xx.
        raise HTTPException(
            status_code=422,
            detail=(
                "El alta de fabricante externo requiere un supplier_id (proveedor) "
                "que este endpoint no admite todavia. Registre primero el proveedor."
            ),
        )

    result = db.execute_query(
        """DECLARE @tmp TABLE (manufacturer_id UNIQUEIDENTIFIER);
           INSERT INTO master.manufacturers
               (manufacturer_id, manufacturer_code, legal_name,
                manufacturer_type, company_id, supplier_id, country_code, is_active)
           OUTPUT inserted.manufacturer_id INTO @tmp
           VALUES (NEWID(), ?, ?, ?, ?, ?, ?, 1);
           SELECT m.manufacturer_id            AS id,
                  m.manufacturer_code          AS code,
                  m.legal_name                 AS name,
                  CASE LOWER(LTRIM(RTRIM(m.manufacturer_type)))
                       WHEN 'internal_workshop' THEN 'internal_workshop'
                       WHEN 'internal' THEN 'internal_workshop'
                       WHEN 'workshop' THEN 'internal_workshop'
                       ELSE 'external'
                  END                          AS manufacturer_type,
                  m.country_code,
                  CAST(NULL AS NVARCHAR(30))   AS tax_id,
                  CAST(NULL AS NVARCHAR(120))  AS contact_email,
                  CAST(NULL AS NVARCHAR(30))   AS contact_phone,
                  CAST(NULL AS INT)            AS company_id,
                  m.is_active,
                  m.created_at,
                  m.updated_at                 AS modified_at
           FROM master.manufacturers m
           JOIN @tmp t ON t.manufacturer_id = m.manufacturer_id;""",
        [
            data.code,
            data.name,
            db_type,
            company_val,
            supplier_val,
            data.country_code,
        ],
    )
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear fabricante")
    return result[0]
