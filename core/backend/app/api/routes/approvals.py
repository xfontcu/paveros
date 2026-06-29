"""Rutas API para Approval Engine — PaverBD Migration 102
Motor de propuestas de aprobacion automaticas.
Cuando se crea/activa una OF, el sistema genera propuestas (OTs, ordenes de compra)
basadas en checks de troquel, stock y materia prima.

Experto #5 (Jefe Mantenimiento): aprobacion de OTs preventivas.
Experto #7 (Resp. Produccion): visibilidad y aprobacion rapida.
Experto #14 (Compras): ordenes de compra auto-propuestas.

Endpoints:
  - GET  /approvals/pending         → Propuestas pendientes con filtros
  - GET  /approvals/dashboard       → Resumen estadistico
  - GET  /approvals/{id}            → Detalle de propuesta
  - POST /approvals/{id}/approve    → Aprobar propuesta (nivel >= 3)
  - POST /approvals/{id}/reject     → Rechazar propuesta (nivel >= 3)
  - POST /approvals/{id}/modify     → Modificar y devolver a revision
  - POST /approvals/{id}/comments   → Anadir comentario
  - GET  /approvals/{id}/comments   → Listar comentarios
  - POST /approvals/check-of/{of_id}→ Ejecutar checks para una OF
  - GET  /approvals/history         → Historial de propuestas
"""
import json
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter, SecurityLevel
from app.security.rls_decorator import rls_required
from app.api.error_handler import handle_api_error

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Pydantic models ──────────────────────────────────────────

class RejectRequest(BaseModel):
    reason: str = Field(..., min_length=1, max_length=500)

class ModifyRequest(BaseModel):
    notes: str = Field(..., min_length=1, max_length=1000)

class CommentRequest(BaseModel):
    text: str = Field(..., min_length=1, max_length=2000)

# ══════════════════════════════════════════════════════════════
# GET /approvals/pending — Propuestas pendientes
# ══════════════════════════════════════════════════════════════

@router.get("/pending")
@rls_required("maintenance.approval_proposals")
@handle_api_error
async def list_pending(
    proposal_type: Optional[str] = Query(None, description="Filtrar: ot_mantenimiento, ot_mecanizado, orden_compra, ot_correctiva"),
    priority: Optional[int] = Query(None, ge=1, le=5),
    urgency: Optional[str] = Query(None, description="red, yellow, blue, green"),
    source_of_id: Optional[UUID] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Lista propuestas pendientes/modificadas, ordenadas por prioridad y fecha (RLS enforced)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "v.")
    filters = ["(v.status = 'pendiente' OR v.status = 'modificada')"]
    params = []

    if proposal_type:
        filters.append("v.proposal_type = ?")
        params.append(proposal_type)
    if priority:
        filters.append("v.priority = ?")
        params.append(priority)
    if urgency:
        filters.append("v.urgency_color = ?")
        params.append(urgency)
    if source_of_id:
        filters.append("v.source_of_id = ?")
        params.append(str(source_of_id))

    filters.append(rls_sql)
    params.extend(rls_params)
    where_clause = " AND ".join(filters)
    sql = """
        SELECT v.id, v.proposal_type, v.priority, v.status, v.created_at, v.created_by,
               v.check_data, v.notes, v.required_approvals, v.current_approvals,
               v.action_type, v.action_detail, v.resolved_at, v.company_id, v.urgency_color,
               v.source_of_id
        FROM maintenance.v_approval_dashboard v
        WHERE """ + where_clause + """
        ORDER BY v.priority ASC, v.created_at DESC
    """
    rows = db.execute_query(sql, tuple(params))
    # CRÍTICO: Parse check_data JSON SEPARADAMENTE de rls_params (no concatenar)
    for row in rows:
        if row.get("check_data"):
            try:
                # check_data es JSON string, rls_params es tupla — NO mezclar
                row["check_data"] = json.loads(row["check_data"])
            except (json.JSONDecodeError, TypeError) as e:
                logger.debug("Approvals JSON parse fallback: %s", e)
                row["check_data"] = None
    return {"items": rows, "count": len(rows)}

# ══════════════════════════════════════════════════════════════
# GET /approvals/dashboard — Resumen estadistico
# ══════════════════════════════════════════════════════════════

@router.get("/dashboard")
@rls_required("maintenance.approval_proposals")
@handle_api_error
async def dashboard_stats(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Resumen: pendientes, aprobadas hoy, rechazadas, totales, por tipo y urgencia (RLS enforced)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "ap.")
    stats_query = """
        SELECT
            SUM(CASE WHEN ap.status IN ('pendiente','modificada') THEN 1 ELSE 0 END) AS pending,
            SUM(CASE WHEN ap.status = 'aprobada' AND CAST(ap.approved_at AS DATE) = CAST(SYSUTCDATETIME() AS DATE) THEN 1 ELSE 0 END) AS approved_today,
            SUM(CASE WHEN ap.status = 'rechazada' THEN 1 ELSE 0 END) AS rejected,
            COUNT(*) AS total,
            SUM(CASE WHEN ap.urgency_color = 'red' AND ap.status IN ('pendiente','modificada') THEN 1 ELSE 0 END) AS critical_pending
        FROM maintenance.approval_proposals ap
        WHERE ap.is_active = 1
        AND """ + rls_sql
    stats = db.execute_query(stats_query, rls_params)

    by_type_query = """
        SELECT ap.proposal_type, COUNT(*) AS cnt
        FROM maintenance.approval_proposals ap
        WHERE ap.is_active = 1 AND ap.status IN ('pendiente','modificada')
        AND """ + rls_sql + """
        GROUP BY ap.proposal_type
    """
    by_type = db.execute_query(by_type_query, rls_params)

    by_urgency_query = """
        SELECT ap.urgency_color, COUNT(*) AS cnt
        FROM maintenance.approval_proposals ap
        WHERE ap.is_active = 1 AND ap.status IN ('pendiente','modificada')
        AND """ + rls_sql + """
        GROUP BY ap.urgency_color
    """
    by_urgency = db.execute_query(by_urgency_query, rls_params)

    s = stats[0] if stats else {}
    return {
        "pending": s.get("pending", 0) or 0,
        "approved_today": s.get("approved_today", 0) or 0,
        "rejected": s.get("rejected", 0) or 0,
        "total": s.get("total", 0) or 0,
        "critical_pending": s.get("critical_pending", 0) or 0,
        "by_type": {r["proposal_type"]: r["cnt"] for r in by_type},
        "by_urgency": {r["urgency_color"]: r["cnt"] for r in by_urgency},
    }

# ══════════════════════════════════════════════════════════════
# GET /approvals/history — Historial
# ══════════════════════════════════════════════════════════════

@router.get("/history")
@rls_required("maintenance.approval_proposals")
@handle_api_error
async def list_history(
    proposal_type: Optional[str] = Query(None),
    status_filter: Optional[str] = Query(None, alias="status"),
    date_from: Optional[str] = Query(None, description="YYYY-MM-DD"),
    date_to: Optional[str] = Query(None, description="YYYY-MM-DD"),
    limit: int = Query(50, ge=1, le=500),
    offset: int = Query(0, ge=0),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Historial de propuestas con filtros."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "v.")
    filters = ["1=1"]
    params = []

    if proposal_type:
        filters.append("v.proposal_type = ?")
        params.append(proposal_type)
    if status_filter:
        filters.append("v.status = ?")
        params.append(status_filter)
    if date_from:
        filters.append("v.created_at >= ?")
        params.append(date_from)
    if date_to:
        filters.append("v.created_at < DATEADD(day, 1, CAST(? AS DATETIME2))")
        params.append(date_to)

    filters.append(rls_sql)
    where_with_rls = " AND ".join(filters)
    all_params = params + rls_params

    # Count (RLS-filtered)
    count_sql = """
        SELECT COUNT(*) AS total FROM maintenance.v_approval_dashboard v WHERE """ + where_with_rls
    count_row = db.execute_query(count_sql, tuple(all_params))
    total = count_row[0]["total"] if count_row else 0

    # Data
    sql = """
        SELECT v.id, v.proposal_type, v.priority, v.status, v.created_at, v.created_by,
               v.check_data, v.notes, v.required_approvals, v.current_approvals,
               v.action_type, v.action_detail, v.resolved_at, v.company_id
        FROM maintenance.v_approval_dashboard v
        WHERE """ + where_with_rls + """
        ORDER BY v.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    data_params = tuple(all_params + [offset, limit])
    rows = db.execute_query(sql, data_params)

    for row in rows:
        if row.get("check_data"):
            try:
                # CRÍTICO: Parse check_data JSON SEPARADAMENTE de rls_params (no concatenar)
                row["check_data"] = json.loads(row["check_data"])
            except (json.JSONDecodeError, TypeError) as e:
                logger.debug("Approvals JSON parse fallback: %s", e)
                row["check_data"] = None

    return {"items": rows, "total": total, "limit": limit, "offset": offset}

# ══════════════════════════════════════════════════════════════
# GET /approvals/{id} — Detalle de propuesta
# ══════════════════════════════════════════════════════════════

@router.get("/{proposal_id}")
@rls_required("maintenance.approval_proposals")
@handle_api_error
def get_proposal(
    proposal_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Detalle completo de una propuesta con check_data parseado (RLS enforced)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "v.")
    sql = """
        SELECT v.id, v.proposal_type, v.priority, v.status, v.created_at, v.created_by,
               v.check_data, v.notes, v.required_approvals, v.current_approvals,
               v.action_type, v.action_detail, v.resolved_at, v.company_id
        FROM maintenance.v_approval_dashboard v
        WHERE v.id = ? AND """ + rls_sql
    rows = db.execute_query(sql, [str(proposal_id)] + rls_params)
    if not rows:
        raise HTTPException(404, "Propuesta no encontrada")

    row = rows[0]
    if row.get("check_data"):
        try:
            row["check_data"] = json.loads(row["check_data"])
        except (json.JSONDecodeError, TypeError) as e:
            logger.debug("Approvals JSON parse fallback: %s", e)
    return row

# ══════════════════════════════════════════════════════════════
# POST /approvals/{id}/approve — Aprobar (nivel >= 3)
# ══════════════════════════════════════════════════════════════

@router.post("/{proposal_id}/approve")
@rls_required("maintenance.approval_proposals")
@handle_api_error
def approve_proposal(
    proposal_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Aprueba la propuesta y genera la OT o PO correspondiente."""
    # FIX 2.10: Explicit permission validation before EXEC
    security_level = user.get("security_level", SecurityLevel.READ)
    if security_level < SecurityLevel.SUPERVISION:
        logger.warning(
            "Unauthorized approval attempt: staff_id=%s, security_level=%d",
            user.get("staff_id"), security_level
        )
        raise HTTPException(403, "Permisos insuficientes para aprobar propuestas")

    staff_id = user.get("staff_id")
    try:
        result = db.execute_query(
            "EXEC maintenance.sp_approve_proposal @proposal_id=?, @approved_by=?, @action='aprobar', @notes=NULL",
            [str(proposal_id), str(staff_id)]
        )
        return {"status": "ok", "result": result[0] if result else {}}
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Approve proposal: data error")
        raise HTTPException(400, "Datos invalidos en aprobacion")
    except Exception as e:
        logger.exception("Approve proposal: unexpected error")
        raise HTTPException(500, "Error interno al procesar la aprobación")

# ══════════════════════════════════════════════════════════════
# POST /approvals/{id}/reject — Rechazar (nivel >= 3)
# ══════════════════════════════════════════════════════════════

@router.post("/{proposal_id}/reject")
@rls_required("maintenance.approval_proposals")
@handle_api_error
def reject_proposal(
    proposal_id: UUID,
    body: RejectRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Rechaza la propuesta con motivo."""
    # FIX 2.10: Explicit permission validation before EXEC
    security_level = user.get("security_level", SecurityLevel.READ)
    if security_level < SecurityLevel.SUPERVISION:
        logger.warning(
            "Unauthorized rejection attempt: staff_id=%s, security_level=%d",
            user.get("staff_id"), security_level
        )
        raise HTTPException(403, "Permisos insuficientes para rechazar propuestas")

    staff_id = user.get("staff_id")
    try:
        result = db.execute_query(
            "EXEC maintenance.sp_approve_proposal @proposal_id=?, @approved_by=?, @action='rechazar', @notes=?",
            [str(proposal_id), str(staff_id), body.reason]
        )
        return {"status": "ok", "result": result[0] if result else {}}
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Reject proposal: data error")
        raise HTTPException(400, "Datos invalidos en rechazo")
    except Exception as e:
        logger.exception("Reject proposal: unexpected error")
        raise HTTPException(500, "Error interno al procesar el rechazo")

# ══════════════════════════════════════════════════════════════
# POST /approvals/{id}/modify — Modificar
# ══════════════════════════════════════════════════════════════

@router.post("/{proposal_id}/modify")
@rls_required("maintenance.approval_proposals")
@handle_api_error
def modify_proposal(
    proposal_id: UUID,
    body: ModifyRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Marca como modificada con notas, vuelve a revision."""
    staff_id = user.get("staff_id")
    try:
        result = db.execute_query(
            "EXEC maintenance.sp_approve_proposal @proposal_id=?, @approved_by=?, @action='modificar', @notes=?",
            [str(proposal_id), str(staff_id), body.notes]
        )
        return {"status": "ok", "result": result[0] if result else {}}
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Modify proposal: data error")
        raise HTTPException(400, "Datos invalidos en modificacion")
    except Exception as e:
        logger.exception("Modify proposal: unexpected error")
        raise HTTPException(500, "Error interno al modificar la propuesta")

# ══════════════════════════════════════════════════════════════
# POST /approvals/{id}/comments — Anadir comentario
# ══════════════════════════════════════════════════════════════

@router.post("/{proposal_id}/comments")
@rls_required("maintenance.approval_proposals")
@handle_api_error
def add_comment(
    proposal_id: UUID,
    body: CommentRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Anade un comentario a la propuesta. CRÍTICO: Valida RLS antes INSERT."""
    staff_id = user.get("staff_id")

    # CRÍTICO: Verificar que propuesta existe Y pertenece a company_id del usuario (RLS)
    rls_sql, rls_params = rls_company_filter(user, "ap.")
    proposal_check = """
        SELECT ap.id FROM maintenance.approval_proposals ap
        WHERE ap.id = ? AND ap.is_active = 1 AND """ + rls_sql
    proposal = db.execute_scalar(proposal_check, [str(proposal_id)] + rls_params)
    if not proposal:
        # No encontrada O no tiene permisos RLS
        raise HTTPException(404, "Propuesta no encontrada o no tiene permisos para acceder")

    # CRÍTICO: INSERT comentario (RLS garantizado por validación previa)
    db.execute_non_query(
        "INSERT INTO maintenance.approval_comments (proposal_id, comment_text, author_id) VALUES (?, ?, ?)",
        [str(proposal_id), body.text, str(staff_id)]
    )
    return {"status": "ok"}

# ══════════════════════════════════════════════════════════════
# GET /approvals/{id}/comments — Listar comentarios
# ══════════════════════════════════════════════════════════════

@router.get("/{proposal_id}/comments")
@rls_required("maintenance.approval_proposals")
async def list_comments(
    proposal_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Lista comentarios de una propuesta (RLS enforced)."""
    # RLS: approval_comments has no company_id; enforce tenant isolation via parent
    # approval_proposals (ap) which does have company_id.
    rls_sql, rls_params = rls_company_filter(user, "ap.")

    # Verify proposal exists and belongs to tenant (RLS enforced)
    exists = db.execute_scalar(
        "SELECT 1 FROM maintenance.approval_proposals ap WHERE ap.id = ? AND " + rls_sql,
        [str(proposal_id)] + rls_params,
    )
    if not exists:
        raise HTTPException(status_code=404, detail="Propuesta no encontrada")

    query = """
        SELECT ac.id, ac.comment_text, ac.created_at,
               ac.author_id,
               s.first_name + ' ' + s.last_name AS author_name
        FROM maintenance.approval_comments ac
        INNER JOIN maintenance.approval_proposals ap ON ac.proposal_id = ap.id
        LEFT JOIN box00_adn.staff s ON ac.author_id = s.id
        WHERE ac.proposal_id = ?
        AND """ + rls_sql + """
        ORDER BY ac.created_at ASC
    """
    rows = db.execute_query(query, [str(proposal_id)] + rls_params)
    return {"items": rows, "count": len(rows)}

# ══════════════════════════════════════════════════════════════
# POST /approvals/check-of/{of_id} — Trigger checks manualmente
# ══════════════════════════════════════════════════════════════

@router.post("/check-of/{of_id}")
@rls_required("maintenance.approval_proposals")
@handle_api_error
def check_of_readiness(
    of_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Ejecuta sp_check_of_readiness para generar propuestas automaticas (RLS enforced)."""
    company_id = user.get("company_id", user.get("companyId"))
    staff_id = user.get("staff_id")

    # Verify OF belongs to user's company
    of_check = db.execute_scalar(
        "SELECT id FROM production.production_orders WHERE id = ? AND company_id = ?",
        [str(of_id), company_id]
    )
    if not of_check:
        raise HTTPException(404, "OF no encontrada o no tiene permisos")

    try:
        result = db.execute_query(
            "EXEC maintenance.sp_check_of_readiness @of_id=?, @created_by=?, @company_id=?",
            [str(of_id), str(staff_id), company_id]
        )
        row = result[0] if result else {}
        proposals = row.get("proposals_created", 0)
        err = row.get("error_message")
        return {
            "proposals_created": proposals,
            "error": err,
        }
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Check OF readiness: data error")
        raise HTTPException(400, "Datos invalidos en verificacion")
    except Exception as e:
        logger.exception("Check OF readiness: unexpected error")
        raise HTTPException(500, "Error interno al ejecutar verificaciones")
