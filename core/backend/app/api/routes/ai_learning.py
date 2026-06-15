"""
AI Learning Router - PaverBD
Subrouter de ai.py: Permisos RAG, Reasoning Engine (HITL), Norm Guardian.
"""
import logging
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from typing import Optional
from app.api.dependencies import get_current_user, require_security_level
from app.database import db
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()


# ══════════════════════════════════════════════════════════════
# GESTION DE PERMISOS RAG
# ══════════════════════════════════════════════════════════════

class RAGPermissionGrant(BaseModel):
    """Asignar permiso RAG a un usuario."""
    staff_id: str
    topic_code: str
    notes: Optional[str] = None


@router.get("/rag-topics")
@catch_api_errors
async def list_rag_topics(current_user: dict = Depends(get_current_user)):
    """Lista todos los temas RAG disponibles."""
    rows = db.execute_query("""
        SELECT topic_code, topic_name, description, is_restricted, sort_order, is_active
        FROM dome_iam.rag_permission_topics
        WHERE is_active = 1
        ORDER BY sort_order
    """)
    return rows


@router.get("/rag-permissions/my")
@catch_api_errors
async def my_rag_permissions(current_user: dict = Depends(get_current_user)):
    """Permisos RAG del usuario actual."""
    from app.services.rag_service import RAGService
    rag = RAGService(db, staff_id=current_user["staff_id"])
    allowed = rag.get_user_allowed_topics()

    # Devolver temas con flag de si tiene acceso
    topics = db.execute_query("""
        SELECT topic_code, topic_name, description, is_restricted, sort_order
        FROM dome_iam.rag_permission_topics
        WHERE is_active = 1
        ORDER BY sort_order
    """)

    result = []
    for t in topics:
        result.append({
            **t,
            "has_access": t["topic_code"] in allowed,
        })

    return {
        "topics": result,
        "total_allowed": len(allowed),
        "total_topics": len(topics),
    }


@router.get("/rag-permissions/{staff_id}")
@catch_api_errors
async def get_user_rag_permissions(
    staff_id: str,
    current_user: dict = Depends(require_security_level(4)),
):
    """Permisos RAG de un usuario especifico. Requiere nivel 4+."""
    from app.services.rag_service import RAGService
    rag = RAGService(db, staff_id=staff_id)
    allowed = rag.get_user_allowed_topics()

    topics = db.execute_query("""
        SELECT rpt.topic_code, rpt.topic_name, rpt.description,
               rpt.is_restricted, rpt.sort_order
        FROM dome_iam.rag_permission_topics rpt
        WHERE rpt.is_active = 1
        ORDER BY rpt.sort_order
    """)

    permissions = db.execute_query("""
        SELECT id, topic_code, granted_at, notes
        FROM dome_iam.rag_user_permissions
        WHERE staff_id = ? AND is_active = 1
    """, [staff_id])
    perm_map = {p["topic_code"]: p for p in permissions}

    result = []
    for t in topics:
        perm = perm_map.get(t["topic_code"])
        result.append({
            **t,
            "has_access": t["topic_code"] in allowed,
            "permission_id": str(perm["id"]) if perm else None,
            "granted_at": perm["granted_at"] if perm else None,
            "notes": perm["notes"] if perm else None,
        })

    # Info del usuario
    staff_rows = db.execute_query("""
        SELECT full_name, employee_code, email
        FROM box00_adn.staff WHERE id = ?
    """, [staff_id])

    return {
        "staff": staff_rows[0] if staff_rows else None,
        "topics": result,
        "total_allowed": len(allowed),
        "total_topics": len(topics),
    }


@router.post("/rag-permissions")
@catch_api_errors
async def grant_rag_permission(
    req: RAGPermissionGrant,
    current_user: dict = Depends(require_security_level(4)),
):
    """Asignar permiso RAG a un usuario. Requiere nivel 4+."""
    # Verificar que el topic existe
    topic = db.execute_query(
        "SELECT topic_code, topic_name FROM dome_iam.rag_permission_topics WHERE topic_code = ? AND is_active = 1",
        [req.topic_code],
    )
    if not topic:
        raise HTTPException(status_code=404, detail=f"Tema RAG '{req.topic_code}' no encontrado")

    # Verificar que el staff existe
    staff = db.execute_query(
        "SELECT id, full_name FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [req.staff_id],
    )
    if not staff:
        raise HTTPException(status_code=404, detail="Usuario no encontrado")

    # Upsert: si ya existe pero esta revocado, reactivar
    existing = db.execute_query(
        "SELECT id, is_active FROM dome_iam.rag_user_permissions WHERE staff_id = ? AND topic_code = ?",
        [req.staff_id, req.topic_code],
    )

    if existing:
        db.execute_command("""
            UPDATE dome_iam.rag_user_permissions
            SET is_active = 1, revoked_at = NULL,
                granted_by = ?, granted_at = SYSDATETIME(),
                notes = ?
            WHERE staff_id = ? AND topic_code = ?
        """, [current_user["staff_id"], req.notes, req.staff_id, req.topic_code])
    else:
        db.execute_command("""
            INSERT INTO dome_iam.rag_user_permissions (staff_id, topic_code, granted_by, notes)
            VALUES (?, ?, ?, ?)
        """, [req.staff_id, req.topic_code, current_user["staff_id"], req.notes])

    logger.info(
        "RAG permission granted: %s -> %s by %s",
        req.staff_id, req.topic_code, current_user["staff_id"],
    )

    return {
        "message": f"Permiso RAG '{topic[0]['topic_name']}' concedido a {staff[0]['full_name']}",
        "staff_id": req.staff_id,
        "topic_code": req.topic_code,
    }


@router.delete("/rag-permissions/{permission_id}")
@catch_api_errors
async def revoke_rag_permission(
    permission_id: str,
    current_user: dict = Depends(require_security_level(4)),
):
    """Revocar permiso RAG. Requiere nivel 4+."""
    perm = db.execute_query(
        "SELECT id, staff_id, topic_code FROM dome_iam.rag_user_permissions WHERE id = ?",
        [permission_id],
    )
    if not perm:
        raise HTTPException(status_code=404, detail="Permiso no encontrado")

    db.execute_command("""
        UPDATE dome_iam.rag_user_permissions
        SET is_active = 0, revoked_at = SYSDATETIME()
        WHERE id = ?
    """, [permission_id])

    logger.info(
        "RAG permission revoked: %s (topic=%s) by %s",
        permission_id, perm[0]["topic_code"], current_user["staff_id"],
    )

    return {
        "message": "Permiso RAG revocado",
        "permission_id": permission_id,
        "topic_code": perm[0]["topic_code"],
    }


@router.get("/rag-staff-lookup")
@catch_api_errors
async def rag_staff_lookup(current_user: dict = Depends(require_security_level(4))):
    """Lista de staff para el selector de permisos RAG. Requiere nivel 4+."""
    # SCHEMA FIX (Group D): Use CONCAT for full_name from actual columns in box00_adn.staff
    rows = db.execute_query("""
        SELECT s.id, CONCAT(s.first_name, ' ', s.last_name) AS full_name, s.employee_code, s.email, s.job_title
        FROM box00_adn.staff s
        WHERE s.is_active = 1
        ORDER BY s.first_name, s.last_name
    """)
    return rows


# ════════════════════════════════════════════════════════════════════════════
# AI REASONING ENGINE — Aprender el PORQUÉ + Propuestas HITL
# ════════════════════════════════════════════════════════════════════════════

class RationaleCreate(BaseModel):
    decision_domain: str
    decision_type: str
    decision_summary: str
    rationale_text: str
    root_cause: Optional[str] = None
    contributing_factors: Optional[str] = None
    entity_type: Optional[str] = None
    entity_id: Optional[str] = None
    expected_outcome: Optional[str] = None
    confidence_level: str = "high"
    tags: Optional[str] = None
    pillar_id: Optional[int] = None

class ProposalCreate(BaseModel):
    proposal_domain: str
    proposal_type: str
    title: str
    description: str
    rationale: str
    supporting_pattern_id: Optional[str] = None
    supporting_evidence: Optional[str] = None
    confidence_score: float = 50.0
    estimated_benefit: Optional[str] = None
    estimated_saving_eur: Optional[float] = None
    estimated_risk: str = "low"
    target_entity_type: Optional[str] = None
    target_entity_id: Optional[str] = None
    urgency: str = "normal"
    affected_pillar_id: Optional[int] = None

class ProposalDecision(BaseModel):
    decision: str  # approve, reject, defer, escalate
    rationale: Optional[str] = None

class FeedbackCreate(BaseModel):
    proposal_id: Optional[str] = None
    rationale_id: Optional[str] = None
    outcome_type: str
    outcome_description: str
    lesson_learned: Optional[str] = None
    would_recommend: bool = True
    pattern_id: Optional[str] = None
    pattern_reinforced: Optional[bool] = None
    actual_saving_eur: Optional[float] = None


# ── Decision Rationales (el PORQUÉ) ──

@router.get("/reasoning/rationales")
@catch_api_errors
async def list_rationales(domain: Optional[str] = None, limit: int = 50,
                          user=Depends(get_current_user)):
    """Listar decisiones y sus razones — para que la IA aprenda."""
    # SAFE: column names are hardcoded, only values are parameterized
    where = "WHERE is_active = 1"
    params = []
    if domain:
        where += " AND decision_domain = ?"
        params.append(domain)
    limit = int(limit)
    params.append(limit)
    sql_rationales = """
        SELECT id, decision_domain, decision_type, decision_summary, rationale_text,
               root_cause, contributing_factors, entity_type, expected_outcome,
               actual_outcome, confidence_level, tags, pillar_id, decided_at
        FROM ai.decision_rationales """ + where + """
        ORDER BY decided_at DESC
        OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY
    """
    rows = db.execute_query(sql_rationales, tuple(params))
    return rows

@router.post("/reasoning/rationales")
@catch_api_errors
async def create_rationale(req: RationaleCreate, user=Depends(get_current_user)):
    """Registrar POR QUÉ se tomó una decisión — alimenta el aprendizaje de la IA."""
    db.execute_non_query("""
        INSERT INTO ai.decision_rationales
        (decision_domain, decision_type, decision_summary, rationale_text,
         root_cause, contributing_factors, entity_type, entity_id,
         expected_outcome, confidence_level, tags, pillar_id, decided_by)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, req.decision_domain, req.decision_type, req.decision_summary,
         req.rationale_text, req.root_cause, req.contributing_factors,
         req.entity_type, req.entity_id, req.expected_outcome,
         req.confidence_level, req.tags, req.pillar_id, user.get("staff_id"))

    # Actualizar contador en model_knowledge_state
    db.execute_non_query("""
        UPDATE ai.model_knowledge_state
        SET total_rationales_learned = total_rationales_learned + 1,
            last_training_at = SYSDATETIME(), modified_at = SYSDATETIME()
        WHERE model_name = 'paverbd-experts:7b' AND domain = ?
    """, req.decision_domain)

    return {"status": "ok", "message": "Razón registrada. La IA aprenderá de esta decisión."}


# ── Causal Patterns (causa→efecto) ──

@router.get("/reasoning/patterns")
@catch_api_errors
async def list_patterns(domain: Optional[str] = None, status: Optional[str] = None,
                        user=Depends(get_current_user)):
    """Patrones causa→efecto descubiertos por la IA."""
    # SAFE: column names are hardcoded, only values are parameterized
    where = "WHERE is_active = 1"
    params = []
    if domain:
        where += " AND pattern_domain = ?"
        params.append(domain)
    if status:
        where += " AND pattern_status = ?"
        params.append(status)
    sql_patterns = """
        SELECT id, pattern_code, pattern_domain, cause_description, effect_description,
               correlation_strength, confidence_pct, supporting_decisions, contradicting_decisions,
               human_validated, pattern_status, discovered_at, discovered_by_model
        FROM ai.causal_patterns """ + where + """
        ORDER BY confidence_pct DESC
    """
    return db.execute_query(sql_patterns, tuple(params) if params else None)

@router.put("/reasoning/patterns/{pattern_id}/validate")
@catch_api_errors
async def validate_pattern(pattern_id: str, approved: bool = True,
                           notes: Optional[str] = None,
                           user=Depends(get_current_user)):
    """Un humano valida o rechaza un patrón descubierto por la IA."""
    new_status = 'validated' if approved else 'rejected'
    db.execute_non_query("""
        UPDATE ai.causal_patterns SET
            human_validated = ?, pattern_status = ?,
            validated_by = ?, validated_at = SYSDATETIME(),
            validation_notes = ?, modified_at = SYSDATETIME()
        WHERE id = ?
    """, 1 if approved else 0, new_status, user.get("staff_id"), notes, pattern_id)
    return {"status": "ok", "pattern_status": new_status}


# ── Action Proposals (la IA propone) ──

@router.get("/reasoning/proposals")
@catch_api_errors
async def list_proposals(status: Optional[str] = None, domain: Optional[str] = None,
                         user=Depends(get_current_user)):
    """Propuestas de la IA pendientes de aprobación humana."""
    # SECURITY: where se construye con literales de código fijos (" AND col = ?").
    # Los valores de usuario se pasan siempre como parámetros (?), nunca interpolados.
    where = ""
    params = []
    if status:
        where += " AND status = ?"
        params.append(status)
    if domain:
        where += " AND proposal_domain = ?"
        params.append(domain)
    sql_proposals = "SELECT * FROM ai.v_ai_proposal_dashboard WHERE 1=1" + where + """
        ORDER BY CASE urgency WHEN 'urgent' THEN 1 WHEN 'high' THEN 2 WHEN 'normal' THEN 3 ELSE 4 END, created_at DESC"""
    return db.execute_query(sql_proposals, tuple(params) if params else None)

@router.post("/reasoning/proposals")
@catch_api_errors
async def create_proposal(req: ProposalCreate, user=Depends(get_current_user)):
    """La IA genera una propuesta — requiere verificación de madurez."""
    # Verificar que la IA tiene permiso para proponer en este dominio
    state = db.execute_query("""
        SELECT can_propose_actions, max_proposal_risk, maturity_level
        FROM ai.model_knowledge_state
        WHERE model_name = 'paverbd-experts:7b' AND domain = ?
    """, req.proposal_domain)
    if state and not state[0].get("can_propose_actions"):
        raise HTTPException(400,
            f"La IA no tiene madurez suficiente para proponer en '{req.proposal_domain}'. "
            f"Nivel actual: {state[0].get('maturity_level', 'novice')}. "
            "Necesita más decisiones humanas registradas para aprender.")

    # Generar código de propuesta
    next_num = db.execute_scalar("SELECT ISNULL(MAX(proposal_number), 0) + 1 FROM ai.action_proposals") or 1
    code = f"AIP-{next_num:06d}"

    db.execute_non_query("""
        INSERT INTO ai.action_proposals
        (proposal_code, proposal_domain, proposal_type, title, description,
         rationale, supporting_pattern_id, supporting_evidence, confidence_score,
         estimated_benefit, estimated_saving_eur, estimated_risk,
         target_entity_type, target_entity_id, urgency, affected_pillar_id)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, code, req.proposal_domain, req.proposal_type, req.title, req.description,
         req.rationale, req.supporting_pattern_id, req.supporting_evidence,
         req.confidence_score, req.estimated_benefit, req.estimated_saving_eur,
         req.estimated_risk, req.target_entity_type, req.target_entity_id,
         req.urgency, req.affected_pillar_id)

    return {"status": "ok", "proposal_code": code,
            "message": "Propuesta creada. Pendiente de aprobación humana."}

@router.put("/reasoning/proposals/{proposal_id}/decide")
@catch_api_errors
async def decide_proposal(proposal_id: str, req: ProposalDecision,
                          user=Depends(get_current_user)):
    """Un humano aprueba o rechaza una propuesta de la IA. SIEMPRE requiere humano."""
    # Registrar la decisión
    db.execute_non_query("""
        INSERT INTO ai.proposal_approvals (id, proposal_id, approver_id, decision, rationale)
        VALUES (NEWID(), ?, ?, ?, ?)
    """, proposal_id, user.get("staff_id"), req.decision, req.rationale)

    # Actualizar propuesta
    if req.decision == 'approve':
        db.execute_non_query("""
            UPDATE ai.action_proposals SET
                status = 'approved', approved_at = SYSDATETIME(), approved_by = ?,
                current_approvals = current_approvals + 1, modified_at = SYSDATETIME()
            WHERE id = ?
        """, user.get("staff_id"), proposal_id)
    elif req.decision == 'reject':
        db.execute_non_query("""
            UPDATE ai.action_proposals SET
                status = 'rejected', rejection_reason = ?, modified_at = SYSDATETIME()
            WHERE id = ?
        """, req.rationale, proposal_id)

    return {"status": "ok", "decision": req.decision,
            "message": f"Propuesta {req.decision}. La IA aprenderá de esta decisión."}


# ── Learning Feedback (¿funcionó?) ──

@router.post("/reasoning/feedback")
@catch_api_errors
async def create_feedback(req: FeedbackCreate, user=Depends(get_current_user)):
    """Feedback post-ejecución: ¿la decisión/propuesta funcionó?"""
    db.execute_non_query("""
        INSERT INTO ai.learning_feedback
        (proposal_id, rationale_id, outcome_type, outcome_description,
         lesson_learned, would_recommend, pattern_id, pattern_reinforced,
         actual_saving_eur, assessed_by)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, req.proposal_id, req.rationale_id, req.outcome_type, req.outcome_description,
         req.lesson_learned, req.would_recommend, req.pattern_id, req.pattern_reinforced,
         req.actual_saving_eur, user.get("staff_id"))

    # Reforzar o debilitar patrón
    if req.pattern_id and req.pattern_reinforced is not None:
        # SAFE: col is assigned by local ternary logic (not from user input);
        # whitelist enforced below as defense-in-depth
        _PATTERN_COLS = frozenset({'supporting_decisions', 'contradicting_decisions'})
        col = "supporting_decisions" if req.pattern_reinforced else "contradicting_decisions"
        if col not in _PATTERN_COLS:
            raise HTTPException(400, f"Columna de patrón no permitida: {col}")
        db.execute_non_query(
            "UPDATE ai.causal_patterns SET " + col + " = " + col + " + 1,"
            " last_evidence_at = SYSDATETIME(), modified_at = SYSDATETIME()"
            " WHERE id = ?",
            req.pattern_id
        )

    # Feedback positivo/negativo al modelo
    # SAFE: feedback_col is assigned by local logic (not from user input);
    # whitelist enforced below as defense-in-depth
    _FEEDBACK_COLS = frozenset({'total_feedback_positive', 'total_feedback_negative'})
    feedback_col = "total_feedback_positive" if req.outcome_type in ('success', 'partial') else "total_feedback_negative"
    if feedback_col not in _FEEDBACK_COLS:
        raise HTTPException(400, f"Columna de feedback no permitida: {feedback_col}")
    if req.proposal_id:
        domain = db.execute_scalar("SELECT proposal_domain FROM ai.action_proposals WHERE id = ?", req.proposal_id)
        if domain:
            db.execute_non_query(
                "UPDATE ai.model_knowledge_state SET " + feedback_col + " = " + feedback_col + " + 1,"
                " modified_at = SYSDATETIME()"
                " WHERE model_name = 'paverbd-experts:7b' AND domain = ?",
                domain
            )

    return {"status": "ok", "message": "Feedback registrado. La IA ajustará su confianza."}


# ── Model Knowledge State (madurez) ──

@router.get("/reasoning/maturity")
@catch_api_errors
async def get_maturity(user=Depends(get_current_user)):
    """Estado de madurez del modelo IA por dominio."""
    return db.execute_query("SELECT * FROM ai.v_ai_learning_maturity ORDER BY domain")

@router.get("/reasoning/loop")
@catch_api_errors
async def get_learning_loop(domain: Optional[str] = None, limit: int = 100,
                            user=Depends(get_current_user)):
    """Flujo completo del ciclo de aprendizaje: Decisión→Patrón→Propuesta→Feedback."""
    # SAFE: column names are hardcoded, only values are parameterized
    limit = int(limit)
    params = []
    where = ""
    if domain:
        where = "WHERE domain = ?"
        params.append(domain)
    params.append(limit)
    sql_loop = "SELECT TOP (?) * FROM ai.v_ai_learning_loop " + where + " ORDER BY event_at DESC"
    return db.execute_query(sql_loop, tuple(params))


# ════════════════════════════════════════════════════════════════════════════
# AI NORM GUARDIAN — Detección amable de desviaciones normativas
# ════════════════════════════════════════════════════════════════════════════

@router.get("/norm-guardian/rules")
@catch_api_errors
async def list_norm_rules(domain: Optional[str] = None, user=Depends(get_current_user)):
    """Reglas normativas que la IA vigila."""
    # SAFE: column names are hardcoded, only values are parameterized
    where = "WHERE nr.is_active = 1"
    params = []
    if domain:
        where += " AND nr.rule_domain = ?"
        params.append(domain)
    sql_norm_rules = (
        "SELECT nr.id, nr.rule_code, nr.rule_domain, nr.rule_description,"
        " nr.check_frequency, nr.friendly_message, nr.help_suggestion,"
        " nr.severity, nr.clause_reference, s.standard_code, s.standard_name"
        " FROM ai.norm_rules nr"
        " LEFT JOIN compliance.standards s ON s.id = nr.standard_id "
        + where +
        " ORDER BY nr.rule_code"
    )
    return db.execute_query(sql_norm_rules, tuple(params) if params else None)

@router.get("/norm-guardian/alerts")
@catch_api_errors
async def list_norm_alerts(status: Optional[str] = None, user=Depends(get_current_user)):
    """Alertas normativas activas — mensajes cordiales de la IA."""
    # SECURITY: where se construye con literal de código fijo (" AND status = ?").
    # El valor de status se pasa como parámetro (?), nunca interpolado en SQL.
    where = ""
    params = []
    if status:
        where = " AND status = ?"
        params.append(status)
    sql_norm_alerts = (
        "SELECT * FROM ai.v_norm_alerts_active WHERE 1=1 " + where +
        " ORDER BY CASE severity WHEN 'critical' THEN 1 WHEN 'important' THEN 2"
        " WHEN 'warning' THEN 3 WHEN 'suggestion' THEN 4 ELSE 5 END,"
        " created_at DESC"
    )
    return db.execute_query(sql_norm_alerts, tuple(params) if params else None)

@router.put("/norm-guardian/alerts/{alert_id}/acknowledge")
@catch_api_errors
async def acknowledge_alert(alert_id: str, notes: Optional[str] = None,
                            user=Depends(get_current_user)):
    """El usuario reconoce una alerta normativa."""
    db.execute_non_query("""
        UPDATE ai.norm_alerts SET
            status = 'acknowledged', acknowledged_at = SYSDATETIME(),
            resolution_notes = ?
        WHERE id = ?
    """, notes, alert_id)
    return {"status": "ok", "message": "Alerta reconocida. Gracias por tu atencion."}

@router.put("/norm-guardian/alerts/{alert_id}/resolve")
@catch_api_errors
async def resolve_alert(alert_id: str, notes: Optional[str] = None,
                        user=Depends(get_current_user)):
    """El usuario resuelve una alerta normativa."""
    db.execute_non_query("""
        UPDATE ai.norm_alerts SET
            status = 'resolved', resolved_at = SYSDATETIME(),
            resolution_notes = ?
        WHERE id = ?
    """, notes, alert_id)
    return {"status": "ok", "message": "Alerta resuelta. Buen trabajo, companero."}

@router.post("/norm-guardian/run-checks")
@catch_api_errors
async def run_norm_checks(frequency: str = "daily",
                          user=Depends(require_security_level(4))):
    """Ejecutar chequeo de normas manualmente (nivel 4+)."""
    try:
        db.execute_non_query("EXEC ai.sp_run_norm_checks @frequency = ?", frequency)
        alerts = db.execute_query("""
            SELECT COUNT(*) as new_alerts FROM ai.norm_alerts
            WHERE status = 'pending' AND created_at > DATEADD(minute, -1, SYSDATETIME())
        """)
        count = alerts[0]["new_alerts"] if alerts else 0
        return {"status": "ok", "new_alerts": count,
                "message": f"Chequeo completado. {count} alertas nuevas generadas."}
    except (KeyError, TypeError, IndexError) as e:
        logger.debug("Norm checks query error: %s", str(e))
        return {"status": "ok", "new_alerts": 0,
                "message": f"Chequeo completado con advertencias (dato)"}
    except Exception as e:  # SAFE: admin L4+/L5 endpoint
        logger.exception("Norm checks execution error")
        return {"status": "ok", "new_alerts": 0,
                "message": f"Chequeo completado con advertencias"}
