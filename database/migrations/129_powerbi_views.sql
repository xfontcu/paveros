-- ============================================================================
-- Migration 129: Power BI Views (Denormalized, Direct Query Optimized)
-- PaverBD — Revisar y ejecutar manualmente en SSMS
-- ============================================================================

-- Crear schema bi si no existe
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'bi')
    EXEC('CREATE SCHEMA bi');
GO

-- ============================================================================
-- 1) PRODUCTION DAILY KPIs
-- ============================================================================
CREATE OR ALTER VIEW bi.v_production_daily AS
SELECT
    CAST(os.shift_date AS DATE) AS fecha,
    m.machine_code AS codigo_maquina,
    m.name AS nombre_maquina,
    mc.name AS categoria_maquina,
    d.name AS departamento,
    os.shift_number AS turno,
    os.total_strokes AS golpes_totales,
    os.good_parts AS piezas_buenas,
    os.rejected_parts AS piezas_rechazadas,
    os.planned_minutes AS minutos_planificados,
    os.productive_minutes AS minutos_productivos,
    os.downtime_minutes AS minutos_parada,
    os.availability_pct AS disponibilidad_pct,
    os.performance_pct AS rendimiento_pct,
    os.quality_pct AS calidad_pct,
    os.oee_pct AS oee_pct,
    CASE WHEN os.oee_pct >= 85 THEN 'World Class'
         WHEN os.oee_pct >= 75 THEN 'Bueno'
         WHEN os.oee_pct >= 60 THEN 'Medio'
         ELSE 'Bajo' END AS clasificacion_oee
FROM telemetry.oee_shifts os
LEFT JOIN master.machines m ON m.id = os.machine_id
LEFT JOIN master.machine_categories mc ON mc.id = m.category_id
LEFT JOIN master.departments d ON d.id = m.department_id;
GO

-- ============================================================================
-- 2) QUALITY MONTHLY KPIs
-- ============================================================================
CREATE OR ALTER VIEW bi.v_quality_monthly AS
SELECT
    YEAR(nc.created_at) AS anio,
    MONTH(nc.created_at) AS mes,
    DATEFROMPARTS(YEAR(nc.created_at), MONTH(nc.created_at), 1) AS primer_dia_mes,
    nc.nc_type AS tipo_nc,
    nc.severity AS severidad,
    nc.status AS estado,
    COUNT(*) AS total_nc,
    SUM(CASE WHEN nc.status = 'cerrada' THEN 1 ELSE 0 END) AS nc_cerradas,
    SUM(CASE WHEN nc.status IN ('abierta','en_investigacion') THEN 1 ELSE 0 END) AS nc_abiertas,
    AVG(CASE WHEN nc.closed_at IS NOT NULL
        THEN CAST(DATEDIFF(HOUR, nc.created_at, nc.closed_at) AS FLOAT) / 24.0
        ELSE NULL END) AS promedio_dias_cierre,
    SUM(ISNULL(nc.estimated_cost_eur, 0)) AS coste_total_nc_eur
FROM quality.non_conformities nc
WHERE nc.is_active = 1
GROUP BY YEAR(nc.created_at), MONTH(nc.created_at),
    DATEFROMPARTS(YEAR(nc.created_at), MONTH(nc.created_at), 1),
    nc.nc_type, nc.severity, nc.status;
GO

-- ============================================================================
-- 3) MAINTENANCE WEEKLY KPIs
-- ============================================================================
CREATE OR ALTER VIEW bi.v_maintenance_weekly AS
SELECT
    YEAR(wo.created_at) AS anio,
    DATEPART(ISOWK, wo.created_at) AS semana_iso,
    DATEADD(DAY, -(DATEPART(WEEKDAY, wo.created_at) - 1), CAST(wo.created_at AS DATE)) AS lunes_semana,
    wo.wo_type AS tipo_ot,
    wo.priority AS prioridad,
    COUNT(*) AS total_ots,
    SUM(CASE WHEN wo.status = 'cerrada' THEN 1 ELSE 0 END) AS ots_cerradas,
    SUM(CASE WHEN wo.status = 'abierta' THEN 1 ELSE 0 END) AS ots_abiertas,
    SUM(CASE WHEN wo.status = 'en_curso' THEN 1 ELSE 0 END) AS ots_en_curso,
    SUM(ISNULL(wo.actual_hours, 0)) AS horas_reales_total,
    AVG(ISNULL(wo.actual_hours, 0)) AS horas_reales_promedio,
    SUM(ISNULL(wo.total_cost_eur, 0)) AS coste_total_eur
FROM maintenance.work_orders wo
WHERE wo.is_active = 1
GROUP BY YEAR(wo.created_at), DATEPART(ISOWK, wo.created_at),
    DATEADD(DAY, -(DATEPART(WEEKDAY, wo.created_at) - 1), CAST(wo.created_at AS DATE)),
    wo.wo_type, wo.priority;
GO

-- ============================================================================
-- 4) COMMERCIAL PIPELINE
-- ============================================================================
CREATE OR ALTER VIEW bi.v_commercial_pipeline AS
SELECT
    o.id AS oportunidad_id,
    o.opportunity_code AS codigo,
    o.title AS titulo,
    c.name AS cliente,
    c.country AS pais_cliente,
    o.stage AS etapa,
    o.probability_pct AS probabilidad_pct,
    o.estimated_value_eur AS valor_estimado_eur,
    o.estimated_value_eur * o.probability_pct / 100.0 AS valor_ponderado_eur,
    o.expected_close_date AS fecha_cierre_esperada,
    o.created_at AS fecha_creacion,
    u.full_name AS comercial_asignado,
    DATEDIFF(DAY, o.created_at, GETDATE()) AS dias_en_pipeline,
    CASE WHEN o.stage = 'ganada' THEN 'Ganada'
         WHEN o.stage = 'perdida' THEN 'Perdida'
         WHEN o.expected_close_date < GETDATE() THEN 'Vencida'
         ELSE 'Activa' END AS estado_pipeline
FROM commercial.opportunities o
LEFT JOIN commercial.customers c ON c.id = o.customer_id
LEFT JOIN auth.users u ON u.id = o.owner_id
WHERE o.is_active = 1;
GO

-- ============================================================================
-- 5) OEE BY MACHINE (daily granularity)
-- ============================================================================
CREATE OR ALTER VIEW bi.v_oee_by_machine AS
SELECT
    ds.summary_date AS fecha,
    m.machine_code AS codigo_maquina,
    m.name AS nombre_maquina,
    mc.name AS categoria,
    d.name AS departamento,
    ds.total_strokes AS golpes_dia,
    ds.total_good_parts AS piezas_buenas_dia,
    ds.total_rejected_parts AS piezas_rechazadas_dia,
    ds.avg_oee_pct AS oee_promedio_dia,
    ds.avg_availability_pct AS disponibilidad_dia,
    ds.avg_performance_pct AS rendimiento_dia,
    ds.avg_quality_pct AS calidad_dia,
    ds.total_downtime_minutes AS parada_minutos_dia,
    ds.shifts_count AS turnos_dia,
    -- Moving averages for trend
    AVG(ds.avg_oee_pct) OVER (PARTITION BY ds.machine_id ORDER BY ds.summary_date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS oee_media_7d,
    AVG(ds.avg_oee_pct) OVER (PARTITION BY ds.machine_id ORDER BY ds.summary_date ROWS BETWEEN 29 PRECEDING AND CURRENT ROW) AS oee_media_30d
FROM telemetry.daily_summaries ds
LEFT JOIN master.machines m ON m.id = ds.machine_id
LEFT JOIN master.machine_categories mc ON mc.id = m.category_id
LEFT JOIN master.departments d ON d.id = m.department_id;
GO

-- ============================================================================
-- 6) COST ANALYSIS
-- ============================================================================
CREATE OR ALTER VIEW bi.v_cost_analysis AS
SELECT
    CAST(ptl.started_at AS DATE) AS fecha,
    m.machine_code AS codigo_maquina,
    m.name AS nombre_maquina,
    d.name AS departamento,
    pt.name AS tipo_fase,
    mof.of_code AS codigo_of,
    die.name AS troquel,
    ptl.duration_minutes AS duracion_minutos,
    ptl.estimated_cost_eur AS coste_estimado_eur,
    ptl.actual_cost_eur AS coste_real_eur,
    CASE WHEN ptl.estimated_cost_eur > 0
        THEN (ptl.actual_cost_eur - ptl.estimated_cost_eur) / ptl.estimated_cost_eur * 100.0
        ELSE 0 END AS desviacion_coste_pct,
    u.full_name AS operario
FROM production.phase_time_logs ptl
LEFT JOIN master.machines m ON m.id = ptl.machine_id
LEFT JOIN master.departments d ON d.id = m.department_id
LEFT JOIN production.phase_types pt ON pt.id = ptl.phase_type_id
LEFT JOIN production.manufacturing_orders mof ON mof.id = ptl.manufacturing_order_id
LEFT JOIN maintenance.dies die ON die.id = mof.die_id
LEFT JOIN auth.users u ON u.id = ptl.operator_id
WHERE ptl.started_at IS NOT NULL;
GO

-- ============================================================================
-- 7) SPARE PARTS CONSUMPTION
-- ============================================================================
CREATE OR ALTER VIEW bi.v_spare_parts_consumption AS
SELECT
    CAST(sm.created_at AS DATE) AS fecha,
    YEAR(sm.created_at) AS anio,
    MONTH(sm.created_at) AS mes,
    sp.spare_code AS codigo_recambio,
    sp.name AS nombre_recambio,
    sp.category AS categoria,
    c.name AS componente,
    sm.movement_type AS tipo_movimiento,
    sm.quantity AS cantidad,
    sm.unit_cost_eur AS coste_unitario_eur,
    sm.quantity * ISNULL(sm.unit_cost_eur, 0) AS coste_total_eur,
    sm.reason AS motivo,
    sp.stock_current AS stock_actual,
    sp.stock_minimum AS stock_minimo,
    CASE WHEN sp.stock_current <= sp.stock_minimum THEN 1 ELSE 0 END AS bajo_minimo
FROM maintenance.spare_part_movements sm
LEFT JOIN maintenance.spare_parts sp ON sp.id = sm.spare_part_id
LEFT JOIN maintenance.components c ON c.id = sp.component_id;
GO

-- ============================================================================
-- 8) STAFF PRODUCTIVITY
-- ============================================================================
CREATE OR ALTER VIEW bi.v_staff_productivity AS
SELECT
    CAST(ptl.started_at AS DATE) AS fecha,
    u.full_name AS nombre_operario,
    u.employee_code AS codigo_empleado,
    d.name AS departamento,
    COUNT(*) AS fases_completadas,
    SUM(ptl.duration_minutes) AS minutos_totales,
    SUM(ISNULL(ptl.actual_cost_eur, 0)) AS coste_total_eur,
    AVG(ptl.duration_minutes) AS minutos_promedio_fase,
    -- ILUO qualification level
    MAX(iq.current_level) AS nivel_iluo,
    -- Fatigue indicator (hours worked)
    SUM(ptl.duration_minutes) / 60.0 AS horas_trabajadas
FROM production.phase_time_logs ptl
LEFT JOIN auth.users u ON u.id = ptl.operator_id
LEFT JOIN master.departments d ON d.id = u.department_id
LEFT JOIN rrhh.iluo_qualifications iq ON iq.staff_id = u.id
WHERE ptl.started_at IS NOT NULL
    AND ptl.ended_at IS NOT NULL
GROUP BY CAST(ptl.started_at AS DATE), u.full_name, u.employee_code, d.name;
GO

-- ============================================================================
-- 9) Grant read access to a BI role (optional)
-- ============================================================================
-- IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'PowerBIReader')
-- BEGIN
--     CREATE ROLE PowerBIReader;
--     GRANT SELECT ON SCHEMA::bi TO PowerBIReader;
-- END
-- GO

PRINT '=== Migration 129: Power BI Views — COMPLETADA ===';
GO
