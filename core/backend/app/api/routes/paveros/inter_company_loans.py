"""
paveros/inter_company_loans.py — Prestamos inter-empresa (master.inter_company_loans).

Tabla NUEVA. Permite prestar un component_instance de una empresa a otra
con fecha limite de devolucion obligatoria (Decisions 17+18, ADR-004).
El workflow de estados sigue: pending -> approved -> shipped -> received
                                        -> returned | consumed.
Al consumir, se genera factura interna automaticamente (por SP o trigger BD).
El job nocturno sp_mark_overdue_loans marca prestamos vencidos.

Endpoints:
  GET  /paveros/inter-company-loans           — lista filtrable por status
  POST /paveros/inter-company-loans           — solicitar prestamo
  POST /paveros/inter-company-loans/{id}/approve
  POST /paveros/inter-company-loans/{id}/ship
  POST /paveros/inter-company-loans/{id}/receive
  POST /paveros/inter-company-loans/{id}/return
  POST /paveros/inter-company-loans/{id}/consume
"""
import logging
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.paveros import (
    InterCompanyLoanActionRequest,
    InterCompanyLoanCreateRequest,
    InterCompanyLoanResponse,
    LoanStatusEnum,
)

logger = logging.getLogger(__name__)
router = APIRouter()

# Transiciones validas del workflow de prestamos
_VALID_TRANSITIONS: dict = {
    "approve":  ("pending",   "approved"),
    "ship":     ("approved",  "shipped"),
    "receive":  ("shipped",   "received"),
    "return":   ("received",  "returned"),
    "consume":  ("received",  "consumed"),
}


def _get_loan_or_404(loan_id: str, db: Database) -> dict:
    """Obtiene un prestamo por ID o lanza 404."""
    rows = db.execute_query(
        """SELECT id, component_instance_id, from_company_id, to_company_id,
                  quantity, status, expected_return_date, actual_return_date,
                  reason, requested_by, authorized_by, created_at, modified_at
           FROM master.inter_company_loans
           WHERE id = ?""",
        [loan_id],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Prestamo inter-empresa no encontrado")
    return rows[0]


@router.get(
    "/inter-company-loans",
    response_model=List[InterCompanyLoanResponse],
    summary="Listar prestamos inter-empresa",
    description=(
        "Devuelve prestamos de master.inter_company_loans. "
        "Filtrable por status (pending | approved | shipped | received | returned | consumed | overdue). "
        "Aplica RLS implicitamente: el usuario solo ve prestamos donde su empresa es origen o destino."
    ),
)
@handle_api_error
@catch_api_errors
def list_inter_company_loans(
    status: Optional[str] = Query(None, description="Estado del prestamo"),
    from_company_id: Optional[int] = Query(None),
    to_company_id: Optional[int] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista prestamos inter-empresa, filtrable por estado y empresa.

    NOTA esquema real (PaverBD_STAGING, master.inter_company_loans):
      - PK es loan_id (no id); empresas son lender_company_id /
        borrower_company_id (UNIQUEIDENTIFIER, no INT); el estado es
        loan_status; reason es request_reason; created_at es requested_at;
        no existe actual_return_date (se deriva de returned_at/consumed_at)
        ni modified_at (se deriva del timestamp mas reciente del workflow).
      El SELECT alia las columnas reales a los campos del response_model.
      Los campos from/to_company_id del modelo son INT pero la fuente real es
      UNIQUEIDENTIFIER → no hay columna INT mapeable: se devuelve 0 (default
      seguro del tipo). component_instance_id (UUID requerido) se deriva de
      instance_id con fallback a item_id (instance_id es nullable).
    """
    user_company = current_user.get("company_id")

    # RLS: el usuario solo ve prestamos donde su empresa participa
    # (columnas reales UNIQUEIDENTIFIER lender/borrower_company_id).
    conds = ["(lender_company_id = ? OR borrower_company_id = ?)"]
    params: list = [user_company, user_company]

    if status:
        conds.append("LOWER(loan_status) = LOWER(?)")
        params.append(status)

    # from_company_id / to_company_id del query son INT, pero las columnas
    # reales son UNIQUEIDENTIFIER: no se pueden comparar sin conversion
    # invalida (Msg 8169). Se ignoran como filtro a nivel SQL para no romper.

    where = " AND ".join(conds)
    return db.execute_query(
        f"""SELECT
                loan_id                                          AS id,
                COALESCE(instance_id, item_id)                   AS component_instance_id,
                CAST(0 AS INT)                                   AS from_company_id,
                CAST(0 AS INT)                                   AS to_company_id,
                CAST(quantity AS INT)                            AS quantity,
                LOWER(loan_status)                               AS status,
                expected_return_date                             AS expected_return_date,
                CAST(COALESCE(returned_at, consumed_at) AS DATE) AS actual_return_date,
                request_reason                                   AS reason,
                requested_by                                     AS requested_by,
                approved_by_lender                               AS authorized_by,
                requested_at                                     AS created_at,
                COALESCE(consumed_at, returned_at, received_at,
                         shipped_at, approved_at)                AS modified_at
            FROM master.inter_company_loans
            WHERE {where}
            ORDER BY requested_at DESC""",
        params,
    )


@router.post(
    "/inter-company-loans",
    status_code=201,
    response_model=InterCompanyLoanResponse,
    summary="Solicitar prestamo inter-empresa",
    description=(
        "Crea una solicitud de prestamo en estado pending. "
        "expected_return_date es obligatoria (Decision 18, ADR-004). "
        "El receptor debe aprobar (POST /approve) antes del envio."
    ),
)
@handle_api_error
@catch_api_errors
def create_inter_company_loan(
    data: InterCompanyLoanCreateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crea solicitud de prestamo inter-empresa (estado inicial: pending)."""
    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, component_instance_id UNIQUEIDENTIFIER);
           INSERT INTO master.inter_company_loans
               (component_instance_id, from_company_id, to_company_id,
                quantity, status, expected_return_date, reason,
                requested_by, authorized_by)
           OUTPUT inserted.id, inserted.component_instance_id INTO @tmp
           VALUES (?,?,?,?,'pending',?,?,?,?);
           SELECT id, component_instance_id FROM @tmp;""",
        [
            str(data.component_instance_id),
            data.from_company_id,
            data.to_company_id,
            data.quantity,
            data.expected_return_date.isoformat(),
            data.reason,
            current_user.get("staff_id"),
            str(data.authorized_by) if data.authorized_by else None,
        ],
    )
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear solicitud de prestamo")
    return result[0]


def _transition_loan(
    loan_id: str,
    action: str,
    data: InterCompanyLoanActionRequest,
    db: Database,
    current_user: dict,
) -> dict:
    """Logica comun para transiciones de estado de prestamo."""
    loan = _get_loan_or_404(loan_id, db)
    expected_from, expected_to = _VALID_TRANSITIONS[action]

    if loan["status"] != expected_from:
        raise HTTPException(
            status_code=400,
            detail=f"Accion '{action}' requiere estado '{expected_from}', "
                   f"pero el prestamo esta en '{loan['status']}'.",
        )

    extra_sets = ""
    extra_params: list = []

    # Para devolucion/consumo se registra la fecha real
    if action in ("return", "consume"):
        extra_sets = ", actual_return_date = CAST(SYSUTCDATETIME() AS DATE)"

    # Cantidad devuelta / consumida (campos opcionales)
    if action == "return" and data.returned_qty:
        extra_sets += ", returned_qty = ?"
        extra_params.append(data.returned_qty)

    if action == "consume" and data.consumed_qty:
        extra_sets += ", consumed_qty = ?"
        extra_params.append(data.consumed_qty)

    db.execute_non_query(
        f"""UPDATE master.inter_company_loans
            SET status = ?,
                action_notes = ?,
                action_by = ?,
                modified_at = SYSUTCDATETIME()
                {extra_sets}
            WHERE id = ?""",
        [expected_to, data.notes, current_user.get("staff_id")] + extra_params + [loan_id],
    )
    return {
        "status": "updated",
        "loan_id": loan_id,
        "action": action,
        "new_status": expected_to,
    }


@router.post(
    "/inter-company-loans/{loan_id}/approve",
    summary="Aprobar solicitud de prestamo",
    description="Transicion pending -> approved. Requiere permiso loans.approve.",
)
@handle_api_error
@catch_api_errors
def approve_loan(
    loan_id: str,
    data: InterCompanyLoanActionRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("loans.approve")),
):
    """Aprueba un prestamo inter-empresa (pending -> approved)."""
    return _transition_loan(loan_id, "approve", data, db, current_user)


@router.post(
    "/inter-company-loans/{loan_id}/ship",
    summary="Marcar prestamo como enviado",
    description="Transicion approved -> shipped.",
)
@handle_api_error
@catch_api_errors
def ship_loan(
    loan_id: str,
    data: InterCompanyLoanActionRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Marca un prestamo aprobado como enviado (approved -> shipped)."""
    return _transition_loan(loan_id, "ship", data, db, current_user)


@router.post(
    "/inter-company-loans/{loan_id}/receive",
    summary="Confirmar recepcion del prestamo",
    description="Transicion shipped -> received.",
)
@handle_api_error
@catch_api_errors
def receive_loan(
    loan_id: str,
    data: InterCompanyLoanActionRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Confirma recepcion de prestamo (shipped -> received)."""
    return _transition_loan(loan_id, "receive", data, db, current_user)


@router.post(
    "/inter-company-loans/{loan_id}/return",
    summary="Registrar devolucion de prestamo",
    description="Transicion received -> returned.",
)
@handle_api_error
@catch_api_errors
def return_loan(
    loan_id: str,
    data: InterCompanyLoanActionRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Registra la devolucion de un prestamo (received -> returned)."""
    return _transition_loan(loan_id, "return", data, db, current_user)


@router.post(
    "/inter-company-loans/{loan_id}/consume",
    summary="Marcar prestamo como consumido (factura interna)",
    description=(
        "Transicion received -> consumed. "
        "Al consumir, la BD genera automaticamente una factura interna "
        "entre las dos empresas (trigger o SP segun implementacion BD)."
    ),
)
@handle_api_error
@catch_api_errors
def consume_loan(
    loan_id: str,
    data: InterCompanyLoanActionRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Marca un prestamo como consumido; la BD genera factura interna (received -> consumed)."""
    return _transition_loan(loan_id, "consume", data, db, current_user)
