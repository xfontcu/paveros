"""V756 — Registros de gestion SGC (ISO 9001 / IATF 16949) — Ola 2 (B1).

Router CRUD para los registros que bloquean la certificacion ISO 9001 / IATF:
  1. Revision por la Direccion        quality.management_reviews (+ actions)
  2. Objetivos de Calidad             quality.quality_objectives
  3. Programa de Auditoria            quality.audit_programs (+ lines)
  4. Auditoria Interna                quality.internal_audits
  5. Riesgos/Oportunidades SGC        quality.sgc_risk_register
  6. LPA Layered Process Audit        quality.layered_process_audits (+ items)
  7. Auditoria de Producto VDA 6.5    quality.product_audits (+ characteristics)
  8. Revision de Diseño (alta+aprob.) engineering.design_reviews

Convenciones (calcadas de run_at_rate_cards.py / quality_advanced.py):
  - APIRouter sin prefijo: se incluye con prefix=API_PREFIX (/api/v1). Las rutas
    declaran su propio segmento /sgc/<entidad>.
  - SQL SIEMPRE parametrizado con '?'. NUNCA f-strings con datos de usuario.
  - RLS por company_id en el WHERE (current_user["company_id"]) salvo nivel
    cross-company (rls_company_filter). En INSERT, company_id = JWT.
  - Niveles: GET sl>=2 (WRITE), POST/PUT sl>=3 (SUPERVISION), approve sl>=4 (MANAGEMENT).
  - is_demo_data NO se inserta (queda DEFAULT 0). status arranca 'draft'.
  - approve: status='approved', approved_by=staff_id, approved_at=SYSUTCDATETIME().

Modelo honesto: solo status='approved' (is_demo_data=0) cuenta como evidencia real.
"""
import logging
from datetime import datetime
from typing import List, Optional
from uuid import UUID

from fastapi import APIRouter, Body, Depends, HTTPException, Request

from app.api.dependencies import (
    SecurityLevel,
    require_security_level,
    rls_company_filter,
)
from app.api.error_handler import handle_api_error
from app.database import Database, get_db
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)
router = APIRouter()


# ── helpers ──────────────────────────────────────────────────────────────────

def _approve_only_draft(status: str, entity: str):
    """Valida que la cabecera este en 'draft' antes de aprobar."""
    if status == "approved":
        raise HTTPException(
            status_code=409,
            detail={"code": "SGC_ALREADY_APPROVED",
                    "message": f"{entity} ya esta aprobado"},
        )
    if status == "closed":
        raise HTTPException(
            status_code=409,
            detail={"code": "SGC_CLOSED",
                    "message": f"{entity} esta cerrado, no se puede aprobar"},
        )


def _to_int(v) -> Optional[int]:
    return int(v) if v is not None else None


# ═══════════════════════════════════════════════════════════════════════════
# 1. REVISION POR LA DIRECCION — quality.management_reviews (+ actions)
# ═══════════════════════════════════════════════════════════════════════════

_MR_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           mgmt_system, review_ref,
           CONVERT(VARCHAR(10), review_date, 23) AS review_date,
           period_covered,
           CAST(chaired_by AS VARCHAR(36)) AS chaired_by,
           attendees, inputs_json, outputs_json, decisions, notes,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM quality.management_reviews
"""


@router.get("/sgc/management-reviews")
@limiter.limit("60/minute")
@handle_api_error
async def list_management_reviews(
    request: Request,
    mgmt_system: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista revisiones por la direccion (RLS por company_id, opcional por sistema)."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = _MR_SELECT + f" WHERE {rls_sql}"
    if mgmt_system:
        sql += " AND mgmt_system = ?"
        rls_params = rls_params + [mgmt_system.upper()]
    return db.execute_query(sql + " ORDER BY review_date DESC", rls_params)


@router.get("/sgc/management-reviews/{review_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_management_review(
    request: Request,
    review_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Devuelve la cabecera + acciones de una revision por la direccion."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        _MR_SELECT + f" WHERE id = ? AND {rls_sql}", [str(review_id)] + rls_params
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Revision por la direccion no encontrada")
    header = rows[0]
    header["actions"] = db.execute_query(
        """
        SELECT CAST(id AS VARCHAR(36)) AS id,
               description,
               CAST(responsible_id AS VARCHAR(36)) AS responsible_id,
               CONVERT(VARCHAR(10), due_date, 23) AS due_date,
               action_status,
               CONVERT(VARCHAR(33), closed_at, 126) AS closed_at
        FROM quality.management_review_actions
        WHERE review_id = ? ORDER BY created_at
        """,
        [str(review_id)],
    )
    return header


@router.post("/sgc/management-reviews", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_management_review(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea cabecera de revision por la direccion + acciones (lineas)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    review_ref = payload.get("review_ref") or f"MR-{datetime.now():%y%m%d%H%M}"
    review_date = payload.get("review_date")
    if not review_date:
        raise HTTPException(status_code=422, detail="review_date es obligatorio")

    rows = db.execute_query(
        """
        INSERT INTO quality.management_reviews
            (company_id, mgmt_system, review_ref, review_date, period_covered, chaired_by,
             attendees, inputs_json, outputs_json, decisions, notes, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [
            company_id, (payload.get("mgmt_system") or "CALIDAD").upper(),
            review_ref, review_date,
            payload.get("period_covered"),
            payload.get("chaired_by"),
            payload.get("attendees"),
            payload.get("inputs_json"),
            payload.get("outputs_json"),
            payload.get("decisions"),
            payload.get("notes"),
            staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar revision")
    review_id = rows[0]["id"]

    for act in (payload.get("actions") or []):
        if not act.get("description"):
            continue
        db.execute_non_query(
            """
            INSERT INTO quality.management_review_actions
                (review_id, company_id, description, responsible_id, due_date, created_by)
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            [review_id, company_id, act["description"],
             act.get("responsible_id"), act.get("due_date"), staff_id],
        )
    return {"id": review_id, "review_ref": review_ref, "status": "draft"}


@router.put("/sgc/management-reviews/{review_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_management_review(
    request: Request,
    review_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza campos editables de la cabecera (no toca status/approve)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE quality.management_reviews
        SET period_covered = COALESCE(?, period_covered),
            chaired_by     = COALESCE(?, chaired_by),
            attendees      = COALESCE(?, attendees),
            inputs_json    = COALESCE(?, inputs_json),
            outputs_json   = COALESCE(?, outputs_json),
            decisions      = COALESCE(?, decisions),
            notes          = COALESCE(?, notes),
            modified_at    = SYSUTCDATETIME(),
            modified_by    = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("period_covered"), payload.get("chaired_by"),
         payload.get("attendees"), payload.get("inputs_json"),
         payload.get("outputs_json"), payload.get("decisions"),
         payload.get("notes"), staff_id, str(review_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Revision no encontrada o no editable (status != draft)")
    return {"id": str(review_id), "updated": True}


@router.post("/sgc/management-reviews/{review_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_management_review(
    request: Request,
    review_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba la revision por la direccion (evidencia real ISO 9.3)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    cur = db.execute_query(
        "SELECT TOP 1 status FROM quality.management_reviews WHERE id = ? AND company_id = ?",
        [str(review_id), company_id],
    )
    if not cur:
        raise HTTPException(status_code=404, detail="Revision por la direccion no encontrada")
    _approve_only_draft(cur[0]["status"], "Revision por la direccion")
    db.execute_non_query(
        """
        UPDATE quality.management_reviews
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [staff_id, staff_id, str(review_id), company_id],
    )
    return {"id": str(review_id), "status": "approved"}


# ═══════════════════════════════════════════════════════════════════════════
# 2. OBJETIVOS DE CALIDAD — quality.quality_objectives
# ═══════════════════════════════════════════════════════════════════════════

_QOBJ_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           mgmt_system, objective_code, objective, process_area, indicator, unit,
           CAST(target_value AS FLOAT) AS target_value,
           CAST(current_value AS FLOAT) AS current_value,
           CAST(baseline_value AS FLOAT) AS baseline_value,
           direction,
           CONVERT(VARCHAR(10), due_date, 23) AS due_date,
           CAST(responsible_id AS VARCHAR(36)) AS responsible_id,
           objective_state, status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM quality.quality_objectives
"""


@router.get("/sgc/quality-objectives")
@limiter.limit("60/minute")
@handle_api_error
async def list_quality_objectives(
    request: Request,
    mgmt_system: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista objetivos de la empresa (opcional por sistema de gestion)."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = _QOBJ_SELECT + f" WHERE {rls_sql}"
    if mgmt_system:
        sql += " AND mgmt_system = ?"
        rls_params = rls_params + [mgmt_system.upper()]
    return db.execute_query(sql + " ORDER BY due_date", rls_params)


@router.get("/sgc/quality-objectives/{objective_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_quality_objective(
    request: Request,
    objective_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Devuelve un objetivo de calidad."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        _QOBJ_SELECT + f" WHERE id = ? AND {rls_sql}", [str(objective_id)] + rls_params
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Objetivo de calidad no encontrado")
    return rows[0]


@router.post("/sgc/quality-objectives", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_quality_objective(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea un objetivo de calidad (status draft)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    if not payload.get("objective"):
        raise HTTPException(status_code=422, detail="objective es obligatorio")
    if not payload.get("indicator"):
        raise HTTPException(status_code=422, detail="indicator es obligatorio")
    if payload.get("target_value") is None:
        raise HTTPException(status_code=422, detail="target_value es obligatorio")

    rows = db.execute_query(
        """
        INSERT INTO quality.quality_objectives
            (company_id, mgmt_system, objective_code, objective, process_area, indicator, unit,
             target_value, current_value, baseline_value, direction, due_date,
             responsible_id, objective_state, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [
            company_id, (payload.get("mgmt_system") or "CALIDAD").upper(),
            payload.get("objective_code"),
            payload["objective"],
            payload.get("process_area"),
            payload["indicator"],
            payload.get("unit"),
            payload["target_value"],
            payload.get("current_value"),
            payload.get("baseline_value"),
            payload.get("direction", "up"),
            payload.get("due_date"),
            payload.get("responsible_id"),
            payload.get("objective_state", "on_track"),
            staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar objetivo")
    return {"id": rows[0]["id"], "status": "draft"}


@router.put("/sgc/quality-objectives/{objective_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_quality_objective(
    request: Request,
    objective_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza el objetivo. Permite current_value / objective_state (seguimiento)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE quality.quality_objectives
        SET current_value   = COALESCE(?, current_value),
            objective_state = COALESCE(?, objective_state),
            target_value    = COALESCE(?, target_value),
            indicator       = COALESCE(?, indicator),
            due_date        = COALESCE(?, due_date),
            responsible_id  = COALESCE(?, responsible_id),
            modified_at     = SYSUTCDATETIME(),
            modified_by     = ?
        WHERE id = ? AND company_id = ?
        """,
        [payload.get("current_value"), payload.get("objective_state"),
         payload.get("target_value"), payload.get("indicator"),
         payload.get("due_date"), payload.get("responsible_id"),
         staff_id, str(objective_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Objetivo de calidad no encontrado")
    return {"id": str(objective_id), "updated": True}


@router.post("/sgc/quality-objectives/{objective_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_quality_objective(
    request: Request,
    objective_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba un objetivo de calidad."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    cur = db.execute_query(
        "SELECT TOP 1 status FROM quality.quality_objectives WHERE id = ? AND company_id = ?",
        [str(objective_id), company_id],
    )
    if not cur:
        raise HTTPException(status_code=404, detail="Objetivo de calidad no encontrado")
    _approve_only_draft(cur[0]["status"], "Objetivo de calidad")
    db.execute_non_query(
        """
        UPDATE quality.quality_objectives
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [staff_id, staff_id, str(objective_id), company_id],
    )
    return {"id": str(objective_id), "status": "approved"}


# ═══════════════════════════════════════════════════════════════════════════
# 3. PROGRAMA DE AUDITORIA — quality.audit_programs (+ lines)
# ═══════════════════════════════════════════════════════════════════════════

_APROG_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           mgmt_system, program_year, title, scope, objectives, status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM quality.audit_programs
"""


@router.get("/sgc/audit-programs")
@limiter.limit("60/minute")
@handle_api_error
async def list_audit_programs(
    request: Request,
    mgmt_system: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista programas de auditoria (opcional por sistema de gestion)."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = _APROG_SELECT + f" WHERE {rls_sql}"
    if mgmt_system:
        sql += " AND mgmt_system = ?"
        rls_params = rls_params + [mgmt_system.upper()]
    return db.execute_query(sql + " ORDER BY program_year DESC", rls_params)


@router.get("/sgc/audit-programs/{program_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_audit_program(
    request: Request,
    program_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Devuelve el programa de auditoria + sus lineas planificadas."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        _APROG_SELECT + f" WHERE id = ? AND {rls_sql}", [str(program_id)] + rls_params
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Programa de auditoria no encontrado")
    header = rows[0]
    header["lines"] = db.execute_query(
        """
        SELECT CAST(id AS VARCHAR(36)) AS id,
               area, standard_code, frequency,
               CONVERT(VARCHAR(10), planned_date, 23) AS planned_date,
               CAST(auditor_id AS VARCHAR(36)) AS auditor_id,
               line_status,
               CAST(audit_id AS VARCHAR(36)) AS audit_id
        FROM quality.audit_program_lines
        WHERE program_id = ? ORDER BY planned_date
        """,
        [str(program_id)],
    )
    return header


@router.post("/sgc/audit-programs", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_audit_program(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea un programa de auditoria + sus lineas (areas planificadas)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    program_year = payload.get("program_year")
    if not program_year:
        raise HTTPException(status_code=422, detail="program_year es obligatorio")

    rows = db.execute_query(
        """
        INSERT INTO quality.audit_programs
            (company_id, mgmt_system, program_year, title, scope, objectives, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?)
        """,
        [company_id, (payload.get("mgmt_system") or "CALIDAD").upper(),
         program_year, payload.get("title"),
         payload.get("scope"), payload.get("objectives"), staff_id],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar programa")
    program_id = rows[0]["id"]

    for ln in (payload.get("lines") or []):
        if not ln.get("area"):
            continue
        db.execute_non_query(
            """
            INSERT INTO quality.audit_program_lines
                (program_id, company_id, area, standard_code, frequency,
                 planned_date, auditor_id, created_by)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            """,
            [program_id, company_id, ln["area"], ln.get("standard_code"),
             ln.get("frequency"), ln.get("planned_date"), ln.get("auditor_id"), staff_id],
        )
    return {"id": program_id, "program_year": program_year, "status": "draft"}


@router.put("/sgc/audit-programs/{program_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_audit_program(
    request: Request,
    program_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza cabecera del programa de auditoria."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE quality.audit_programs
        SET title      = COALESCE(?, title),
            scope      = COALESCE(?, scope),
            objectives = COALESCE(?, objectives),
            modified_at = SYSUTCDATETIME(),
            modified_by = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("title"), payload.get("scope"), payload.get("objectives"),
         staff_id, str(program_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Programa no encontrado o no editable (status != draft)")
    return {"id": str(program_id), "updated": True}


@router.post("/sgc/audit-programs/{program_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_audit_program(
    request: Request,
    program_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba el programa de auditoria."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    cur = db.execute_query(
        "SELECT TOP 1 status FROM quality.audit_programs WHERE id = ? AND company_id = ?",
        [str(program_id), company_id],
    )
    if not cur:
        raise HTTPException(status_code=404, detail="Programa de auditoria no encontrado")
    _approve_only_draft(cur[0]["status"], "Programa de auditoria")
    db.execute_non_query(
        """
        UPDATE quality.audit_programs
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [staff_id, staff_id, str(program_id), company_id],
    )
    return {"id": str(program_id), "status": "approved"}


# ═══════════════════════════════════════════════════════════════════════════
# 4. AUDITORIA INTERNA — quality.internal_audits
# ═══════════════════════════════════════════════════════════════════════════

_IAUDIT_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           mgmt_system, audit_ref,
           CAST(program_line_id AS VARCHAR(36)) AS program_line_id,
           standard_code, area,
           CAST(auditor_id AS VARCHAR(36)) AS auditor_id,
           CAST(auditee_id AS VARCHAR(36)) AS auditee_id,
           CONVERT(VARCHAR(10), audit_date, 23) AS audit_date,
           result, findings_count, summary,
           CAST(audit_id AS VARCHAR(36)) AS audit_id,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM quality.internal_audits
"""


@router.get("/sgc/internal-audits")
@limiter.limit("60/minute")
@handle_api_error
async def list_internal_audits(
    request: Request,
    mgmt_system: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista auditorias internas (opcional por sistema de gestion)."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = _IAUDIT_SELECT + f" WHERE {rls_sql}"
    if mgmt_system:
        sql += " AND mgmt_system = ?"
        rls_params = rls_params + [mgmt_system.upper()]
    return db.execute_query(sql + " ORDER BY audit_date DESC", rls_params)


@router.get("/sgc/internal-audits/{audit_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_internal_audit(
    request: Request,
    audit_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Devuelve una auditoria interna."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        _IAUDIT_SELECT + f" WHERE id = ? AND {rls_sql}", [str(audit_id)] + rls_params
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Auditoria interna no encontrada")
    return rows[0]


@router.post("/sgc/internal-audits", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_internal_audit(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea una auditoria interna (status draft)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    audit_ref = payload.get("audit_ref") or f"IA-{datetime.now():%y%m%d%H%M}"
    audit_date = payload.get("audit_date")
    area = payload.get("area")
    if not audit_date:
        raise HTTPException(status_code=422, detail="audit_date es obligatorio")
    if not area:
        raise HTTPException(status_code=422, detail="area es obligatorio")

    rows = db.execute_query(
        """
        INSERT INTO quality.internal_audits
            (company_id, mgmt_system, audit_ref, program_line_id, standard_code, area,
             auditor_id, auditee_id, audit_date, result, findings_count,
             summary, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [
            company_id, (payload.get("mgmt_system") or "CALIDAD").upper(), audit_ref,
            payload.get("program_line_id"),
            payload.get("standard_code"),
            area,
            payload.get("auditor_id"),
            payload.get("auditee_id"),
            audit_date,
            payload.get("result"),
            _to_int(payload.get("findings_count")),
            payload.get("summary"),
            staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar auditoria interna")
    return {"id": rows[0]["id"], "audit_ref": audit_ref, "status": "draft"}


@router.put("/sgc/internal-audits/{audit_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_internal_audit(
    request: Request,
    audit_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza la auditoria interna (resultado, hallazgos, resumen)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE quality.internal_audits
        SET result         = COALESCE(?, result),
            findings_count = COALESCE(?, findings_count),
            summary        = COALESCE(?, summary),
            auditor_id     = COALESCE(?, auditor_id),
            auditee_id     = COALESCE(?, auditee_id),
            standard_code  = COALESCE(?, standard_code),
            modified_at    = SYSUTCDATETIME(),
            modified_by    = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("result"), _to_int(payload.get("findings_count")),
         payload.get("summary"), payload.get("auditor_id"),
         payload.get("auditee_id"), payload.get("standard_code"),
         staff_id, str(audit_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Auditoria no encontrada o no editable (status != draft)")
    return {"id": str(audit_id), "updated": True}


@router.post("/sgc/internal-audits/{audit_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_internal_audit(
    request: Request,
    audit_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba la auditoria interna (evidencia real ISO 9.2)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    cur = db.execute_query(
        "SELECT TOP 1 status FROM quality.internal_audits WHERE id = ? AND company_id = ?",
        [str(audit_id), company_id],
    )
    if not cur:
        raise HTTPException(status_code=404, detail="Auditoria interna no encontrada")
    _approve_only_draft(cur[0]["status"], "Auditoria interna")
    db.execute_non_query(
        """
        UPDATE quality.internal_audits
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [staff_id, staff_id, str(audit_id), company_id],
    )
    return {"id": str(audit_id), "status": "approved"}


# ═══════════════════════════════════════════════════════════════════════════
# 5. RIESGOS Y OPORTUNIDADES SGC — quality.sgc_risk_register
# ═══════════════════════════════════════════════════════════════════════════

_RISK_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           mgmt_system, risk_code, item_type, description, process_area,
           probability, impact, risk_score, action_plan,
           CAST(responsible_id AS VARCHAR(36)) AS responsible_id,
           CONVERT(VARCHAR(10), due_date, 23) AS due_date,
           item_state, status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM quality.sgc_risk_register
"""


@router.get("/sgc/risk-register")
@limiter.limit("60/minute")
@handle_api_error
async def list_sgc_risks(
    request: Request,
    mgmt_system: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista riesgos/oportunidades (opcional por sistema de gestion)."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = _RISK_SELECT + f" WHERE {rls_sql}"
    if mgmt_system:
        sql += " AND mgmt_system = ?"
        rls_params = rls_params + [mgmt_system.upper()]
    return db.execute_query(sql + " ORDER BY risk_score DESC", rls_params)


@router.get("/sgc/risk-register/{risk_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_sgc_risk(
    request: Request,
    risk_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Devuelve un riesgo/oportunidad del SGC."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        _RISK_SELECT + f" WHERE id = ? AND {rls_sql}", [str(risk_id)] + rls_params
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Riesgo/oportunidad no encontrado")
    return rows[0]


@router.post("/sgc/risk-register", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_sgc_risk(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea un riesgo u oportunidad del SGC (status draft)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    if not payload.get("description"):
        raise HTTPException(status_code=422, detail="description es obligatorio")
    risk_code = payload.get("risk_code") or f"RSK-{datetime.now():%y%m%d%H%M}"

    rows = db.execute_query(
        """
        INSERT INTO quality.sgc_risk_register
            (company_id, mgmt_system, risk_code, item_type, description, process_area,
             probability, impact, action_plan, responsible_id, due_date,
             item_state, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [
            company_id, (payload.get("mgmt_system") or "CALIDAD").upper(), risk_code,
            payload.get("item_type", "risk"),
            payload["description"],
            payload.get("process_area"),
            _to_int(payload.get("probability")),
            _to_int(payload.get("impact")),
            payload.get("action_plan"),
            payload.get("responsible_id"),
            payload.get("due_date"),
            payload.get("item_state", "open"),
            staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar riesgo")
    return {"id": rows[0]["id"], "risk_code": risk_code, "status": "draft"}


@router.put("/sgc/risk-register/{risk_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_sgc_risk(
    request: Request,
    risk_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza un riesgo/oportunidad (probabilidad, impacto, plan, estado)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE quality.sgc_risk_register
        SET description    = COALESCE(?, description),
            process_area   = COALESCE(?, process_area),
            probability    = COALESCE(?, probability),
            impact         = COALESCE(?, impact),
            action_plan    = COALESCE(?, action_plan),
            responsible_id = COALESCE(?, responsible_id),
            due_date       = COALESCE(?, due_date),
            item_state     = COALESCE(?, item_state),
            modified_at    = SYSUTCDATETIME(),
            modified_by    = ?
        WHERE id = ? AND company_id = ?
        """,
        [payload.get("description"), payload.get("process_area"),
         _to_int(payload.get("probability")), _to_int(payload.get("impact")),
         payload.get("action_plan"), payload.get("responsible_id"),
         payload.get("due_date"), payload.get("item_state"),
         staff_id, str(risk_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Riesgo/oportunidad no encontrado")
    return {"id": str(risk_id), "updated": True}


@router.post("/sgc/risk-register/{risk_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_sgc_risk(
    request: Request,
    risk_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba el registro de riesgo/oportunidad del SGC."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    cur = db.execute_query(
        "SELECT TOP 1 status FROM quality.sgc_risk_register WHERE id = ? AND company_id = ?",
        [str(risk_id), company_id],
    )
    if not cur:
        raise HTTPException(status_code=404, detail="Riesgo/oportunidad no encontrado")
    _approve_only_draft(cur[0]["status"], "Riesgo/oportunidad SGC")
    db.execute_non_query(
        """
        UPDATE quality.sgc_risk_register
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [staff_id, staff_id, str(risk_id), company_id],
    )
    return {"id": str(risk_id), "status": "approved"}


# ═══════════════════════════════════════════════════════════════════════════
# 6. LPA — quality.layered_process_audits (+ items)
# ═══════════════════════════════════════════════════════════════════════════

_LPA_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           lpa_ref, process_line,
           CAST(machine_id AS VARCHAR(36)) AS machine_id,
           layer, shift,
           CAST(auditor_id AS VARCHAR(36)) AS auditor_id,
           CONVERT(VARCHAR(10), audit_date, 23) AS audit_date,
           items_total, items_conform, items_nok,
           CAST(conformity_pct AS FLOAT) AS conformity_pct,
           nc_summary, status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM quality.layered_process_audits
"""


def _recalc_lpa_counts(db: Database, lpa_id: str):
    """Recalcula items_total/conform/nok desde quality.lpa_items y los persiste.

    'na' no cuenta como total auditado conforme/nok pero si en el total de items.
    conformity_pct es columna calculada PERSISTED (no se escribe)."""
    agg = db.execute_query(
        """
        SELECT COUNT(*) AS total,
               SUM(CASE WHEN result = 'ok'  THEN 1 ELSE 0 END) AS conform,
               SUM(CASE WHEN result = 'nok' THEN 1 ELSE 0 END) AS nok
        FROM quality.lpa_items WHERE lpa_id = ?
        """,
        [lpa_id],
    )
    row = agg[0] if agg else {"total": 0, "conform": 0, "nok": 0}
    db.execute_non_query(
        """
        UPDATE quality.layered_process_audits
        SET items_total = ?, items_conform = ?, items_nok = ?
        WHERE id = ?
        """,
        [_to_int(row["total"]) or 0, _to_int(row["conform"]) or 0,
         _to_int(row["nok"]) or 0, lpa_id],
    )


@router.get("/sgc/lpa")
@limiter.limit("60/minute")
@handle_api_error
async def list_lpa(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista Layered Process Audits de la empresa."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(
        _LPA_SELECT + f" WHERE {rls_sql} ORDER BY audit_date DESC", rls_params
    )


@router.get("/sgc/lpa/{lpa_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_lpa(
    request: Request,
    lpa_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Devuelve la cabecera LPA + sus items."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        _LPA_SELECT + f" WHERE id = ? AND {rls_sql}", [str(lpa_id)] + rls_params
    )
    if not rows:
        raise HTTPException(status_code=404, detail="LPA no encontrada")
    header = rows[0]
    header["items"] = db.execute_query(
        """
        SELECT CAST(id AS VARCHAR(36)) AS id,
               seq, question, result, observation,
               CAST(nc_id AS VARCHAR(36)) AS nc_id
        FROM quality.lpa_items WHERE lpa_id = ? ORDER BY seq
        """,
        [str(lpa_id)],
    )
    return header


@router.post("/sgc/lpa", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_lpa(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea una LPA + items. El backend calcula items_total/conform/nok desde los items."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    lpa_ref = payload.get("lpa_ref") or f"LPA-{datetime.now():%y%m%d%H%M}"
    process_line = payload.get("process_line")
    layer = payload.get("layer")
    audit_date = payload.get("audit_date")
    if not process_line:
        raise HTTPException(status_code=422, detail="process_line es obligatorio")
    if not layer:
        raise HTTPException(status_code=422, detail="layer es obligatorio")
    if not audit_date:
        raise HTTPException(status_code=422, detail="audit_date es obligatorio")

    rows = db.execute_query(
        """
        INSERT INTO quality.layered_process_audits
            (company_id, lpa_ref, process_line, machine_id, layer, shift,
             auditor_id, audit_date, nc_summary, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [
            company_id, lpa_ref, process_line,
            payload.get("machine_id"), layer, payload.get("shift"),
            payload.get("auditor_id"), audit_date,
            payload.get("nc_summary"), staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar LPA")
    lpa_id = rows[0]["id"]

    seq = 0
    for it in (payload.get("items") or []):
        if not it.get("question"):
            continue
        seq += 1
        db.execute_non_query(
            """
            INSERT INTO quality.lpa_items
                (lpa_id, company_id, seq, question, result, observation, nc_id)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """,
            [lpa_id, company_id, it.get("seq", seq), it["question"],
             it.get("result", "na"), it.get("observation"), it.get("nc_id")],
        )
    _recalc_lpa_counts(db, lpa_id)
    return {"id": lpa_id, "lpa_ref": lpa_ref, "status": "draft"}


@router.put("/sgc/lpa/{lpa_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_lpa(
    request: Request,
    lpa_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza la cabecera LPA. Si llegan items, los reemplaza y recalcula contadores."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE quality.layered_process_audits
        SET process_line = COALESCE(?, process_line),
            machine_id   = COALESCE(?, machine_id),
            layer        = COALESCE(?, layer),
            shift        = COALESCE(?, shift),
            auditor_id   = COALESCE(?, auditor_id),
            nc_summary   = COALESCE(?, nc_summary),
            modified_at  = SYSUTCDATETIME(),
            modified_by  = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("process_line"), payload.get("machine_id"),
         payload.get("layer"), payload.get("shift"), payload.get("auditor_id"),
         payload.get("nc_summary"), staff_id, str(lpa_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="LPA no encontrada o no editable (status != draft)")

    if payload.get("items") is not None:
        db.execute_non_query("DELETE FROM quality.lpa_items WHERE lpa_id = ?", [str(lpa_id)])
        seq = 0
        for it in payload["items"]:
            if not it.get("question"):
                continue
            seq += 1
            db.execute_non_query(
                """
                INSERT INTO quality.lpa_items
                    (lpa_id, company_id, seq, question, result, observation, nc_id)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                """,
                [str(lpa_id), company_id, it.get("seq", seq), it["question"],
                 it.get("result", "na"), it.get("observation"), it.get("nc_id")],
            )
        _recalc_lpa_counts(db, str(lpa_id))
    return {"id": str(lpa_id), "updated": True}


@router.post("/sgc/lpa/{lpa_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_lpa(
    request: Request,
    lpa_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba la LPA (recalcula contadores antes de cerrar)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    cur = db.execute_query(
        "SELECT TOP 1 status FROM quality.layered_process_audits WHERE id = ? AND company_id = ?",
        [str(lpa_id), company_id],
    )
    if not cur:
        raise HTTPException(status_code=404, detail="LPA no encontrada")
    _approve_only_draft(cur[0]["status"], "LPA")
    _recalc_lpa_counts(db, str(lpa_id))
    db.execute_non_query(
        """
        UPDATE quality.layered_process_audits
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [staff_id, staff_id, str(lpa_id), company_id],
    )
    return {"id": str(lpa_id), "status": "approved"}


# ═══════════════════════════════════════════════════════════════════════════
# 7. AUDITORIA DE PRODUCTO VDA 6.5 — quality.product_audits (+ characteristics)
# ═══════════════════════════════════════════════════════════════════════════

_PAUDIT_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           audit_ref, product_ref,
           CAST(die_id AS VARCHAR(36)) AS die_id,
           lot_ref, sample_size, sampling_plan,
           CAST(auditor_id AS VARCHAR(36)) AS auditor_id,
           CONVERT(VARCHAR(10), audit_date, 23) AS audit_date,
           result,
           CAST(score_pct AS FLOAT) AS score_pct,
           summary, status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM quality.product_audits
"""


@router.get("/sgc/product-audits")
@limiter.limit("60/minute")
@handle_api_error
async def list_product_audits(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista auditorias de producto VDA 6.5 de la empresa."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(
        _PAUDIT_SELECT + f" WHERE {rls_sql} ORDER BY audit_date DESC", rls_params
    )


@router.get("/sgc/product-audits/{audit_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_product_audit(
    request: Request,
    audit_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Devuelve la cabecera de auditoria de producto + caracteristicas medidas."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        _PAUDIT_SELECT + f" WHERE id = ? AND {rls_sql}", [str(audit_id)] + rls_params
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Auditoria de producto no encontrada")
    header = rows[0]
    header["characteristics"] = db.execute_query(
        """
        SELECT CAST(id AS VARCHAR(36)) AS id,
               seq, characteristic,
               CAST(spec_nominal AS FLOAT) AS spec_nominal,
               CAST(spec_tol_low AS FLOAT) AS spec_tol_low,
               CAST(spec_tol_high AS FLOAT) AS spec_tol_high,
               CAST(measured_value AS FLOAT) AS measured_value,
               is_special, result, observation
        FROM quality.product_audit_characteristics
        WHERE product_audit_id = ? ORDER BY seq
        """,
        [str(audit_id)],
    )
    return header


@router.post("/sgc/product-audits", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_product_audit(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea una auditoria de producto VDA 6.5 + caracteristicas."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    audit_ref = payload.get("audit_ref") or f"PA-{datetime.now():%y%m%d%H%M}"
    product_ref = payload.get("product_ref")
    audit_date = payload.get("audit_date")
    if not product_ref:
        raise HTTPException(status_code=422, detail="product_ref es obligatorio")
    if not audit_date:
        raise HTTPException(status_code=422, detail="audit_date es obligatorio")

    rows = db.execute_query(
        """
        INSERT INTO quality.product_audits
            (company_id, audit_ref, product_ref, die_id, lot_ref, sample_size,
             sampling_plan, auditor_id, audit_date, result, score_pct, summary, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [
            company_id, audit_ref, product_ref,
            payload.get("die_id"), payload.get("lot_ref"),
            _to_int(payload.get("sample_size")),
            payload.get("sampling_plan"),
            payload.get("auditor_id"), audit_date,
            payload.get("result"), payload.get("score_pct"),
            payload.get("summary"), staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar auditoria de producto")
    audit_id = rows[0]["id"]

    seq = 0
    for ch in (payload.get("characteristics") or []):
        if not ch.get("characteristic"):
            continue
        seq += 1
        db.execute_non_query(
            """
            INSERT INTO quality.product_audit_characteristics
                (product_audit_id, company_id, seq, characteristic,
                 spec_nominal, spec_tol_low, spec_tol_high, measured_value,
                 is_special, result, observation)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            [audit_id, company_id, ch.get("seq", seq), ch["characteristic"],
             ch.get("spec_nominal"), ch.get("spec_tol_low"), ch.get("spec_tol_high"),
             ch.get("measured_value"), 1 if ch.get("is_special") else 0,
             ch.get("result", "ok"), ch.get("observation")],
        )
    return {"id": audit_id, "audit_ref": audit_ref, "status": "draft"}


@router.put("/sgc/product-audits/{audit_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_product_audit(
    request: Request,
    audit_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza la cabecera de auditoria de producto (resultado, score, resumen)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE quality.product_audits
        SET result        = COALESCE(?, result),
            score_pct     = COALESCE(?, score_pct),
            summary       = COALESCE(?, summary),
            sample_size   = COALESCE(?, sample_size),
            sampling_plan = COALESCE(?, sampling_plan),
            lot_ref       = COALESCE(?, lot_ref),
            modified_at   = SYSUTCDATETIME(),
            modified_by   = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("result"), payload.get("score_pct"), payload.get("summary"),
         _to_int(payload.get("sample_size")), payload.get("sampling_plan"),
         payload.get("lot_ref"), staff_id, str(audit_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Auditoria de producto no encontrada o no editable (status != draft)")
    return {"id": str(audit_id), "updated": True}


@router.post("/sgc/product-audits/{audit_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_product_audit(
    request: Request,
    audit_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba la auditoria de producto VDA 6.5."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    cur = db.execute_query(
        "SELECT TOP 1 status FROM quality.product_audits WHERE id = ? AND company_id = ?",
        [str(audit_id), company_id],
    )
    if not cur:
        raise HTTPException(status_code=404, detail="Auditoria de producto no encontrada")
    _approve_only_draft(cur[0]["status"], "Auditoria de producto")
    db.execute_non_query(
        """
        UPDATE quality.product_audits
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [staff_id, staff_id, str(audit_id), company_id],
    )
    return {"id": str(audit_id), "status": "approved"}


# ═══════════════════════════════════════════════════════════════════════════
# 8. REVISION DE DISENO — engineering.design_reviews (alta + aprobacion)
# ───────────────────────────────────────────────────────────────────────────
# El GET de listado ya existe en lifecycle.py. Aqui solo se anaden POST de alta
# y POST /approve, usando las columnas que V756 anadio (company_id, design_phase,
# result, approved_by/at, is_demo_data, created_by).
# ═══════════════════════════════════════════════════════════════════════════

@router.post("/sgc/design-reviews", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_design_review(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea una revision de diseno (ISO 8.3). status inicial 'draft'."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    project_id = payload.get("project_id")
    if not project_id:
        raise HTTPException(status_code=422, detail="project_id es obligatorio")

    rows = db.execute_query(
        """
        INSERT INTO engineering.design_reviews
            (project_id, review_type, design_phase, scheduled_date, status,
             participants, findings, actions, notes, result, company_id, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, 'draft', ?, ?, ?, ?, ?, ?, ?)
        """,
        [
            project_id,
            payload.get("review_type"),
            payload.get("design_phase"),
            payload.get("scheduled_date"),
            payload.get("participants"),
            payload.get("findings"),
            payload.get("actions"),
            payload.get("notes"),
            payload.get("result"),
            company_id,
            staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar revision de diseno")
    return {"id": rows[0]["id"], "status": "draft"}


@router.post("/sgc/design-reviews/{review_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_design_review(
    request: Request,
    review_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba la revision de diseno (evidencia real ISO 8.3)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    cur = db.execute_query(
        "SELECT TOP 1 status FROM engineering.design_reviews "
        "WHERE id = ? AND (company_id = ? OR company_id IS NULL)",
        [str(review_id), company_id],
    )
    if not cur:
        raise HTTPException(status_code=404, detail="Revision de diseno no encontrada")
    if (cur[0].get("status") or "").lower() == "approved":
        raise HTTPException(
            status_code=409,
            detail={"code": "SGC_ALREADY_APPROVED", "message": "Revision de diseno ya aprobada"},
        )
    db.execute_non_query(
        """
        UPDATE engineering.design_reviews
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            company_id = COALESCE(company_id, ?),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ?
        """,
        [staff_id, company_id, staff_id, str(review_id)],
    )
    return {"id": str(review_id), "status": "approved"}
