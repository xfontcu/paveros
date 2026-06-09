"""V757 — Registros legales RGPD / ISO 27001 / TISAX (Ola 2 B2).

CRUD de los registros legalmente exigibles cuyas tablas crea V757_legal_records.sql:

RGPD:
  - compliance.processing_activities   (RAT, art.30)          -> /compliance/processing-activities
  - compliance.data_breaches           (art.33-34)            -> /compliance/data-breaches
  - compliance.dpia_assessments        (art.35)               -> /compliance/dpia
  - compliance.processor_agreements    (DPA, art.28)          -> /compliance/processor-agreements

ISO 27001 / TISAX:
  - security.risk_assessments          (6.1)                  -> /security/risk-assessments
  - security.soa_controls              (6.1.3, Anexo A)       -> /security/soa
  - security.information_assets        (A.5.9)                -> /security/information-assets
  - security.classification_levels     (TISAX)                -> /security/classification-levels
  - security.classification_assignments(TISAX)               -> /security/classification-assignments

El router se incluye en main.py con prefix=settings.API_PREFIX (/api/v1), por lo
que aqui las rutas llevan el path completo (/compliance/..., /security/...).

Reglas (ver tabla V757):
  - Filtro RLS por company_id = current_user["company_id"] en todo WHERE.
  - status arranca 'draft'; /approve -> status='approved', approved_by/at.
  - NO se escribe is_demo_data (DEFAULT 0). created_by = staff_id del JWT.
  - SQL SIEMPRE parametrizado con '?' (nunca f-strings en SQL).
  - Niveles: datos sensibles GET/POST/PUT sl>=4; data_breaches y dpo-approve sl>=5;
    classification-levels GET sl>=3.
  - Ref legible generada server-side (activity_code, breach_ref, dpia_ref, ...).
"""
import logging
from datetime import datetime, timezone
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Request

from app.api.dependencies import SecurityLevel, require_security_level
from app.api.error_handler import handle_api_error
from app.database import Database, get_db
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)
router = APIRouter()


# ── Helpers ─────────────────────────────────────────────────────────────────

def _now_utc() -> datetime:
    return datetime.now(timezone.utc)


def _ref(prefix: str) -> str:
    """Genera una referencia legible: PREFIX-YYYYMMDD-HHMMSSffff."""
    return f"{prefix}-{_now_utc().strftime('%Y%m%d-%H%M%S%f')}"


def _row_or_404(rows: list, detail: str = "Registro no encontrado") -> dict:
    if not rows:
        raise HTTPException(status_code=404, detail=detail)
    return rows[0]


def _require(payload: dict, *fields: str) -> None:
    """Valida campos obligatorios presentes y no vacios en el body."""
    missing = [f for f in fields if payload.get(f) in (None, "")]
    if missing:
        raise HTTPException(
            status_code=422,
            detail=f"Faltan campos obligatorios: {', '.join(missing)}",
        )


# ══════════════════════════════════════════════════════════════════════════
# 1. RAT — compliance.processing_activities (RGPD art.30) — sl>=4
# ══════════════════════════════════════════════════════════════════════════

_RAT_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           activity_code, activity_name, purpose, legal_basis, legal_basis_detail,
           data_subject_cats, data_categories, special_categories,
           recipients, intl_transfers, intl_transfer_detail,
           retention_period, security_measures, controller_name, dpo_contact,
           CONVERT(VARCHAR(33), review_date, 23) AS review_date,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at,
           CAST(created_by AS VARCHAR(36)) AS created_by
    FROM compliance.processing_activities
"""


@router.get("/compliance/processing-activities")
@limiter.limit("60/minute")
@handle_api_error
async def list_processing_activities(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Lista el RAT (Registro de Actividades de Tratamiento) de la empresa."""
    return db.execute_query(
        _RAT_SELECT + " WHERE company_id = ? ORDER BY created_at DESC",
        [current_user["company_id"]],
    )


@router.get("/compliance/processing-activities/{rec_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_processing_activity(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    rows = db.execute_query(
        _RAT_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/processing-activities", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_processing_activity(
    request: Request,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Crea una actividad de tratamiento (RAT) en estado draft."""
    _require(payload, "activity_name", "purpose", "legal_basis",
             "data_subject_cats", "data_categories", "retention_period",
             "security_measures", "controller_name")
    activity_code = payload.get("activity_code") or _ref("RAT")
    rows = db.execute_query(
        """
        INSERT INTO compliance.processing_activities
            (company_id, activity_code, activity_name, purpose, legal_basis,
             legal_basis_detail, data_subject_cats, data_categories, special_categories,
             recipients, intl_transfers, intl_transfer_detail, retention_period,
             security_measures, controller_name, dpo_contact, review_date,
             status, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'draft', ?)
        """,
        [
            current_user["company_id"], activity_code, payload["activity_name"],
            payload["purpose"], payload["legal_basis"], payload.get("legal_basis_detail"),
            payload["data_subject_cats"], payload["data_categories"],
            1 if payload.get("special_categories") else 0,
            payload.get("recipients"), 1 if payload.get("intl_transfers") else 0,
            payload.get("intl_transfer_detail"), payload["retention_period"],
            payload["security_measures"], payload["controller_name"],
            payload.get("dpo_contact"), payload.get("review_date"),
            current_user.get("staff_id"),
        ],
    )
    new_id = _row_or_404(rows, "Fallo al insertar RAT")["id"]
    return _row_or_404(db.execute_query(_RAT_SELECT + " WHERE id = ?", [new_id]))


@router.put("/compliance/processing-activities/{rec_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_processing_activity(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE compliance.processing_activities
        SET activity_name = COALESCE(?, activity_name),
            purpose = COALESCE(?, purpose),
            legal_basis = COALESCE(?, legal_basis),
            legal_basis_detail = COALESCE(?, legal_basis_detail),
            data_subject_cats = COALESCE(?, data_subject_cats),
            data_categories = COALESCE(?, data_categories),
            special_categories = COALESCE(?, special_categories),
            recipients = COALESCE(?, recipients),
            intl_transfers = COALESCE(?, intl_transfers),
            intl_transfer_detail = COALESCE(?, intl_transfer_detail),
            retention_period = COALESCE(?, retention_period),
            security_measures = COALESCE(?, security_measures),
            controller_name = COALESCE(?, controller_name),
            dpo_contact = COALESCE(?, dpo_contact),
            review_date = COALESCE(?, review_date),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [
            payload.get("activity_name"), payload.get("purpose"),
            payload.get("legal_basis"), payload.get("legal_basis_detail"),
            payload.get("data_subject_cats"), payload.get("data_categories"),
            (1 if payload["special_categories"] else 0) if "special_categories" in payload else None,
            payload.get("recipients"),
            (1 if payload["intl_transfers"] else 0) if "intl_transfers" in payload else None,
            payload.get("intl_transfer_detail"), payload.get("retention_period"),
            payload.get("security_measures"), payload.get("controller_name"),
            payload.get("dpo_contact"), payload.get("review_date"),
            current_user.get("staff_id"), str(rec_id), current_user["company_id"],
        ],
    )
    rows = db.execute_query(
        _RAT_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/processing-activities/{rec_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_processing_activity(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE compliance.processing_activities
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), current_user.get("staff_id"),
         str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _RAT_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


# ══════════════════════════════════════════════════════════════════════════
# 2. Brechas — compliance.data_breaches (RGPD art.33-34) — sl>=5
# ══════════════════════════════════════════════════════════════════════════

_BREACH_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           breach_ref,
           CONVERT(VARCHAR(33), detected_at, 126) AS detected_at,
           CONVERT(VARCHAR(33), occurred_at, 126) AS occurred_at,
           description, breach_type, affected_data, affected_count, risk_level,
           notified_aepd,
           CONVERT(VARCHAR(33), notified_aepd_at, 126) AS notified_aepd_at,
           aepd_reference, notified_subjects,
           CONVERT(VARCHAR(33), notified_subjects_at, 126) AS notified_subjects_at,
           within_72h, containment_measures, breach_state,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at,
           CAST(created_by AS VARCHAR(36)) AS created_by
    FROM compliance.data_breaches
"""


@router.get("/compliance/data-breaches")
@limiter.limit("60/minute")
@handle_api_error
async def list_data_breaches(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SOVEREIGN))),
):
    """Lista las brechas de datos (art.33-34) de la empresa."""
    return db.execute_query(
        _BREACH_SELECT + " WHERE company_id = ? ORDER BY detected_at DESC",
        [current_user["company_id"]],
    )


@router.get("/compliance/data-breaches/{rec_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_data_breach(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SOVEREIGN))),
):
    rows = db.execute_query(
        _BREACH_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/data-breaches", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_data_breach(
    request: Request,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SOVEREIGN))),
):
    """Registra una brecha de datos en estado draft. detected_at por defecto NOW."""
    _require(payload, "description", "breach_type", "affected_data")
    breach_ref = payload.get("breach_ref") or _ref("BRECHA")
    rows = db.execute_query(
        """
        INSERT INTO compliance.data_breaches
            (company_id, breach_ref, detected_at, occurred_at, description,
             breach_type, affected_data, affected_count, risk_level,
             containment_measures, status, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, COALESCE(?, SYSUTCDATETIME()), ?, ?, ?, ?, ?,
                COALESCE(?, 'medio'), ?, 'draft', ?)
        """,
        [
            current_user["company_id"], breach_ref, payload.get("detected_at"),
            payload.get("occurred_at"), payload["description"], payload["breach_type"],
            payload["affected_data"], payload.get("affected_count"),
            payload.get("risk_level"), payload.get("containment_measures"),
            current_user.get("staff_id"),
        ],
    )
    new_id = _row_or_404(rows, "Fallo al insertar brecha")["id"]
    return _row_or_404(db.execute_query(_BREACH_SELECT + " WHERE id = ?", [new_id]))


@router.put("/compliance/data-breaches/{rec_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_data_breach(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SOVEREIGN))),
):
    db.execute_non_query(
        """
        UPDATE compliance.data_breaches
        SET description = COALESCE(?, description),
            breach_type = COALESCE(?, breach_type),
            affected_data = COALESCE(?, affected_data),
            affected_count = COALESCE(?, affected_count),
            risk_level = COALESCE(?, risk_level),
            occurred_at = COALESCE(?, occurred_at),
            containment_measures = COALESCE(?, containment_measures),
            breach_state = COALESCE(?, breach_state),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [
            payload.get("description"), payload.get("breach_type"),
            payload.get("affected_data"), payload.get("affected_count"),
            payload.get("risk_level"), payload.get("occurred_at"),
            payload.get("containment_measures"), payload.get("breach_state"),
            current_user.get("staff_id"), str(rec_id), current_user["company_id"],
        ],
    )
    rows = db.execute_query(
        _BREACH_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/data-breaches/{rec_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_data_breach(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SOVEREIGN))),
):
    db.execute_non_query(
        """
        UPDATE compliance.data_breaches
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), current_user.get("staff_id"),
         str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _BREACH_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/data-breaches/{rec_id}/notify-aepd")
@limiter.limit("20/minute")
@handle_api_error
async def notify_aepd(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SOVEREIGN))),
):
    """Graba la notificacion a la AEPD (art.33): notified_aepd=1 + fecha + referencia."""
    db.execute_non_query(
        """
        UPDATE compliance.data_breaches
        SET notified_aepd = 1,
            notified_aepd_at = COALESCE(notified_aepd_at, SYSUTCDATETIME()),
            aepd_reference = COALESCE(?, aepd_reference),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [payload.get("aepd_reference"), current_user.get("staff_id"),
         str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _BREACH_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/data-breaches/{rec_id}/notify-subjects")
@limiter.limit("20/minute")
@handle_api_error
async def notify_subjects(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SOVEREIGN))),
):
    """Graba la comunicacion a los interesados (art.34): notified_subjects=1 + fecha."""
    db.execute_non_query(
        """
        UPDATE compliance.data_breaches
        SET notified_subjects = 1,
            notified_subjects_at = COALESCE(notified_subjects_at, SYSUTCDATETIME()),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _BREACH_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


# ══════════════════════════════════════════════════════════════════════════
# 3. DPIA — compliance.dpia_assessments (RGPD art.35) — sl>=4
# ══════════════════════════════════════════════════════════════════════════

_DPIA_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           dpia_ref,
           CAST(processing_activity_id AS VARCHAR(36)) AS processing_activity_id,
           title, necessity_assessment, risks_identified, mitigation_measures,
           residual_risk, prior_consultation,
           CONVERT(VARCHAR(33), prior_consultation_at, 126) AS prior_consultation_at,
           dpo_opinion,
           CAST(dpo_approved_by AS VARCHAR(36)) AS dpo_approved_by,
           CONVERT(VARCHAR(33), dpo_approved_at, 126) AS dpo_approved_at,
           CONVERT(VARCHAR(33), review_date, 23) AS review_date,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at,
           CAST(created_by AS VARCHAR(36)) AS created_by
    FROM compliance.dpia_assessments
"""


@router.get("/compliance/dpia")
@limiter.limit("60/minute")
@handle_api_error
async def list_dpia(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Lista las DPIA (Evaluacion de Impacto, art.35) de la empresa."""
    return db.execute_query(
        _DPIA_SELECT + " WHERE company_id = ? ORDER BY created_at DESC",
        [current_user["company_id"]],
    )


@router.get("/compliance/dpia/{rec_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_dpia(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    rows = db.execute_query(
        _DPIA_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/dpia", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_dpia(
    request: Request,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Crea una DPIA en estado draft."""
    _require(payload, "title", "necessity_assessment", "risks_identified",
             "mitigation_measures")
    dpia_ref = payload.get("dpia_ref") or _ref("DPIA")
    rows = db.execute_query(
        """
        INSERT INTO compliance.dpia_assessments
            (company_id, dpia_ref, processing_activity_id, title,
             necessity_assessment, risks_identified, mitigation_measures,
             residual_risk, prior_consultation, prior_consultation_at,
             dpo_opinion, review_date, status, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, COALESCE(?, 'medio'), ?, ?, ?, ?, 'draft', ?)
        """,
        [
            current_user["company_id"], dpia_ref,
            str(payload["processing_activity_id"]) if payload.get("processing_activity_id") else None,
            payload["title"], payload["necessity_assessment"],
            payload["risks_identified"], payload["mitigation_measures"],
            payload.get("residual_risk"),
            1 if payload.get("prior_consultation") else 0,
            payload.get("prior_consultation_at"), payload.get("dpo_opinion"),
            payload.get("review_date"), current_user.get("staff_id"),
        ],
    )
    new_id = _row_or_404(rows, "Fallo al insertar DPIA")["id"]
    return _row_or_404(db.execute_query(_DPIA_SELECT + " WHERE id = ?", [new_id]))


@router.put("/compliance/dpia/{rec_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_dpia(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE compliance.dpia_assessments
        SET title = COALESCE(?, title),
            necessity_assessment = COALESCE(?, necessity_assessment),
            risks_identified = COALESCE(?, risks_identified),
            mitigation_measures = COALESCE(?, mitigation_measures),
            residual_risk = COALESCE(?, residual_risk),
            prior_consultation = COALESCE(?, prior_consultation),
            prior_consultation_at = COALESCE(?, prior_consultation_at),
            dpo_opinion = COALESCE(?, dpo_opinion),
            review_date = COALESCE(?, review_date),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [
            payload.get("title"), payload.get("necessity_assessment"),
            payload.get("risks_identified"), payload.get("mitigation_measures"),
            payload.get("residual_risk"),
            (1 if payload["prior_consultation"] else 0) if "prior_consultation" in payload else None,
            payload.get("prior_consultation_at"), payload.get("dpo_opinion"),
            payload.get("review_date"), current_user.get("staff_id"),
            str(rec_id), current_user["company_id"],
        ],
    )
    rows = db.execute_query(
        _DPIA_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/dpia/{rec_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_dpia(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE compliance.dpia_assessments
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), current_user.get("staff_id"),
         str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _DPIA_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/dpia/{rec_id}/dpo-approve")
@limiter.limit("20/minute")
@handle_api_error
async def dpo_approve_dpia(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SOVEREIGN))),
):
    """Aprobacion del DPO (sl>=5): graba dpo_approved_by/at y opcional dpo_opinion."""
    db.execute_non_query(
        """
        UPDATE compliance.dpia_assessments
        SET dpo_approved_by = ?, dpo_approved_at = SYSUTCDATETIME(),
            dpo_opinion = COALESCE(?, dpo_opinion),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), payload.get("dpo_opinion"),
         current_user.get("staff_id"), str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _DPIA_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


# ══════════════════════════════════════════════════════════════════════════
# 4. DPA — compliance.processor_agreements (RGPD art.28) — sl>=4
# ══════════════════════════════════════════════════════════════════════════

_DPA_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           dpa_ref, processor_name, processor_country, subject_matter,
           data_processed, processing_duration, subprocessors, guarantees,
           intl_transfer, transfer_safeguard,
           CONVERT(VARCHAR(33), signed_date, 23) AS signed_date,
           CONVERT(VARCHAR(33), expiry_date, 23) AS expiry_date,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at,
           CAST(created_by AS VARCHAR(36)) AS created_by
    FROM compliance.processor_agreements
"""


@router.get("/compliance/processor-agreements")
@limiter.limit("60/minute")
@handle_api_error
async def list_processor_agreements(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Lista los contratos de encargado del tratamiento (DPA, art.28)."""
    return db.execute_query(
        _DPA_SELECT + " WHERE company_id = ? ORDER BY created_at DESC",
        [current_user["company_id"]],
    )


@router.get("/compliance/processor-agreements/{rec_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_processor_agreement(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    rows = db.execute_query(
        _DPA_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/processor-agreements", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_processor_agreement(
    request: Request,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Crea un DPA en estado draft."""
    _require(payload, "processor_name", "subject_matter", "data_processed",
             "processing_duration", "guarantees")
    dpa_ref = payload.get("dpa_ref") or _ref("DPA")
    rows = db.execute_query(
        """
        INSERT INTO compliance.processor_agreements
            (company_id, dpa_ref, processor_name, processor_country, subject_matter,
             data_processed, processing_duration, subprocessors, guarantees,
             intl_transfer, transfer_safeguard, signed_date, expiry_date,
             status, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'draft', ?)
        """,
        [
            current_user["company_id"], dpa_ref, payload["processor_name"],
            payload.get("processor_country"), payload["subject_matter"],
            payload["data_processed"], payload["processing_duration"],
            payload.get("subprocessors"), payload["guarantees"],
            1 if payload.get("intl_transfer") else 0,
            payload.get("transfer_safeguard"), payload.get("signed_date"),
            payload.get("expiry_date"), current_user.get("staff_id"),
        ],
    )
    new_id = _row_or_404(rows, "Fallo al insertar DPA")["id"]
    return _row_or_404(db.execute_query(_DPA_SELECT + " WHERE id = ?", [new_id]))


@router.put("/compliance/processor-agreements/{rec_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_processor_agreement(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE compliance.processor_agreements
        SET processor_name = COALESCE(?, processor_name),
            processor_country = COALESCE(?, processor_country),
            subject_matter = COALESCE(?, subject_matter),
            data_processed = COALESCE(?, data_processed),
            processing_duration = COALESCE(?, processing_duration),
            subprocessors = COALESCE(?, subprocessors),
            guarantees = COALESCE(?, guarantees),
            intl_transfer = COALESCE(?, intl_transfer),
            transfer_safeguard = COALESCE(?, transfer_safeguard),
            signed_date = COALESCE(?, signed_date),
            expiry_date = COALESCE(?, expiry_date),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [
            payload.get("processor_name"), payload.get("processor_country"),
            payload.get("subject_matter"), payload.get("data_processed"),
            payload.get("processing_duration"), payload.get("subprocessors"),
            payload.get("guarantees"),
            (1 if payload["intl_transfer"] else 0) if "intl_transfer" in payload else None,
            payload.get("transfer_safeguard"), payload.get("signed_date"),
            payload.get("expiry_date"), current_user.get("staff_id"),
            str(rec_id), current_user["company_id"],
        ],
    )
    rows = db.execute_query(
        _DPA_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/compliance/processor-agreements/{rec_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_processor_agreement(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE compliance.processor_agreements
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), current_user.get("staff_id"),
         str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _DPA_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


# ══════════════════════════════════════════════════════════════════════════
# 5. Riesgos SI — security.risk_assessments (ISO 27001 6.1) — sl>=4
# ══════════════════════════════════════════════════════════════════════════

_RISK_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           risk_ref,
           CAST(asset_id AS VARCHAR(36)) AS asset_id,
           asset_description, threat, vulnerability, likelihood, impact,
           risk_score, risk_level, treatment, control_applied,
           CAST(soa_control_id AS VARCHAR(36)) AS soa_control_id,
           responsible_owner, residual_likelihood, residual_impact, treatment_state,
           CONVERT(VARCHAR(33), review_date, 23) AS review_date,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at,
           CAST(created_by AS VARCHAR(36)) AS created_by
    FROM security.risk_assessments
"""


@router.get("/security/risk-assessments")
@limiter.limit("60/minute")
@handle_api_error
async def list_risk_assessments(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Lista las evaluaciones de riesgo SI (ISO 27001 6.1)."""
    return db.execute_query(
        _RISK_SELECT + " WHERE company_id = ? ORDER BY risk_score DESC, created_at DESC",
        [current_user["company_id"]],
    )


@router.get("/security/risk-assessments/{rec_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_risk_assessment(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    rows = db.execute_query(
        _RISK_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/security/risk-assessments", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_risk_assessment(
    request: Request,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Crea una evaluacion de riesgo SI en estado draft."""
    _require(payload, "asset_description", "threat", "vulnerability",
             "likelihood", "impact", "treatment", "responsible_owner")
    risk_ref = payload.get("risk_ref") or _ref("RISK")
    rows = db.execute_query(
        """
        INSERT INTO security.risk_assessments
            (company_id, risk_ref, asset_id, asset_description, threat, vulnerability,
             likelihood, impact, risk_level, treatment, control_applied, soa_control_id,
             responsible_owner, residual_likelihood, residual_impact, treatment_state,
             review_date, status, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, COALESCE(?, 'medio'), ?, ?, ?, ?, ?, ?,
                COALESCE(?, 'abierto'), ?, 'draft', ?)
        """,
        [
            current_user["company_id"], risk_ref,
            str(payload["asset_id"]) if payload.get("asset_id") else None,
            payload["asset_description"], payload["threat"], payload["vulnerability"],
            int(payload["likelihood"]), int(payload["impact"]),
            payload.get("risk_level"), payload["treatment"],
            payload.get("control_applied"),
            str(payload["soa_control_id"]) if payload.get("soa_control_id") else None,
            payload["responsible_owner"], payload.get("residual_likelihood"),
            payload.get("residual_impact"), payload.get("treatment_state"),
            payload.get("review_date"), current_user.get("staff_id"),
        ],
    )
    new_id = _row_or_404(rows, "Fallo al insertar riesgo")["id"]
    return _row_or_404(db.execute_query(_RISK_SELECT + " WHERE id = ?", [new_id]))


@router.put("/security/risk-assessments/{rec_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_risk_assessment(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE security.risk_assessments
        SET asset_description = COALESCE(?, asset_description),
            threat = COALESCE(?, threat),
            vulnerability = COALESCE(?, vulnerability),
            likelihood = COALESCE(?, likelihood),
            impact = COALESCE(?, impact),
            risk_level = COALESCE(?, risk_level),
            treatment = COALESCE(?, treatment),
            control_applied = COALESCE(?, control_applied),
            responsible_owner = COALESCE(?, responsible_owner),
            residual_likelihood = COALESCE(?, residual_likelihood),
            residual_impact = COALESCE(?, residual_impact),
            treatment_state = COALESCE(?, treatment_state),
            review_date = COALESCE(?, review_date),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [
            payload.get("asset_description"), payload.get("threat"),
            payload.get("vulnerability"),
            int(payload["likelihood"]) if "likelihood" in payload and payload["likelihood"] is not None else None,
            int(payload["impact"]) if "impact" in payload and payload["impact"] is not None else None,
            payload.get("risk_level"), payload.get("treatment"),
            payload.get("control_applied"), payload.get("responsible_owner"),
            payload.get("residual_likelihood"), payload.get("residual_impact"),
            payload.get("treatment_state"), payload.get("review_date"),
            current_user.get("staff_id"), str(rec_id), current_user["company_id"],
        ],
    )
    rows = db.execute_query(
        _RISK_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/security/risk-assessments/{rec_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_risk_assessment(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE security.risk_assessments
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), current_user.get("staff_id"),
         str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _RISK_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


# ══════════════════════════════════════════════════════════════════════════
# 6. SoA — security.soa_controls (ISO 27001 6.1.3) — sl>=4
#     GET lista + POST + PUT (editar applicable/justification/impl/evidence)
# ══════════════════════════════════════════════════════════════════════════

_SOA_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           control_code, control_name, control_category, applicable, justification,
           implementation_state, evidence, responsible_owner,
           CONVERT(VARCHAR(33), review_date, 23) AS review_date,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at,
           CAST(created_by AS VARCHAR(36)) AS created_by
    FROM security.soa_controls
"""


@router.get("/security/soa")
@limiter.limit("60/minute")
@handle_api_error
async def list_soa_controls(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Lista la Declaracion de Aplicabilidad (SoA, Anexo A) de la empresa."""
    return db.execute_query(
        _SOA_SELECT + " WHERE company_id = ? ORDER BY control_code",
        [current_user["company_id"]],
    )


@router.get("/security/soa/{rec_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_soa_control(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    rows = db.execute_query(
        _SOA_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/security/soa", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_soa_control(
    request: Request,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Crea un control SoA en estado draft. NO se fabrica evidencia (justificacion vacia)."""
    _require(payload, "control_code", "control_name", "control_category")
    rows = db.execute_query(
        """
        INSERT INTO security.soa_controls
            (company_id, control_code, control_name, control_category, applicable,
             justification, implementation_state, evidence, responsible_owner,
             review_date, status, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, COALESCE(?, 1), ?, COALESCE(?, 'no_implementado'), ?, ?, ?, 'draft', ?)
        """,
        [
            current_user["company_id"], payload["control_code"],
            payload["control_name"], payload["control_category"],
            (1 if payload["applicable"] else 0) if "applicable" in payload else None,
            payload.get("justification"), payload.get("implementation_state"),
            payload.get("evidence"), payload.get("responsible_owner"),
            payload.get("review_date"), current_user.get("staff_id"),
        ],
    )
    new_id = _row_or_404(rows, "Fallo al insertar control SoA")["id"]
    return _row_or_404(db.execute_query(_SOA_SELECT + " WHERE id = ?", [new_id]))


@router.put("/security/soa/{rec_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_soa_control(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Edita applicable / justification / implementation_state / evidence (entre otros)."""
    db.execute_non_query(
        """
        UPDATE security.soa_controls
        SET control_name = COALESCE(?, control_name),
            control_category = COALESCE(?, control_category),
            applicable = COALESCE(?, applicable),
            justification = COALESCE(?, justification),
            implementation_state = COALESCE(?, implementation_state),
            evidence = COALESCE(?, evidence),
            responsible_owner = COALESCE(?, responsible_owner),
            review_date = COALESCE(?, review_date),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [
            payload.get("control_name"), payload.get("control_category"),
            (1 if payload["applicable"] else 0) if "applicable" in payload else None,
            payload.get("justification"), payload.get("implementation_state"),
            payload.get("evidence"), payload.get("responsible_owner"),
            payload.get("review_date"), current_user.get("staff_id"),
            str(rec_id), current_user["company_id"],
        ],
    )
    rows = db.execute_query(
        _SOA_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/security/soa/{rec_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_soa_control(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE security.soa_controls
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), current_user.get("staff_id"),
         str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _SOA_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


# ══════════════════════════════════════════════════════════════════════════
# 7. Activos de informacion — security.information_assets (A.5.9) — sl>=4
# ══════════════════════════════════════════════════════════════════════════

_ASSET_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           asset_code, asset_name, asset_type, owner, classification, location,
           criticality, cia_confidentiality, cia_integrity, cia_availability,
           CONVERT(VARCHAR(33), review_date, 23) AS review_date,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at,
           CAST(created_by AS VARCHAR(36)) AS created_by
    FROM security.information_assets
"""


@router.get("/security/information-assets")
@limiter.limit("60/minute")
@handle_api_error
async def list_information_assets(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Lista el inventario de activos de informacion (A.5.9)."""
    return db.execute_query(
        _ASSET_SELECT + " WHERE company_id = ? ORDER BY criticality DESC, created_at DESC",
        [current_user["company_id"]],
    )


@router.get("/security/information-assets/{rec_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_information_asset(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    rows = db.execute_query(
        _ASSET_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/security/information-assets", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_information_asset(
    request: Request,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Crea un activo de informacion en estado draft."""
    _require(payload, "asset_name", "asset_type", "owner")
    asset_code = payload.get("asset_code") or _ref("ACT")
    rows = db.execute_query(
        """
        INSERT INTO security.information_assets
            (company_id, asset_code, asset_name, asset_type, owner, classification,
             location, criticality, cia_confidentiality, cia_integrity,
             cia_availability, review_date, status, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, COALESCE(?, 'interno'), ?, COALESCE(?, 'media'),
                ?, ?, ?, ?, 'draft', ?)
        """,
        [
            current_user["company_id"], asset_code, payload["asset_name"],
            payload["asset_type"], payload["owner"], payload.get("classification"),
            payload.get("location"), payload.get("criticality"),
            payload.get("cia_confidentiality"), payload.get("cia_integrity"),
            payload.get("cia_availability"), payload.get("review_date"),
            current_user.get("staff_id"),
        ],
    )
    new_id = _row_or_404(rows, "Fallo al insertar activo")["id"]
    return _row_or_404(db.execute_query(_ASSET_SELECT + " WHERE id = ?", [new_id]))


@router.put("/security/information-assets/{rec_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_information_asset(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE security.information_assets
        SET asset_name = COALESCE(?, asset_name),
            asset_type = COALESCE(?, asset_type),
            owner = COALESCE(?, owner),
            classification = COALESCE(?, classification),
            location = COALESCE(?, location),
            criticality = COALESCE(?, criticality),
            cia_confidentiality = COALESCE(?, cia_confidentiality),
            cia_integrity = COALESCE(?, cia_integrity),
            cia_availability = COALESCE(?, cia_availability),
            review_date = COALESCE(?, review_date),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [
            payload.get("asset_name"), payload.get("asset_type"),
            payload.get("owner"), payload.get("classification"),
            payload.get("location"), payload.get("criticality"),
            payload.get("cia_confidentiality"), payload.get("cia_integrity"),
            payload.get("cia_availability"), payload.get("review_date"),
            current_user.get("staff_id"), str(rec_id), current_user["company_id"],
        ],
    )
    rows = db.execute_query(
        _ASSET_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/security/information-assets/{rec_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_information_asset(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE security.information_assets
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), current_user.get("staff_id"),
         str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _ASSET_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


# ══════════════════════════════════════════════════════════════════════════
# 8a. Clasificacion — security.classification_levels (TISAX) — GET sl>=3, POST/PUT sl>=4
# ══════════════════════════════════════════════════════════════════════════

_CLVL_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           level_code, level_order, level_name, handling_rules, color_hex,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at,
           CAST(created_by AS VARCHAR(36)) AS created_by
    FROM security.classification_levels
"""


@router.get("/security/classification-levels")
@limiter.limit("60/minute")
@handle_api_error
async def list_classification_levels(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Lista los niveles de clasificacion de informacion (TISAX). GET sl>=3."""
    return db.execute_query(
        _CLVL_SELECT + " WHERE company_id = ? ORDER BY level_order",
        [current_user["company_id"]],
    )


@router.get("/security/classification-levels/{rec_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_classification_level(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    rows = db.execute_query(
        _CLVL_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/security/classification-levels", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_classification_level(
    request: Request,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Crea un nivel de clasificacion en estado draft."""
    _require(payload, "level_code", "level_order", "level_name", "handling_rules")
    rows = db.execute_query(
        """
        INSERT INTO security.classification_levels
            (company_id, level_code, level_order, level_name, handling_rules,
             color_hex, status, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, 'draft', ?)
        """,
        [
            current_user["company_id"], payload["level_code"],
            int(payload["level_order"]), payload["level_name"],
            payload["handling_rules"], payload.get("color_hex"),
            current_user.get("staff_id"),
        ],
    )
    new_id = _row_or_404(rows, "Fallo al insertar nivel")["id"]
    return _row_or_404(db.execute_query(_CLVL_SELECT + " WHERE id = ?", [new_id]))


@router.put("/security/classification-levels/{rec_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_classification_level(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE security.classification_levels
        SET level_order = COALESCE(?, level_order),
            level_name = COALESCE(?, level_name),
            handling_rules = COALESCE(?, handling_rules),
            color_hex = COALESCE(?, color_hex),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [
            int(payload["level_order"]) if "level_order" in payload and payload["level_order"] is not None else None,
            payload.get("level_name"), payload.get("handling_rules"),
            payload.get("color_hex"), current_user.get("staff_id"),
            str(rec_id), current_user["company_id"],
        ],
    )
    rows = db.execute_query(
        _CLVL_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/security/classification-levels/{rec_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_classification_level(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE security.classification_levels
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), current_user.get("staff_id"),
         str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _CLVL_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


# ══════════════════════════════════════════════════════════════════════════
# 8b. Clasificacion — security.classification_assignments (TISAX) — sl>=4
# ══════════════════════════════════════════════════════════════════════════

_CASSIGN_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(64)) AS company_id,
           object_type, object_ref, level_code, classified_reason,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at,
           CAST(created_by AS VARCHAR(36)) AS created_by
    FROM security.classification_assignments
"""


@router.get("/security/classification-assignments")
@limiter.limit("60/minute")
@handle_api_error
async def list_classification_assignments(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Lista las asignaciones de clasificacion a objetos (TISAX)."""
    return db.execute_query(
        _CASSIGN_SELECT + " WHERE company_id = ? ORDER BY created_at DESC",
        [current_user["company_id"]],
    )


@router.get("/security/classification-assignments/{rec_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_classification_assignment(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    rows = db.execute_query(
        _CASSIGN_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/security/classification-assignments", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_classification_assignment(
    request: Request,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Crea una asignacion de clasificacion a un objeto, en estado draft."""
    _require(payload, "object_type", "object_ref", "level_code")
    rows = db.execute_query(
        """
        INSERT INTO security.classification_assignments
            (company_id, object_type, object_ref, level_code, classified_reason,
             status, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, 'draft', ?)
        """,
        [
            current_user["company_id"], payload["object_type"],
            payload["object_ref"], payload["level_code"],
            payload.get("classified_reason"), current_user.get("staff_id"),
        ],
    )
    new_id = _row_or_404(rows, "Fallo al insertar asignacion")["id"]
    return _row_or_404(db.execute_query(_CASSIGN_SELECT + " WHERE id = ?", [new_id]))


@router.put("/security/classification-assignments/{rec_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_classification_assignment(
    request: Request,
    rec_id: UUID,
    payload: dict,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE security.classification_assignments
        SET object_type = COALESCE(?, object_type),
            object_ref = COALESCE(?, object_ref),
            level_code = COALESCE(?, level_code),
            classified_reason = COALESCE(?, classified_reason),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [
            payload.get("object_type"), payload.get("object_ref"),
            payload.get("level_code"), payload.get("classified_reason"),
            current_user.get("staff_id"), str(rec_id), current_user["company_id"],
        ],
    )
    rows = db.execute_query(
        _CASSIGN_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)


@router.post("/security/classification-assignments/{rec_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_classification_assignment(
    request: Request,
    rec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    db.execute_non_query(
        """
        UPDATE security.classification_assignments
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [current_user.get("staff_id"), current_user.get("staff_id"),
         str(rec_id), current_user["company_id"]],
    )
    rows = db.execute_query(
        _CASSIGN_SELECT + " WHERE id = ? AND company_id = ?",
        [str(rec_id), current_user["company_id"]],
    )
    return _row_or_404(rows)
