"""Rutas API para Kiosk Production Controls — PaverBD Migration 104
Controles de produccion en kiosco: inicio de serie, golpes, controles dimensionales,
paradas, informes de turno.

Experto #7 (Resp. Produccion): seguimiento real-time de produccion.
Experto #12 (Resp. Calidad): aprobacion inicio de serie, controles.
Experto #20 (Prensista Senior): registro de golpes, piezas malas, paradas.

Endpoints:
  - POST /production-kiosk/start-run         → Iniciar produccion (setup)
  - POST /production-kiosk/runs/{id}/initial-series → Mediciones inicio serie
  - POST /production-kiosk/runs/{id}/approve-initial → Aprobar inicio serie (L3+)
  - POST /production-kiosk/runs/{id}/record-strokes  → Registrar lote golpes
  - POST /production-kiosk/runs/{id}/record-measurement → Control dimensional
  - POST /production-kiosk/runs/{id}/record-visual    → Control visual
  - POST /production-kiosk/runs/{id}/stop             → Registrar parada
  - POST /production-kiosk/runs/{id}/resume           → Reanudar produccion
  - POST /production-kiosk/runs/{id}/finish           → Finalizar produccion
  - GET  /production-kiosk/runs/{id}/status           → Estado actual
  - GET  /production-kiosk/runs/{id}/controls         → Controles realizados
  - GET  /production-kiosk/active-runs                → Runs activos
  - GET  /production-kiosk/shift-report/{id}          → Informe de turno
"""
import json
import logging
from datetime import datetime, timezone
from typing import List, Optional
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api._triple_check_gate import enforce_triple_check
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

_VALID_STATUSES = {'setup', 'inicio_serie', 'produccion', 'parada', 'finalizado'}
_VALID_STOP_TYPES = {'planificada', 'no_planificada', 'cambio_operario', 'control', 'averia'}

# ── Pydantic Schemas ──────────────────────────────────────────────

class StartRunRequest(BaseModel):
    of_id: UUID
    machine_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    operator_id: Optional[UUID] = None
    shift: Optional[str] = Field(None, max_length=10)
    override_reason: Optional[str] = Field(None, max_length=500,
        description="Motivo de la desviacion L5 si el triple-check C7 falla (IATF 8.7)")

class MeasurementValue(BaseModel):
    item_id: int
    values: List[float] = Field(..., min_length=1, max_length=10)

class InitialSeriesRequest(BaseModel):
    measurements: List[MeasurementValue]

class RecordStrokesRequest(BaseModel):
    strokes: int = Field(..., ge=1)
    good: int = Field(..., ge=0)
    bad: int = Field(..., ge=0)

class SingleMeasurement(BaseModel):
    item_id: int
    value: float
    stroke_number: Optional[int] = None

class RecordMeasurementRequest(BaseModel):
    measurements: List[SingleMeasurement]

class VisualCheck(BaseModel):
    item_id: int
    result: str = Field(..., pattern=r'^(OK|NOK)$')
    notes: Optional[str] = None

class RecordVisualRequest(BaseModel):
    checks: List[VisualCheck]

class StopRequest(BaseModel):
    stop_code: Optional[str] = Field(None, max_length=30)
    reason: Optional[str] = Field(None, max_length=500)
    stop_type: str = Field('planificada', max_length=20)

# ══════════════════════════════════════════════════════════════════
# POST /start-run — Start a new production run
# ══════════════════════════════════════════════════════════════════

@router.post("/start-run")
@handle_api_error
@catch_api_errors
def start_run(
    body: StartRunRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Start a new production run (setup phase). Checks control plan exists."""
    of_id = str(body.of_id)

    # Check OF exists
    of_row = db.execute_query(
        "SELECT id, of_number AS order_number, die_id FROM maintenance.manufacturing_orders WHERE id = ?",
        [of_id],
    )
    if not of_row:
        raise HTTPException(404, f"OF {of_id} no encontrada")

    die_id = str(body.die_id) if body.die_id else (str(of_row[0].get('die_id', '')) if of_row[0].get('die_id') else None)
    machine_id = str(body.machine_id) if body.machine_id else None
    operator_id = str(body.operator_id) if body.operator_id else user.get('staff_id')

    # Check for existing active run on this OF
    existing = db.execute_query(
        "SELECT id FROM quality.production_runs WHERE of_id = ? AND is_active = 1 AND status != 'finalizado'",
        [of_id],
    )
    if existing:
        raise HTTPException(409, f"Ya existe un run activo para OF {of_id}")

    # ── C7 GATE fail-closed (IATF 8.6.4) — triple-check ANTES de mecanizar ──
    # Mantenimiento de troquel + recambios en stock (entity_type='die').
    # Bloquea (409) si falla, salvo override documentado por supervisor L5+.
    gate = enforce_triple_check(
        db, user, entity_type="die", entity_id=die_id,
        machine_id=machine_id, override_reason=body.override_reason,
    )

    # Find control plan for this die (approved)
    cp_row = None
    if die_id:
        cp_row = db.execute_query(
            """SELECT id, initial_series_count, requires_supervisor_approval
               FROM quality.control_plans
               WHERE die_id = ? AND status = 'aprobado'
               ORDER BY created_at DESC""",
            [die_id],
        )

    control_plan_id = str(cp_row[0]['id']) if cp_row else None
    initial_count = cp_row[0].get('initial_series_count', 5) if cp_row else 5

    # Insert run
    run_id = db.execute_insert_returning_id(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
           INSERT INTO quality.production_runs
           (company_id, of_id, die_id, machine_id, control_plan_id,
            status, current_operator_id, shift)
           OUTPUT INSERTED.id INTO @tmp
           VALUES (?, ?, ?, ?, ?, 'setup', ?, ?);
           SELECT id FROM @tmp;""",
        [
            user.get('company_id'),
            of_id,
            die_id,
            machine_id,
            control_plan_id,
            operator_id,
            body.shift,
        ],
    )

    # Get control plan items summary
    cp_items = []
    if control_plan_id:
        cp_items = db.execute_query(
            """SELECT cpi.cpi_id AS item_id, cpi.characteristic, cpi.specification,
                      cpi.upper_tolerance, cpi.lower_tolerance, cpi.measurement_method,
                      cpi.control_frequency
               FROM quality.control_plan_items cpi
               INNER JOIN quality.control_plan_headers cph ON cph.cp_id = cpi.cp_id
               INNER JOIN quality.control_plans cp ON cp.id = cph.control_plan_id
               WHERE cp.id = ?
               ORDER BY cpi.cpi_id""",
            [control_plan_id],
        )

    return {
        "run_id": str(run_id),
        "status": "setup",
        "control_plan_id": control_plan_id,
        "initial_series_count": initial_count,
        "control_plan_items": cp_items,
        "triple_check": {
            "passed": gate.get("passed", False),
            "override": gate.get("override", False),
            "notary_id": gate.get("notary_id"),
            "reasons": gate.get("reasons", []),
        },
        "message": f"Run iniciado para OF {of_row[0].get('order_number', of_id)}",
    }

# ══════════════════════════════════════════════════════════════════
# POST /runs/{run_id}/initial-series — Submit initial series measurements
# ══════════════════════════════════════════════════════════════════

@router.post("/runs/{run_id}/initial-series")
@handle_api_error
@catch_api_errors
def submit_initial_series(
    run_id: UUID,
    body: InitialSeriesRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Submit 5-piece initial series measurements. Checks tolerances."""
    rid = str(run_id)
    run = _get_run_or_404(db, rid)

    # Update status to inicio_serie
    db.execute_non_query(
        "UPDATE quality.production_runs SET status = 'inicio_serie' WHERE id = ?",
        [rid],
    )

    results = []
    all_ok = True

    if not body.measurements:
        return {"result": "all_ok", "items": [], "message": "Inicio de serie OK"}

    # Pre-fetch all control_plan_items in 1 query
    item_ids = [meas.item_id for meas in body.measurements]
    placeholders = ",".join(["?"] * len(item_ids))
    fetched = db.execute_query(
        f"""SELECT cpi_id, characteristic, specification,
                   upper_tolerance, lower_tolerance
            FROM quality.control_plan_items WHERE cpi_id IN ({placeholders})""",
        item_ids,
    )
    items_map = {str(r["cpi_id"]): r for r in fetched}

    measurements_to_insert = []
    for meas in body.measurements:
        it = items_map.get(str(meas.item_id))
        if not it:
            results.append({"item_id": meas.item_id, "error": "Item no encontrado"})
            continue

        upper = it.get('upper_tolerance')
        lower = it.get('lower_tolerance')
        piece_results = []

        for i, val in enumerate(meas.values):
            ok = True
            if upper is not None and val > float(upper):
                ok = False
            if lower is not None and val < float(lower):
                ok = False
            if not ok:
                all_ok = False
            piece_results.append({"piece": i + 1, "value": val, "ok": ok})
            measurements_to_insert.append({
                "company_id": user.get('company_id', 1),
                "plan_item_id": str(meas.item_id),
                "of_id": str(run.get('of_id')) if run.get('of_id') else None,
                "sample_number": i + 1,
                "measured_value": val,
                "result": 'OK' if ok else 'NOK',
                "measured_by": str(user.get('staff_id')),
            })

        results.append({
            "item_id": meas.item_id,
            "characteristic": it.get('characteristic'),
            "specification": it.get('specification'),
            "upper_tolerance": upper,
            "lower_tolerance": lower,
            "pieces": piece_results,
            "all_ok": all(p["ok"] for p in piece_results),
        })

    # Bulk INSERT all measurements in 1 query
    if measurements_to_insert:
        db.execute_non_query(
            """INSERT INTO quality.control_measurements
                   (company_id, plan_item_id, of_id, sample_number, measured_value,
                    result, measured_by, source)
               SELECT
                   j.company_id,
                   CAST(j.plan_item_id AS UNIQUEIDENTIFIER),
                   CAST(j.of_id        AS UNIQUEIDENTIFIER),
                   j.sample_number,
                   j.measured_value,
                   j.result,
                   CAST(j.measured_by  AS UNIQUEIDENTIFIER),
                   'kiosk_initial'
               FROM OPENJSON(?) WITH (
                   company_id    INT           '$.company_id',
                   plan_item_id  NVARCHAR(50)  '$.plan_item_id',
                   of_id         NVARCHAR(50)  '$.of_id',
                   sample_number INT           '$.sample_number',
                   measured_value DECIMAL(18,4) '$.measured_value',
                   result        NVARCHAR(10)  '$.result',
                   measured_by   NVARCHAR(50)  '$.measured_by'
               ) j""",
            [json.dumps(measurements_to_insert)],
        )

    return {
        "result": "all_ok" if all_ok else "has_nok",
        "items": results,
        "message": "Inicio de serie OK" if all_ok else "ATENCION: Hay valores fuera de tolerancia",
    }

# ══════════════════════════════════════════════════════════════════
# POST /runs/{run_id}/approve-initial — Supervisor approves initial series
# ══════════════════════════════════════════════════════════════════

@router.post("/runs/{run_id}/approve-initial")
@handle_api_error
@catch_api_errors
def approve_initial_series(
    run_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Supervisor (L3+) approves initial series, transitions to produccion."""
    rid = str(run_id)
    run = _get_run_or_404(db, rid)

    if run.get('status') != 'inicio_serie':
        raise HTTPException(400, f"Run no esta en inicio_serie (actual: {run.get('status')})")

    # Calculate next control stroke based on control plan frequency
    next_stroke = _calculate_next_control_stroke(db, run, 0)

    db.execute_non_query(
        """UPDATE quality.production_runs
           SET initial_series_approved = 1,
               initial_series_approved_by = ?,
               initial_series_approved_at = SYSUTCDATETIME(),
               status = 'produccion',
               next_control_at_stroke = ?
           WHERE id = ?""",
        [user.get('staff_id'), next_stroke, rid],
    )

    return {
        "status": "produccion",
        "initial_series_approved": True,
        "next_control_at_stroke": next_stroke,
        "message": "Inicio de serie aprobado. Produccion en marcha.",
    }

# ══════════════════════════════════════════════════════════════════
# POST /runs/{run_id}/record-strokes — Record stroke batch
# ══════════════════════════════════════════════════════════════════

@router.post("/runs/{run_id}/record-strokes")
@handle_api_error
@catch_api_errors
def record_strokes(
    run_id: UUID,
    body: RecordStrokesRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Record a batch of strokes. Checks if next_control_at is reached."""
    rid = str(run_id)
    run = _get_run_or_404(db, rid)

    if run.get('status') not in ('produccion', 'parada'):
        raise HTTPException(400, f"No se pueden registrar golpes en estado {run.get('status')}")

    new_total = (run.get('total_strokes') or 0) + body.strokes
    new_good = (run.get('good_pieces') or 0) + body.good
    new_bad = (run.get('bad_pieces') or 0) + body.bad

    db.execute_non_query(
        """UPDATE quality.production_runs
           SET total_strokes = ?,
               good_pieces = ?,
               bad_pieces = ?,
               status = CASE WHEN status = 'parada' THEN 'produccion' ELSE status END
           WHERE id = ?""",
        [new_total, new_good, new_bad, rid],
    )

    # Check if next control is due
    next_at = run.get('next_control_at_stroke')
    needs_control = False
    control_items: list = []

    if next_at and new_total >= next_at:
        needs_control = True
        # Get dimensional items from control plan
        if run.get('control_plan_id'):
            control_items = db.execute_query(
                """SELECT cpi.cpi_id AS item_id, cpi.characteristic, cpi.specification,
                          cpi.upper_tolerance, cpi.lower_tolerance, cpi.measurement_method
                   FROM quality.control_plan_items cpi
                   INNER JOIN quality.control_plan_headers cph ON cph.cp_id = cpi.cp_id
                   INNER JOIN quality.control_plans cp ON cp.id = cph.control_plan_id
                   WHERE cp.id = ? AND cpi.control_type IN ('dimensional', 'variable')
                   ORDER BY cpi.cpi_id""",
                [str(run.get('control_plan_id'))],
            )

    return {
        "total_strokes": new_total,
        "good_pieces": new_good,
        "bad_pieces": new_bad,
        "needs_control": needs_control,
        "control_items": control_items,
    }

# ══════════════════════════════════════════════════════════════════
# POST /runs/{run_id}/record-measurement — Record dimensional control
# ══════════════════════════════════════════════════════════════════

@router.post("/runs/{run_id}/record-measurement")
@handle_api_error
@catch_api_errors
def record_measurement(
    run_id: UUID,
    body: RecordMeasurementRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Record dimensional control measurements. Checks tolerances."""
    rid = str(run_id)
    run = _get_run_or_404(db, rid)

    results = []
    has_nok = False

    for m in body.measurements:
        item = db.execute_query(
            """SELECT cpi_id, characteristic, specification,
                      upper_tolerance, lower_tolerance
               FROM quality.control_plan_items WHERE cpi_id = ?""",
            [m.item_id],
        )
        if not item:
            continue

        it = item[0]
        upper = float(it['upper_tolerance']) if it.get('upper_tolerance') is not None else None
        lower = float(it['lower_tolerance']) if it.get('lower_tolerance') is not None else None

        ok = True
        if upper is not None and m.value > upper:
            ok = False
        if lower is not None and m.value < lower:
            ok = False

        if not ok:
            has_nok = True

        # Insert measurement
        db.execute_non_query(
            """INSERT INTO quality.control_measurements
               (company_id, plan_item_id, of_id, stroke_number, measured_value,
                result, measured_by, source)
               VALUES (?, ?, ?, ?, ?, ?, ?, 'kiosk_control')""",
            [
                user.get('company_id', 1),
                m.item_id,
                run.get('of_id'),
                m.stroke_number,
                m.value,
                'OK' if ok else 'NOK',
                user.get('staff_id'),
            ],
        )

        item_result = {
            "item_id": m.item_id,
            "characteristic": it.get('characteristic'),
            "value": m.value,
            "ok": ok,
            "upper_tolerance": upper,
            "lower_tolerance": lower,
        }
        if not ok:
            item_result["alert"] = True
            item_result["action"] = "PARADA"
        results.append(item_result)

    # Calculate next control stroke
    current_strokes = run.get('total_strokes', 0)
    next_stroke = _calculate_next_control_stroke(db, run, current_strokes)
    db.execute_non_query(
        "UPDATE quality.production_runs SET next_control_at_stroke = ? WHERE id = ?",
        [next_stroke, rid],
    )

    # If NOK, auto-stop
    if has_nok:
        db.execute_non_query(
            "UPDATE quality.production_runs SET status = 'parada' WHERE id = ?",
            [rid],
        )
        # Record automatic stop
        db.execute_non_query(
            """INSERT INTO quality.production_stops
               (run_id, stop_code, stop_reason, stop_type, reported_by)
               VALUES (?, 'CTRL_NOK', 'Parada automatica: control dimensional NOK', 'control', ?)""",
            [rid, user.get('staff_id')],
        )

    return {
        "measurements": results,
        "has_nok": has_nok,
        "next_control_at_stroke": next_stroke,
        "message": "PARADA: Control dimensional NOK" if has_nok else "Control OK",
    }

# ══════════════════════════════════════════════════════════════════
# POST /runs/{run_id}/record-visual — Record visual control
# ══════════════════════════════════════════════════════════════════

@router.post("/runs/{run_id}/record-visual")
@handle_api_error
@catch_api_errors
def record_visual(
    run_id: UUID,
    body: RecordVisualRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Record visual control checks."""
    rid = str(run_id)
    run = _get_run_or_404(db, rid)
    has_nok = False

    for c in body.checks:
        if c.result == 'NOK':
            has_nok = True
        db.execute_non_query(
            """INSERT INTO quality.control_measurements
               (company_id, plan_item_id, of_id, stroke_number, result,
                notes, measured_by, source)
               VALUES (?, ?, ?, ?, ?, ?, ?, 'kiosk_visual')""",
            [
                user.get('company_id', 1),
                c.item_id,
                run.get('of_id'),
                run.get('total_strokes'),
                c.result,
                c.notes,
                user.get('staff_id'),
            ],
        )

    return {
        "has_nok": has_nok,
        "checks_count": len(body.checks),
        "message": "Control visual registrado",
    }

# ══════════════════════════════════════════════════════════════════
# POST /runs/{run_id}/stop — Record a production stop
# ══════════════════════════════════════════════════════════════════

@router.post("/runs/{run_id}/stop")
@handle_api_error
@catch_api_errors
def record_stop(
    run_id: UUID,
    body: StopRequest,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Record a production stop."""
    rid = str(run_id)
    run = _get_run_or_404(db, rid)

    if body.stop_type not in _VALID_STOP_TYPES:
        raise HTTPException(400, f"Tipo de parada invalido: {body.stop_type}")

    db.execute_non_query(
        "UPDATE quality.production_runs SET status = 'parada' WHERE id = ?",
        [rid],
    )

    db.execute_non_query(
        """INSERT INTO quality.production_stops
           (run_id, stop_code, stop_reason, stop_type, reported_by)
           VALUES (?, ?, ?, ?, ?)""",
        [rid, body.stop_code, body.reason, body.stop_type, user.get('staff_id')],
    )

    return {"status": "parada", "message": "Parada registrada"}

# ══════════════════════════════════════════════════════════════════
# POST /runs/{run_id}/resume — Resume from stop
# ══════════════════════════════════════════════════════════════════

@router.post("/runs/{run_id}/resume")
@handle_api_error
@catch_api_errors
def resume_run(
    run_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Resume production from stop."""
    rid = str(run_id)
    run = _get_run_or_404(db, rid)

    if run.get('status') != 'parada':
        raise HTTPException(400, f"No esta en parada (actual: {run.get('status')})")

    # Close any open stops
    db.execute_non_query(
        """UPDATE quality.production_stops
           SET ended_at = SYSUTCDATETIME()
           WHERE run_id = ? AND ended_at IS NULL""",
        [rid],
    )

    db.execute_non_query(
        "UPDATE quality.production_runs SET status = 'produccion' WHERE id = ?",
        [rid],
    )

    return {"status": "produccion", "message": "Produccion reanudada"}

# ══════════════════════════════════════════════════════════════════
# POST /runs/{run_id}/finish — Finish production run
# ══════════════════════════════════════════════════════════════════

@router.post("/runs/{run_id}/finish")
@handle_api_error
@catch_api_errors
def finish_run(
    run_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Finish the production run. Generates shift report data."""
    rid = str(run_id)
    run = _get_run_or_404(db, rid)

    if run.get('status') == 'finalizado':
        raise HTTPException(400, "Run ya finalizado")

    # Close any open stops
    db.execute_non_query(
        """UPDATE quality.production_stops
           SET ended_at = SYSUTCDATETIME()
           WHERE run_id = ? AND ended_at IS NULL""",
        [rid],
    )

    # Finalize
    db.execute_non_query(
        """UPDATE quality.production_runs
           SET status = 'finalizado',
               finished_at = SYSUTCDATETIME(),
               is_active = 0
           WHERE id = ?""",
        [rid],
    )

    # Get shift report
    report = db.execute_query(
        "SELECT * FROM quality.v_shift_report WHERE run_id = ?",
        [rid],
    )

    return {
        "status": "finalizado",
        "report": report[0] if report else None,
        "message": "Produccion finalizada",
    }

# ══════════════════════════════════════════════════════════════════
# GET /runs/{run_id}/status — Current run status
# ══════════════════════════════════════════════════════════════════

@router.get("/runs/{run_id}/status")
@handle_api_error
@catch_api_errors
def get_run_status(
    run_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Get detailed status of a production run."""
    rid = str(run_id)
    rows = db.execute_query(
        "SELECT * FROM quality.v_production_run_status WHERE run_id = ?",
        [rid],
    )
    if not rows:
        raise HTTPException(404, "Run no encontrado")

    run_data = rows[0]

    # Get stops
    stops = db.execute_query(
        """SELECT id, stop_code, stop_reason, stop_type, started_at, ended_at, duration_minutes
           FROM quality.production_stops WHERE run_id = ?
           AND {rls_sql}
           ORDER BY started_at DESC""".format(rls_sql=rls_sql),
        [rid] + rls_params,
    )

    run_data['stops'] = stops
    return run_data

# ══════════════════════════════════════════════════════════════════
# GET /runs/{run_id}/controls — All controls done in this run
# ══════════════════════════════════════════════════════════════════

@router.get("/runs/{run_id}/controls")
@handle_api_error
@catch_api_errors
def get_run_controls(
    run_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "cm.")
    f"""Get all controls (measurements) done during this run."""
    rid = str(run_id)
    run = _get_run_or_404(db, rid)

    controls = db.execute_query(
        """SELECT cm.id, cm.plan_item_id, cpi.characteristic, cpi.specification,
                  cm.stroke_number, cm.sample_number, cm.measured_value,
                  cm.result, cm.source, cm.measured_at, cm.visual_notes AS notes
           FROM quality.control_measurements cm
           LEFT JOIN quality.control_plan_items cpi ON cpi.cpi_id = cm.plan_item_id
           WHERE cm.of_id = ? AND cm.measured_at >= ?
           AND {rls_sql}
           ORDER BY cm.measured_at DESC""".format(rls_sql=rls_sql),
        [run.get('of_id'), run.get('started_at')] + rls_params,
    )

    return {"controls": controls, "total": len(controls)}

# ══════════════════════════════════════════════════════════════════
# GET /active-runs — All currently active production runs
# ══════════════════════════════════════════════════════════════════

@router.get("/active-runs")
@handle_api_error
@catch_api_errors
def get_active_runs(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "")
    f"""Get all currently active production runs."""
    rows = db.execute_query(
        """SELECT * FROM quality.v_production_run_status
           WHERE run_id IN (
               SELECT id FROM quality.production_runs WHERE is_active = 1 AND status != 'finalizado'
           )
           AND {rls_sql}
           ORDER BY started_at DESC""".format(rls_sql=rls_sql),
        rls_params,
    )
    return {"runs": rows, "total": len(rows)}

# ══════════════════════════════════════════════════════════════════
# GET /shift-report/{run_id} — Auto-generated shift report
# ══════════════════════════════════════════════════════════════════

@router.get("/shift-report/{run_id}")
@handle_api_error
@catch_api_errors
def get_shift_report(
    run_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(user, "cm.")
    f"""Get auto-generated shift report for a run."""
    rid = str(run_id)

    report = db.execute_query(
        "SELECT * FROM quality.v_shift_report WHERE run_id = ?",
        [rid],
    )
    if not report:
        raise HTTPException(404, "Run no encontrado")

    # Get stops detail
    stops_rls_sql, stops_rls_params = rls_company_filter(user, "")
    stops = db.execute_query(
        """SELECT stop_code, stop_reason, stop_type, started_at, ended_at, duration_minutes
           FROM quality.production_stops WHERE run_id = ?
           AND {rls_sql}
           ORDER BY started_at""".format(rls_sql=stops_rls_sql),
        [rid] + stops_rls_params,
    )

    # Get controls timeline
    run = _get_run_or_404(db, rid)
    controls = db.execute_query(
        """SELECT cm.plan_item_id, cpi.characteristic, cm.stroke_number,
                  cm.measured_value, cm.result, cm.source, cm.measured_at
           FROM quality.control_measurements cm
           LEFT JOIN quality.control_plan_items cpi ON cpi.cpi_id = cm.plan_item_id
           WHERE cm.of_id = ? AND cm.measured_at >= ?
           AND {rls_sql}
           ORDER BY cm.measured_at""".format(rls_sql=rls_sql),
        [run.get('of_id'), run.get('started_at')] + rls_params,
    )

    result = report[0]
    result['stops_detail'] = stops
    result['controls_timeline'] = controls
    return result

# ── Helpers ───────────────────────────────────────────────────────

@catch_api_errors
def _get_run_or_404(db: Database, run_id: str) -> dict:
    """Get a production run or raise 404."""
    rows = db.execute_query(
        """SELECT id, company_id, of_id, die_id, machine_id, control_plan_id,
                  status, pieces_good, pieces_reject,
                  current_operator_id, shift,
                  started_at, finalized_at, is_active
           FROM quality.production_runs WHERE id = ?""",
        [run_id],
    )
    if not rows:
        raise HTTPException(404, f"Run {run_id} no encontrado")
    return rows[0]

@catch_api_errors
def _calculate_next_control_stroke(db: Database, run: dict, current_strokes: int) -> int:
    """Calculate the next stroke at which a control is due, based on control plan frequency."""
    default_interval = 100  # Every 100 strokes by default

    if run.get('control_plan_id'):
        freq_row = db.execute_query(
            """SELECT TOP 1 cpi.control_frequency
               FROM quality.control_plan_items cpi
               INNER JOIN quality.control_plan_headers cph ON cph.cp_id = cpi.cp_id
               INNER JOIN quality.control_plans cp ON cp.id = cph.control_plan_id
               WHERE cp.id = ? AND cpi.control_frequency IS NOT NULL AND cpi.control_frequency != ''
               ORDER BY cpi.cpi_id""",
            [str(run.get('control_plan_id'))],
        )
        if freq_row:
            freq_str = str(freq_row[0].get('control_frequency', ''))
            # Try to parse numeric frequency (e.g. "100", "50 golpes")
            import re
            nums = re.findall(r'\d+', freq_str)
            if nums:
                default_interval = int(nums[0])

    # Next control at the next interval boundary
    return current_strokes + default_interval
