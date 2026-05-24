"""
Andon IoT Router — PaverBD V246/V241
Endpoints Andon (sp_andon_call V246) + Filtro IoT (sp_filter_iot_event V241).
"""
import json
import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.schemas.andon import (
    AndonCallRequest, AndonAcknowledgeRequest, AndonResolveRequest,
    IotFilterRequest,
    _VALID_CATEGORIES, _VALID_URGENCIES,
)

logger = logging.getLogger(__name__)
router = APIRouter()

_require_l1 = require_security_level(1)   # Operarios pueden llamar Andon
_require_l3 = require_security_level(3)   # Supervisores acusan/resuelven


# ── ANDON ────────────────────────────────────────────────────────────────────

@router.post("/call", status_code=201)
@catch_api_errors
def andon_call(
    data: AndonCallRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l1),
):
    """Lanza un evento Andon. Llama sp_andon_call (V246).

    Cualquier operario (L1+) puede activar Andon.
    """
    if data.event_category not in _VALID_CATEGORIES:
        raise HTTPException(400, f"event_category invalido. Válidos: {', '.join(sorted(_VALID_CATEGORIES))}")
    if data.urgency not in _VALID_URGENCIES:
        raise HTTPException(400, f"urgency invalida. Válidas: {', '.join(sorted(_VALID_URGENCIES))}")

    with db.connection() as conn:
        cur = conn.cursor()
        try:
            cur.execute("""
                DECLARE @andon_id UNIQUEIDENTIFIER;
                EXEC production.sp_andon_call
                    @event_category = ?,
                    @urgency        = ?,
                    @machine_id     = ?,
                    @message        = ?,
                    @company_id     = ?,
                    @called_by      = ?,
                    @andon_event_id = @andon_id OUTPUT;
                SELECT @andon_id AS andon_event_id;
            """, [data.event_category, data.urgency,
                  data.machine_id, data.message,
                  user["company_id"], user["staff_id"]])

            row = cur.fetchone()
        finally:
            cur.close()

    if not row or not row[0]:
        raise HTTPException(500, "sp_andon_call no devolvió ID de evento")

    andon_id = str(row[0])
    logger.info("Andon call category=%s urgency=%s id=%s user=%s",
                data.event_category, data.urgency, andon_id, user["email"])

    return {"andon_event_id": andon_id, "message": "Andon registrado, supervisor avisado"}


@router.get("/active")
@catch_api_errors
def andon_active(
    company_id: str = Query(None, description="UUID empresa (opcional si JWT lo aporta)"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l1),
):
    """Eventos Andon activos (open/acknowledged/in_progress) de la empresa."""
    cid = company_id or user["company_id"]
    rows = db.execute_query("""
        SELECT ae.id, ae.event_category, ae.urgency, ae.status,
               ae.message, ae.machine_id,
               m.name AS machine_name,
               FORMAT(ae.called_at, 'yyyy-MM-dd HH:mm:ss') AS called_at,
               CONCAT(s.first_name, ' ', s.last_name) AS called_by_name,
               ae.acknowledged_at, ae.resolved_at
        FROM production.andon_events ae
        LEFT JOIN master.machines m ON m.id = ae.machine_id
        LEFT JOIN box00_adn.staff s ON s.id = ae.called_by
        WHERE ae.company_id = ?
          AND ae.status IN ('open', 'acknowledged', 'in_progress')
          AND ae.is_active = 1
        ORDER BY
            CASE ae.urgency
                WHEN 'critical' THEN 0
                WHEN 'high'     THEN 1
                WHEN 'medium'   THEN 2
                WHEN 'low'      THEN 3
                ELSE 4
            END,
            ae.called_at DESC
    """, [cid])
    return rows


@router.put("/{andon_id}/acknowledge")
@catch_api_errors
def andon_acknowledge(
    andon_id: str,
    data: AndonAcknowledgeRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l3),
):
    """Supervisor acusa recibo del Andon. Requiere L3+."""
    existing = db.execute_query(
        "SELECT id, status FROM production.andon_events WHERE id = ? AND is_active = 1",
        [andon_id]
    )
    if not existing:
        raise HTTPException(404, "Evento Andon no encontrado")
    if existing[0]["status"] not in ("open", "acknowledged"):
        raise HTTPException(409, f"No se puede acusar recibo: estado actual '{existing[0]['status']}'")

    db.execute_non_query("""
        UPDATE production.andon_events
        SET status = 'acknowledged',
            acknowledged_by = ?,
            acknowledged_at = SYSDATETIME(),
            modified_at = SYSDATETIME()
        WHERE id = ? AND is_active = 1
    """, [data.acknowledged_by, andon_id])

    logger.info("Andon %s acknowledged by %s", andon_id, user["email"])
    return {"message": "Andon acusado", "andon_id": andon_id, "status": "acknowledged"}


@router.put("/{andon_id}/resolve")
@catch_api_errors
def andon_resolve(
    andon_id: str,
    data: AndonResolveRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l3),
):
    """Resuelve un evento Andon. Requiere L3+."""
    existing = db.execute_query(
        "SELECT id, status FROM production.andon_events WHERE id = ? AND is_active = 1",
        [andon_id]
    )
    if not existing:
        raise HTTPException(404, "Evento Andon no encontrado")
    if existing[0]["status"] == "resolved":
        raise HTTPException(409, "El evento Andon ya está resuelto")

    db.execute_non_query("""
        UPDATE production.andon_events
        SET status = 'resolved',
            resolution_notes = ?,
            resolved_by = ?,
            resolved_at = SYSDATETIME(),
            modified_at = SYSDATETIME()
        WHERE id = ? AND is_active = 1
    """, [data.resolution_notes, user["staff_id"], andon_id])

    logger.info("Andon %s resolved by %s", andon_id, user["email"])
    return {"message": "Andon resuelto", "andon_id": andon_id, "status": "resolved"}


# ── IoT FILTER ───────────────────────────────────────────────────────────────

@router.post("/iot/filter")
@catch_api_errors
def iot_filter_event(
    data: IotFilterRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l1),
):
    """Filtra evento IoT. Llama sp_filter_iot_event (V241).

    Retorna decision: accepted / rejected / quarantined.
    """
    payload_str = json.dumps(data.payload_json) if data.payload_json is not None else None

    with db.connection() as conn:
        cur = conn.cursor()
        try:
            cur.execute("""
                DECLARE @decision NVARCHAR(50), @reason NVARCHAR(500), @event_id UNIQUEIDENTIFIER;
                EXEC nexus.sp_filter_iot_event
                    @department_id = ?,
                    @machine_id    = ?,
                    @event_type    = ?,
                    @severity      = ?,
                    @payload_json  = ?,
                    @company_id    = ?,
                    @decision      = @decision  OUTPUT,
                    @reason        = @reason    OUTPUT,
                    @event_id      = @event_id  OUTPUT;
                SELECT @decision AS decision, @reason AS reason,
                       @event_id AS event_id;
            """, [data.department_id, data.machine_id, data.event_type,
                  data.severity, payload_str, user["company_id"]])

            row = cur.fetchone()
        finally:
            cur.close()

    if not row:
        raise HTTPException(500, "sp_filter_iot_event no devolvió resultado")

    return {
        "decision": row[0],
        "reason": row[1],
        "event_id": str(row[2]) if row[2] else None,
    }
