"""
ISA-95 Equipment Hierarchy + VDA 6.3 Audit Endpoints
PaverBD -- 2026-04-08
"""

import logging
from typing import Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, require_permission
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter(tags=["ISA-95 & VDA 6.3"])


# ══════════════════════════════════════════════════════════════════════
# ISA-95 Equipment Hierarchy
# ══════════════════════════════════════════════════════════════════════

@router.get("/isa95/equipment-hierarchy")
@catch_api_errors
def get_equipment_hierarchy(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Get full ISA-95 equipment hierarchy tree."""
    return db.execute_query("""
        SELECT id, parent_id, level, name, description, isa95_code,
               is_active, created_at
        FROM isa95.equipment_hierarchy
        WHERE is_active = 1
        ORDER BY
            CASE level
                WHEN 'enterprise' THEN 1
                WHEN 'site' THEN 2
                WHEN 'area' THEN 3
                WHEN 'work_center' THEN 4
                WHEN 'work_unit' THEN 5
                ELSE 6
            END,
            name
    """)


@router.get("/isa95/equipment-hierarchy/{node_id}")
@catch_api_errors
def get_equipment_node(
    node_id: int,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Get a single equipment node with its children."""
    node = db.execute_query(
        "SELECT * FROM isa95.equipment_hierarchy WHERE id = ?", [node_id])
    if not node:
        raise HTTPException(404, "Nodo no encontrado")
    children = db.execute_query(
        "SELECT * FROM isa95.equipment_hierarchy WHERE parent_id = ? AND is_active = 1 ORDER BY name",
        [node_id])
    return {**node[0], "children": children}


# ══════════════════════════════════════════════════════════════════════
# VDA 6.3 Process Audit
# ══════════════════════════════════════════════════════════════════════

@router.get("/quality/vda/elements")
@catch_api_errors
def get_vda_elements(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Get VDA 6.3 process elements (P1-P7) with questions."""
    import json as _json
    # Refactor N+1 -> 1 query: FOR JSON PATH con compliance.vda_questions (element_id FK)
    rows = db.execute_query("""
        SELECT pe.id, pe.element_code, pe.element_name, pe.description,
               pe.weight_factor, pe.is_active,
               (
                   SELECT q.id, q.question_code, q.question_text,
                          q.guidance_notes AS guidance_text,
                          NULL AS min_requirements
                   FROM compliance.vda_questions q
                   WHERE q.element_id = pe.id AND q.is_active = 1
                   ORDER BY q.question_code
                   FOR JSON PATH
               ) AS questions_json
        FROM quality.vda_process_elements pe
        WHERE pe.is_active = 1
        ORDER BY pe.element_code
    """)
    elements = []
    for row in rows:
        el = dict(row)
        raw = el.pop("questions_json", None)
        el["questions"] = _json.loads(raw) if raw else []
        elements.append(el)
    return elements


@router.get("/quality/vda/audits")
@catch_api_errors
def list_vda_audits(
    limit: int = 20,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """List VDA 6.3 audit summaries."""
    return db.execute_query("""
        SELECT TOP(?) vas.id, vas.audit_date, vas.audit_type, vas.auditor_name,
               vas.auditee_process, vas.overall_score, vas.grade,
               vas.major_ncs, vas.minor_ncs, vas.observations,
               vas.status, vas.created_at
        FROM quality.vda_audit_summary vas
        ORDER BY vas.audit_date DESC
    """, [limit])


@router.get("/quality/vda/audits/{audit_id}")
@catch_api_errors
def get_vda_audit_detail(
    audit_id: int,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Get VDA audit detail with scores per element."""
    audit = db.execute_query(
        "SELECT * FROM quality.vda_audit_summary WHERE id = ?", [audit_id])
    if not audit:
        raise HTTPException(404, "Auditoria no encontrada")

    scores = db.execute_query("""
        SELECT s.id, s.process_element_id, pe.element_code, pe.element_name,
               s.score, s.evidence, s.findings, s.corrective_actions
        FROM quality.vda_audit_scores s
        JOIN quality.vda_process_elements pe ON pe.id = s.process_element_id
        WHERE s.audit_id = ?
        ORDER BY pe.element_code
    """, [audit_id])

    return {**audit[0], "scores": scores}


class VdaAuditCreate(BaseModel):
    audit_date: str
    audit_type: str = "process"
    auditor_name: str
    auditee_process: str
    scores: list  # [{process_element_id, score, evidence, findings}]
    observations: Optional[str] = None


@router.post("/quality/vda/audits", status_code=201)
@catch_api_errors
def create_vda_audit(
    data: VdaAuditCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("quality.write")),
):
    """Create a new VDA 6.3 audit with scores."""
    import json as _json

    if not data.scores:
        raise HTTPException(status_code=400, detail="At least one score required")

    element_ids = list({s["process_element_id"] for s in data.scores})
    ph = ",".join(["?"] * len(element_ids))
    weight_rows = db.execute_query(
        f"SELECT id, weight_factor FROM quality.vda_process_elements WHERE id IN ({ph})",
        element_ids,
    )
    weight_by_id = {str(r["id"]): float(r["weight_factor"]) for r in weight_rows}

    total_score = 0.0
    total_weight = 0.0
    major_ncs = 0
    minor_ncs = 0
    for s in data.scores:
        score = s.get("score", 0)
        weight = weight_by_id.get(str(s["process_element_id"]), 1.0)
        total_score += score * weight
        total_weight += weight
        if score <= 4:
            major_ncs += 1
        elif score <= 6:
            minor_ncs += 1

    overall = round(total_score / total_weight, 1) if total_weight > 0 else 0

    if overall >= 90:
        grade = "A"
    elif overall >= 80:
        grade = "B"
    elif overall >= 60:
        grade = "C"
    else:
        grade = "D"

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO quality.vda_audit_summary
            (audit_date, audit_type, auditor_name, auditee_process,
             overall_score, grade, major_ncs, minor_ncs, observations,
             status, company_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'completed', ?, ?)
                SELECT id FROM @tmp;
    """, [data.audit_date, data.audit_type, data.auditor_name,
          data.auditee_process, overall, grade, major_ncs, minor_ncs,
          data.observations, current_user.get("company_id", 10),
          current_user["staff_id"]])
    audit_id = result[0]["id"]

    scores_payload = [
        {
            "audit_id": str(audit_id),
            "process_element_id": str(s["process_element_id"]),
            "score": s.get("score", 0),
            "evidence": s.get("evidence"),
            "findings": s.get("findings"),
            "corrective_actions": s.get("corrective_actions"),
        }
        for s in data.scores
    ]
    db.execute_non_query("""
        INSERT INTO quality.vda_audit_scores
            (audit_id, process_element_id, score, evidence, findings, corrective_actions)
        SELECT
            CAST(j.audit_id AS UNIQUEIDENTIFIER),
            CAST(j.process_element_id AS UNIQUEIDENTIFIER),
            j.score, j.evidence, j.findings, j.corrective_actions
        FROM OPENJSON(?) WITH (
            audit_id           NVARCHAR(50)  '$.audit_id',
            process_element_id NVARCHAR(50)  '$.process_element_id',
            score              INT           '$.score',
            evidence           NVARCHAR(MAX) '$.evidence',
            findings           NVARCHAR(MAX) '$.findings',
            corrective_actions NVARCHAR(MAX) '$.corrective_actions'
        ) j
    """, [_json.dumps(scores_payload)])

    return {"id": audit_id, "overall_score": overall, "grade": grade}


# ══════════════════════════════════════════════════════════════════════
# ISO 55001 Asset Condition Assessments
# ══════════════════════════════════════════════════════════════════════

@router.get("/assets/register")
@catch_api_errors
def list_assets(
    asset_type: Optional[str] = None,
    limit: int = 100,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """List ISO 55001 asset register."""
    where = ["ar.is_active = 1"]
    params: list = []
    if asset_type:
        where.append("ar.asset_type = ?")
        params.append(asset_type)
    params = [limit] + params
    return db.execute_query(f"""
        SELECT TOP(?) ar.id, ar.asset_code, ar.asset_name, ar.asset_type,
               ar.location, ar.criticality, ar.condition_score,
               ar.last_assessment_date, ar.next_assessment_due,
               ar.replacement_cost_eur, ar.useful_life_years,
               ar.is_active
        FROM maintenance.asset_register ar
        WHERE {' AND '.join(where)}
        ORDER BY ar.criticality DESC, ar.asset_name
    """, params)


@router.get("/assets/{asset_id}/assessments")
@catch_api_errors
def get_asset_assessments(
    asset_id: int,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Get condition assessments for an asset."""
    asset = db.execute_query(
        "SELECT * FROM maintenance.asset_register WHERE id = ?", [asset_id])
    if not asset:
        raise HTTPException(404, "Activo no encontrado")

    assessments = db.execute_query("""
        SELECT aca.id, aca.assessment_date, aca.condition_score,
               aca.assessment_method, aca.findings, aca.recommendations,
               aca.next_action, aca.assessed_by, s.full_name AS assessor_name
        FROM maintenance.asset_condition_assessments aca
        LEFT JOIN box00_adn.staff s ON s.id = aca.assessed_by
        WHERE aca.asset_id = ?
        ORDER BY aca.assessment_date DESC
    """, [asset_id])

    return {**asset[0], "assessments": assessments}


class AssetAssessmentCreate(BaseModel):
    asset_id: int
    condition_score: int  # 1-5 (1=critical, 5=excellent)
    assessment_method: str = "visual"
    findings: Optional[str] = None
    recommendations: Optional[str] = None
    next_action: Optional[str] = None


@router.post("/assets/assessments", status_code=201)
@catch_api_errors
def create_asset_assessment(
    data: AssetAssessmentCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Record an asset condition assessment (ISO 55001)."""
    if data.condition_score < 1 or data.condition_score > 5:
        raise HTTPException(400, "condition_score debe ser 1-5")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.asset_condition_assessments
            (asset_id, assessment_date, condition_score, assessment_method,
             findings, recommendations, next_action, assessed_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, CAST(GETDATE() AS DATE), ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [data.asset_id, data.condition_score, data.assessment_method,
          data.findings, data.recommendations, data.next_action,
          current_user["staff_id"]])

    # Update asset register with latest score
    db.execute_non_query("""
        UPDATE maintenance.asset_register
        SET condition_score = ?, last_assessment_date = CAST(GETDATE() AS DATE),
            next_assessment_due = DATEADD(MONTH, 6, GETDATE())
        WHERE id = ?
    """, (data.condition_score, data.asset_id))

    return {"id": result[0]["id"], "message": "Evaluacion registrada"}


# ══════════════════════════════════════════════════════════════════════
# MFA Endpoints (placeholder for frontend)
# ══════════════════════════════════════════════════════════════════════

@router.get("/auth/mfa-status")
@catch_api_errors
def get_mfa_status(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(1)),
):
    """Check if MFA is enabled for current user."""
    enrollment = db.execute_query("""
        SELECT id, method, is_active, enrolled_at, last_verified_at
        FROM dome_iam.mfa_enrollments
        WHERE staff_id = ? AND is_active = 1
    """, [current_user["staff_id"]])
    if enrollment:
        return {
            "enabled": True,
            "method": enrollment[0]["method"],
            "enrolled_at": enrollment[0]["enrolled_at"],
            "last_verified": enrollment[0].get("last_verified_at"),
        }
    return {"enabled": False, "method": None}


@router.post("/auth/mfa-enroll")
@catch_api_errors
def enroll_mfa(
    method: str = "totp",
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(1)),
):
    """Enroll current user in MFA."""
    VALID_METHODS = {"totp", "email", "sms"}
    if method not in VALID_METHODS:
        raise HTTPException(400, f"Metodo no valido. Permitidos: {', '.join(VALID_METHODS)}")

    # Check not already enrolled
    existing = db.execute_query("""
        SELECT id FROM dome_iam.mfa_enrollments
        WHERE staff_id = ? AND is_active = 1
    """, [current_user["staff_id"]])
    if existing:
        raise HTTPException(400, "MFA ya esta activado. Desactiva primero.")

    # For TOTP: generate secret (placeholder)
    import secrets
    secret = secrets.token_hex(20)

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO dome_iam.mfa_enrollments
            (staff_id, method, secret_enc, is_active, enrolled_at)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, 1, SYSDATETIME())
                SELECT id FROM @tmp;
    """, [current_user["staff_id"], method, secret])

    qr_uri = f"otpauth://totp/PaverBD:{current_user.get('email', 'user')}?secret={secret}&issuer=PaverBD"
    return {
        "id": str(result[0]["id"]),
        "method": method,
        "qr_uri": qr_uri if method == "totp" else None,
        "message": "MFA activado",
    }


@router.post("/auth/mfa-disable")
@catch_api_errors
def disable_mfa(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(1)),
):
    """Disable MFA for current user."""
    db.execute_non_query("""
        UPDATE dome_iam.mfa_enrollments
        SET is_active = 0
        WHERE staff_id = ? AND is_active = 1
    """, (current_user["staff_id"],))
    return {"message": "MFA desactivado"}
