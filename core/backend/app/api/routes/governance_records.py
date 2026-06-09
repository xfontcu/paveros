"""V758 — Esqueleto de gobierno multi-sistema — Ola 3A.

Router CRUD para los registros de gobierno transversales que el panel de 7
expertos (2026-06-08) marco como P0 y que hoy solo existian para CALIDAD:

  1. Politica del sistema de gestion (5.2)   governance.policies
  2. Contexto de la organizacion (4.1)       governance.org_context
  3. Partes interesadas (4.2)                governance.interested_parties
  4. Requisitos legales + cumplimiento       governance.legal_requirements
  5. Plan de comunicacion (7.4)              governance.communication_plan
  6. Salidas no conformes (8.7)              governance.nonconforming_outputs
  7. Incidentes de seguridad (A.5.24-27)     governance.security_incidents

El campo mgmt_system (CALIDAD/SGSI/SST/AMBIENTAL/ENERGIA) permite instanciar el
MISMO registro para cada sistema de gestion. Las entidades 1-5 lo aceptan como
filtro (query ?mgmt_system=SGSI) y en el alta (body, default CALIDAD).

Convenciones (calcadas de sgc_records.py):
  - APIRouter sin prefijo: se incluye con prefix=API_PREFIX (/api/v1).
  - SQL SIEMPRE parametrizado con '?'. RLS por company_id (rls_company_filter).
  - Niveles: GET sl>=2 (WRITE), POST/PUT sl>=3 (SUPERVISION), approve sl>=4 (MANAGEMENT).
  - is_demo_data NO se inserta (DEFAULT 0). status arranca 'draft'.
  - Modelo honesto: solo status='approved' (is_demo_data=0) cuenta como evidencia real.
"""
import logging
from datetime import datetime
from typing import Optional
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

_SYSTEMS = {"CALIDAD", "SGSI", "SST", "AMBIENTAL", "ENERGIA"}


# ── helpers ──────────────────────────────────────────────────────────────────

def _approve_only_draft(status: str, entity: str):
    if status == "approved":
        raise HTTPException(status_code=409, detail={
            "code": "GOV_ALREADY_APPROVED", "message": f"{entity} ya esta aprobado"})
    if status == "closed":
        raise HTTPException(status_code=409, detail={
            "code": "GOV_CLOSED", "message": f"{entity} esta cerrado, no se puede aprobar"})


def _norm_system(value, default="CALIDAD") -> str:
    v = (value or default).upper()
    if v not in _SYSTEMS:
        raise HTTPException(status_code=422, detail=f"mgmt_system invalido: {value}")
    return v


def _to_int(v) -> Optional[int]:
    return int(v) if v is not None else None


async def _generic_approve(db, table, entity, item_id, current_user):
    """Aprueba una cabecera de gobierno (status draft -> approved)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    cur = db.execute_query(
        f"SELECT TOP 1 status FROM {table} WHERE id = ? AND company_id = ?",
        [str(item_id), company_id],
    )
    if not cur:
        raise HTTPException(status_code=404, detail=f"{entity} no encontrado")
    _approve_only_draft(cur[0]["status"], entity)
    db.execute_non_query(
        f"""
        UPDATE {table}
        SET status = 'approved', approved_by = ?, approved_at = SYSUTCDATETIME(),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [staff_id, staff_id, str(item_id), company_id],
    )
    return {"id": str(item_id), "status": "approved"}


# ═══════════════════════════════════════════════════════════════════════════
# 1. POLITICA DEL SISTEMA DE GESTION (5.2) — governance.policies
# ═══════════════════════════════════════════════════════════════════════════

_POL_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           mgmt_system, title, policy_text, version,
           CONVERT(VARCHAR(10), effective_date, 23) AS effective_date,
           CONVERT(VARCHAR(10), review_date, 23) AS review_date,
           communicated, communication_notes, status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM governance.policies
"""


@router.get("/governance/policies")
@limiter.limit("60/minute")
@handle_api_error
async def list_policies(
    request: Request,
    mgmt_system: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista politicas de la empresa, opcionalmente filtradas por sistema."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = _POL_SELECT + f" WHERE {rls_sql}"
    if mgmt_system:
        sql += " AND mgmt_system = ?"
        rls_params = rls_params + [_norm_system(mgmt_system)]
    return db.execute_query(sql + " ORDER BY mgmt_system, created_at DESC", rls_params)


@router.get("/governance/policies/{policy_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_policy(
    request: Request,
    policy_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Devuelve una politica."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        _POL_SELECT + f" WHERE id = ? AND {rls_sql}", [str(policy_id)] + rls_params)
    if not rows:
        raise HTTPException(status_code=404, detail="Politica no encontrada")
    return rows[0]


@router.post("/governance/policies", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_policy(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea una politica del sistema de gestion (status draft)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    if not payload.get("title"):
        raise HTTPException(status_code=422, detail="title es obligatorio")
    if not payload.get("policy_text"):
        raise HTTPException(status_code=422, detail="policy_text es obligatorio")
    rows = db.execute_query(
        """
        INSERT INTO governance.policies
            (company_id, mgmt_system, title, policy_text, version, effective_date,
             review_date, communicated, communication_notes, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [company_id, _norm_system(payload.get("mgmt_system")), payload["title"],
         payload["policy_text"], payload.get("version"), payload.get("effective_date"),
         payload.get("review_date"), 1 if payload.get("communicated") else 0,
         payload.get("communication_notes"), staff_id],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar politica")
    return {"id": rows[0]["id"], "status": "draft"}


@router.put("/governance/policies/{policy_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_policy(
    request: Request,
    policy_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza una politica (solo en draft)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE governance.policies
        SET title = COALESCE(?, title),
            policy_text = COALESCE(?, policy_text),
            version = COALESCE(?, version),
            effective_date = COALESCE(?, effective_date),
            review_date = COALESCE(?, review_date),
            communicated = COALESCE(?, communicated),
            communication_notes = COALESCE(?, communication_notes),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("title"), payload.get("policy_text"), payload.get("version"),
         payload.get("effective_date"), payload.get("review_date"),
         (1 if payload["communicated"] else 0) if "communicated" in payload else None,
         payload.get("communication_notes"), staff_id, str(policy_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Politica no encontrada o no editable (status != draft)")
    return {"id": str(policy_id), "updated": True}


@router.post("/governance/policies/{policy_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_policy(
    request: Request,
    policy_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba una politica (evidencia real 5.2)."""
    return await _generic_approve(db, "governance.policies", "Politica", policy_id, current_user)


# ═══════════════════════════════════════════════════════════════════════════
# 2. CONTEXTO DE LA ORGANIZACION (4.1) — governance.org_context
# ═══════════════════════════════════════════════════════════════════════════

_CTX_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           mgmt_system, issue_type, category, description, relevance, implication,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM governance.org_context
"""


@router.get("/governance/context")
@limiter.limit("60/minute")
@handle_api_error
async def list_context(
    request: Request,
    mgmt_system: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista cuestiones de contexto (internas/externas) de la empresa."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = _CTX_SELECT + f" WHERE {rls_sql}"
    if mgmt_system:
        sql += " AND mgmt_system = ?"
        rls_params = rls_params + [_norm_system(mgmt_system)]
    return db.execute_query(sql + " ORDER BY issue_type, relevance DESC", rls_params)


@router.post("/governance/context", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_context(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea una cuestion de contexto (4.1)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    if not payload.get("description"):
        raise HTTPException(status_code=422, detail="description es obligatorio")
    issue_type = (payload.get("issue_type") or "internal").lower()
    if issue_type not in ("internal", "external"):
        raise HTTPException(status_code=422, detail="issue_type debe ser internal/external")
    rows = db.execute_query(
        """
        INSERT INTO governance.org_context
            (company_id, mgmt_system, issue_type, category, description, relevance,
             implication, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [company_id, _norm_system(payload.get("mgmt_system")), issue_type,
         payload.get("category"), payload["description"],
         _to_int(payload.get("relevance")), payload.get("implication"), staff_id],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar contexto")
    return {"id": rows[0]["id"], "status": "draft"}


@router.put("/governance/context/{ctx_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_context(
    request: Request,
    ctx_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza una cuestion de contexto (solo draft)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE governance.org_context
        SET category = COALESCE(?, category),
            description = COALESCE(?, description),
            relevance = COALESCE(?, relevance),
            implication = COALESCE(?, implication),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("category"), payload.get("description"),
         _to_int(payload.get("relevance")), payload.get("implication"),
         staff_id, str(ctx_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Contexto no encontrado o no editable (status != draft)")
    return {"id": str(ctx_id), "updated": True}


@router.post("/governance/context/{ctx_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_context(
    request: Request,
    ctx_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba una cuestion de contexto."""
    return await _generic_approve(db, "governance.org_context", "Contexto", ctx_id, current_user)


# ═══════════════════════════════════════════════════════════════════════════
# 3. PARTES INTERESADAS (4.2) — governance.interested_parties
# ═══════════════════════════════════════════════════════════════════════════

_IP_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           mgmt_system, party_name, party_type, needs_expectations, requirements,
           influence, monitoring_method, status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM governance.interested_parties
"""


@router.get("/governance/interested-parties")
@limiter.limit("60/minute")
@handle_api_error
async def list_interested_parties(
    request: Request,
    mgmt_system: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista partes interesadas y sus requisitos."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = _IP_SELECT + f" WHERE {rls_sql}"
    if mgmt_system:
        sql += " AND mgmt_system = ?"
        rls_params = rls_params + [_norm_system(mgmt_system)]
    return db.execute_query(sql + " ORDER BY influence DESC, party_name", rls_params)


@router.post("/governance/interested-parties", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_interested_party(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea una parte interesada (4.2)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    if not payload.get("party_name"):
        raise HTTPException(status_code=422, detail="party_name es obligatorio")
    rows = db.execute_query(
        """
        INSERT INTO governance.interested_parties
            (company_id, mgmt_system, party_name, party_type, needs_expectations,
             requirements, influence, monitoring_method, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [company_id, _norm_system(payload.get("mgmt_system")), payload["party_name"],
         payload.get("party_type"), payload.get("needs_expectations"),
         payload.get("requirements"), _to_int(payload.get("influence")),
         payload.get("monitoring_method"), staff_id],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar parte interesada")
    return {"id": rows[0]["id"], "status": "draft"}


@router.put("/governance/interested-parties/{party_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_interested_party(
    request: Request,
    party_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza una parte interesada (solo draft)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE governance.interested_parties
        SET party_name = COALESCE(?, party_name),
            party_type = COALESCE(?, party_type),
            needs_expectations = COALESCE(?, needs_expectations),
            requirements = COALESCE(?, requirements),
            influence = COALESCE(?, influence),
            monitoring_method = COALESCE(?, monitoring_method),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("party_name"), payload.get("party_type"),
         payload.get("needs_expectations"), payload.get("requirements"),
         _to_int(payload.get("influence")), payload.get("monitoring_method"),
         staff_id, str(party_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Parte interesada no encontrada o no editable (status != draft)")
    return {"id": str(party_id), "updated": True}


@router.post("/governance/interested-parties/{party_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_interested_party(
    request: Request,
    party_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba una parte interesada."""
    return await _generic_approve(db, "governance.interested_parties", "Parte interesada", party_id, current_user)


# ═══════════════════════════════════════════════════════════════════════════
# 4. REQUISITOS LEGALES + CUMPLIMIENTO — governance.legal_requirements
# ═══════════════════════════════════════════════════════════════════════════

_LR_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           mgmt_system, requirement_ref, title, legal_source, scope_area,
           applicability, compliance_status,
           CONVERT(VARCHAR(10), last_evaluation_date, 23) AS last_evaluation_date,
           evidence, gap_action,
           CAST(responsible_id AS VARCHAR(36)) AS responsible_id,
           CONVERT(VARCHAR(10), next_review_date, 23) AS next_review_date,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM governance.legal_requirements
"""


@router.get("/governance/legal-requirements")
@limiter.limit("60/minute")
@handle_api_error
async def list_legal_requirements(
    request: Request,
    mgmt_system: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista requisitos legales y su estado de cumplimiento."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = _LR_SELECT + f" WHERE {rls_sql}"
    if mgmt_system:
        sql += " AND mgmt_system = ?"
        rls_params = rls_params + [_norm_system(mgmt_system)]
    return db.execute_query(sql + " ORDER BY compliance_status, next_review_date", rls_params)


@router.post("/governance/legal-requirements", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_legal_requirement(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea un requisito legal aplicable (6.1.3 / 9.1.2)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    if not payload.get("title"):
        raise HTTPException(status_code=422, detail="title es obligatorio")
    req_ref = payload.get("requirement_ref") or f"LEG-{datetime.now():%y%m%d%H%M}"
    rows = db.execute_query(
        """
        INSERT INTO governance.legal_requirements
            (company_id, mgmt_system, requirement_ref, title, legal_source, scope_area,
             applicability, compliance_status, last_evaluation_date, evidence,
             gap_action, responsible_id, next_review_date, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [company_id, _norm_system(payload.get("mgmt_system")), req_ref, payload["title"],
         payload.get("legal_source"), payload.get("scope_area"),
         payload.get("applicability"), payload.get("compliance_status", "pending"),
         payload.get("last_evaluation_date"), payload.get("evidence"),
         payload.get("gap_action"), payload.get("responsible_id"),
         payload.get("next_review_date"), staff_id],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar requisito legal")
    return {"id": rows[0]["id"], "requirement_ref": req_ref, "status": "draft"}


@router.put("/governance/legal-requirements/{req_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_legal_requirement(
    request: Request,
    req_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza requisito legal + evaluacion de cumplimiento (permitido fuera de draft)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE governance.legal_requirements
        SET title = COALESCE(?, title),
            legal_source = COALESCE(?, legal_source),
            scope_area = COALESCE(?, scope_area),
            applicability = COALESCE(?, applicability),
            compliance_status = COALESCE(?, compliance_status),
            last_evaluation_date = COALESCE(?, last_evaluation_date),
            evidence = COALESCE(?, evidence),
            gap_action = COALESCE(?, gap_action),
            responsible_id = COALESCE(?, responsible_id),
            next_review_date = COALESCE(?, next_review_date),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ?
        """,
        [payload.get("title"), payload.get("legal_source"), payload.get("scope_area"),
         payload.get("applicability"), payload.get("compliance_status"),
         payload.get("last_evaluation_date"), payload.get("evidence"),
         payload.get("gap_action"), payload.get("responsible_id"),
         payload.get("next_review_date"), staff_id, str(req_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Requisito legal no encontrado")
    return {"id": str(req_id), "updated": True}


@router.post("/governance/legal-requirements/{req_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_legal_requirement(
    request: Request,
    req_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba el registro de requisito legal."""
    return await _generic_approve(db, "governance.legal_requirements", "Requisito legal", req_id, current_user)


# ═══════════════════════════════════════════════════════════════════════════
# 5. PLAN DE COMUNICACION (7.4) — governance.communication_plan
# ═══════════════════════════════════════════════════════════════════════════

_COM_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           mgmt_system, topic, what_content, audience, channel, frequency, direction,
           CAST(responsible_id AS VARCHAR(36)) AS responsible_id,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM governance.communication_plan
"""


@router.get("/governance/communication")
@limiter.limit("60/minute")
@handle_api_error
async def list_communication(
    request: Request,
    mgmt_system: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista entradas del plan de comunicacion (7.4)."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = _COM_SELECT + f" WHERE {rls_sql}"
    if mgmt_system:
        sql += " AND mgmt_system = ?"
        rls_params = rls_params + [_norm_system(mgmt_system)]
    return db.execute_query(sql + " ORDER BY direction, topic", rls_params)


@router.post("/governance/communication", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_communication(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Crea una entrada del plan de comunicacion."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    if not payload.get("topic"):
        raise HTTPException(status_code=422, detail="topic es obligatorio")
    direction = (payload.get("direction") or "internal").lower()
    if direction not in ("internal", "external", "both"):
        raise HTTPException(status_code=422, detail="direction debe ser internal/external/both")
    rows = db.execute_query(
        """
        INSERT INTO governance.communication_plan
            (company_id, mgmt_system, topic, what_content, audience, channel,
             frequency, direction, responsible_id, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [company_id, _norm_system(payload.get("mgmt_system")), payload["topic"],
         payload.get("what_content"), payload.get("audience"), payload.get("channel"),
         payload.get("frequency"), direction, payload.get("responsible_id"), staff_id],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar comunicacion")
    return {"id": rows[0]["id"], "status": "draft"}


@router.put("/governance/communication/{com_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_communication(
    request: Request,
    com_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza una entrada del plan de comunicacion (solo draft)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE governance.communication_plan
        SET topic = COALESCE(?, topic),
            what_content = COALESCE(?, what_content),
            audience = COALESCE(?, audience),
            channel = COALESCE(?, channel),
            frequency = COALESCE(?, frequency),
            responsible_id = COALESCE(?, responsible_id),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("topic"), payload.get("what_content"), payload.get("audience"),
         payload.get("channel"), payload.get("frequency"), payload.get("responsible_id"),
         staff_id, str(com_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Comunicacion no encontrada o no editable (status != draft)")
    return {"id": str(com_id), "updated": True}


@router.post("/governance/communication/{com_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_communication(
    request: Request,
    com_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba una entrada del plan de comunicacion."""
    return await _generic_approve(db, "governance.communication_plan", "Comunicacion", com_id, current_user)


# ═══════════════════════════════════════════════════════════════════════════
# 6. SALIDAS NO CONFORMES (8.7) — governance.nonconforming_outputs
# ═══════════════════════════════════════════════════════════════════════════

_NCO_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           nc_ref,
           CONVERT(VARCHAR(10), detected_date, 23) AS detected_date,
           source, product_ref, lot_ref,
           CAST(quantity AS FLOAT) AS quantity,
           description, disposition, disposition_justification,
           CAST(authorized_by AS VARCHAR(36)) AS authorized_by,
           concession_ref,
           CAST(linked_ncr_id AS VARCHAR(36)) AS linked_ncr_id,
           status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM governance.nonconforming_outputs
"""


@router.get("/governance/nonconforming-outputs")
@limiter.limit("60/minute")
@handle_api_error
async def list_nonconforming_outputs(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista salidas no conformes (8.7) de la empresa."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(_NCO_SELECT + f" WHERE {rls_sql} ORDER BY detected_date DESC", rls_params)


@router.get("/governance/nonconforming-outputs/{nco_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_nonconforming_output(
    request: Request,
    nco_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Devuelve una salida no conforme."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(_NCO_SELECT + f" WHERE id = ? AND {rls_sql}", [str(nco_id)] + rls_params)
    if not rows:
        raise HTTPException(status_code=404, detail="Salida no conforme no encontrada")
    return rows[0]


@router.post("/governance/nonconforming-outputs", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_nonconforming_output(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Registra una salida no conforme con su disposicion (8.7)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    if not payload.get("description"):
        raise HTTPException(status_code=422, detail="description es obligatorio")
    detected_date = payload.get("detected_date")
    if not detected_date:
        raise HTTPException(status_code=422, detail="detected_date es obligatorio")
    nc_ref = payload.get("nc_ref") or f"NCO-{datetime.now():%y%m%d%H%M}"
    rows = db.execute_query(
        """
        INSERT INTO governance.nonconforming_outputs
            (company_id, nc_ref, detected_date, source, product_ref, lot_ref, quantity,
             description, disposition, disposition_justification, authorized_by,
             concession_ref, linked_ncr_id, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [company_id, nc_ref, detected_date, payload.get("source"),
         payload.get("product_ref"), payload.get("lot_ref"), payload.get("quantity"),
         payload["description"], payload.get("disposition"),
         payload.get("disposition_justification"), payload.get("authorized_by"),
         payload.get("concession_ref"), payload.get("linked_ncr_id"), staff_id],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar salida no conforme")
    return {"id": rows[0]["id"], "nc_ref": nc_ref, "status": "draft"}


@router.put("/governance/nonconforming-outputs/{nco_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_nonconforming_output(
    request: Request,
    nco_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza la salida no conforme (disposicion, justificacion, autoridad)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE governance.nonconforming_outputs
        SET source = COALESCE(?, source),
            product_ref = COALESCE(?, product_ref),
            lot_ref = COALESCE(?, lot_ref),
            quantity = COALESCE(?, quantity),
            description = COALESCE(?, description),
            disposition = COALESCE(?, disposition),
            disposition_justification = COALESCE(?, disposition_justification),
            authorized_by = COALESCE(?, authorized_by),
            concession_ref = COALESCE(?, concession_ref),
            linked_ncr_id = COALESCE(?, linked_ncr_id),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("source"), payload.get("product_ref"), payload.get("lot_ref"),
         payload.get("quantity"), payload.get("description"), payload.get("disposition"),
         payload.get("disposition_justification"), payload.get("authorized_by"),
         payload.get("concession_ref"), payload.get("linked_ncr_id"),
         staff_id, str(nco_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Salida no conforme no encontrada o no editable (status != draft)")
    return {"id": str(nco_id), "updated": True}


@router.post("/governance/nonconforming-outputs/{nco_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_nonconforming_output(
    request: Request,
    nco_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Aprueba la disposicion de la salida no conforme (8.7)."""
    return await _generic_approve(db, "governance.nonconforming_outputs", "Salida no conforme", nco_id, current_user)


# ═══════════════════════════════════════════════════════════════════════════
# 7. INCIDENTES DE SEGURIDAD (A.5.24-27) — governance.security_incidents
# ═══════════════════════════════════════════════════════════════════════════

_SI_SELECT = """
    SELECT CAST(id AS VARCHAR(36)) AS id,
           CAST(company_id AS VARCHAR(36)) AS company_id,
           incident_ref,
           CONVERT(VARCHAR(33), detected_at, 126) AS detected_at,
           category, severity, affected_assets, description, impact, detection_source,
           containment_actions, eradication_actions, recovery_actions, root_cause,
           lessons_learned, reported_to_authority, is_data_breach,
           CAST(linked_breach_id AS VARCHAR(36)) AS linked_breach_id,
           CAST(responsible_id AS VARCHAR(36)) AS responsible_id,
           incident_status, status,
           CAST(approved_by AS VARCHAR(36)) AS approved_by,
           CONVERT(VARCHAR(33), approved_at, 126) AS approved_at,
           is_demo_data,
           CONVERT(VARCHAR(33), created_at, 126) AS created_at
    FROM governance.security_incidents
"""


@router.get("/governance/security-incidents")
@limiter.limit("60/minute")
@handle_api_error
async def list_security_incidents(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Lista incidentes de seguridad de la informacion (ISO 27001 A.5.24-27)."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(_SI_SELECT + f" WHERE {rls_sql} ORDER BY detected_at DESC", rls_params)


@router.get("/governance/security-incidents/{inc_id}")
@limiter.limit("60/minute")
@handle_api_error
async def get_security_incident(
    request: Request,
    inc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.WRITE))),
):
    """Devuelve un incidente de seguridad."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(_SI_SELECT + f" WHERE id = ? AND {rls_sql}", [str(inc_id)] + rls_params)
    if not rows:
        raise HTTPException(status_code=404, detail="Incidente de seguridad no encontrado")
    return rows[0]


@router.post("/governance/security-incidents", status_code=201)
@limiter.limit("30/minute")
@handle_api_error
async def create_security_incident(
    request: Request,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Registra un incidente de seguridad de la informacion."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    if not payload.get("description"):
        raise HTTPException(status_code=422, detail="description es obligatorio")
    detected_at = payload.get("detected_at")
    if not detected_at:
        raise HTTPException(status_code=422, detail="detected_at es obligatorio")
    incident_ref = payload.get("incident_ref") or f"SEC-{datetime.now():%y%m%d%H%M}"
    rows = db.execute_query(
        """
        INSERT INTO governance.security_incidents
            (company_id, incident_ref, detected_at, category, severity, affected_assets,
             description, impact, detection_source, containment_actions,
             eradication_actions, recovery_actions, root_cause, lessons_learned,
             reported_to_authority, is_data_breach, linked_breach_id, responsible_id,
             incident_status, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS id
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        [company_id, incident_ref, detected_at, payload.get("category"),
         payload.get("severity", "medium"), payload.get("affected_assets"),
         payload["description"], payload.get("impact"), payload.get("detection_source"),
         payload.get("containment_actions"), payload.get("eradication_actions"),
         payload.get("recovery_actions"), payload.get("root_cause"),
         payload.get("lessons_learned"),
         1 if payload.get("reported_to_authority") else 0,
         1 if payload.get("is_data_breach") else 0,
         payload.get("linked_breach_id"), payload.get("responsible_id"),
         payload.get("incident_status", "open"), staff_id],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar incidente de seguridad")
    return {"id": rows[0]["id"], "incident_ref": incident_ref, "status": "draft"}


@router.put("/governance/security-incidents/{inc_id}")
@limiter.limit("30/minute")
@handle_api_error
async def update_security_incident(
    request: Request,
    inc_id: UUID,
    payload: dict = Body(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.SUPERVISION))),
):
    """Actualiza el incidente (contencion, erradicacion, recuperacion, estado, lecciones)."""
    company_id = current_user["company_id"]
    staff_id = current_user.get("staff_id")
    affected = db.execute_non_query(
        """
        UPDATE governance.security_incidents
        SET category = COALESCE(?, category),
            severity = COALESCE(?, severity),
            affected_assets = COALESCE(?, affected_assets),
            impact = COALESCE(?, impact),
            containment_actions = COALESCE(?, containment_actions),
            eradication_actions = COALESCE(?, eradication_actions),
            recovery_actions = COALESCE(?, recovery_actions),
            root_cause = COALESCE(?, root_cause),
            lessons_learned = COALESCE(?, lessons_learned),
            reported_to_authority = COALESCE(?, reported_to_authority),
            is_data_breach = COALESCE(?, is_data_breach),
            linked_breach_id = COALESCE(?, linked_breach_id),
            responsible_id = COALESCE(?, responsible_id),
            incident_status = COALESCE(?, incident_status),
            modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ? AND company_id = ? AND status = 'draft'
        """,
        [payload.get("category"), payload.get("severity"), payload.get("affected_assets"),
         payload.get("impact"), payload.get("containment_actions"),
         payload.get("eradication_actions"), payload.get("recovery_actions"),
         payload.get("root_cause"), payload.get("lessons_learned"),
         (1 if payload["reported_to_authority"] else 0) if "reported_to_authority" in payload else None,
         (1 if payload["is_data_breach"] else 0) if "is_data_breach" in payload else None,
         payload.get("linked_breach_id"), payload.get("responsible_id"),
         payload.get("incident_status"), staff_id, str(inc_id), company_id],
    )
    if not affected:
        raise HTTPException(status_code=404, detail="Incidente no encontrado o no editable (status != draft)")
    return {"id": str(inc_id), "updated": True}


@router.post("/governance/security-incidents/{inc_id}/approve")
@limiter.limit("20/minute")
@handle_api_error
async def approve_security_incident(
    request: Request,
    inc_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(int(SecurityLevel.MANAGEMENT))),
):
    """Cierra/aprueba el incidente de seguridad (evidencia real A.5.24-27)."""
    return await _generic_approve(db, "governance.security_incidents", "Incidente de seguridad", inc_id, current_user)
