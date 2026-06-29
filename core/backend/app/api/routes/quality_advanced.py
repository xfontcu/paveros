"""Rutas API para Quality SPC/FMEA/8D Module - PaverBD
FMEA, Control Plans, SPC Charts, 8D Problem Reports, CAPA.
Basado en schema quality (tablas avanzadas)."""
from app.security.sql_safety import SafeQuery, WhereBuilder
import logging
from datetime import datetime
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, Query
from app.api.error_handler_fixed import catch_api_errors
from app.database import db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.schemas.quality import (
    FmeaHeaderCreate, FmeaHeaderUpdate, FmeaItemCreate, FmeaItemUpdate,
    ControlPlanHeaderCreate, ControlPlanItemCreate,
    SpcChartCreate, SpcReadingCreate,
    Report8DCreate, Report8DStepUpdate,
    CapaCreate, CapaUpdate,
    MsaStudyCreate, MsaStudyResultsUpdate,
    PpapCreate, PpapElementValue,
    CapabilityStudyCreate, CapabilityStudyResultsUpdate,
)

logger = logging.getLogger(__name__)

router = APIRouter()


# ═══════════════════════════════════════════════════════════════════════════
#  FMEA
# ═══════════════════════════════════════════════════════════════════════════

@router.get("/quality/fmea")
@catch_api_errors
async def list_fmeas(
    company_id: int = Query(20),
    status: str = Query(None),
    fmea_type: str = Query(None),
    user: dict = Depends(get_current_user),
):
    """Listar cabeceras FMEA con filtros opcionales."""
    builder = WhereBuilder()
    builder.add_required("company_id = :co", co=user['company_id'])
    if status:
        builder.add_optional("status = :st", status, st=status)
    if fmea_type:
        builder.add_optional("fmea_type = :ft", fmea_type, ft=fmea_type)

    rows = SafeQuery(
        """SELECT fmea_id AS id, company_id, fmea_code, fmea_type, title, product_id, die_id,
                   process_name, team_leader_id, revision, status,
                   created_at, updated_at
            FROM quality.fmea_headers WHERE {builder} ORDER BY created_at DESC""",
        builder=builder
    ).fetch()
    return rows or []


@router.get("/quality/fmea/risk-summary")
@catch_api_errors
async def fmea_risk_summary(company_id: int = Query(20), user: dict = Depends(get_current_user)):
    """Resumen de riesgo FMEA desde vista v_fmea_risk_summary.

    NOTA: la vista v_fmea_risk_summary NO expone company_id (P6); no se aplica
    filtro RLS aquí. El resumen es agregado a nivel de cabecera FMEA.
    """
    rows = SafeQuery(
        "SELECT * FROM quality.v_fmea_risk_summary ORDER BY max_rpn DESC"
    ).fetch()
    return rows or []


@router.get("/quality/fmea/{fmea_id}")
@catch_api_errors
async def get_fmea(fmea_id: str, user: dict = Depends(get_current_user)):
    """Obtener cabecera FMEA + items."""
    # fmea_id is INT in DB — reject non-integer path params immediately (B-fix)
    try:
        fmea_id_int = int(fmea_id)
    except (ValueError, TypeError):
        raise HTTPException(status_code=404, detail="FMEA no encontrado")
    try:
        header = SafeQuery(
            """SELECT fmea_id AS id, company_id, fmea_code, fmea_type, title, product_id, die_id,
                      process_name, team_leader_id, revision, status,
                      created_at, updated_at
               FROM quality.fmea_headers WHERE fmea_id = :id AND company_id = :co""",
            id=fmea_id_int,
            co=user['company_id']
        ).fetch()
    except Exception:
        raise HTTPException(status_code=404, detail="FMEA no encontrado")
    if not header:
        raise HTTPException(status_code=404, detail="FMEA no encontrado")
    items = db.execute_query(
        """SELECT item_id AS id, fmea_id, item_number, process_step,
                  function_requirement, failure_mode, failure_effect, failure_cause,
                  severity, occurrence, detection, rpn, ap_level,
                  current_controls_prevention, current_controls_detection,
                  recommended_action, responsible_id, target_date,
                  action_taken, new_severity, new_occurrence, new_detection, new_rpn,
                  action_completed_at, created_at, modified_at
           FROM quality.fmea_items WHERE fmea_id = ? ORDER BY item_number""",
        [fmea_id_int],
    )
    result = header[0]
    result["items"] = items or []
    return result


@router.post("/quality/fmea")
@catch_api_errors
async def create_fmea(data: FmeaHeaderCreate, user: dict = Depends(require_permission(2))):
    """Crear cabecera FMEA."""
    sql = """
        DECLARE @tmp TABLE (id INT);
        INSERT INTO quality.fmea_headers
            (company_id, fmea_type, title, product_id, die_id, process_name,
             team_leader_id, revision, status, created_at, updated_at)
        OUTPUT INSERTED.fmea_id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, 1, 'draft', GETUTCDATE(), GETUTCDATE())
                SELECT id FROM @tmp;
    """
    params = [
        user["company_id"], data.fmea_type, data.title, data.product_id,
        data.die_id, data.process_name, data.team_leader_id,
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear FMEA")
    return {"id": result[0]["id"], "message": "FMEA creado"}


@router.put("/quality/fmea/{fmea_id}")
@catch_api_errors
async def update_fmea(fmea_id: str, data: FmeaHeaderUpdate, user: dict = Depends(require_permission(2))):
    """Actualizar cabecera FMEA."""
    # Whitelist de campos permitidos para actualizar
    ALLOWED_FIELDS = {'fmea_type', 'title', 'product_id', 'die_id', 'process_name', 'responsible_id', 'notes', 'status'}

    updates = {k: v for k, v in data.dict(exclude_none=True).items() if k in ALLOWED_FIELDS}
    if not updates:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")

    # Construir SET clause con placeholders
    set_parts = [f"{k} = ?" for k in updates.keys()]
    set_parts.append("updated_at = GETDATE()")
    set_clause = ", ".join(set_parts)

    # Parámetros: valores del update + fmea_id + company_id
    params = list(updates.values()) + [fmea_id, user['company_id']]

    affected = SafeQuery(
        f"UPDATE quality.fmea_headers SET {set_clause} WHERE fmea_id = ? AND company_id = ?",
        params
    ).execute_non_query()

    if affected == 0:
        raise HTTPException(status_code=404, detail="FMEA no encontrado")
    return {"message": "FMEA actualizado"}


@router.post("/quality/fmea/{fmea_id}/items")
@catch_api_errors
async def add_fmea_item(fmea_id: str, data: FmeaItemCreate, user: dict = Depends(require_permission(2))):
    """Agregar item a FMEA."""
    # Verificar que existe la cabecera (con RLS)
    header = SafeQuery(
        "SELECT fmea_id FROM quality.fmea_headers WHERE fmea_id = :id AND company_id = :co",
        id=fmea_id,
        co=user['company_id']
    ).fetch()
    if not header:
        raise HTTPException(status_code=404, detail="FMEA no encontrado")

    rpn = data.severity * data.occurrence * data.detection

    sql = """
        DECLARE @tmp TABLE (id INT);
        INSERT INTO quality.fmea_items
            (fmea_id, process_step, failure_mode, failure_effect,
             failure_cause, severity, occurrence, detection, rpn,
             current_controls_prevention, current_controls_detection,
             recommended_action, responsible_id, target_date, created_at, updated_at)
        OUTPUT INSERTED.item_id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, GETUTCDATE(), GETUTCDATE())
                SELECT id FROM @tmp;
    """
    params = [
        fmea_id, data.process_step, data.failure_mode,
        data.failure_effect, data.failure_cause,
        data.severity, data.occurrence, data.detection, rpn,
        data.current_controls_prevention, data.current_controls_detection,
        data.recommended_action, data.responsible_id, data.target_date,
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear item FMEA")
    return {"id": result[0]["id"], "rpn": rpn, "message": "Item FMEA creado"}


@router.put("/quality/fmea/items/{item_id}")
@catch_api_errors
async def update_fmea_item(item_id: str, data: FmeaItemUpdate, user: dict = Depends(require_permission(2))):
    """Actualizar item FMEA."""
    updates = data.dict(exclude_none=True)
    if not updates:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")

    # Recalcular RPN si cambian S/O/D
    if any(k in updates for k in ("severity", "occurrence", "detection")):
        current = db.execute_query(
            "SELECT severity, occurrence, detection FROM quality.fmea_items WHERE item_id = ?",
            [item_id],
        )
        if not current:
            raise HTTPException(status_code=404, detail="Item FMEA no encontrado")
        s = updates.get("severity", current[0]["severity"])
        o = updates.get("occurrence", current[0]["occurrence"])
        d = updates.get("detection", current[0]["detection"])
        updates["rpn"] = s * o * d

    # Recalcular new_rpn si cambian new_S/O/D
    if any(k in updates for k in ("new_severity", "new_occurrence", "new_detection")):
        current = db.execute_query(
            "SELECT new_severity, new_occurrence, new_detection FROM quality.fmea_items WHERE item_id = ?",
            [item_id],
        )
        if current:
            ns = updates.get("new_severity", current[0].get("new_severity"))
            no_ = updates.get("new_occurrence", current[0].get("new_occurrence"))
            nd = updates.get("new_detection", current[0].get("new_detection"))
            if ns and no_ and nd:
                updates["new_rpn"] = ns * no_ * nd

    # Whitelist de campos permitidos
    ALLOWED_FIELDS = {'process_step', 'failure_mode', 'failure_effect', 'failure_cause',
                      'severity', 'occurrence', 'detection', 'rpn', 'current_controls_prevention', 'current_controls_detection',
                      'recommended_action', 'responsible_id', 'target_date',
                      'action_taken', 'new_severity', 'new_occurrence', 'new_detection', 'new_rpn'}

    updates_safe = {k: v for k, v in updates.items() if k in ALLOWED_FIELDS}

    # Construir SET clause
    set_parts = [f"fi.{k} = ?" for k in updates_safe.keys()]
    set_parts.append("fi.updated_at = GETDATE()")
    set_clause = ", ".join(set_parts)

    # Parámetros: valores + item_id + company_id
    params = list(updates_safe.values()) + [item_id, user['company_id']]

    affected = SafeQuery(
        f"""UPDATE fi SET {set_clause}
            FROM quality.fmea_items fi
            JOIN quality.fmea_headers h ON h.fmea_id = fi.fmea_id
            WHERE fi.item_id = ? AND h.company_id = ?""",
        params
    ).execute_non_query()
    if affected == 0:
        raise HTTPException(status_code=404, detail="Item FMEA no encontrado")
    return {"message": "Item FMEA actualizado", "rpn": updates.get("rpn")}


# ═══════════════════════════════════════════════════════════════════════════
#  CONTROL PLANS
# ═══════════════════════════════════════════════════════════════════════════

@router.get("/quality/control-plans-advanced")
@catch_api_errors
async def list_control_plans(
    company_id: int = Query(20),
    status: str = Query(None),
    plan_type: str = Query(None),
    user: dict = Depends(get_current_user),
):
    """Listar planes de control avanzados."""
    builder = WhereBuilder()
    builder.add_required("company_id = :co", co=user['company_id'])
    if status:
        builder.add_optional("status = :st", status, st=status)
    if plan_type:
        builder.add_optional("cp_type = :pt", plan_type, pt=plan_type)

    rows = SafeQuery(
        """SELECT cp_id AS id, company_id, cp_code, title, cp_type, product_id, die_id,
                   fmea_id, revision, status, created_at
            FROM quality.control_plan_headers WHERE {builder} ORDER BY created_at DESC""",
        builder=builder
    ).fetch()
    return rows or []


@router.post("/quality/control-plans-advanced")
@catch_api_errors
async def create_control_plan(data: ControlPlanHeaderCreate, user: dict = Depends(require_permission(2))):
    """Crear cabecera de plan de control."""
    sql = """
        DECLARE @tmp TABLE (id INT);
        INSERT INTO quality.control_plan_headers
            (company_id, title, plan_type, product_id, die_id, fmea_id, notes, revision, status, created_at, updated_at)
        OUTPUT INSERTED.cph_id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, 1, 'draft', GETUTCDATE(), GETUTCDATE())
                SELECT id FROM @tmp;
    """
    params = [
        user["company_id"], data.title, data.plan_type, data.product_id,
        data.die_id, data.fmea_id, data.notes,
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear plan de control")
    return {"id": result[0]["id"], "message": "Plan de control creado"}


@router.post("/quality/control-plans-advanced/{cp_id}/items")
@catch_api_errors
async def add_control_plan_item(cp_id: str, data: ControlPlanItemCreate, user: dict = Depends(require_permission(2))):
    """Agregar item a plan de control."""
    header = SafeQuery(
        "SELECT cph_id FROM quality.control_plan_headers WHERE cph_id = :id AND company_id = :co",
        id=cp_id,
        co=user['company_id']
    ).fetch()
    if not header:
        raise HTTPException(status_code=404, detail="Plan de control no encontrado")

    sql = """
        DECLARE @tmp TABLE (id INT);
        INSERT INTO quality.control_plan_items
            (control_plan_id, process_step, characteristic_name, characteristic_type,
             specification, nominal_value, upper_limit, lower_limit,
             measurement_method, sample_size, sample_frequency, reaction_plan, created_at, updated_at)
        OUTPUT INSERTED.cpi_id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, GETUTCDATE(), GETUTCDATE())
                SELECT id FROM @tmp;
    """
    params = [
        cp_id, data.process_step, data.characteristic_name, data.characteristic_type,
        data.specification, data.nominal_value, data.upper_limit, data.lower_limit,
        data.measurement_method, data.sample_size, data.sample_frequency,
        data.reaction_plan,
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear item de plan de control")
    return {"id": result[0]["id"], "message": "Item de plan de control creado"}


# ═══════════════════════════════════════════════════════════════════════════
#  SPC
# ═══════════════════════════════════════════════════════════════════════════

@router.get("/quality/spc/charts")
@catch_api_errors
async def list_spc_charts(
    company_id: int = Query(20),
    chart_type: str = Query(None),
    is_active: bool = Query(True),
    user: dict = Depends(get_current_user),
):
    """Listar gráficos SPC."""
    builder = WhereBuilder()
    builder.add_required("company_id = :co", co=user['company_id'])
    if chart_type:
        builder.add_optional("chart_type = :ct", chart_type, ct=chart_type)
    if is_active is not None:
        builder.add_optional("is_active = :ia", is_active, ia=1 if is_active else 0)

    rows = SafeQuery(
        """SELECT chart_id AS id, company_id, chart_code AS chart_name, chart_type, characteristic_name,
                   die_id, product_id,
                   target_value AS nominal_value, usl AS upper_spec_limit, lsl AS lower_spec_limit,
                   ucl, lcl, center_line, subgroup_size AS sample_size,
                   is_active, created_at
            FROM quality.spc_charts WHERE {builder} ORDER BY created_at DESC""",
        builder=builder
    ).fetch()
    return rows or []


@router.post("/quality/spc/charts")
@catch_api_errors
async def create_spc_chart(data: SpcChartCreate, user: dict = Depends(require_permission(2))):
    """Crear gráfico SPC."""
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO quality.spc_charts
            (company_id, chart_code, chart_type, characteristic_name,
             die_id, product_id,
             target_value, usl, lsl,
             ucl, lcl, center_line, subgroup_size)
        OUTPUT INSERTED.chart_id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        user["company_id"], data.chart_name, data.chart_type, data.characteristic_name,
        data.die_id, data.product_id,
        data.nominal_value, data.upper_spec_limit, data.lower_spec_limit,
        data.ucl, data.lcl, data.center_line, data.sample_size,
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear gráfico SPC")
    return {"id": result[0]["id"], "message": "Gráfico SPC creado"}


@router.get("/quality/spc/status")
@catch_api_errors
async def spc_status(company_id: int = Query(20), user: dict = Depends(get_current_user)):
    """Estado general SPC desde vista v_spc_status.

    NOTA: v_spc_status NO expone company_id (P6); no se aplica filtro RLS.
    """
    rows = SafeQuery(
        "SELECT * FROM quality.v_spc_status"
    ).fetch()
    return rows or []


@router.get("/quality/spc/charts/{chart_id}/readings")
@catch_api_errors
async def list_spc_readings(
    chart_id: str,
    limit: int = Query(100, ge=1, le=1000),
    user: dict = Depends(get_current_user),
):
    """Listar lecturas SPC de un gráfico."""
    # chart_id is INT in DB — reject non-integer path params immediately (B-fix)
    try:
        chart_id_int = int(chart_id)
    except (ValueError, TypeError):
        raise HTTPException(status_code=404, detail="Gráfico SPC no encontrado")
    try:
        chart = SafeQuery(
            "SELECT chart_id FROM quality.spc_charts WHERE chart_id = :id AND company_id = :co",
            id=chart_id_int,
            co=user['company_id']
        ).fetch()
    except Exception:
        raise HTTPException(status_code=404, detail="Gráfico SPC no encontrado")
    if not chart:
        raise HTTPException(status_code=404, detail="Gráfico SPC no encontrado")

    try:
        rows = db.execute_query(
            """SELECT TOP (?) reading_id AS id, chart_id, reading_values AS values_json,
                      subgroup_mean AS mean_value, subgroup_range AS range_value,
                      subgroup_stddev AS std_dev,
                      operator_id, notes, is_out_of_control,
                      measured_at AS reading_timestamp
               FROM quality.spc_readings
               WHERE chart_id = ? ORDER BY measured_at DESC""",
            [limit, chart_id_int],
        )
    except Exception:
        raise HTTPException(status_code=500, detail="Error al obtener lecturas SPC")
    return rows or []


@router.post("/quality/spc/charts/{chart_id}/readings")
@catch_api_errors
async def add_spc_reading(chart_id: str, data: SpcReadingCreate, user: dict = Depends(require_permission(2))):
    """Agregar lectura SPC (array de valores)."""
    chart = SafeQuery(
        "SELECT chart_id, subgroup_size FROM quality.spc_charts WHERE chart_id = :id AND company_id = :co",
        id=chart_id,
        co=user['company_id']
    ).fetch()
    if not chart:
        raise HTTPException(status_code=404, detail="Gráfico SPC no encontrado")

    # Calcular estadísticos del subgrupo
    values = data.values
    n = len(values)
    mean_val = sum(values) / n
    range_val = max(values) - min(values)
    std_val = (sum((x - mean_val) ** 2 for x in values) / max(n - 1, 1)) ** 0.5

    # Serializar valores como string CSV
    values_str = ",".join(str(v) for v in values)

    sql = """
        DECLARE @tmp TABLE (id INT);
        INSERT INTO quality.spc_readings
            (chart_id, values_json, sample_size, mean_value, range_value,
             std_dev, operator_id, notes, is_out_of_control, reading_timestamp, created_at, updated_at)
        OUTPUT INSERTED.reading_id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, GETUTCDATE(), GETUTCDATE(), GETUTCDATE())
                SELECT id FROM @tmp;
    """
    params = [
        chart_id, values_str, n, mean_val, range_val,
        std_val, data.operator_id, data.notes,
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al registrar lectura SPC")
    return {
        "id": result[0]["id"],
        "mean": round(mean_val, 6),
        "range": round(range_val, 6),
        "std_dev": round(std_val, 6),
        "sample_size": n,
        "message": "Lectura SPC registrada",
    }


@router.get("/quality/spc/charts/{chart_id}/capability")
@catch_api_errors
async def get_spc_capability(chart_id: str, user: dict = Depends(get_current_user)):
    """Obtener último cálculo de capacidad SPC."""
    # chart_id is INT in DB — reject non-integer path params immediately (B-fix)
    try:
        chart_id_int = int(chart_id)
    except (ValueError, TypeError):
        raise HTTPException(status_code=404, detail="No hay datos de capacidad para este gráfico")
    try:
        rows = SafeQuery(
            """SELECT TOP 1 sc.capability_id, sc.chart_id, sc.cp, sc.cpk, sc.pp, sc.ppk,
                      sc.ppm_total, sc.sigma_level,
                      sc.capability_status, sc.sample_count, sc.calculated_at
               FROM quality.spc_capability sc
               JOIN quality.spc_charts c ON c.chart_id = sc.chart_id
               WHERE sc.chart_id = :id AND c.company_id = :co
               ORDER BY sc.calculated_at DESC""",
            id=chart_id_int,
            co=user['company_id']
        ).fetch()
    except Exception:
        raise HTTPException(status_code=404, detail="No hay datos de capacidad para este gráfico")
    if not rows:
        raise HTTPException(status_code=404, detail="No hay datos de capacidad para este gráfico")
    return rows[0]


# ═══════════════════════════════════════════════════════════════════════════
#  8D PROBLEM REPORTS
# ═══════════════════════════════════════════════════════════════════════════

@router.get("/quality/8d")
@catch_api_errors
async def list_8d_reports(
    company_id: int = Query(20),
    status: str = Query(None),
    severity: str = Query(None),
    user: dict = Depends(get_current_user),
):
    """Listar reportes 8D desde vista dashboard."""
    builder = WhereBuilder()
    builder.add_required("company_id = :co", co=user['company_id'])
    if status:
        builder.add_optional("status = :st", status, st=status)
    if severity:
        builder.add_optional("severity = :sv", severity, sv=severity)

    rows = SafeQuery(
        "SELECT * FROM quality.v_8d_dashboard WHERE {builder} ORDER BY created_at DESC",
        builder=builder
    ).fetch()
    return rows or []


@router.get("/quality/8d/{report_id}")
@catch_api_errors
async def get_8d_report(report_id: str, user: dict = Depends(get_current_user)):
    """Obtener reporte 8D completo."""
    # report_id is INT in DB — reject non-integer path params immediately (B-fix)
    try:
        report_id_int = int(report_id)
    except (ValueError, TypeError):
        raise HTTPException(status_code=404, detail="Reporte 8D no encontrado")
    try:
        rows = SafeQuery(
            """SELECT report_id, company_id, title,
                      d0_awareness AS problem_description,
                      priority AS severity, source,
                      product_id, die_id, customer_id,
                      d1_team_leader_id AS responsible_id,
                      current_step,
                      d1_team_members AS d1_team,
                      d2_description AS d2_problem_description,
                      d3_containment AS d3_containment_action,
                      d4_root_cause,
                      d5_corrective AS d5_corrective_action,
                      d6_implementation,
                      d7_prevention AS d7_preventive_action,
                      d8_recognition AS d8_closure_notes,
                      d8_closed_at AS closed_at,
                      created_at, updated_at
               FROM quality.problem_reports_8d WHERE report_id = :id AND company_id = :co""",
            id=report_id_int,
            co=user['company_id']
        ).fetch()
    except Exception:
        raise HTTPException(status_code=404, detail="Reporte 8D no encontrado")
    if not rows:
        raise HTTPException(status_code=404, detail="Reporte 8D no encontrado")
    return rows[0]


@router.post("/quality/8d")
@catch_api_errors
async def create_8d_report(data: Report8DCreate, user: dict = Depends(require_permission(2))):
    """Crear reporte 8D."""
    # B4 fix: real columns only — d0_awareness (not problem_description), priority (not severity),
    # removed phantoms manufacturing_order_id/responsible_id/current_step/status/closed_at.
    sql = """
        DECLARE @tmp TABLE (id INT);
        INSERT INTO quality.problem_reports_8d
            (company_id, title, d0_awareness, priority, source,
             product_id, die_id, customer_id, created_at, updated_at)
        OUTPUT INSERTED.report_id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, GETUTCDATE(), GETUTCDATE())
                SELECT id FROM @tmp;
    """
    params = [
        user["company_id"], data.title, data.problem_description,
        data.severity, data.source,
        data.product_id, data.die_id, data.customer_id,
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear reporte 8D")
    return {"id": result[0]["id"], "message": "Reporte 8D creado"}


@router.put("/quality/8d/{report_id}/step")
@catch_api_errors
async def advance_8d_step(report_id: str, data: Report8DStepUpdate, user: dict = Depends(require_permission(2))):
    """Avanzar al siguiente paso D del reporte 8D."""
    # B4 fix: no 'status' column in problem_reports_8d; use d8_closed_at IS NOT NULL as closed indicator
    current = SafeQuery(
        "SELECT report_id, current_step, d8_closed_at FROM quality.problem_reports_8d WHERE report_id = :id AND company_id = :co",
        id=report_id,
        co=user['company_id']
    ).fetch()

    if not current:
        raise HTTPException(status_code=404, detail="Reporte 8D no encontrado")

    if current[0].get("d8_closed_at") is not None:
        raise HTTPException(status_code=400, detail="Reporte 8D ya cerrado")

    # Construir SET clause
    set_parts = ["current_step = ?", "updated_at = GETDATE()"]
    params = [data.step]

    # B4 fix: use real DB column names (verified against live schema).
    # d1→d1_team_members, d2→d2_description, d3→d3_containment,
    # d5→d5_corrective, d7→d7_prevention, d8→d8_recognition.
    # D8 closure: d8_closed_at (not closed_at, no status column in 8D table).
    # WHERE uses real PK report_id (not id).
    d_fields = {
        1: ("d1_team_members", data.d1_team),
        2: ("d2_description", data.d2_problem_description),
        3: ("d3_containment", data.d3_containment_action),
        4: ("d4_root_cause", data.d4_root_cause),
        5: ("d5_corrective", data.d5_corrective_action),
        6: ("d6_implementation", data.d6_implementation),
        7: ("d7_prevention", data.d7_preventive_action),
        8: ("d8_recognition", data.d8_closure_notes),
    }

    field_name, field_value = d_fields.get(data.step, (None, None))
    if field_name and field_value is not None:
        set_parts.append(f"{field_name} = ?")
        params.append(field_value)

    # Si se completa D8, registrar cierre (no hay columna status en problem_reports_8d)
    if data.step == 8 and data.d8_closure_notes:
        set_parts.append("d8_closed_at = GETDATE()")

    params.extend([report_id, user['company_id']])
    set_clause = ", ".join(set_parts)

    affected = SafeQuery(
        f"UPDATE quality.problem_reports_8d SET {set_clause} WHERE report_id = ? AND company_id = ?",
        params
    ).execute_non_query()
    if affected == 0:
        raise HTTPException(status_code=404, detail="Reporte 8D no encontrado")
    return {"message": f"Reporte 8D avanzado a D{data.step}"}


# ═══════════════════════════════════════════════════════════════════════════
#  CAPA (Corrective & Preventive Actions)
# ═══════════════════════════════════════════════════════════════════════════

@router.get("/quality/capa")
@catch_api_errors
async def list_capa(
    company_id: int = Query(20),
    status: str = Query(None),
    capa_type: str = Query(None),
    priority: str = Query(None),
    user: dict = Depends(get_current_user),
):
    """Listar acciones correctivas/preventivas."""
    builder = WhereBuilder()
    builder.add_required("company_id = :co", co=user['company_id'])
    if status:
        builder.add_optional("status = :st", status, st=status)
    if capa_type:
        builder.add_optional("capa_type = :ct", capa_type, ct=capa_type)
    # priority column does not exist in quality.corrective_actions; filter skipped

    rows = SafeQuery(
        """SELECT capa_id AS id, company_id, capa_type, title, description,
                   source_type, source_id, responsible_id,
                   target_date AS due_date, NULL AS priority,
                   status, root_cause, action_plan,
                   effectiveness_check AS verification_result,
                   completed_date AS closed_at, NULL AS closed_by,
                   created_at, updated_at
            FROM quality.corrective_actions WHERE {builder} ORDER BY created_at DESC""",
        builder=builder
    ).fetch()
    return rows or []


@router.post("/quality/capa")
@catch_api_errors
async def create_capa(data: CapaCreate, user: dict = Depends(require_permission(2))):
    """Crear acción correctiva/preventiva."""
    # B4 fix: due_date->target_date (real column), removed phantom priority column
    sql = """
        DECLARE @tmp TABLE (id INT);
        INSERT INTO quality.corrective_actions
            (company_id, capa_type, title, description, source_type, source_id,
             responsible_id, target_date, status)
        OUTPUT INSERTED.capa_id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'open')
                SELECT id FROM @tmp;
    """
    params = [
        user["company_id"], data.capa_type, data.title, data.description,
        data.source_type, data.source_id, data.responsible_id,
        data.due_date,
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear CAPA")
    return {"id": result[0]["id"], "message": "CAPA creada"}


@router.put("/quality/capa/{capa_id}")
@catch_api_errors
async def update_capa(capa_id: str, data: CapaUpdate, user: dict = Depends(require_permission(2))):
    """Actualizar estado/contenido de CAPA."""
    # B4 fix: removed phantoms (verification_result, closed_by, priority, due_date),
    # added real columns (target_date, completed_date, effectiveness_date, is_effective, responsible_id).
    # 'effectiveness_check' maps directly. WHERE uses real PK capa_id.
    ALLOWED_FIELDS = {'title', 'description', 'status', 'root_cause', 'action_plan',
                      'effectiveness_check', 'target_date', 'completed_date',
                      'effectiveness_date', 'is_effective', 'responsible_id'}

    updates = {k: v for k, v in data.dict(exclude_none=True).items() if k in ALLOWED_FIELDS}
    if not updates:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")

    # Construir SET clause
    set_parts = [f"{k} = ?" for k in updates.keys()]
    set_parts.append("updated_at = GETDATE()")
    set_clause = ", ".join(set_parts)

    params = list(updates.values()) + [capa_id, user['company_id']]

    affected = SafeQuery(
        f"UPDATE quality.corrective_actions SET {set_clause} WHERE capa_id = ? AND company_id = ?",
        params
    ).execute_non_query()
    if affected == 0:
        raise HTTPException(status_code=404, detail="CAPA no encontrada")
    return {"message": "CAPA actualizada"}


@router.get("/quality/capa/status")
@catch_api_errors
async def capa_status(company_id: int = Query(20), user: dict = Depends(get_current_user)):
    """Resumen de estado CAPA desde vista v_capa_status."""
    rows = SafeQuery(
        "SELECT * FROM quality.v_capa_status WHERE company_id = :co",
        co=user['company_id']
    ).fetch()
    return rows or []


# ══════════════════════════════════════════════════════════════
# IATF 16949 + VDA 6.3 — MSA, PPAP, Capability Studies
# ══════════════════════════════════════════════════════════════

# ── MSA Studies (Gage R&R, Bias, Linearity, Stability) ──

@router.get("/msa-studies")
@catch_api_errors
async def msa_studies_list(
    study_type: Optional[str] = Query(None),
    verdict: Optional[str] = Query(None),
    company_id: int = Query(20),
    user: dict = Depends(get_current_user),
):
    """Lista estudios MSA (Gage R&R, Bias, Linearity, etc.)."""
    builder = WhereBuilder()
    builder.add_required("company_id = :co", co=user['company_id'])
    builder.add_required("is_active = :ia", is_active=1, ia=1)
    if study_type:
        builder.add_optional("study_type = :st", study_type, st=study_type)
    if verdict:
        builder.add_optional("verdict = :vd", verdict, vd=verdict)

    rows = SafeQuery(
        """SELECT id, company_id, study_code, study_type, study_date,
                    instrument_name, characteristic, usl, lsl,
                    num_operators, num_parts, num_trials,
                    grr_percent, repeatability_pct, reproducibility_pct,
                    part_variation_pct, ndc, bias_value, bias_percent,
                    linearity_slope, linearity_r_squared,
                    kappa_value, effectiveness_pct,
                    verdict, corrective_action, is_active, created_at, modified_at
             FROM quality.msa_studies WHERE {builder} ORDER BY study_date DESC""",
        builder=builder
    ).fetch()
    return rows


@router.post("/msa-studies", status_code=201)
@catch_api_errors
async def msa_study_create(data: MsaStudyCreate, user: dict = Depends(require_permission(2))):
    """Crear estudio MSA."""
    code = f"MSA-{datetime.now().strftime('%y%m%d%H%M')}"
    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, study_code NVARCHAR(50));
        INSERT INTO quality.msa_studies (id, company_id, study_code, study_type, study_date,
            instrument_name, characteristic, usl, lsl,
            num_operators, num_parts, num_trials, verdict)
        OUTPUT inserted.id, inserted.study_code INTO @tmp
        VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending')
                SELECT id, study_code FROM @tmp;
    """, [user["company_id"], code, data.study_type, data.study_date,
          data.instrument_name, data.characteristic, data.usl, data.lsl,
          data.num_operators, data.num_parts, data.num_trials])
    return {"created": True, "id": str(result[0]["id"]), "code": code}


@router.put("/msa-studies/{study_id}/results", status_code=200)
@catch_api_errors
async def msa_study_results(study_id: str, data: MsaStudyResultsUpdate, user: dict = Depends(require_permission(2))):
    """Registrar resultados de estudio MSA."""
    # Whitelist de campos permitidos
    ALLOWED_FIELDS = {'grr_percent', 'repeatability_pct', 'reproducibility_pct', 'part_variation_pct',
                      'ndc', 'bias_value', 'bias_percent', 'linearity_slope', 'linearity_r_squared',
                      'kappa_value', 'effectiveness_pct', 'verdict', 'corrective_action'}

    updates = {k: v for k, v in data.model_dump(exclude_none=True).items() if k in ALLOWED_FIELDS}
    if not updates:
        raise HTTPException(400, "No hay campos válidos")

    # Construir SET clause
    set_parts = [f"{k} = ?" for k in updates.keys()]
    set_parts.append("modified_at = SYSDATETIME()")
    set_clause = ", ".join(set_parts)

    params = list(updates.values()) + [study_id, user['company_id']]

    affected = SafeQuery(
        f"UPDATE quality.msa_studies SET {set_clause} WHERE id = ? AND company_id = ?", params
    ).execute_non_query()
    if not affected:
        raise HTTPException(404, "Estudio MSA no encontrado")
    return {"updated": True}


# ── PPAP Submissions ──

@router.get("/ppap")
@catch_api_errors
async def ppap_list(
    status: Optional[str] = Query(None),
    customer: Optional[str] = Query(None),
    company_id: int = Query(20),
    user: dict = Depends(get_current_user),
):
    """Lista submissions PPAP."""
    builder = WhereBuilder()
    builder.add_required("company_id = :co", co=user['company_id'])
    builder.add_required("is_active = :ia", is_active=1, ia=1)
    if status:
        builder.add_optional("status = :st", status, st=status)
    if customer:
        builder.add_optional("customer_name LIKE :cu", customer, cu=f"%{customer}%")

    rows = SafeQuery(
        """SELECT id, company_id, ppap_code, submission_level, submission_date,
                    product_name, part_number, revision, customer_name, status,
                    e01_design_records AS e01, e02_eng_change_docs AS e02,
                    e03_customer_approval AS e03, e04_dfmea AS e04,
                    e05_process_flow AS e05, e06_pfmea AS e06,
                    e07_control_plan AS e07, e08_msa_studies AS e08,
                    e09_dimensional_results AS e09, e10_material_test_results AS e10,
                    e11_initial_process_studies AS e11, e12_qualified_lab_docs AS e12,
                    e13_appearance_approval AS e13, e14_sample_parts AS e14,
                    e15_master_sample AS e15, e16_checking_aids AS e16,
                    e17_customer_specific_reqs AS e17, e18_psw AS e18,
                    customer_decision, customer_decision_date, customer_comments,
                    psw_number, psw_weight, psw_material,
                    is_active, created_at, modified_at
             FROM quality.ppap_submissions WHERE {builder} ORDER BY submission_date DESC""",
        builder=builder
    ).fetch()
    return rows


@router.post("/ppap", status_code=201)
@catch_api_errors
async def ppap_create(data: PpapCreate, user: dict = Depends(require_permission(2))):
    """Crear submission PPAP."""
    code = f"PPAP-{datetime.now().strftime('%y%m%d%H%M')}"
    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, ppap_code NVARCHAR(50));
        INSERT INTO quality.ppap_submissions (id, company_id, ppap_code, submission_level,
            submission_date, product_name, part_number, revision, customer_name, status)
        OUTPUT inserted.id, inserted.ppap_code INTO @tmp
        VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, 'in_preparation')
                SELECT id, ppap_code FROM @tmp;
    """, [user["company_id"], code, data.submission_level, data.submission_date,
          data.product_name, data.part_number, data.revision, data.customer_name])
    return {"created": True, "id": str(result[0]["id"]), "code": code}


@router.put("/ppap/{ppap_id}/elements", status_code=200)
@catch_api_errors
async def ppap_update_elements(ppap_id: str, data: PpapElementValue, user: dict = Depends(require_permission(2))):
    """Actualizar elementos PPAP (e01 a e18) y estado."""
    # Map from short field names (schema/API) to actual DB column names
    _ppap_field_col_map = {
        'e01': 'e01_design_records', 'e02': 'e02_eng_change_docs',
        'e03': 'e03_customer_approval', 'e04': 'e04_dfmea',
        'e05': 'e05_process_flow', 'e06': 'e06_pfmea',
        'e07': 'e07_control_plan', 'e08': 'e08_msa_studies',
        'e09': 'e09_dimensional_results', 'e10': 'e10_material_test_results',
        'e11': 'e11_initial_process_studies', 'e12': 'e12_qualified_lab_docs',
        'e13': 'e13_appearance_approval', 'e14': 'e14_sample_parts',
        'e15': 'e15_master_sample', 'e16': 'e16_checking_aids',
        'e17': 'e17_customer_specific_reqs', 'e18': 'e18_psw',
        'status': 'status', 'customer_decision': 'customer_decision',
        'customer_decision_date': 'customer_decision_date',
        'customer_comments': 'customer_comments',
        'psw_number': 'psw_number', 'psw_weight': 'psw_weight',
        'psw_material': 'psw_material',
    }

    updates = {k: v for k, v in data.model_dump(exclude_none=True).items() if k in _ppap_field_col_map}
    if not updates:
        raise HTTPException(400, "No hay campos válidos")

    # Construir SET clause using actual DB column names
    set_parts = [f"{_ppap_field_col_map[k]} = ?" for k in updates.keys()]
    set_parts.append("modified_at = SYSDATETIME()")
    set_clause = ", ".join(set_parts)

    params = list(updates.values()) + [ppap_id, user['company_id']]

    affected = SafeQuery(
        f"UPDATE quality.ppap_submissions SET {set_clause} WHERE id = ? AND company_id = ?", params
    ).execute_non_query()
    if not affected:
        raise HTTPException(404, "PPAP no encontrado")
    return {"updated": True}


@router.get("/ppap/{ppap_id}")
@catch_api_errors
async def ppap_detail(ppap_id: str, user: dict = Depends(get_current_user)):
    """Detalle PPAP con 18 elementos."""
    rows = SafeQuery(
        """SELECT id, company_id, ppap_code, submission_level, submission_date,
                  product_name, part_number, revision, customer_name, status,
                  e01_design_records AS e01, e02_eng_change_docs AS e02,
                  e03_customer_approval AS e03, e04_dfmea AS e04,
                  e05_process_flow AS e05, e06_pfmea AS e06,
                  e07_control_plan AS e07, e08_msa_studies AS e08,
                  e09_dimensional_results AS e09, e10_material_test_results AS e10,
                  e11_initial_process_studies AS e11, e12_qualified_lab_docs AS e12,
                  e13_appearance_approval AS e13, e14_sample_parts AS e14,
                  e15_master_sample AS e15, e16_checking_aids AS e16,
                  e17_customer_specific_reqs AS e17, e18_psw AS e18,
                  customer_decision, customer_decision_date, customer_comments,
                  psw_number, psw_weight, psw_material,
                  is_active, created_at, modified_at
           FROM quality.ppap_submissions WHERE id = :id AND company_id = :co""",
        id=ppap_id,
        co=user['company_id']
    ).fetch()
    if not rows:
        raise HTTPException(404, "PPAP no encontrado")
    return rows[0]


# ── Capability Studies (MFU/PFU) ──

@router.get("/capability-studies")
@catch_api_errors
async def capability_studies_list(
    study_type: Optional[str] = Query(None),
    verdict: Optional[str] = Query(None),
    company_id: int = Query(20),
    user: dict = Depends(get_current_user),
):
    """Lista estudios de capacidad MFU/PFU."""
    builder = WhereBuilder()
    builder.add_required("company_id = :co", co=user['company_id'])
    builder.add_required("is_active = :ia", is_active=1, ia=1)
    if study_type:
        builder.add_optional("study_type = :st", study_type, st=study_type)
    if verdict:
        builder.add_optional("verdict = :vd", verdict, vd=verdict)

    rows = SafeQuery(
        """SELECT id, company_id, study_code, study_type, study_date,
                    machine_id, process_name, characteristic, usl, lsl,
                    sample_size, min_cpk_required,
                    mean_value, std_deviation, cp, cpk, pp, ppk, cm, cmk,
                    ppm_estimated, sigma_level,
                    verdict, corrective_action, is_active, created_at, modified_at
             FROM quality.capability_studies WHERE {builder} ORDER BY study_date DESC""",
        builder=builder
    ).fetch()
    return rows


@router.post("/capability-studies", status_code=201)
@catch_api_errors
async def capability_study_create(data: CapabilityStudyCreate, user: dict = Depends(require_permission(2))):
    """Crear estudio de capacidad."""
    code = f"CS-{datetime.now().strftime('%y%m%d%H%M')}"
    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, study_code NVARCHAR(50));
        INSERT INTO quality.capability_studies (id, company_id, study_code, study_type,
            study_date, machine_id, process_name, characteristic, usl, lsl,
            sample_size, min_cpk_required, verdict)
        OUTPUT inserted.id, inserted.study_code INTO @tmp
        VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending')
                SELECT id, study_code FROM @tmp;
    """, [user["company_id"], code, data.study_type, data.study_date,
          data.machine_id, data.process_name, data.characteristic,
          data.usl, data.lsl, data.sample_size, data.min_cpk_required])
    return {"created": True, "id": str(result[0]["id"]), "code": code}


@router.put("/capability-studies/{study_id}/results", status_code=200)
@catch_api_errors
async def capability_study_results(study_id: str, data: CapabilityStudyResultsUpdate, user: dict = Depends(require_permission(2))):
    """Registrar resultados de estudio de capacidad."""
    # Whitelist de campos permitidos
    ALLOWED_FIELDS = {'mean_value', 'std_deviation', 'cp', 'cpk', 'pp', 'ppk', 'cm', 'cmk',
                      'ppm_estimated', 'sigma_level', 'verdict', 'corrective_action'}

    updates = {k: v for k, v in data.model_dump(exclude_none=True).items() if k in ALLOWED_FIELDS}
    if not updates:
        raise HTTPException(400, "No hay campos válidos")

    # Construir SET clause
    set_parts = [f"{k} = ?" for k in updates.keys()]
    set_parts.append("modified_at = SYSDATETIME()")
    set_clause = ", ".join(set_parts)

    params = list(updates.values()) + [study_id, user['company_id']]

    affected = SafeQuery(
        f"UPDATE quality.capability_studies SET {set_clause} WHERE id = ? AND company_id = ?", params
    ).execute_non_query()
    if not affected:
        raise HTTPException(404, "Estudio de capacidad no encontrado")
    return {"updated": True}


# ── Automotive Readiness Dashboard ──

@router.get("/automotive-readiness")
@catch_api_errors
async def automotive_readiness(user: dict = Depends(get_current_user)):
    """Dashboard IATF/VDA: estado PPAP, MSA, Capability."""
    # v_automotive_readiness is an aggregate view (area/completed/in_progress/issues)
    # with no company_id column — returns global IATF/VDA readiness summary
    rows = SafeQuery(
        "SELECT * FROM quality.v_automotive_readiness"
    ).fetch()
    return rows or []
