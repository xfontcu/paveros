"""
paveros/control_fixtures.py — Utillajes de control (engineering.control_fixtures).

Tabla NUEVA — no existia en PaverBD (agente confirmo vacio total).
Decision 4 + Decision 3 (ADR-004): el utillaje de control comparte ciclo de
vida con la pieza que controla; se retira AUTOMATICAMENTE cuando el producto
entra en EOP via trigger tr_products_eop_retires_fixtures.

Endpoints:
  GET  /paveros/control-fixtures                          — lista filtrable
  POST /paveros/control-fixtures                          — alta utillaje
  GET  /paveros/fixture-lifecycle-log/{fixture_id}        — historial eventos
"""
import logging
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import (
    ControlFixtureCreateRequest,
    ControlFixtureResponse,
    FixtureLifecycleLogResponse,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get(
    "/control-fixtures",
    response_model=List[ControlFixtureResponse],
    summary="Listar utillajes de control PaverOS",
    description=(
        "Devuelve utillajes de control (calibres, plantillas dimensionales, etc.) "
        "de engineering.control_fixtures. "
        "Filtrable por lifecycle_status (active | calibration | retired). "
        "Aplica RLS por company_id."
    ),
)
@handle_api_error
@catch_api_errors
def list_control_fixtures(
    lifecycle_status: Optional[str] = Query(None, description="active | calibration | retired"),
    product_id: Optional[str] = Query(None, description="UUID pieza controlada"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista utillajes de control activos de la empresa del usuario."""
    rls_sql, rls_params = rls_company_filter(current_user, "cf.")

    conds = [rls_sql]
    params: list = list(rls_params)

    if lifecycle_status:
        conds.append("cf.lifecycle_status = ?")
        params.append(lifecycle_status)

    if product_id:
        conds.append("cf.product_id = ?")
        params.append(product_id)

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT cf.id, cf.code, cf.description, cf.product_id,
                   cf.manufacturer_id, cf.lifecycle_status,
                   cf.calibration_interval_days,
                   cf.last_calibration_date, cf.next_calibration_date,
                   cf.company_id, cf.created_at
            FROM engineering.control_fixtures cf
            WHERE {where}
            ORDER BY cf.code ASC""",
        params,
    )


@router.post(
    "/control-fixtures",
    status_code=201,
    response_model=ControlFixtureResponse,
    summary="Crear utillaje de control PaverOS",
    description=(
        "Alta de nuevo utillaje de control. "
        "Requiere permiso engineering.write. "
        "El product_id vincula el utillaje a la pieza: cuando la pieza entre "
        "en EOP, el trigger tr_products_eop_retires_fixtures retira el utillaje "
        "automaticamente (Decision 4, ADR-004)."
    ),
)
@handle_api_error
@catch_api_errors
def create_control_fixture(
    data: ControlFixtureCreateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Crea un utillaje de control en engineering.control_fixtures."""
    existing = db.execute_query(
        "SELECT id FROM engineering.control_fixtures WHERE code = ? AND company_id = ?",
        [data.code, data.company_id],
    )
    if existing:
        raise HTTPException(
            status_code=409,
            detail=f"Ya existe un utillaje con code='{data.code}' para company_id={data.company_id}",
        )

    result = db.execute_query(
        """INSERT INTO engineering.control_fixtures
               (code, description, product_id, manufacturer_id,
                calibration_interval_days, last_calibration_date,
                next_calibration_date, company_id, lifecycle_status)
           OUTPUT inserted.id, inserted.code, inserted.description,
                  inserted.product_id, inserted.manufacturer_id,
                  inserted.lifecycle_status, inserted.calibration_interval_days,
                  inserted.last_calibration_date, inserted.next_calibration_date,
                  inserted.company_id, inserted.created_at
           VALUES (?,?,?,?,?,?,?,'active',?)""",
        [
            data.code,
            data.description,
            str(data.product_id),
            str(data.manufacturer_id),
            data.calibration_interval_days,
            data.last_calibration_date,
            data.next_calibration_date,
            data.company_id,
        ],
    )
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear utillaje de control")
    return result[0]


@router.get(
    "/fixture-lifecycle-log/{fixture_id}",
    response_model=List[FixtureLifecycleLogResponse],
    summary="Historial de ciclo de vida de utillaje de control",
    description=(
        "Devuelve todos los eventos del log de ciclo de vida de un utillaje "
        "(calibraciones, cambios de estado, retirada automatica EOP). "
        "Tabla engineering.fixture_lifecycle_log, orden cronologico."
    ),
)
@handle_api_error
@catch_api_errors
def get_fixture_lifecycle_log(
    fixture_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Devuelve el log de ciclo de vida de un utillaje especifico."""
    fixture = db.execute_query(
        "SELECT id FROM engineering.control_fixtures WHERE id = ?",
        [fixture_id],
    )
    if not fixture:
        raise HTTPException(status_code=404, detail="Utillaje de control no encontrado")

    return db.execute_query(
        """SELECT id, fixture_id, event_type, event_date,
                  performed_by, notes, from_status, to_status
           FROM engineering.fixture_lifecycle_log
           WHERE fixture_id = ?
           ORDER BY event_date ASC""",
        [fixture_id],
    )
