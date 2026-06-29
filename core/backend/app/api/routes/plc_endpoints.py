"""
Rutas API — PLC & Edge AI
Sprint 2 — PaverBD v233

Endpoints:
  POST /plc/arm-request          → Solicitud de autorización de arranque de prensa
  POST /plc/edge-ai-event        → Ingestión de evento Edge AI (parada/anomalía)
  GET  /plc/edge-ai-events       → Listado de eventos Edge AI recientes

Stored Procedures usados:
  production.sp_plc_arm_request  (autorización de arranque con triple check C7)
  iot.sp_ingest_parada_event     (V252, evento Edge AI de parada)
"""
import json
import logging
from typing import Optional

from fastapi import APIRouter, Depends, Query, HTTPException
from app.database import Database, get_db
from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors
from app.schemas.plc import PLCArmRequestCreate, PLCArmRequestResponse, EdgeAIEventCreate, EdgeAIEventResponse

logger = logging.getLogger(__name__)

router = APIRouter()


# ── POST /plc/arm-request ─────────────────────────────────────────────────────

@router.post("/arm-request", response_model=PLCArmRequestResponse)
@catch_api_errors
def plc_arm_request(
    data: PLCArmRequestCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Solicita autorización de arranque de prensa vía Triple Check.

    Llama a sp_plc_arm_request que verifica:
      - Check de Mantenimiento (preventivo al día)
      - Check de Material (material disponible y apto)
      - Check de Recambios (piezas de desgaste disponibles)

    Retorna token de autorización si los tres checks son verdes,
    o razones de bloqueo si alguno falla.
    """
    staff_id = current_user.get("staff_id")
    company_id = current_user.get("company_id")

    # El triple-check canonico soporta production_order|die. Mapear la OF a su troquel.
    entity_type = data.entity_type
    entity_id = data.entity_id
    if entity_type == "manufacturing_order":
        of_row = db.execute_query(
            "SELECT die_id FROM maintenance.manufacturing_orders WHERE id = ?",
            [data.entity_id],
        )
        if not of_row or not of_row[0].get("die_id"):
            raise HTTPException(404, f"OF {data.entity_id} no encontrada o sin troquel asignado")
        entity_type = "die"
        entity_id = str(of_row[0]["die_id"])

    try:
        with db.connection() as conn:
            cur = conn.cursor()
            try:
                cur.execute(
                    """
                    DECLARE @token NVARCHAR(200), @authorized BIT, @reasons NVARCHAR(MAX), @expires DATETIME2;
                    EXEC production.sp_plc_arm_request
                        @machine_id=?, @entity_type=?, @entity_id=?, @company_id=?, @requested_by=?,
                        @token=@token OUTPUT, @arm_authorized=@authorized OUTPUT,
                        @reasons=@reasons OUTPUT, @expires_at=@expires OUTPUT;
                    SELECT @token, @authorized, @reasons, @expires;
                    """,
                    [data.machine_id, entity_type, entity_id, company_id, staff_id],
                )
                row = cur.fetchone()
            finally:
                cur.close()
    except Exception as exc:
        logger.error("sp_plc_arm_request error machine=%s: %s", data.machine_id, exc)
        raise HTTPException(
            status_code=502,
            detail=f"Error al procesar solicitud de arranque PLC: {exc}",
        )

    if not row:
        raise HTTPException(
            status_code=502,
            detail=f"sp_plc_arm_request no devolvió resultado para machine_id={data.machine_id}",
        )

    # @reasons es un array JSON; resumimos las dimensiones fallidas para 'reason'
    reason_text = None
    if row[2]:
        try:
            items = json.loads(row[2])
            fails = [i.get("detail") for i in items
                     if isinstance(i, dict) and i.get("passed") in (False, 0)]
            reason_text = "; ".join([d for d in fails if d]) or None
        except Exception:
            reason_text = str(row[2])[:500]

    return PLCArmRequestResponse(
        arm_token=row[0],
        arm_authorized=bool(row[1]) if row[1] is not None else False,
        machine_id=data.machine_id,
        entity_type=data.entity_type,
        entity_id=data.entity_id,
        reason=reason_text,
    )


# ── POST /plc/edge-ai-event ───────────────────────────────────────────────────

@router.post("/edge-ai-event", response_model=EdgeAIEventResponse, status_code=201)
@catch_api_errors
def ingest_edge_ai_event(
    data: EdgeAIEventCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Registra un evento de parada/anomalía generado por Edge AI en el PLC.

    Llama a sp_ingest_parada_event (V252) que:
      - Persiste el evento en el registro de paradas Edge AI.
      - Evalúa si la puntuación supera el umbral de acción automática.
      - Puede desencadenar alertas o comandos LED según configuración.
    """
    payload_json = json.dumps(data.payload, ensure_ascii=False) if data.payload is not None else None

    try:
        result = db.execute_query(
            """
            EXEC iot.sp_ingest_parada_event
                @machine_id   = ?,
                @anomaly_type = ?,
                @score        = ?,
                @decision     = ?,
                @latency_ms   = ?,
                @payload      = ?
            """,
            (
                data.machine_id,
                data.anomaly_type,
                data.score,
                data.decision,
                data.latency_ms,
                payload_json,
            ),
        )
    except Exception as exc:
        logger.error("sp_ingest_parada_event error machine=%s: %s", data.machine_id, exc)
        raise HTTPException(
            status_code=502,
            detail=f"Error al registrar evento Edge AI: {exc}",
        )

    event_id = result[0].get("event_id") if result else None

    logger.info(
        "Evento Edge AI registrado: machine=%s tipo=%s score=%.3f decision=%s event_id=%s",
        data.machine_id, data.anomaly_type, data.score, data.decision, event_id,
    )

    return EdgeAIEventResponse(
        event_id=str(event_id) if event_id else None,
        machine_id=data.machine_id,
        anomaly_type=data.anomaly_type,
        decision=data.decision,
        registered=True,
    )


# ── GET /plc/edge-ai-events ───────────────────────────────────────────────────

@router.get("/edge-ai-events")
@catch_api_errors
def list_edge_ai_events(
    machine_id: Optional[str] = Query(default=None, description="Filtrar por máquina"),
    days: int = Query(default=1, ge=1, le=90, description="Número de días hacia atrás"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista los últimos eventos Edge AI de parada para una máquina.

    Permite filtrar por machine_id y ventana de días hacia atrás (default: 1 día).
    Ordenados del más reciente al más antiguo.
    """
    conditions = ["e.created_at >= DATEADD(DAY, -?, SYSDATETIME())"]
    params: list = [days]

    if machine_id:
        conditions.append("e.machine_id = ?")
        params.append(machine_id)

    where = " AND ".join(conditions)

    sql = f"""
        SELECT
            e.id,
            e.machine_id,
            e.anomaly_type,
            e.score,
            e.decision,
            e.latency_ms,
            e.payload,
            e.created_at,
            m.name AS machine_name
        FROM iot.edge_ai_events e
        LEFT JOIN master.machines m ON m.id = e.machine_id
        WHERE {where}
        ORDER BY e.created_at DESC
    """

    try:
        return db.execute_query(sql, params)
    except Exception as exc:
        logger.warning("edge_ai_events query error: %s", exc)
        return []
