"""V682 IATF Recambios R9 — sign-off Concilio Ingeniería pre-fabricación.

5 endpoints:
  - POST   /api/v1/spare-parts/approvals                              → crear DRAFT
  - POST   /api/v1/spare-parts/approvals/{approval_id}/sign-engineering → firma Eng Lead
  - POST   /api/v1/spare-parts/approvals/{approval_id}/sign-quality     → firma Quality Lead
  - POST   /api/v1/spare-parts/approvals/{approval_id}/sign-compliance  → firma Compliance (APPROVED)
  - GET    /api/v1/spare-parts/approvals/pending                        → pendientes por step

Tabla: engineering.spare_part_approvals (V682).
RLS 4-dim heredada V670.
Concilio firma: 4 expertos (Rol 1 BD + 13 Compliance + 26 Lead Engineering + 35 Calidad).

Workflow estados:
  DRAFT  → PENDING_ENG  → PENDING_QC  → PENDING_COMP  → APPROVED
            (sign-eng)      (sign-qc)     (sign-comp)
        ↓ (cualquier paso si security_level >= 7)
  REJECTED

Trigger BD INSTEAD OF DELETE: DENY DELETE retention 5+ años IATF §7.5.3.
"""
import logging
from typing import List, Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Request

from app.api.dependencies import (
    SecurityLevel,
    get_current_user,
    require_security_level,
)
from app.api.error_handler import handle_api_error
from app.database import Database, get_db
from app.middleware.rate_limit import limiter
from app.schemas.spare_part_approvals import (
    SparePartApprovalCreate,
    SparePartApprovalReject,
    SparePartApprovalResponse,
    SparePartApprovalSign,
)

logger = logging.getLogger(__name__)
router = APIRouter()


_BASE_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS approval_id,
           CAST(spare_part_id AS VARCHAR(36)) AS spare_part_id,
           approval_type, revision, status, current_step,
           CAST(engineering_lead_id AS VARCHAR(36)) AS engineering_lead_id,
           CONVERT(VARCHAR(33), engineering_signed_at, 126) AS engineering_signed_at,
           CAST(quality_lead_id AS VARCHAR(36)) AS quality_lead_id,
           CONVERT(VARCHAR(33), quality_signed_at, 126) AS quality_signed_at,
           CAST(compliance_id AS VARCHAR(36)) AS compliance_id,
           CONVERT(VARCHAR(33), compliance_signed_at, 126) AS compliance_signed_at,
           CONVERT(VARCHAR(33), approval_date, 126) AS approval_date,
           rejection_reason,
           CAST(previous_approval_id AS VARCHAR(36)) AS previous_approval_id,
           CAST(ppap_submission_id AS VARCHAR(36)) AS ppap_submission_id,
           CAST(die_id AS VARCHAR(36)) AS die_id,
           CAST(die_component_id AS VARCHAR(36)) AS die_component_id,
           notes,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM engineering.spare_part_approvals
"""


def _fetch_one_or_404(db: Database, approval_id: UUID) -> dict:
    rows = db.execute_query(_BASE_SELECT + " WHERE id = ?", [str(approval_id)])
    if not rows:
        raise HTTPException(status_code=404, detail="Approval no encontrado")
    return rows[0]


# ══════════════════════════════════════════════════════════════════════════
# POST /api/v1/spare-parts/approvals — crear DRAFT, auto → PENDING_ENG
# ══════════════════════════════════════════════════════════════════════════

@router.post("/approvals", status_code=201, response_model=SparePartApprovalResponse)
@limiter.limit("30/minute")
@handle_api_error
async def create_approval(
    request: Request,
    payload: SparePartApprovalCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Crea aprobación nueva en estado DRAFT, transición automática a PENDING_ENG."""
    # Validación: REVISION requiere previous_approval_id
    if payload.approval_type == "REVISION" and not payload.previous_approval_id:
        raise HTTPException(
            status_code=422,
            detail={
                "code": "V682_REVISION_REQUIRES_PREVIOUS",
                "message": "approval_type=REVISION requiere previous_approval_id (hash-chain)",
            },
        )

    company_id = current_user.get("company_id")
    staff_id = current_user.get("staff_id")

    rows = db.execute_query(
        """
        INSERT INTO engineering.spare_part_approvals
            (spare_part_id, approval_type, revision, previous_approval_id,
             ppap_submission_id, die_id, die_component_id, notes,
             status, current_step, company_id, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS approval_id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'PENDING_ENG', 'PENDING_ENG', ?, ?)
        """,
        [
            str(payload.spare_part_id),
            payload.approval_type,
            payload.revision,
            str(payload.previous_approval_id) if payload.previous_approval_id else None,
            str(payload.ppap_submission_id) if payload.ppap_submission_id else None,
            str(payload.die_id) if payload.die_id else None,
            str(payload.die_component_id) if payload.die_component_id else None,
            payload.notes,
            company_id,
            staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar approval")

    approval_id = rows[0]["approval_id"]
    full = _fetch_one_or_404(db, UUID(approval_id))
    return SparePartApprovalResponse(**full)


# ══════════════════════════════════════════════════════════════════════════
# Helper firma 1 paso
# ══════════════════════════════════════════════════════════════════════════

def _sign_step(
    db: Database,
    approval_id: UUID,
    current_user: dict,
    expected_step: str,
    next_step: str,
    column_id: str,
    column_signed_at: str,
    final: bool = False,
    notes: Optional[str] = None,
) -> dict:
    """Firma un paso del workflow.

    Valida estado, actualiza columna_id + signed_at, transiciona current_step.
    Si final=True, calcula approval_date + status='APPROVED' + hash-chain.
    """
    # 1) Verificar estado actual = expected_step
    current = db.execute_query(
        "SELECT TOP 1 status, current_step FROM engineering.spare_part_approvals WHERE id = ?",
        [str(approval_id)],
    )
    if not current:
        raise HTTPException(status_code=404, detail="Approval no encontrado")
    status_val = current[0].get("status")
    current_step = current[0].get("current_step")
    if status_val == "APPROVED":
        raise HTTPException(
            status_code=409,
            detail={"code": "V682_ALREADY_APPROVED", "message": "Approval ya APPROVED"},
        )
    if status_val == "REJECTED":
        raise HTTPException(
            status_code=409,
            detail={"code": "V682_REJECTED", "message": "Approval rechazado, no se puede firmar"},
        )
    if current_step != expected_step:
        raise HTTPException(
            status_code=409,
            detail={
                "code": "V682_OUT_OF_ORDER",
                "message": f"Firma fuera de orden: estado actual={current_step}, requiere={expected_step}",
                "current_step": current_step,
                "expected": expected_step,
            },
        )

    staff_id = current_user.get("staff_id")

    if not final:
        # Firma intermedia
        update_sql = f"""
            UPDATE engineering.spare_part_approvals
            SET {column_id} = ?,
                {column_signed_at} = SYSUTCDATETIME(),
                current_step = ?,
                status = ?,
                modified_at = SYSUTCDATETIME(),
                modified_by = ?,
                notes = COALESCE(?, notes)
            WHERE id = ?
        """
        db.execute_non_query(
            update_sql,
            [staff_id, next_step, next_step, staff_id, notes, str(approval_id)],
        )
    else:
        # Firma final compliance — APPROVED + approval_date + hash-chain (delega a BD)
        # current_hash se calcula vía función BD si existe (V682 trigger),
        # o se setea NULL para que BD trigger lo rellene.
        update_sql = f"""
            UPDATE engineering.spare_part_approvals
            SET {column_id} = ?,
                {column_signed_at} = SYSUTCDATETIME(),
                current_step = 'APPROVED',
                status = 'APPROVED',
                approval_date = SYSUTCDATETIME(),
                modified_at = SYSUTCDATETIME(),
                modified_by = ?,
                notes = COALESCE(?, notes)
            WHERE id = ?
        """
        db.execute_non_query(
            update_sql,
            [staff_id, staff_id, notes, str(approval_id)],
        )

    return _fetch_one_or_404(db, approval_id)


# ══════════════════════════════════════════════════════════════════════════
# POST /api/v1/spare-parts/approvals/{approval_id}/sign-engineering
# ══════════════════════════════════════════════════════════════════════════

@router.post(
    "/approvals/{approval_id}/sign-engineering",
    response_model=SparePartApprovalResponse,
)
@limiter.limit("20/minute")
@handle_api_error
async def sign_engineering(
    request: Request,
    approval_id: UUID,
    payload: SparePartApprovalSign,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Firma Engineering Lead (PENDING_ENG → PENDING_QC). Requiere security_level >= 3."""
    full = _sign_step(
        db,
        approval_id,
        current_user,
        expected_step="PENDING_ENG",
        next_step="PENDING_QC",
        column_id="engineering_lead_id",
        column_signed_at="engineering_signed_at",
        final=False,
        notes=payload.notes,
    )
    return SparePartApprovalResponse(**full)


# ══════════════════════════════════════════════════════════════════════════
# POST /api/v1/spare-parts/approvals/{approval_id}/sign-quality
# ══════════════════════════════════════════════════════════════════════════

@router.post(
    "/approvals/{approval_id}/sign-quality",
    response_model=SparePartApprovalResponse,
)
@limiter.limit("20/minute")
@handle_api_error
async def sign_quality(
    request: Request,
    approval_id: UUID,
    payload: SparePartApprovalSign,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Firma Quality Lead (PENDING_QC → PENDING_COMP). Requiere security_level >= 3."""
    full = _sign_step(
        db,
        approval_id,
        current_user,
        expected_step="PENDING_QC",
        next_step="PENDING_COMP",
        column_id="quality_lead_id",
        column_signed_at="quality_signed_at",
        final=False,
        notes=payload.notes,
    )
    return SparePartApprovalResponse(**full)


# ══════════════════════════════════════════════════════════════════════════
# POST /api/v1/spare-parts/approvals/{approval_id}/sign-compliance
# ══════════════════════════════════════════════════════════════════════════

@router.post(
    "/approvals/{approval_id}/sign-compliance",
    response_model=SparePartApprovalResponse,
)
@limiter.limit("20/minute")
@handle_api_error
async def sign_compliance(
    request: Request,
    approval_id: UUID,
    payload: SparePartApprovalSign,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Firma Compliance final (PENDING_COMP → APPROVED). Requiere security_level >= 4."""
    full = _sign_step(
        db,
        approval_id,
        current_user,
        expected_step="PENDING_COMP",
        next_step="APPROVED",
        column_id="compliance_id",
        column_signed_at="compliance_signed_at",
        final=True,
        notes=payload.notes,
    )
    return SparePartApprovalResponse(**full)


# ══════════════════════════════════════════════════════════════════════════
# POST /api/v1/spare-parts/approvals/{approval_id}/reject — Director only
# ══════════════════════════════════════════════════════════════════════════

@router.post(
    "/approvals/{approval_id}/reject",
    response_model=SparePartApprovalResponse,
)
@limiter.limit("10/minute")
@handle_api_error
async def reject_approval(
    request: Request,
    approval_id: UUID,
    payload: SparePartApprovalReject,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(7)),
):
    """Rechazo Director (security_level >= 7). Pone status=REJECTED en cualquier paso."""
    current = db.execute_query(
        "SELECT TOP 1 status FROM engineering.spare_part_approvals WHERE id = ?",
        [str(approval_id)],
    )
    if not current:
        raise HTTPException(status_code=404, detail="Approval no encontrado")
    if current[0].get("status") == "APPROVED":
        raise HTTPException(
            status_code=409,
            detail={"code": "V682_CANNOT_REJECT_APPROVED", "message": "Approval ya APPROVED, no se puede rechazar"},
        )
    if current[0].get("status") == "REJECTED":
        raise HTTPException(
            status_code=409,
            detail={"code": "V682_ALREADY_REJECTED", "message": "Approval ya rechazado"},
        )
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """
        UPDATE engineering.spare_part_approvals
        SET status = 'REJECTED',
            current_step = 'REJECTED',
            rejection_reason = ?,
            modified_at = SYSUTCDATETIME(),
            modified_by = ?
        WHERE id = ?
        """,
        [payload.rejection_reason, staff_id, str(approval_id)],
    )
    return SparePartApprovalResponse(**_fetch_one_or_404(db, approval_id))


# ══════════════════════════════════════════════════════════════════════════
# GET /api/v1/spare-parts/approvals/pending
# ══════════════════════════════════════════════════════════════════════════

@router.get("/approvals/pending", response_model=List[SparePartApprovalResponse])
@limiter.limit("60/minute")
@handle_api_error
async def list_pending_approvals(
    request: Request,
    step: Optional[str] = Query(
        None,
        description="Filtrar por step: PENDING_ENG | PENDING_QC | PENDING_COMP",
    ),
    spare_part_id: Optional[UUID] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista aprobaciones pendientes (no APPROVED, no REJECTED)."""
    allowed_steps = {"PENDING_ENG", "PENDING_QC", "PENDING_COMP"}
    sql = _BASE_SELECT + " WHERE status NOT IN ('APPROVED','REJECTED')"
    params: List = []
    if step:
        if step not in allowed_steps:
            raise HTTPException(
                status_code=422,
                detail={"code": "V682_INVALID_STEP", "message": f"step debe ser uno de {sorted(allowed_steps)}"},
            )
        sql += " AND current_step = ?"
        params.append(step)
    if spare_part_id:
        sql += " AND spare_part_id = ?"
        params.append(str(spare_part_id))
    sql += " ORDER BY created_at ASC"

    rows = db.execute_query(sql, params)
    return [SparePartApprovalResponse(**r) for r in rows]
