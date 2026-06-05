"""Rutas API para Quality Flags — PaverBD v27
Alertas automáticas de calidad: desvío temporal, anomalías sensor, pausas consecutivas.
Migración 23: maintenance.quality_flags + v_quality_flags_active."""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

FLAG_TYPES = frozenset({
    'time_overrun', 'time_underrun', 'cost_overrun',
    'sensor_anomaly', 'consecutive_pauses', 'mtbf_warning',
    'iluo_insufficient',       # Mig 27: operario sin ILUO suficiente para la fase
    'worker_fatigue_warning',  # Mig 28: IFC alto al hacer checkout
})
SEVERITIES = frozenset({'info', 'warning', 'critical'})


# ── Quality Flag Generation Logic ────────────────────────────────────

@catch_api_errors
def generate_quality_flags(tx, phase_id: str, operator_id: str):
    """Genera quality flags tras completar una fase.
    Se llama desde phases.py checkout con phase_completed=True.
    tx = cursor de transacción activa."""

    # 1. Obtener datos de la fase completada
    tx.execute(
        """SELECT ocp.id, ocp.phase_type_id, ocp.actual_minutes, ocp.machine_id,
                  ocp.labor_cost_eur, ocp.machine_cost_eur, ocp.consumables_cost_eur,
                  ocp.total_cost_eur, ocp.estimated_minutes,
                  pt.code AS phase_code, pt.name AS phase_name
           FROM maintenance.of_component_phases ocp
           INNER JOIN master.manufacturing_phase_types pt ON pt.id = ocp.phase_type_id
           WHERE ocp.id = ?""",
        [phase_id]
    )
    phase = tx.fetchone()
    if not phase:
        return []

    actual_min = phase[2]  # actual_minutes
    machine_id = phase[3]
    phase_type_id = phase[1]
    phase_code = phase[9]
    phase_name = phase[10]
    estimated_min = phase[8]
    total_cost = phase[7]
    flags_created = []

    # Helper: obtener company_id de la fase
    tx.execute(
        """SELECT oc.company_id FROM maintenance.of_component_phases ocp
           INNER JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
           WHERE ocp.id = ?""",
        [phase_id]
    )
    company_row = tx.fetchone()
    company_id = company_row[0] if company_row else 1

    # 2. Comparar vs MTM estándar (complejidad 'medium' por defecto)
    if actual_min:
        tx.execute(
            """SELECT standard_minutes, tolerance_pct
               FROM master.mtm_standard_times
               WHERE phase_type_id = ? AND complexity_level = 'medium'
                 AND material_category IS NULL AND is_active = 1""",
            [str(phase_type_id)]
        )
        mtm = tx.fetchone()
        if mtm:
            std_min = float(mtm[0])
            tol_pct = float(mtm[1])
            deviation_pct = ((actual_min - std_min) / std_min) * 100 if std_min > 0 else 0

            if deviation_pct > tol_pct:
                severity = 'critical' if deviation_pct > tol_pct * 2 else 'warning'
                tx.execute(
                    """INSERT INTO maintenance.quality_flags
                       (of_component_phase_id, machine_id, flag_type, severity, title, detail,
                        metric_value, metric_threshold, company_id, created_by)
                       VALUES (?, ?, 'time_overrun', ?, ?, ?, ?, ?, ?, ?)""",
                    [phase_id, str(machine_id) if machine_id else None, severity,
                     f"Tiempo excedido en {phase_name}",
                     f"Duración real: {actual_min} min vs MTM estándar: {std_min} min "
                     f"(+{deviation_pct:.1f}%, tolerancia: ±{tol_pct}%)",
                     actual_min, std_min * (1 + tol_pct / 100),
                     company_id, operator_id]
                )
                flags_created.append('time_overrun')
                logger.info("Quality flag TIME_OVERRUN: phase=%s dev=%.1f%%", phase_id, deviation_pct)

            elif deviation_pct < -tol_pct:
                tx.execute(
                    """INSERT INTO maintenance.quality_flags
                       (of_component_phase_id, machine_id, flag_type, severity, title, detail,
                        metric_value, metric_threshold, company_id, created_by)
                       VALUES (?, ?, 'time_underrun', 'info', ?, ?, ?, ?, ?, ?)""",
                    [phase_id, str(machine_id) if machine_id else None,
                     f"Tiempo inferior al estándar en {phase_name}",
                     f"Duración real: {actual_min} min vs MTM estándar: {std_min} min "
                     f"({deviation_pct:.1f}%, tolerancia: ±{tol_pct}%). Verificar calidad.",
                     actual_min, std_min * (1 - tol_pct / 100),
                     company_id, operator_id]
                )
                flags_created.append('time_underrun')
                logger.info("Quality flag TIME_UNDERRUN: phase=%s dev=%.1f%%", phase_id, deviation_pct)

    # 3. Pausas consecutivas: ≥3 checkouts con checkout_reason != 'normal' en esta fase
    tx.execute(
        """SELECT COUNT(*) FROM maintenance.phase_time_logs
           WHERE of_component_phase_id = ? AND is_active = 1
             AND checkout_reason IS NOT NULL AND checkout_reason <> 'normal'""",
        [phase_id]
    )
    _row = tx.fetchone()
    pause_count = int(_row[0]) if _row and _row[0] is not None else 0
    if pause_count >= 3:
        tx.execute(
            """INSERT INTO maintenance.quality_flags
               (of_component_phase_id, machine_id, flag_type, severity, title, detail,
                metric_value, metric_threshold, company_id, created_by)
               VALUES (?, ?, 'consecutive_pauses', 'warning', ?, ?, ?, ?, ?, ?)""",
            [phase_id, str(machine_id) if machine_id else None,
             f"Múltiples pausas en {phase_name}",
             f"{pause_count} interrupciones registradas durante la fase. "
             f"Revisar causas para identificar problemas recurrentes.",
             pause_count, 3,
             company_id, operator_id]
        )
        flags_created.append('consecutive_pauses')

    # 4. Anomalías IoT durante la ventana temporal de la fase
    if machine_id:
        tx.execute(
            """SELECT m.iot_device_id FROM master.machines m WHERE m.id = ?""",
            [str(machine_id)]
        )
        device_row = tx.fetchone()
        if device_row and device_row[0]:
            device_id = device_row[0]
            # Contar anomalías durante la fase
            tx.execute(
                """SELECT COUNT(*) FROM maintenance.iot_heartbeats h
                   WHERE h.device_id = ? AND h.is_anomaly = 1
                     AND h.heartbeat_at >= (
                         SELECT MIN(started_at) FROM maintenance.phase_time_logs
                         WHERE of_component_phase_id = ? AND is_active = 1
                     )
                     AND h.heartbeat_at <= SYSDATETIME()""",
                [device_id, phase_id]
            )
            _row = tx.fetchone()
            anomaly_count = int(_row[0]) if _row and _row[0] is not None else 0
            if anomaly_count > 0:
                tx.execute(
                    """INSERT INTO maintenance.quality_flags
                       (of_component_phase_id, machine_id, flag_type, severity, title, detail,
                        metric_value, metric_threshold, company_id, created_by)
                       VALUES (?, ?, 'sensor_anomaly', ?, ?, ?, ?, ?, ?, ?)""",
                    [phase_id, str(machine_id),
                     'critical' if anomaly_count >= 5 else 'warning',
                     f"Anomalías de sensor durante {phase_name}",
                     f"{anomaly_count} lecturas anómalas del dispositivo IoT ({device_id}) "
                     f"detectadas durante la ejecución de la fase.",
                     anomaly_count, 1,
                     company_id, operator_id]
                )
                flags_created.append('sensor_anomaly')

    # 5. ILUO gate — Migración 27
    # Si el operario no tiene calificación suficiente para este tipo de fase, flag warning.
    # No bloquea el checkout (operativo), pero queda registrado para revisión del jefe.
    if phase_type_id and operator_id:
        tx.execute(
            """SELECT iq.level, iq.required_level
               FROM rrhh.iluo_qualifications iq
               WHERE iq.staff_id = ? AND iq.phase_type_id = ? AND iq.is_active = 1""",
            [operator_id, str(phase_type_id)]
        )
        iluo_row = tx.fetchone()
        if iluo_row:
            iluo_level_map = {'I': 1, 'L': 2, 'U': 3, 'O': 4}
            actual_lvl    = iluo_level_map.get(iluo_row[0], 0)
            required_lvl  = iluo_level_map.get(iluo_row[1], 0) if iluo_row[1] else 0
            if required_lvl > 0 and actual_lvl < required_lvl:
                lvl_names = {1: 'I', 2: 'L', 3: 'U', 4: 'O'}
                tx.execute(
                    """INSERT INTO maintenance.quality_flags
                           (of_component_phase_id, flag_type, severity, title, detail,
                            metric_value, metric_threshold, company_id, created_by, is_active)
                       VALUES (?, 'iluo_insufficient', 'warning',
                               ?, ?, ?, ?, ?, ?, 1)""",
                    [phase_id,
                     f"ILUO insuficiente — {phase_name}",
                     f"Operario certificado nivel {iluo_row[0]}, se requiere {iluo_row[1]}",
                     float(actual_lvl), float(required_lvl),
                     company_id, operator_id]
                )
                flags_created.append('iluo_insufficient')

    # 6. Worker fatigue warning — Migración 28
    # Consulta IFC automático del operario. Si high/critical → flag warning.
    if operator_id:
        tx.execute(
            """SELECT auto_ifc_score, auto_risk_level, hours_7d, consecutive_days
               FROM rrhh.v_operator_fatigue_realtime
               WHERE staff_id = ?""",
            [operator_id]
        )
        fatigue_row = tx.fetchone()
        if fatigue_row and fatigue_row[1] in ('high', 'critical'):
            ifc_score = float(fatigue_row[0]) if fatigue_row[0] else 0
            risk_lvl = fatigue_row[1]
            hours_7d = float(fatigue_row[2]) if fatigue_row[2] else 0
            cons_days = int(fatigue_row[3]) if fatigue_row[3] else 0
            severity = 'critical' if risk_lvl == 'critical' else 'warning'
            tx.execute(
                """INSERT INTO maintenance.quality_flags
                       (of_component_phase_id, flag_type, severity, title, detail,
                        metric_value, metric_threshold, company_id, created_by, is_active)
                   VALUES (?, 'worker_fatigue_warning', ?,
                           ?, ?, ?, ?, ?, ?, 1)""",
                [phase_id, severity,
                 f"Fatiga operario — {phase_name}",
                 f"IFC automático: {ifc_score:.1f}/100 (nivel: {risk_lvl}). "
                 f"Horas 7d: {hours_7d:.1f}h, días consecutivos: {cons_days}.",
                 ifc_score, 50.0,  # threshold = 50 (high)
                 company_id, operator_id]
            )
            flags_created.append('worker_fatigue_warning')
            logger.info("Quality flag WORKER_FATIGUE: phase=%s score=%.1f risk=%s",
                        phase_id, ifc_score, risk_lvl)

    # 7. Cost overrun — Migración 29
    # Si la fase tiene estimated_cost_eur y el coste real supera el umbral (>15% warning, >30% critical)
    tx.execute(
        """SELECT estimated_cost_eur, total_cost_eur
           FROM maintenance.of_component_phases
           WHERE id = ? AND estimated_cost_eur IS NOT NULL AND estimated_cost_eur > 0""",
        [phase_id]
    )
    cost_row = tx.fetchone()
    if cost_row:
        est_cost = float(cost_row[0])
        act_cost = float(cost_row[1] or 0)
        if act_cost > 0 and est_cost > 0:
            cost_deviation_pct = ((act_cost - est_cost) / est_cost) * 100
            if cost_deviation_pct > 15:
                cost_severity = 'critical' if cost_deviation_pct > 30 else 'warning'
                tx.execute(
                    """INSERT INTO maintenance.quality_flags
                           (of_component_phase_id, machine_id, flag_type, severity, title, detail,
                            metric_value, metric_threshold, company_id, created_by, is_active)
                       VALUES (?, ?, 'cost_overrun', ?,
                               ?, ?, ?, ?, ?, ?, 1)""",
                    [phase_id, str(machine_id) if machine_id else None, cost_severity,
                     f"Sobrecoste en {phase_name}",
                     f"Coste real {act_cost:.2f}€ supera estimado {est_cost:.2f}€ "
                     f"en +{cost_deviation_pct:.1f}%",
                     act_cost, est_cost * 1.15,
                     company_id, operator_id]
                )
                flags_created.append('cost_overrun')
                logger.info("Quality flag COST_OVERRUN: phase=%s actual=%.2f estimated=%.2f dev=%.1f%%",
                            phase_id, act_cost, est_cost, cost_deviation_pct)

    return flags_created


# ── Endpoints ──────────────────────────────────────────────────────


@router.get("/quality-flags")
@catch_api_errors
def list_quality_flags(
    of_id: Optional[UUID] = Query(None, description="Filtrar por OF"),
    machine_id: Optional[UUID] = Query(None, description="Filtrar por máquina"),
    severity: Optional[str] = Query(None, description="info | warning | critical"),
    acknowledged: Optional[bool] = Query(None, description="Filtrar por estado acknowledge"),
    limit: int = Query(100, ge=1, le=500),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar quality flags con filtros."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = f"""
        SELECT TOP(?) flag_id, flag_type, severity, title, detail,
               metric_value, metric_threshold, is_acknowledged,
               acknowledged_by, acknowledged_at, flag_created_at,
               of_component_phase_id, phase_code, phase_name, phase_status,
               actual_minutes, of_component_id, of_id, of_number, component_def_id,
               machine_id, machine_asset_code, machine_name,
               mtm_standard_minutes, mtm_tolerance_pct
        FROM maintenance.v_quality_flags_active
        WHERE {rls_sql}
    """
    params: list = [limit] + rls_params

    if of_id:
        sql += " AND of_id = ?"
        params.append(str(of_id))
    if machine_id:
        sql += " AND machine_id = ?"
        params.append(str(machine_id))
    if severity:
        if severity not in SEVERITIES:
            raise HTTPException(422, f"severity debe ser: {', '.join(sorted(SEVERITIES))}")
        sql += " AND severity = ?"
        params.append(severity)
    if acknowledged is not None:
        sql += " AND is_acknowledged = ?"
        params.append(1 if acknowledged else 0)

    sql += " ORDER BY flag_created_at DESC"
    return db.execute_query(sql, params)


@router.get("/quality-flags/dashboard")
@catch_api_errors
def quality_flags_dashboard(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Resumen de quality flags: conteos por severidad, top fases problemáticas."""
    rls_sql, rls_params = rls_company_filter(current_user, "")

    # Conteos por severidad (no-acknowledged)
    severity_counts = db.execute_query(
        f"""SELECT severity, COUNT(*) AS count
           FROM maintenance.v_quality_flags_active
           WHERE {rls_sql} AND is_acknowledged = 0
           GROUP BY severity""",
        rls_params
    )

    # Top 10 fases con más flags
    top_phases = db.execute_query(
        f"""SELECT TOP(10) phase_code, phase_name, of_number, component_def_id,
                  COUNT(*) AS flag_count,
                  SUM(CASE WHEN severity = 'critical' THEN 1 ELSE 0 END) AS critical_count,
                  SUM(CASE WHEN severity = 'warning' THEN 1 ELSE 0 END) AS warning_count
           FROM maintenance.v_quality_flags_active
           WHERE {rls_sql} AND is_acknowledged = 0
           GROUP BY phase_code, phase_name, of_number, component_def_id
           ORDER BY critical_count DESC, flag_count DESC""",
        rls_params
    )

    # Top 5 máquinas con anomalías
    top_machines = db.execute_query(
        f"""SELECT TOP(5) machine_asset_code, machine_name,
                  COUNT(*) AS flag_count,
                  SUM(CASE WHEN flag_type = 'sensor_anomaly' THEN 1 ELSE 0 END) AS sensor_flags
           FROM maintenance.v_quality_flags_active
           WHERE {rls_sql} AND is_acknowledged = 0 AND machine_id IS NOT NULL
           GROUP BY machine_asset_code, machine_name
           ORDER BY flag_count DESC""",
        rls_params
    )

    # Total no acknowledged
    total_row = db.execute_query(
        f"""SELECT COUNT(*) AS total FROM maintenance.quality_flags
           WHERE {rls_sql} AND is_active = 1 AND is_acknowledged = 0""",
        rls_params
    )

    return {
        "total_unacknowledged": total_row[0]["total"] if total_row else 0,
        "by_severity": {r["severity"]: r["count"] for r in severity_counts},
        "top_phases": top_phases,
        "top_machines": top_machines,
    }


@router.post("/quality-flags/{flag_id}/acknowledge")
@catch_api_errors
def acknowledge_quality_flag(
    flag_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Marcar un quality flag como revisado/acknowledged."""
    affected = db.execute_non_query(
        """UPDATE maintenance.quality_flags
           SET is_acknowledged = 1,
               acknowledged_by = ?,
               acknowledged_at = SYSDATETIME()
           WHERE id = ? AND is_active = 1 AND is_acknowledged = 0""",
        [current_user["staff_id"], str(flag_id)]
    )
    if affected == 0:
        raise HTTPException(404, "Flag no encontrado o ya fue reconocido")
    return {"message": "Flag reconocido", "flag_id": str(flag_id)}


@router.get("/manufacturing-orders/{of_id}/quality-flags")
@catch_api_errors
def get_of_quality_flags(
    of_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar quality flags de una OF específica."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(
        f"""SELECT flag_id, flag_type, severity, title, detail,
                  metric_value, metric_threshold, is_acknowledged,
                  acknowledged_by, acknowledged_at, flag_created_at,
                  of_component_phase_id, phase_code, phase_name, phase_status,
                  actual_minutes, component_def_id,
                  machine_id, machine_asset_code, machine_name,
                  mtm_standard_minutes, mtm_tolerance_pct
           FROM maintenance.v_quality_flags_active
           WHERE of_id = ? AND {rls_sql}
           ORDER BY CASE severity WHEN 'critical' THEN 1 WHEN 'warning' THEN 2 ELSE 3 END,
                    flag_created_at DESC""",
        [str(of_id)] + rls_params
    )
