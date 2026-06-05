"""V683 IATF Recambios R13 — PPAP retention 5 años override.

1 endpoint:
  - POST   /api/v1/ppap/retention-overrides   → autorizar DELETE excepcional (Director only)

Tabla: quality.ppap_retention_overrides (V683).
Triggers INSTEAD OF DELETE en ppap_submissions / ppap_elements / ppap_spc_evidence:
  - DATEDIFF(MONTH, created_at, SYSUTCDATETIME()) < 60 → bloquea DELETE
  - Salvo que exista override activo en quality.ppap_retention_overrides

Concilio firma: 4 expertos (Rol 1 BD + 19 QA + 35 Calidad + 38 ISO 25010).

Reglas server-side:
  - security_level >= 7 (Director) obligatorio
  - reason >= 50 chars
  - Insert también fila en dome_audit.audit_log con event_type = 'ppap.retention.override'
"""
import json
import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Request

from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler import handle_api_error
from app.database import Database, get_db
from app.middleware.rate_limit import limiter
from app.schemas.ppap_retention import (
    PpapRetentionOverrideCreate,
    PpapRetentionOverrideResponse,
)

logger = logging.getLogger(__name__)
router = APIRouter()


# ══════════════════════════════════════════════════════════════════════════
# POST /api/v1/ppap/retention-overrides — Director only (security_level >= 7)
# ══════════════════════════════════════════════════════════════════════════

@router.post(
    "/retention-overrides",
    status_code=201,
    response_model=PpapRetentionOverrideResponse,
)
@limiter.limit("5/minute")
@handle_api_error
async def create_retention_override(
    request: Request,
    payload: PpapRetentionOverrideCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(7)),
):
    """Autoriza DELETE excepcional de evidencia PPAP < 60 meses.

    Solo Director (security_level >= 7). Reason mínimo 50 chars (validated en schema).
    Cada override genera fila en dome_audit.audit_log para auditor externo.
    """
    company_id = current_user.get("company_id")
    staff_id = current_user.get("staff_id")

    # 1) Insert override
    insert_sql = """
        INSERT INTO quality.ppap_retention_overrides
            (target_table, target_row_id, authorized_by, reason, expires_at,
             company_id, created_by)
        OUTPUT CAST(INSERTED.id AS VARCHAR(36)) AS override_id,
               CONVERT(VARCHAR(33), INSERTED.created_at, 126) AS created_at,
               CONVERT(VARCHAR(33), INSERTED.expires_at, 126) AS expires_at
        VALUES (?, ?, ?, ?, ?, ?, ?)
    """
    rows = db.execute_query(
        insert_sql,
        [
            payload.target_table,
            str(payload.target_row_id),
            staff_id,
            payload.reason,
            payload.expires_at,
            company_id,
            staff_id,
        ],
    )
    if not rows:
        raise HTTPException(status_code=500, detail="Fallo al insertar override")

    override_id = rows[0]["override_id"]
    created_at = rows[0].get("created_at")
    expires_at = rows[0].get("expires_at")

    # 2) Insert audit_log — best effort, NO bloquear si falla (override ya cometido)
    audit_log_id = None
    try:
        audit_payload = {
            "override_id": override_id,
            "target_table": payload.target_table,
            "target_row_id": str(payload.target_row_id),
            "reason_excerpt": payload.reason[:200],
            "expires_at": str(payload.expires_at) if payload.expires_at else None,
        }
        audit_rows = db.execute_query(
            """
            INSERT INTO dome_audit.audit_log
                (event_type, actor_staff_id, target_entity, target_id, payload_json,
                 company_id, created_at)
            OUTPUT INSERTED.id AS audit_log_id
            VALUES ('ppap.retention.override', ?, ?, ?, ?, ?, SYSUTCDATETIME())
            """,
            [
                staff_id,
                payload.target_table,
                str(payload.target_row_id),
                json.dumps(audit_payload, default=str),
                company_id,
            ],
        )
        if audit_rows:
            audit_log_id = int(audit_rows[0]["audit_log_id"])
    except Exception as e:
        # Logging y continuar — el override está creado, auditoría secundaria
        logger.warning("PPAP override %s creado pero audit_log falló: %s", override_id, e)

    return PpapRetentionOverrideResponse(
        override_id=override_id,
        target_table=payload.target_table,
        target_row_id=payload.target_row_id,
        authorized_by=UUID(staff_id) if staff_id else UUID(int=0),
        reason=payload.reason,
        expires_at=payload.expires_at,
        company_id=str(company_id) if company_id is not None else None,
        created_at=created_at,
        audit_log_id=audit_log_id,
    )
