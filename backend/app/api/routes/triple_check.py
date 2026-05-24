"""
Triple Check Router — PaverBD V245/V251
Llama sp_triple_check_blocking (V245) y sp_plc_arm_request (V251).
Requiere security_level >= 3 (supervisores).
"""
import json
import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.schemas.triple_check import (
    TripleCheckEvaluateRequest, TripleCheckEvaluateResponse,
    PlcArmRequest, PlcArmResponse, TripleCheckReason,
)

logger = logging.getLogger(__name__)
router = APIRouter()

_require_l3 = require_security_level(3)


# ── Helpers ──────────────────────────────────────────────────────────────────

def _parse_reasons(raw: str | None) -> list[TripleCheckReason]:
    """Convierte JSON devuelto por el SP en lista de TripleCheckReason."""
    if not raw:
        return []
    try:
        items = json.loads(raw)
        return [TripleCheckReason(**item) for item in (items if isinstance(items, list) else [])]
    except Exception:
        return []


# ── Endpoints ────────────────────────────────────────────────────────────────

@router.post("/evaluate", response_model=TripleCheckEvaluateResponse)
@catch_api_errors
def triple_check_evaluate(
    data: TripleCheckEvaluateRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l3),
):
    """Evalúa triple check para una entidad.

    Llama sp_triple_check_blocking (V245) con OUTPUT params:
      @passed BIT OUTPUT, @score FLOAT OUTPUT, @reasons NVARCHAR(MAX) OUTPUT
    """
    import pyodbc

    with db.connection() as conn:
        cur = conn.cursor()
        try:
            cur.execute("""
                DECLARE @passed BIT, @score FLOAT, @reasons NVARCHAR(MAX), @eval_at DATETIME2;
                EXEC production.sp_triple_check_blocking
                    @entity_type = ?,
                    @entity_id   = ?,
                    @company_id  = ?,
                    @checked_by  = ?,
                    @passed      = @passed  OUTPUT,
                    @score       = @score   OUTPUT,
                    @reasons     = @reasons OUTPUT,
                    @evaluated_at = @eval_at OUTPUT;
                SELECT @passed AS passed, @score AS score, @reasons AS reasons,
                       @eval_at AS evaluated_at;
            """, [data.entity_type, data.entity_id,
                  user["company_id"], user["staff_id"]])

            row = cur.fetchone()
        finally:
            cur.close()

    if not row:
        raise HTTPException(500, "sp_triple_check_blocking no devolvió resultado")

    passed = bool(row[0]) if row[0] is not None else False
    score  = float(row[1]) if row[1] is not None else None
    reasons = _parse_reasons(row[2])
    evaluated_at = row[3]

    logger.info("Triple check entity=%s/%s passed=%s user=%s",
                data.entity_type, data.entity_id, passed, user["email"])

    return TripleCheckEvaluateResponse(
        entity_type=data.entity_type,
        entity_id=data.entity_id,
        passed=passed,
        score=score,
        reasons=reasons,
        evaluated_at=evaluated_at,
    )


@router.post("/plc-arm-request", response_model=PlcArmResponse)
@catch_api_errors
def plc_arm_request(
    data: PlcArmRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l3),
):
    """Solicita autorización PLC-ARM tras triple check.

    Llama sp_plc_arm_request (V251) — retorna token + arm_authorized + reasons.
    """
    with db.connection() as conn:
        cur = conn.cursor()
        try:
            cur.execute("""
                DECLARE @token NVARCHAR(200), @authorized BIT, @reasons NVARCHAR(MAX), @expires DATETIME2;
                EXEC production.sp_plc_arm_request
                    @machine_id   = ?,
                    @entity_type  = ?,
                    @entity_id    = ?,
                    @company_id   = ?,
                    @requested_by = ?,
                    @token        = @token      OUTPUT,
                    @arm_authorized = @authorized OUTPUT,
                    @reasons      = @reasons    OUTPUT,
                    @expires_at   = @expires    OUTPUT;
                SELECT @token AS token, @authorized AS arm_authorized,
                       @reasons AS reasons, @expires AS expires_at;
            """, [data.machine_id, data.entity_type, data.entity_id,
                  user["company_id"], user["staff_id"]])

            row = cur.fetchone()
        finally:
            cur.close()

    if not row:
        raise HTTPException(500, "sp_plc_arm_request no devolvió resultado")

    arm_authorized = bool(row[1]) if row[1] is not None else False
    reasons = _parse_reasons(row[2])

    logger.info("PLC arm request machine=%s authorized=%s user=%s",
                data.machine_id, arm_authorized, user["email"])

    return PlcArmResponse(
        token=row[0],
        arm_authorized=arm_authorized,
        reasons=reasons,
        expires_at=row[3],
    )


@router.get("/history")
@catch_api_errors
def triple_check_history(
    machine_id: str = Query(..., description="UUID de la máquina"),
    days: int = Query(7, ge=1, le=90, description="Últimos N días"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l3),
):
    """Historial de triple checks de una máquina (últimos N días).

    Consulta el notario/log de validaciones por máquina.
    """
    rls_sql, rls_params = rls_company_filter(user, "tc.")
    rows = db.execute_query(f"""
        SELECT tc.id, tc.machine_id, tc.entity_type, tc.entity_id,
               tc.passed, tc.score, tc.reasons_json,
               FORMAT(tc.evaluated_at, 'yyyy-MM-dd HH:mm:ss') AS evaluated_at,
               CONCAT(s.first_name, ' ', s.last_name) AS checked_by_name
        FROM production.triple_check_log tc
        LEFT JOIN box00_adn.staff s ON s.id = tc.checked_by
        WHERE tc.machine_id = ?
          AND tc.evaluated_at >= DATEADD(DAY, -?, SYSDATETIME())
          AND {rls_sql}
        ORDER BY tc.evaluated_at DESC
    """, [machine_id, days] + rls_params)

    return rows
