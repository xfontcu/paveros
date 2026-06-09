"""V681 IATF Recambios R3 — lot traceability FIFO cradle-to-grave.

4 endpoints:
  - POST   /api/v1/spare-parts/lot-trace                              → crear envío
  - GET    /api/v1/spare-parts/lot-trace/{lot_trace_id}               → ver uno
  - GET    /api/v1/spare-parts/lot-trace/spare/{spare_part_id}        → ver todos por spare
  - POST   /api/v1/spare-parts/lot-trace/{lot_trace_id}/return        → marcar devolución

Tabla: maintenance.spare_part_lot_traceability (V681).
RLS 4-dim: fn_rls_dept_company_demo (heredado V670).
Concilio firma: 7 expertos (Rol 1 BD + 4 DevOps + 9 Logistics + 19 QA + 29 Supply Chain + 35 Calidad + 38 ISO 25010).

Reglas de negocio (server-side):
  - quantity_shipped <= stock_disponible spare_part_inventory
  - production_lot regex ^[A-Z]{1,3}-\\d{4,8}-[A-Z0-9]{2,6}$
  - fifo_position asignado por IDENTITY (no exponer al cliente)
  - hash_chain opcional SHA-256(prev_row_hash || row_data) si AUDIT_CHAIN habilitado
"""
import logging
from typing import List, Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Request

from app.api.dependencies import (
    SecurityLevel,
    get_current_user,
    require_security_level,
    rls_company_filter,
)
from app.api.error_handler import handle_api_error
from app.database import Database, get_db
from app.middleware.rate_limit import limiter
from app.schemas.spare_part_traceability import (
    SparePartLotTraceCreate,
    SparePartLotTraceResponse,
    SparePartLotTraceReturn,
)

logger = logging.getLogger(__name__)
router = APIRouter()


def _row_to_response(row: dict) -> dict:
    """Mapea fila BD a dict-respuesta canónico, ocultando hash_chain binario."""
    if not row:
        return {}
    out = dict(row)
    # No exponer hash_chain binario al cliente — opcional auditoría interna
    out.pop("hash_chain", None)
    out.pop("audit_ledger_id", None)
    return out


# ══════════════════════════════════════════════════════════════════════════
# POST /api/v1/spare-parts/lot-trace — crear envío
# ══════════════════════════════════════════════════════════════════════════

@router.post("/lot-trace", status_code=201, response_model=SparePartLotTraceResponse)
@limiter.limit("60/minute")
@handle_api_error
async def create_lot_trace(
    request: Request,
    payload: SparePartLotTraceCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Crea entrada lot traceability (envío spare a cliente).

    Requiere security_level >= 2 (WRITE).
    Validación stock: quantity_shipped <= available_qty del spare_part_inventory.
    """
    company_id = current_user.get("company_id")
    staff_id = current_user.get("staff_id")

    # 1) Verificar spare_part existe y obtener stock disponible (RLS filtra automáticamente)
    # spare_part_inventory es un registro POR INSTANCIA física (no hay columna de cantidad);
    # una instancia es disponible para envío cuando status='disponible' (CK_spi_status_valid).
    # available_qty = 1 si la instancia está disponible, 0 en cualquier otro estado.
    spare_rows = db.execute_query(
        """
        SELECT TOP 1 id,
               CASE WHEN status = 'disponible' THEN 1 ELSE 0 END AS available_qty,
               company_id
        FROM maintenance.spare_part_inventory
        WHERE id = ? AND is_active = 1
        """,
        [str(payload.spare_part_id)],
    )
    if not spare_rows:
        # 404 garantiza filtro RLS cross-company (Paver no ve recambios Relem)
        raise HTTPException(status_code=404, detail="Spare part no encontrado o sin acceso")

    spare_row = spare_rows[0]
    available = int(spare_row.get("available_qty") or 0)
    if payload.quantity_shipped > available:
        raise HTTPException(
            status_code=409,
            detail={
                "code": "V681_INSUFFICIENT_STOCK",
                "message": f"quantity_shipped={payload.quantity_shipped} excede available_qty={available}",
                "available_qty": available,
                "quantity_shipped": payload.quantity_shipped,
            },
        )

    # 2) INSERT lot trace (fifo_position auto IDENTITY) + OUTPUT id + fifo_position
    insert_sql = """
        INSERT INTO maintenance.spare_part_lot_traceability
            (spare_part_id, customer_id, material_lot_id, production_lot, customer_po_number,
             quantity_shipped, ship_address_country, ship_carrier, ship_tracking_ref,
             company_id, created_by, shipped_at)
        OUTPUT CAST(INSERTED.lot_trace_id AS VARCHAR(36)) AS lot_trace_id,
               INSERTED.fifo_position,
               CONVERT(VARCHAR(33), INSERTED.shipped_at, 126) AS shipped_at,
               CONVERT(VARCHAR(33), INSERTED.created_at, 126) AS created_at
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, SYSUTCDATETIME())
    """
    rows = db.execute_query(
        insert_sql,
        [
            str(payload.spare_part_id),
            str(payload.customer_id) if payload.customer_id else None,
            str(payload.material_lot_id) if payload.material_lot_id else None,
            payload.production_lot,
            payload.customer_po_number,
            payload.quantity_shipped,
            payload.ship_address_country,
            payload.ship_carrier,
            payload.ship_tracking_ref,
            company_id,
            staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar lot_trace")

    out = rows[0]
    return SparePartLotTraceResponse(
        lot_trace_id=out["lot_trace_id"],
        spare_part_id=payload.spare_part_id,
        customer_id=payload.customer_id,
        material_lot_id=payload.material_lot_id,
        production_lot=payload.production_lot,
        customer_po_number=payload.customer_po_number,
        quantity_shipped=payload.quantity_shipped,
        fifo_position=int(out["fifo_position"]),
        shipped_at=out.get("shipped_at"),
        returned_at=None,
        returned_reason=None,
        ship_address_country=payload.ship_address_country,
        ship_carrier=payload.ship_carrier,
        ship_tracking_ref=payload.ship_tracking_ref,
        company_id=str(company_id) if company_id is not None else None,
        created_at=out.get("created_at"),
    )


# ══════════════════════════════════════════════════════════════════════════
# GET /api/v1/spare-parts/lot-trace/{lot_trace_id}
# ══════════════════════════════════════════════════════════════════════════

@router.get("/lot-trace/{lot_trace_id}", response_model=SparePartLotTraceResponse)
@limiter.limit("120/minute")
@handle_api_error
async def get_lot_trace(
    request: Request,
    lot_trace_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtiene un lot_trace por id. RLS filtra cross-company y cross-dept."""
    rows = db.execute_query(
        """
        SELECT CAST(lot_trace_id AS VARCHAR(36)) AS lot_trace_id,
               CAST(spare_part_id AS VARCHAR(36)) AS spare_part_id,
               CAST(customer_id AS VARCHAR(36)) AS customer_id,
               CAST(material_lot_id AS VARCHAR(36)) AS material_lot_id,
               production_lot, customer_po_number, quantity_shipped, fifo_position,
               CONVERT(VARCHAR(33), shipped_at, 126) AS shipped_at,
               CONVERT(VARCHAR(33), returned_at, 126) AS returned_at,
               returned_reason,
               ship_address_country, ship_carrier, ship_tracking_ref,
               CAST(company_id AS VARCHAR(64)) AS company_id,
               CONVERT(VARCHAR(33), created_at, 126) AS created_at
        FROM maintenance.spare_part_lot_traceability
        WHERE lot_trace_id = ?
        """,
        [str(lot_trace_id)],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Lot trace no encontrado")
    return SparePartLotTraceResponse(**_row_to_response(rows[0]))


# ══════════════════════════════════════════════════════════════════════════
# GET /api/v1/spare-parts/lot-trace/spare/{spare_part_id}
# ══════════════════════════════════════════════════════════════════════════

@router.get("/lot-trace/spare/{spare_part_id}", response_model=List[SparePartLotTraceResponse])
@limiter.limit("60/minute")
@handle_api_error
async def list_lot_traces_for_spare(
    request: Request,
    spare_part_id: UUID,
    include_returned: bool = Query(default=True, description="Incluir entries devueltas"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista lot_traces de un spare ordenados por fifo_position ascendente.

    FIFO garantiza orden cradle-to-grave para auditor externo.
    """
    sql = """
        SELECT CAST(lot_trace_id AS VARCHAR(36)) AS lot_trace_id,
               CAST(spare_part_id AS VARCHAR(36)) AS spare_part_id,
               CAST(customer_id AS VARCHAR(36)) AS customer_id,
               CAST(material_lot_id AS VARCHAR(36)) AS material_lot_id,
               production_lot, customer_po_number, quantity_shipped, fifo_position,
               CONVERT(VARCHAR(33), shipped_at, 126) AS shipped_at,
               CONVERT(VARCHAR(33), returned_at, 126) AS returned_at,
               returned_reason,
               ship_address_country, ship_carrier, ship_tracking_ref,
               CAST(company_id AS VARCHAR(64)) AS company_id,
               CONVERT(VARCHAR(33), created_at, 126) AS created_at
        FROM maintenance.spare_part_lot_traceability
        WHERE spare_part_id = ?
    """
    params = [str(spare_part_id)]
    if not include_returned:
        sql += " AND returned_at IS NULL"
    sql += " ORDER BY fifo_position ASC"

    rows = db.execute_query(sql, params)
    return [SparePartLotTraceResponse(**_row_to_response(r)) for r in rows]


# ══════════════════════════════════════════════════════════════════════════
# POST /api/v1/spare-parts/lot-trace/{lot_trace_id}/return — marcar devolución
# ══════════════════════════════════════════════════════════════════════════

@router.post("/lot-trace/{lot_trace_id}/return", response_model=SparePartLotTraceResponse)
@limiter.limit("30/minute")
@handle_api_error
async def return_lot_trace(
    request: Request,
    lot_trace_id: UUID,
    payload: SparePartLotTraceReturn,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Marca un lot_trace como devuelto.

    No permite re-marcar (returned_at IS NULL gate).
    Link opcional a sistema RMA externo (V685 R18 puede enlazar 8D después).
    """
    # 1) Verificar existe y no ha sido devuelto ya
    rows = db.execute_query(
        """
        SELECT TOP 1 lot_trace_id, returned_at
        FROM maintenance.spare_part_lot_traceability
        WHERE lot_trace_id = ?
        """,
        [str(lot_trace_id)],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Lot trace no encontrado")
    if rows[0].get("returned_at") is not None:
        raise HTTPException(
            status_code=409,
            detail={
                "code": "V681_ALREADY_RETURNED",
                "message": "Lot trace ya fue marcado como devuelto",
            },
        )

    # 2) UPDATE (RLS filtra automáticamente)
    update_sql = """
        UPDATE maintenance.spare_part_lot_traceability
        SET returned_at = SYSUTCDATETIME(),
            returned_reason = ?,
            rma_id = ?,
            modified_at = SYSUTCDATETIME(),
            modified_by = ?
        OUTPUT CAST(INSERTED.lot_trace_id AS VARCHAR(36)) AS lot_trace_id,
               CAST(INSERTED.spare_part_id AS VARCHAR(36)) AS spare_part_id,
               CAST(INSERTED.customer_id AS VARCHAR(36)) AS customer_id,
               CAST(INSERTED.material_lot_id AS VARCHAR(36)) AS material_lot_id,
               INSERTED.production_lot, INSERTED.customer_po_number,
               INSERTED.quantity_shipped, INSERTED.fifo_position,
               CONVERT(VARCHAR(33), INSERTED.shipped_at, 126) AS shipped_at,
               CONVERT(VARCHAR(33), INSERTED.returned_at, 126) AS returned_at,
               INSERTED.returned_reason,
               INSERTED.ship_address_country, INSERTED.ship_carrier, INSERTED.ship_tracking_ref,
               CAST(INSERTED.company_id AS VARCHAR(64)) AS company_id,
               CONVERT(VARCHAR(33), INSERTED.created_at, 126) AS created_at
        WHERE lot_trace_id = ?
    """
    updated = db.execute_query(
        update_sql,
        [
            payload.returned_reason,
            str(payload.rma_id) if payload.rma_id else None,
            current_user.get("staff_id"),
            str(lot_trace_id),
        ],
    )
    if not updated:
        raise HTTPException(status_code=404, detail="Lot trace no encontrado")
    return SparePartLotTraceResponse(**_row_to_response(updated[0]))
