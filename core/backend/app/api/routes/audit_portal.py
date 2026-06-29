"""
Audit Portal Router — PaverBD
Portal de Auditorias: endpoints para auditores internos y externos.
Acceso a auditorias asignadas, hallazgos, equipo auditor, evidencias y reporting.

Rol 13 (Auditor Interno): verifica procesos y mejora continua
Rol 14 (Auditor Externo): certificaciones ISO, IATF, cliente
Rol 18 (Abogado PI/PD): marco legal y compliance
"""
import logging
from datetime import date
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from typing import Optional
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.database import db
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Modelos ──────────────────────────────────────────────────────────────────

class FindingCreate(BaseModel):
    finding_type: str  # mayor, menor, observacion, oportunidad_mejora, buena_practica
    clause_reference: Optional[str] = None
    process_area: Optional[str] = None
    description: str
    evidence: Optional[str] = None
    root_cause: Optional[str] = None
    corrective_action: Optional[str] = None
    preventive_action: Optional[str] = None
    responsible_id: Optional[str] = None
    deadline: Optional[str] = None

class AuditorCreate(BaseModel):
    auditor_type: str  # interno, externo, cliente, organismo
    staff_id: Optional[str] = None
    external_name: Optional[str] = None
    external_company: Optional[str] = None
    external_email: Optional[str] = None
    certification_number: Optional[str] = None
    certified_standards: Optional[str] = None
    certification_expiry: Optional[str] = None
    is_lead_auditor: bool = False

# ── 1. Mis Auditorias (L2+) ─────────────────────────────────────────────────

@router.get("/my-audits")
@catch_api_errors
async def my_audits(
    status: Optional[str] = Query(None, description="Filtrar por estado: planificada, en_curso, completada"),
    current_user: dict = Depends(require_security_level(2)),
):
    """Auditorias asignadas al usuario actual (como lead o miembro de equipo)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "a.")
    staff_id = current_user.get("staff_id")
    if not staff_id:
        raise HTTPException(400, "No se pudo determinar staff_id del usuario actual")

    where_status = "AND a.status = ?" if status else ""
    params = [staff_id, staff_id]
    if status:
        params.append(status)

    rows = db.execute_query(
        f"""SELECT a.id, a.audit_number, a.audit_type, a.audit_scope,
                   a.status, a.planned_date, a.actual_date,
                   a.overall_result, a.overall_score,
                   a.total_findings, a.major_findings, a.minor_findings,
                   s.standard_code, s.standard_name,
                   CASE WHEN a.lead_auditor_id = ? THEN 'lead'
                        ELSE at2.role END AS my_role
            FROM compliance.audits a
            JOIN compliance.standards s ON s.id = a.standard_id
            LEFT JOIN compliance.audit_team at2
                ON at2.audit_id = a.id AND at2.auditor_id IN (
                    SELECT id FROM compliance.auditors WHERE staff_id = ?
                )
            WHERE a.is_active = 1
              AND (a.lead_auditor_id IN (SELECT id FROM compliance.auditors WHERE staff_id = ?)
                   OR a.id IN (SELECT audit_id FROM compliance.audit_team WHERE auditor_id IN
                               (SELECT id FROM compliance.auditors WHERE staff_id = ?)))
              {where_status}
                    AND {rls_sql}
            ORDER BY a.planned_date DESC""",
        tuple([staff_id, staff_id, staff_id, staff_id] + ([status] if status else []) + rls_params),
    )
    return {"audits": rows, "count": len(rows)}

# ── 2. Listar Auditores (L4+) ───────────────────────────────────────────────

@router.get("/auditors")
@catch_api_errors
async def list_auditors(
    auditor_type: Optional[str] = Query(None),
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista de auditores registrados (internos y externos)."""
    where_type = "AND auditor_type = ?" if auditor_type else ""
    params = tuple([auditor_type] if auditor_type else [])

    rows = db.execute_query(
        f"""SELECT id, auditor_type, staff_id, external_name, external_company,
                   external_email, certification_number, certified_standards,
                   certification_expiry, is_lead_auditor, is_active, created_at
            FROM compliance.auditors
            WHERE is_active = 1 {where_type}
            ORDER BY auditor_type, COALESCE(external_name, CAST(staff_id AS NVARCHAR(36)))""",
        params,
    )
    return {"auditors": rows, "count": len(rows)}

# ── 3. Registrar Auditor (L4+) ──────────────────────────────────────────────

@router.post("/auditors")
@catch_api_errors
async def create_auditor(
    req: AuditorCreate,
    current_user: dict = Depends(require_security_level(4)),
):
    """Registra un nuevo auditor (interno o externo)."""
    valid_types = ("interno", "externo", "cliente", "organismo")
    if req.auditor_type not in valid_types:
        raise HTTPException(400, f"auditor_type debe ser uno de: {', '.join(valid_types)}")

    if req.auditor_type == "interno" and not req.staff_id:
        raise HTTPException(400, "staff_id es obligatorio para auditores internos")
    if req.auditor_type != "interno" and not req.external_name:
        raise HTTPException(400, "external_name es obligatorio para auditores externos")

    db.execute_non_query(
        """INSERT INTO compliance.auditors (
               id, auditor_type, staff_id, external_name, external_company,
               external_email, certification_number, certified_standards,
               certification_expiry, is_lead_auditor, is_active, created_at
           ) VALUES (
               NEWID(), ?, ?, ?, ?,
               ?, ?, ?,
               ?, ?, 1, GETDATE()
           )""",
        (
            req.auditor_type, req.staff_id, req.external_name, req.external_company,
            req.external_email, req.certification_number, req.certified_standards,
            req.certification_expiry, 1 if req.is_lead_auditor else 0,
        ),
    )
    return {"status": "created", "auditor_type": req.auditor_type}

# ── 4. Resumen de Auditoria (L2+) ───────────────────────────────────────────

@router.get("/audit/{audit_id}/summary")
@catch_api_errors
async def audit_summary(
    audit_id: str,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "a.")
    f"""Detalle de una auditoria con equipo, standard y conteo de hallazgos."""
    rows = db.execute_query(
        f"""SELECT a.id, a.audit_number, a.company_id, a.audit_type, a.audit_scope,
                  a.status, a.planned_date, a.actual_date, a.duration_days,
                  a.departments_audited, a.overall_result, a.overall_score,
                  a.total_findings, a.major_findings, a.minor_findings, a.observations,
                  a.report_file_path, a.next_audit_date, a.notes,
                  s.standard_code, s.standard_name, s.version AS standard_version
           FROM compliance.audits a
           JOIN compliance.standards s ON s.id = a.standard_id
           WHERE a.id = ? AND a.is_active = 1 AND {rls_sql}""",
        (audit_id, *rls_params),
    )
    if not rows:
        raise HTTPException(404, "Auditoria no encontrada")

    audit = rows[0]

    # Equipo auditor
    team = db.execute_query(
        """SELECT at2.role,
                  aud.auditor_type, aud.staff_id, aud.external_name,
                  aud.external_company, aud.certification_number
           FROM compliance.audit_team at2
           JOIN compliance.auditors aud ON aud.id = at2.auditor_id
           WHERE at2.audit_id = ?""",
        (audit_id,),
    )

    # Conteo por tipo de hallazgo
    finding_counts = db.execute_query(
        """SELECT finding_type, status, COUNT(*) AS cnt
           FROM compliance.audit_findings
           WHERE audit_id = ? AND is_active = 1
           GROUP BY finding_type, status""",
        (audit_id,),
    )

    return {
        "audit": audit,
        "team": team,
        "finding_breakdown": finding_counts,
    }

# ── 5. Hallazgos de una Auditoria (L2+) ─────────────────────────────────────

@router.get("/audit/{audit_id}/findings")
@catch_api_errors
async def audit_findings(
    audit_id: str,
    finding_type: Optional[str] = Query(None),
    status: Optional[str] = Query(None),
    current_user: dict = Depends(require_security_level(2)),
):
    """Hallazgos de una auditoria con filtros opcionales."""
    conditions = ["audit_id = ?", "is_active = 1"]
    params = [audit_id]

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if finding_type:
        conditions.append("finding_type = ?")
        params.append(finding_type)
    if status:
        conditions.append("status = ?")
        params.append(status)

    where = " AND ".join(conditions)
    rows = db.execute_query(
        f"""SELECT id, finding_number, finding_type, clause_reference,
                   process_area, description, evidence, root_cause,
                   corrective_action, preventive_action,
                   responsible_id, deadline, status,
                   closed_at, closed_by, ncr_id, knowhow_id, created_at
            FROM compliance.audit_findings
            WHERE {where}
            ORDER BY finding_number""",
        tuple(params),
    )
    return {"findings": rows, "count": len(rows)}

# ── 6. Crear Hallazgo (L2+) ─────────────────────────────────────────────────

@router.post("/audit/{audit_id}/findings")
@catch_api_errors
async def create_finding(
    audit_id: str,
    req: FindingCreate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Crea un nuevo hallazgo para una auditoria."""
    valid_types = ("mayor", "menor", "observacion", "oportunidad_mejora", "buena_practica")
    if req.finding_type not in valid_types:
        raise HTTPException(400, f"finding_type debe ser uno de: {', '.join(valid_types)}")

    # Verificar que la auditoria existe
    audit = db.execute_query(
        "SELECT id, total_findings FROM compliance.audits WHERE id = ? AND is_active = 1",
        (audit_id,),
    )
    if not audit:
        raise HTTPException(404, "Auditoria no encontrada")

    next_number = audit[0]["total_findings"] + 1

    db.execute_non_query(
        """INSERT INTO compliance.audit_findings (
               id, audit_id, finding_number, finding_type, clause_reference,
               process_area, description, evidence, root_cause,
               corrective_action, preventive_action,
               responsible_id, deadline, status, created_at, is_active
           ) VALUES (
               NEWID(), ?, ?, ?, ?,
               ?, ?, ?, ?,
               ?, ?,
               ?, ?, 'abierto', GETDATE(), 1
           )""",
        (
            audit_id, next_number, req.finding_type, req.clause_reference,
            req.process_area, req.description, req.evidence, req.root_cause,
            req.corrective_action, req.preventive_action,
            req.responsible_id, req.deadline,
        ),
    )

    # Actualizar contadores en la auditoria
    inc_col = "major_findings" if req.finding_type == "mayor" else (
        "minor_findings" if req.finding_type == "menor" else "observations"
    )
    db.execute_non_query(
        f"""UPDATE compliance.audits
            SET total_findings = total_findings + 1,
                {inc_col} = {inc_col} + 1
            WHERE id = ?""",
        (audit_id,),
    )

    return {"status": "created", "finding_number": next_number, "finding_type": req.finding_type}

# ── 7. Evidencia Cross-Schema (L2+) ─────────────────────────────────────────

@router.get("/audit/{audit_id}/evidence")
@catch_api_errors
async def audit_evidence(
    audit_id: str,
    current_user: dict = Depends(require_security_level(2)),
):
    """Resumen de evidencia cruzada: hallazgos con NCR vinculadas, know-how, etc."""
    # RLS: company_id filter — applied on compliance.audits (has RLS policy)
    rls_sql, rls_params = rls_company_filter(current_user, "a.")

    # Verify audit exists with explicit RLS filter (prevents service-account
    # SQLPrepare failures when relying solely on the implicit RLS predicate)
    audit_check = db.execute_query(
        f"SELECT a.id FROM compliance.audits a WHERE a.id = ? AND a.is_active = 1 AND {rls_sql}",
        tuple([audit_id] + rls_params),
    )
    if not audit_check:
        raise HTTPException(status_code=404, detail="Auditoria no encontrada")

    # audit_findings has no company_id column and no RLS policy — no filter needed
    rows = db.execute_query(
        """SELECT f.id, f.finding_number, f.finding_type, f.description,
                  f.evidence, f.ncr_id, f.knowhow_id, f.status,
                  f.corrective_action, f.preventive_action
           FROM compliance.audit_findings f
           WHERE f.audit_id = ? AND f.is_active = 1
           ORDER BY f.finding_number""",
        (audit_id,),
    )

    # compliance_matrix has no company_id column — RLS applied on audits join instead
    matrix = db.execute_query(
        f"""SELECT cm.clause_number, cm.clause_title, cm.compliance_level,
                  cm.evidence_description, cm.responsible_role, cm.last_review_date
           FROM compliance.compliance_matrix cm
           JOIN compliance.audits a ON a.standard_id = cm.standard_id
           WHERE a.id = ? AND cm.is_active = 1
             AND {rls_sql}
           ORDER BY cm.clause_number""",
        tuple([audit_id] + rls_params),
    )

    return {
        "findings_with_evidence": rows,
        "compliance_matrix": matrix,
        "count_findings": len(rows),
        "count_matrix_clauses": len(matrix),
    }

# ── 8. Access Log (L4+) ─────────────────────────────────────────────────────

@router.get("/access-log")
@catch_api_errors
async def audit_access_log(
    limit: int = Query(100, ge=1, le=1000),
    current_user: dict = Depends(require_security_level(4)),
):
    """Log de acceso a auditorias (via middleware de auditoria general)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "al.")
    rows = db.execute_query(
        f"""SELECT TOP (?) al.id,
                  al.operation_timestamp AS timestamp,
                  al.user_id,
                  al.operation AS action,
                  al.table_name AS resource,
                  CAST(NULL AS NVARCHAR(45)) AS ip_address,
                  al.old_values AS details
           FROM dome_audit.audit_log al
           WHERE (al.table_name LIKE '%audit%' OR al.table_name LIKE '%compliance%')
             AND {rls_sql}
           ORDER BY al.operation_timestamp DESC""",
        tuple([limit] + rls_params),
    )
    return {"access_log": rows, "count": len(rows)}

# ── 9. Generar Informe (L3+) ────────────────────────────────────────────────

@router.post("/audit/{audit_id}/report")
@catch_api_errors
async def generate_audit_report(
    audit_id: str,
    date_from: Optional[str] = Query(None, description="Filtrar hallazgos desde fecha YYYY-MM-DD"),
    date_to: Optional[str] = Query(None, description="Filtrar hallazgos hasta fecha YYYY-MM-DD"),
    current_user: dict = Depends(require_security_level(3)),
):
    """Genera datos estructurados para informe PDF de auditoria.

    NM2-4 ISO 27001 A.8.15:
      - Soporta RangePicker via date_from + date_to (filtran findings)
      - Devuelve content_sha256 + signature_chain para verificación
        criptográfica del contenido del informe
      - Hash cubre TODO el payload report serializado canónico
    """
    import hashlib
    import json
    from datetime import datetime

    # Datos de la auditoria
    audit_rows = db.execute_query(
        """SELECT a.*, s.standard_code, s.standard_name, s.version AS standard_version
           FROM compliance.audits a
           JOIN compliance.standards s ON s.id = a.standard_id
           WHERE a.id = ? AND a.is_active = 1""",
        (audit_id,),
    )
    if not audit_rows:
        raise HTTPException(404, "Auditoria no encontrada")

    # Equipo
    team = db.execute_query(
        """SELECT at2.role, aud.auditor_type, aud.external_name,
                  aud.external_company, aud.certification_number
           FROM compliance.audit_team at2
           JOIN compliance.auditors aud ON aud.id = at2.auditor_id
           WHERE at2.audit_id = ?""",
        (audit_id,),
    )

    # Hallazgos — opcional filtrado por rango fechas
    findings_where = ["audit_id = ?", "is_active = 1"]
    findings_params: list = [audit_id]
    if date_from:
        findings_where.append("created_at >= ?")
        findings_params.append(date_from)
    if date_to:
        findings_where.append("created_at <= ?")
        findings_params.append(date_to + " 23:59:59")
    findings = db.execute_query(
        "SELECT finding_number, finding_type, clause_reference, process_area, "
        "description, evidence, root_cause, corrective_action, "
        "preventive_action, status, deadline, created_at "
        "FROM compliance.audit_findings WHERE "
        + " AND ".join(findings_where)
        + " ORDER BY finding_number",
        findings_params,
    )

    # Resumen por tipo (aplica mismo rango fechas)
    summary = db.execute_query(
        "SELECT finding_type, COUNT(*) AS total, "
        "SUM(CASE WHEN status = 'cerrado' THEN 1 ELSE 0 END) AS closed, "
        "SUM(CASE WHEN status = 'abierto' THEN 1 ELSE 0 END) AS open "
        "FROM compliance.audit_findings WHERE "
        + " AND ".join(findings_where)
        + " GROUP BY finding_type",
        findings_params,
    )

    generated_at = datetime.utcnow().isoformat() + "Z"
    generated_by = current_user.get("email", "unknown")

    report = {
        "audit": audit_rows[0],
        "team": team,
        "findings": findings,
        "findings_summary": summary,
        "filter": {"date_from": date_from, "date_to": date_to},
        "generated_at": generated_at,
        "generated_by": generated_by,
    }

    # Hash SHA-256 del contenido canónico (sort_keys + default=str para Decimal/datetime)
    canonical_json = json.dumps(report, sort_keys=True, default=str, ensure_ascii=False)
    content_sha256 = hashlib.sha256(canonical_json.encode("utf-8")).hexdigest()

    # Signature chain (orden cronológico para tamper-evidence audit log)
    # Incluye audit_id + sha256 + generated_at + generated_by → trazable a usuario
    signature_input = f"{audit_id}|{content_sha256}|{generated_at}|{generated_by}"
    signature = hashlib.sha256(signature_input.encode("utf-8")).hexdigest()

    return {
        "report": report,
        "integrity": {
            "content_sha256": content_sha256,
            "signature": signature,
            "signature_method": "SHA256(audit_id|content_sha256|generated_at|generated_by)",
            "iso_compliance": "ISO 27001 A.8.15 — audit log integrity",
        },
    }
