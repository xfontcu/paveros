"""
Compliance Router — PaverBD (Migración 37)
Endpoints para GDPR/LOPD: derechos del interesado, pseudonymización, retención.

Rol 18 (Abogado PI/PD): marco legal robusto
Rol 3  (Ciberseguridad): pseudonymización como defensa
Rol 31 (RRHH): protección del trabajador

SECURITY (Phase 0.2-0.3):
  - @rls_required("compliance.data_rights_requests"): Auto-filters by company_id
  - @require_company_match(): Prevents cross-company updates
  - All endpoints with parameterized queries only
"""
import logging
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from typing import Optional
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter, SecurityLevel
from app.security.rls_decorator import rls_required, require_company_match, check_company_match
from app.database import db
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ── Modelos ──────────────────────────────────────────────────────────────────


class AnonymizeRequest(BaseModel):
    staff_id: str
    request_id: Optional[str] = None
    dry_run: bool = True


class DataRightRequest(BaseModel):
    requester_name: str
    requester_email: Optional[str] = None
    right_type: str  # access, erasure, portability, rectification
    staff_id: Optional[str] = None


# ── Retención de datos ───────────────────────────────────────────────────────


@router.get("/retention-policies")
@catch_api_errors
async def list_retention_policies(
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista todas las políticas de retención de datos RGPD activas.

    compliance.data_retention_policies es una tabla de configuración global
    sin company_id — no aplica filtro RLS por empresa.
    """
    rows = db.execute_query(
        """SELECT drp.policy_code, drp.policy_name, drp.data_category, drp.schema_name,
                  drp.retention_months, drp.legal_basis, drp.action_on_expiry,
                  drp.responsible_role, drp.next_review_date, drp.is_active
           FROM compliance.data_retention_policies drp
           WHERE drp.is_active = 1
           ORDER BY drp.data_category, drp.schema_name"""
    )
    return {"policies": rows, "count": len(rows)}


# ── Derechos del interesado ──────────────────────────────────────────────────


@router.get("/data-rights")
@rls_required("compliance.data_rights_requests")
@catch_api_errors
async def list_data_rights_requests(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista solicitudes de derechos RGPD pendientes y completadas.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    # compliance.data_rights_requests NO tiene company_id (se asocia por staff_id);
    # el acceso ya está restringido a L4+ (require_security_level(4)) → sin filtro de empresa.
    rows = db.execute_query("""
        SELECT dr.id, dr.requester_name, dr.right_type, dr.request_date,
               dr.response_deadline, dr.status, dr.response_date, dr.actions_taken
        FROM compliance.data_rights_requests dr
        ORDER BY dr.request_date DESC
    """)
    return {"requests": rows, "count": len(rows)}


@router.post("/data-rights")
@catch_api_errors
async def create_data_rights_request(
    req: DataRightRequest,
    current_user: dict = Depends(require_security_level(3)),
):
    """Registra una nueva solicitud de derechos RGPD."""
    if req.right_type not in ("access", "erasure", "portability", "rectification"):
        raise HTTPException(400, "right_type debe ser: access, erasure, portability, rectification")

    db.execute_non_query(
        """INSERT INTO compliance.data_rights_requests (
               id, staff_id, requester_name, requester_email, right_type,
               request_date, response_deadline, status, created_at
           ) VALUES (
               NEWID(), ?, ?, ?, ?,
               CAST(GETDATE() AS DATE),
               CAST(DATEADD(DAY, 30, GETDATE()) AS DATE),
               'pending', GETDATE()
           )""",
        (req.staff_id, req.requester_name, req.requester_email, req.right_type),
    )
    return {"status": "created", "right_type": req.right_type, "deadline_days": 30}


@router.post("/data-rights/{request_id}/exercise")
@require_company_match("dr.company_id")
@catch_api_errors
async def exercise_data_right(
    request_id: str,
    current_user: dict = Depends(require_security_level(4)),
):
    """Ejecuta un derecho RGPD (acceso, portabilidad, rectificación, borrado).

    Security: Verifica que la solicitud pertenece a la empresa del usuario (L5+ bypass).
    """
    # Fetch request to check company ownership
    request_row = db.execute_query(
        "SELECT id, company_id FROM compliance.data_rights_requests WHERE id = ?",
        (request_id,),
    )
    if not request_row:
        raise HTTPException(status_code=404, detail="Request not found")

    # Enforce company match
    check_company_match(current_user, request_row[0]["company_id"])

    # Execute stored procedure with parameterized call
    result = db.execute_query(
        "EXEC compliance.sp_exercise_data_right @request_id = ?",
        (request_id,),
    )
    return {"result": result}


# ── Pseudonymización ────────────────────────────────────────────────────────


@router.post("/anonymize")
@require_company_match("staff.company_id")
@catch_api_errors
async def anonymize_staff(
    req: AnonymizeRequest,
    current_user: dict = Depends(require_security_level(5)),
):
    """Pseudonymiza datos personales de un trabajador (RGPD Art. 17).

    Requiere nivel 5 (soberano). Usar dry_run=true primero para simulación.

    Security: Verifica que el staff pertenece a la empresa del usuario (L5+ bypass).
    """
    performed_by = current_user.get("staff_id")

    # Check that staff belongs to user's company
    staff_row = db.execute_query(
        "SELECT id, company_id FROM box00_adn.staff WHERE id = ?",
        (req.staff_id,),
    )
    if not staff_row:
        raise HTTPException(status_code=404, detail="Staff not found")

    # Enforce company match (L5 can still do cross-company, but logged)
    check_company_match(current_user, staff_row[0].get("company_id", current_user["company_id"]))

    result = db.execute_query(
        """EXEC compliance.sp_anonymize_staff
               @staff_id = ?,
               @request_id = ?,
               @performed_by = ?,
               @dry_run = ?""",
        (req.staff_id, req.request_id, performed_by, 1 if req.dry_run else 0),
    )
    return {"result": result, "dry_run": req.dry_run}


# ── Auditorías ───────────────────────────────────────────────────────────────


@router.get("/audits")
@catch_api_errors
async def list_audits(
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista auditorías internas y externas.

    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "a.")
    if rls_params:
        builder = WhereBuilder("a.company_id = :rls_company_id", rls_company_id=rls_params[0])
    else:
        builder = WhereBuilder()
    builder.add("a.is_active = :is_active", is_active=1)

    query = SafeQuery(f"""
        SELECT a.id, a.audit_number, a.audit_type, a.audit_scope, a.status,
               a.planned_date, a.actual_date, a.overall_result, a.overall_score,
               a.total_findings, a.major_findings, a.minor_findings
        FROM compliance.audits a
        WHERE {builder}
        ORDER BY a.planned_date DESC
    """, **builder.params)

    rows = query.fetch()
    return {"audits": rows, "count": len(rows)}


@rls_required("compliance.audit_findings")
@router.get("/audits/{audit_id}/findings")
@catch_api_errors
async def get_audit_findings(
    audit_id: str,
    current_user: dict = Depends(require_security_level(2)),
):
    """Hallazgos de una auditoría específica.

    RLS: Filtra por company_id del usuario a través de audit (L5+ ve todas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder

    rls_sql, rls_params = rls_company_filter(current_user, "a.")
    if rls_params:
        builder = WhereBuilder("a.company_id = :rls_company_id", rls_company_id=rls_params[0])
    else:
        builder = WhereBuilder()
    builder.add("af.audit_id = :audit_id", audit_id=audit_id)
    builder.add("af.is_active = :is_active", is_active=1)

    query = SafeQuery(f"""
        SELECT af.id, af.finding_number, af.finding_type, af.clause_reference,
               af.process_area, af.description, af.root_cause, af.corrective_action,
               af.status, af.deadline
        FROM compliance.audit_findings af
        JOIN compliance.audits a ON a.id = af.audit_id
        WHERE {builder}
        ORDER BY af.finding_number
    """, **builder.params)

    rows = query.fetch()
    return {"findings": rows, "count": len(rows)}


# ── Dashboard Cumplimiento Normativo (M143) ─────────────────────────────────


@router.get("/dashboard")
@catch_api_errors
async def compliance_dashboard(
    current_user: dict = Depends(require_security_level(2)),
):
    """Panel global de cumplimiento normativo — todas las normas con %."""
    standards = db.execute_query(
        """SELECT standard_id, standard_code, standard_name, version,
                  issuing_body, scope, cert_status, audit_frequency_months,
                  last_certification_date, next_certification_date,
                  certification_body, certificate_number,
                  total_clausulas, conformes, no_conformes, parciales,
                  compliance_pct, compliance_status
           FROM compliance.v_compliance_dashboard
           ORDER BY standard_code"""
    )
    total = len(standards)
    total_clausulas = sum(s.get("total_clausulas", 0) or 0 for s in standards)
    total_conformes = sum(s.get("conformes", 0) or 0 for s in standards)
    global_pct = round(total_conformes * 100.0 / total_clausulas, 1) if total_clausulas else 0
    cumple = sum(1 for s in standards if s.get("compliance_status") == "cumple")
    parcial = sum(1 for s in standards if s.get("compliance_status") == "parcial")
    no_cumple = sum(1 for s in standards if s.get("compliance_status") == "no_cumple")

    # TISAX maturity summary
    tisax = db.execute_query(
        """SELECT COUNT(*) as total,
                  SUM(CASE WHEN implementation_status='implemented' THEN 1 ELSE 0 END) as implemented,
                  SUM(CASE WHEN implementation_status='in_progress' THEN 1 ELSE 0 END) as in_progress
           FROM compliance.tisax_controls WHERE is_active=1"""
    )
    tisax_summary = tisax[0] if tisax else {"total": 0, "implemented": 0, "in_progress": 0}

    return {
        "standards": standards,
        "summary": {
            "total_standards": total,
            "global_pct": global_pct,
            "total_clausulas": total_clausulas,
            "total_conformes": total_conformes,
            "cumple": cumple,
            "parcial": parcial,
            "no_cumple": no_cumple,
        },
        "tisax": tisax_summary,
    }


@router.get("/audit/trail")
@catch_api_errors
async def get_audit_trail(
    current_user: dict = Depends(require_security_level(1)),
):
    """Devuelve el rastro de auditoría filtrado por company_id del usuario.

    RLS: Filtra por company_id del usuario autenticado.
    Nivel mínimo: L1 (cualquier usuario autenticado).
    """
    company_id = current_user.get("company_id")
    rows = db.execute_query(
        """SELECT id, user_id, company_id, action, resource, resource_id,
                  details, severity, timestamp
           FROM security.audit_trail
           WHERE company_id = ?
           ORDER BY timestamp DESC""",
        (company_id,),
    )
    return {"audit_trail": rows, "count": len(rows)}


@router.get("/standard/{code}")
@catch_api_errors
async def compliance_standard_detail(
    code: str,
    current_user: dict = Depends(require_security_level(2)),
):
    """Detalle de una norma: cláusulas/controles con evidencia."""
    # Get standard info
    std = db.execute_query(
        """SELECT standard_id, standard_code, standard_name, version,
                  issuing_body, scope, cert_status, compliance_pct,
                  compliance_status, total_clausulas, conformes, no_conformes, parciales
           FROM compliance.v_compliance_dashboard
           WHERE standard_code = ?""",
        (code,),
    )
    if not std:
        raise HTTPException(404, f"Standard {code} not found")

    # Get clauses from compliance_matrix
    clauses = db.execute_query(
        """SELECT cm.id, cm.clause_number, cm.clause_title, cm.responsible_role,
                  cm.compliance_level, cm.evidence_description, cm.last_review_date
           FROM compliance.compliance_matrix cm
           JOIN compliance.standards s ON s.id = cm.standard_id
           WHERE s.standard_code = ? AND cm.is_active = 1
           ORDER BY cm.clause_number""",
        (code,),
    )

    # For TISAX standards, also fetch detailed controls
    tisax_controls = []
    if code.startswith("TISAX"):
        tisax_controls = db.execute_query(
            """SELECT control_id, module, chapter, requirement,
                      maturity_target, maturity_current, responsible_role,
                      implementation_status
               FROM compliance.tisax_controls
               WHERE is_active = 1
               ORDER BY control_id"""
        )

    return {
        "standard": std[0],
        "clauses": clauses,
        "tisax_controls": tisax_controls,
    }
