-- ============================================================================
-- MIGRATION V243: Dashboards por rol — vistas listas para BI/Frontend
-- Date: 2026-05-10
-- Purpose: Una vista por rol, expone exactamente lo que ese rol necesita ver.
--          Sin acceso directo a tablas, los dashboards leen estas vistas.
--          Compatible con Power BI, Grafana, frontend React.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V243: Dashboards por rol';
PRINT '============================================================================';
GO

-- ============================================================================
-- 1. OPERARIO — su día actual (turno + eficiencia + cualificaciones)
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_dashboard_operator
AS
SELECT
    s.id                                  AS session_id,
    s.operator_id,
    op.first_name + N' ' + op.last_name   AS operario,
    m.asset_code                          AS maquina_codigo,
    m.name                                AS maquina_nombre,
    s.started_at,
    s.ended_at,
    DATEDIFF(MINUTE, s.started_at, ISNULL(s.ended_at, SYSUTCDATETIME())) AS minutos_sesion,
    s.parts_produced_count,
    s.parts_scrap_count,
    s.is_training_session,
    s.is_disputed,
    s.cnc_program_name,
    s.cnc_program_version,
    s.work_instruction_version_number,
    cr.code                               AS checkout_reason_code,
    cr.label                              AS checkout_reason_label,
    -- Eficiencia
    CASE WHEN s.parts_produced_count > 0 THEN
        CAST((s.parts_produced_count - ISNULL(s.parts_scrap_count, 0)) * 100.0 / s.parts_produced_count AS DECIMAL(5,2))
    ELSE NULL END                         AS calidad_pct
FROM production.operator_machine_sessions AS s
INNER JOIN box00_adn.staff AS op ON op.id = s.operator_id
INNER JOIN master.machines AS m ON m.id = s.machine_id
LEFT JOIN production.checkout_reason_codes AS cr ON cr.id = s.checkout_reason_id
WHERE s.is_active = 1
  AND s.started_at >= DATEADD(HOUR, -24, SYSUTCDATETIME());
GO

PRINT '  [OK] v_dashboard_operator (sus sesiones de las ultimas 24h).';
GO

-- ============================================================================
-- 2. SUPERVISOR / JEFE DE PLANTA — vista de la planta hoy
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_dashboard_supervisor
AS
SELECT
    m.id                  AS machine_id,
    m.asset_code,
    m.name                AS machine_name,
    d.department_code,
    -- Sesion activa
    (SELECT TOP 1 op.first_name + N' ' + op.last_name
     FROM production.operator_machine_sessions s
     INNER JOIN box00_adn.staff op ON op.id = s.operator_id
     WHERE s.machine_id = m.id AND s.ended_at IS NULL AND s.is_active = 1
     ORDER BY s.started_at DESC)               AS operario_actual,
    (SELECT TOP 1 DATEDIFF(MINUTE, s.started_at, SYSUTCDATETIME())
     FROM production.operator_machine_sessions s
     WHERE s.machine_id = m.id AND s.ended_at IS NULL AND s.is_active = 1
     ORDER BY s.started_at DESC)               AS minutos_activo,
    (SELECT TOP 1 DATEDIFF(SECOND, s.last_heartbeat_at, SYSUTCDATETIME())
     FROM production.operator_machine_sessions s
     WHERE s.machine_id = m.id AND s.ended_at IS NULL
     ORDER BY s.started_at DESC)               AS segundos_sin_heartbeat,
    -- Sesiones del día
    (SELECT COUNT(*) FROM production.operator_machine_sessions s
     WHERE s.machine_id = m.id AND s.started_at >= CAST(GETDATE() AS DATE)) AS sesiones_hoy,
    (SELECT SUM(parts_produced_count) FROM production.operator_machine_sessions s
     WHERE s.machine_id = m.id AND s.started_at >= CAST(GETDATE() AS DATE)) AS piezas_hoy,
    (SELECT SUM(parts_scrap_count) FROM production.operator_machine_sessions s
     WHERE s.machine_id = m.id AND s.started_at >= CAST(GETDATE() AS DATE)) AS scrap_hoy
FROM master.machines AS m
LEFT JOIN master.departments AS d ON d.id = m.department_id
WHERE m.is_active = 1;
GO

PRINT '  [OK] v_dashboard_supervisor (estado planta tiempo real).';
GO

-- ============================================================================
-- 3. CONTROLLER FINANCIERO — costes por OF y desviaciones
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_dashboard_controller
AS
SELECT
    po.id                  AS production_order_id,
    po.po_number,
    po.status,
    c.name                 AS empresa,
    po.estimated_cost_eur,
    po.actual_cost_eur,
    po.cost_per_piece_eur,
    po.quantity_ordered,
    po.quantity_produced,
    po.quantity_scrap,
    po.quantity_good,
    -- Desviación coste
    CASE WHEN po.estimated_cost_eur > 0 AND po.actual_cost_eur IS NOT NULL THEN
        CAST(((po.actual_cost_eur - po.estimated_cost_eur) * 100.0 / po.estimated_cost_eur) AS DECIMAL(8,2))
    ELSE NULL END          AS desviacion_pct,
    -- Margen
    po.material_lot_id,
    ml.material_grade,
    -- Tarifa snapshot (V227)
    (SELECT mrh.rate_eur_hour FROM master.machine_rate_history mrh
     WHERE mrh.machine_id = po.workcenter_id AND mrh.effective_to IS NULL) AS tarifa_vigente_eur_hora
FROM production.production_orders AS po
INNER JOIN box00_adn.companies AS c ON c.id = po.company_id
LEFT JOIN materials.material_lots AS ml ON ml.id = po.material_lot_id
WHERE po.is_active = 1;
GO

PRINT '  [OK] v_dashboard_controller (costes por OF + desviaciones).';
GO

-- ============================================================================
-- 4. AUDITOR IATF/VDA 6.3 — trazabilidad completa por sesión
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_dashboard_auditor_iatf
AS
SELECT
    t.session_id,
    t.operario,
    t.maquina,
    t.started_at,
    t.ended_at,
    -- Programa CNC con checksum (Biblia Ley 7)
    CASE WHEN t.cnc_program_name IS NOT NULL AND t.cnc_program_version IS NOT NULL
         THEN N'OK' ELSE N'FALTA' END                  AS programa_cnc_status,
    t.cnc_program_name,
    t.cnc_program_version,
    t.cnc_program_checksum,
    -- Instruccion de trabajo (V229)
    CASE WHEN t.work_instruction_id IS NOT NULL THEN N'OK' ELSE N'FALTA' END AS instruccion_status,
    t.work_instruction_version_number,
    -- Material (V228)
    CASE WHEN t.material_lot_id IS NOT NULL THEN N'OK' ELSE N'FALTA' END     AS material_status,
    t.material_lot_code,
    t.hardness_hrc,
    -- ISA-95 (V240)
    t.work_request_id,
    t.production_event_type,
    -- Score VDA 6.3 (cuántas dimensiones de trazabilidad están completas)
    CAST(
        (CASE WHEN t.cnc_program_name IS NOT NULL THEN 1 ELSE 0 END) +
        (CASE WHEN t.work_instruction_id IS NOT NULL THEN 1 ELSE 0 END) +
        (CASE WHEN t.material_lot_id IS NOT NULL THEN 1 ELSE 0 END) +
        (CASE WHEN t.work_request_id IS NOT NULL THEN 1 ELSE 0 END) +
        (CASE WHEN t.machine_rate_history_id IS NOT NULL THEN 1 ELSE 0 END)
    AS INT) * 20                                         AS vda_completeness_pct,
    t.parts_produced_count,
    t.parts_scrap_count,
    t.is_training_session,
    t.is_disputed
FROM production.v_session_traceability AS t;
GO

PRINT '  [OK] v_dashboard_auditor_iatf (score VDA 6.3 por sesion).';
GO

-- ============================================================================
-- 5. DIRECTOR HOLDING — KPIs ejecutivos del grupo
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_dashboard_director
AS
SELECT
    c.id                                            AS company_id,
    c.name                                          AS empresa,
    -- Estructura
    (SELECT COUNT(*) FROM master.departments WHERE company_id = c.id AND is_active = 1) AS departamentos,
    (SELECT COUNT(*) FROM master.machines WHERE company_id = c.id AND is_active = 1) AS maquinas,
    (SELECT COUNT(*) FROM box00_adn.staff WHERE company_id = c.id AND is_active = 1) AS operarios,
    -- Producción últimos 30 días
    (SELECT COUNT(*) FROM production.production_orders po
     WHERE po.company_id = c.id AND po.status = 'completada'
       AND po.actual_end >= DATEADD(DAY, -30, SYSUTCDATETIME())) AS ofs_completadas_30d,
    -- Calidad NCs
    (SELECT COUNT(*) FROM production.operator_machine_sessions s
     WHERE s.company_id = c.id AND s.parts_scrap_count > 0
       AND s.started_at >= DATEADD(DAY, -30, SYSUTCDATETIME())) AS sesiones_con_scrap_30d,
    -- Holding queue health
    (SELECT COUNT(*) FROM nexus.global_priority_queue WHERE originating_company_id = c.id
       AND status IN ('pending','scoring','assigned')) AS tareas_holding_activas,
    -- Notario
    (SELECT COUNT(*) FROM security.notary_validations
     WHERE company_id = c.id AND validation_result = 'failed'
       AND validated_at >= DATEADD(DAY, -7, SYSUTCDATETIME())) AS validaciones_failed_7d
FROM box00_adn.companies AS c
WHERE c.is_active = 1;
GO

PRINT '  [OK] v_dashboard_director (KPIs por empresa).';
GO

-- ============================================================================
-- 6. ADMIN IT / DBA — health del sistema
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_dashboard_admin
AS
SELECT
    metric, value_decimal, unit, computed_at
FROM dbo.v_hub_central_kpis
UNION ALL
SELECT
    'sessions_zombie_pending' AS metric,
    CAST(COUNT(*) AS DECIMAL(18,2)) AS value_decimal,
    'sesiones' AS unit,
    SYSUTCDATETIME() AS computed_at
FROM production.operator_machine_sessions
WHERE ended_at IS NULL
  AND last_heartbeat_at < DATEADD(SECOND, -ISNULL(heartbeat_timeout_seconds, 30), SYSUTCDATETIME())
  AND is_active = 1
UNION ALL
SELECT 'iot_events_quarantined_24h',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'eventos', SYSUTCDATETIME()
FROM telemetry.iot_filtered_events
WHERE filter_decision = 'quarantined' AND received_at >= DATEADD(HOUR, -24, SYSUTCDATETIME())
UNION ALL
SELECT 'biometric_credentials_active',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'credenciales', SYSUTCDATETIME()
FROM security.biometric_signatures WHERE is_active = 1
UNION ALL
SELECT 'audit_ledger_records',
       CAST(COUNT(*) AS DECIMAL(18,2)), 'eventos', SYSUTCDATETIME()
FROM maintenance.audit_ledger;
GO

-- Renombrar columna 'kpi' a 'metric' por compatibilidad con UNION
EXEC sp_refreshview 'dbo.v_dashboard_admin';
GO

PRINT '  [OK] v_dashboard_admin (health sistema completo).';
GO

-- ============================================================================
-- 7. ALERTAS ACTIVAS — vista para oncall/dispatchers
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_dashboard_alerts_active
AS
SELECT
    'sesion_zombie_no_cerrada' AS alert_type,
    'high' AS severity,
    s.id AS scope_id,
    'OMS ' + CAST(s.id AS NVARCHAR(36)) AS scope_label,
    'Sesion sin heartbeat reciente, posible zombie' AS message,
    s.last_heartbeat_at AS event_at
FROM production.operator_machine_sessions s
WHERE s.ended_at IS NULL
  AND s.last_heartbeat_at < DATEADD(SECOND, -ISNULL(s.heartbeat_timeout_seconds, 30), SYSUTCDATETIME())
  AND s.is_active = 1
UNION ALL
SELECT
    'cuello_botella_empresa',
    'medium',
    cq.company_id,
    c.name + ' ' + cq.task_type,
    'Cuello de botella detectado pendiente',
    cq.created_at
FROM nexus.company_queues cq
INNER JOIN box00_adn.companies c ON c.id = cq.company_id
WHERE cq.bottleneck_detected = 1 AND cq.status IN ('pending','balancing')
UNION ALL
SELECT
    'iluo_caduca_pronto',
    'medium',
    iq.staff_id,
    s.first_name + N' ' + s.last_name,
    'Cualificacion ILUO caduca en 30 dias',
    iq.expiry_date
FROM rrhh.iluo_qualifications iq
INNER JOIN box00_adn.staff s ON s.id = iq.staff_id
WHERE iq.is_active = 1
  AND iq.expiry_date BETWEEN SYSUTCDATETIME() AND DATEADD(DAY, 30, SYSUTCDATETIME())
UNION ALL
SELECT
    'iot_evento_critico_quarantine',
    'critical',
    ife.machine_id,
    'machine ' + CAST(ife.machine_id AS NVARCHAR(36)),
    'IoT critico en cuarentena: ' + ISNULL(ife.filter_reason, ''),
    ife.received_at
FROM telemetry.iot_filtered_events ife
WHERE ife.filter_decision = 'quarantined'
  AND ife.event_severity = 'critical'
  AND ife.promoted_to_company = 0;
GO

PRINT '  [OK] v_dashboard_alerts_active (oncall/dispatchers).';
GO

PRINT '============================================================================';
PRINT 'V243 COMPLETADA — 7 dashboards por rol';
PRINT '  v_dashboard_operator       : kiosko (24h)';
PRINT '  v_dashboard_supervisor     : planta tiempo real';
PRINT '  v_dashboard_controller     : costes por OF + desviaciones';
PRINT '  v_dashboard_auditor_iatf   : trazabilidad VDA 6.3 con score';
PRINT '  v_dashboard_director       : KPIs holding por empresa';
PRINT '  v_dashboard_admin          : health sistema';
PRINT '  v_dashboard_alerts_active  : alertas activas para oncall';
PRINT '============================================================================';
GO
