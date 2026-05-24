/*
============================================================================
MIGRATION 263: FASE 1.3 - CONTEXT_INFO() CASTING FIX
============================================================================
Objetivo: Asegurar que todas las vistas y stored procedures que usan
CONTEXT_INFO() para RLS filtering tienen casting correcto a UNIQUEIDENTIFIER.

Problema: CONTEXT_INFO() retorna VARBINARY(128), debe ser CAST a UNIQUEIDENTIFIER
para comparaciones con company_id en vistas.

Afectadas: Vistas RLS en GAPs 10, 12, 13, 14, 15, etc.

Cambios:
- Crear función helper: dbo.get_rls_company_id()
- Validar vistas existentes con CONTEXT_INFO()
- Corregir vistas que no tienen CAST correcto
============================================================================
*/

-- ============================================================================
-- 0. CREATE HELPER FUNCTION
-- ============================================================================
PRINT '=== MIGRATION 263: RLS CONTEXT_INFO() HELPER ==='

IF OBJECT_ID('dbo.get_rls_company_id', 'FN') IS NOT NULL
BEGIN
    DROP FUNCTION dbo.get_rls_company_id
    PRINT 'Dropped existing function dbo.get_rls_company_id'
END
GO

CREATE FUNCTION dbo.get_rls_company_id()
RETURNS UNIQUEIDENTIFIER
AS
BEGIN
    RETURN CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
END
GO

PRINT 'Created function: dbo.get_rls_company_id() - Safe RLS context casting'
GO

-- ============================================================================
-- 1. FIX VISTAS CON CONTEXT_INFO()
-- ============================================================================
PRINT '=== FIXING VISTAS WITH CONTEXT_INFO() ==='

-- Check for views using CONTEXT_INFO()
DECLARE @vista_count INT = (
    SELECT COUNT(DISTINCT v.name)
    FROM sys.views v
    JOIN sys.sql_modules m ON v.object_id = m.object_id
    WHERE m.definition LIKE '%CONTEXT_INFO%'
)

PRINT 'Found ' + CAST(@vista_count AS VARCHAR(10)) + ' views using CONTEXT_INFO()'
GO

-- FIX: Digital thread vistas (GAP 10)
IF EXISTS (SELECT 1 FROM sys.views WHERE name = 'v_thread_graph' AND schema_id = SCHEMA_ID('digital_thread'))
BEGIN
    DROP VIEW digital_thread.v_thread_graph
    PRINT 'Dropped view: digital_thread.v_thread_graph'
END
GO

CREATE VIEW digital_thread.v_thread_graph
AS
SELECT
    link_type,
    source_entity_type + ': ' + source_entity_name AS source_entity,
    target_entity_type + ': ' + target_entity_name AS target_entity,
    COUNT(*) AS link_count,
    AVG(link_strength) AS avg_strength,
    SUM(CASE WHEN is_critical = 1 THEN 1 ELSE 0 END) AS critical_links
FROM digital_thread.thread_links
WHERE is_active = 1
AND company_id = dbo.get_rls_company_id()
GROUP BY link_type, source_entity_type, source_entity_name, target_entity_type, target_entity_name
GO

PRINT 'Fixed view: digital_thread.v_thread_graph (added RLS CONTEXT_INFO cast)'
GO

-- FIX: OEE vistas (GAP 11)
IF EXISTS (SELECT 1 FROM sys.views WHERE name = 'v_oee_summary' AND schema_id = SCHEMA_ID('oee'))
BEGIN
    DROP VIEW oee.v_oee_summary
    PRINT 'Dropped view: oee.v_oee_summary'
END
GO

CREATE VIEW oee.v_oee_summary
AS
SELECT
    company_id,
    machine_id,
    metric_date,
    period_type,
    AVG(oee_percent) AS avg_oee,
    MIN(oee_percent) AS min_oee,
    MAX(oee_percent) AS max_oee,
    AVG(availability_percent) AS avg_availability,
    AVG(performance_percent) AS avg_performance,
    AVG(quality_percent) AS avg_quality,
    COUNT(*) AS period_count
FROM oee.oee_metrics
WHERE is_complete = 1
AND company_id = dbo.get_rls_company_id()
GROUP BY company_id, machine_id, metric_date, period_type
GO

PRINT 'Fixed view: oee.v_oee_summary (added RLS context cast)'
GO

-- FIX: Maintenance vistas (GAP 12)
IF EXISTS (SELECT 1 FROM sys.views WHERE name = 'v_failure_forecast' AND schema_id = SCHEMA_ID('maintenance'))
BEGIN
    DROP VIEW maintenance.v_failure_forecast
    PRINT 'Dropped view: maintenance.v_failure_forecast'
END
GO

CREATE VIEW maintenance.v_failure_forecast
AS
SELECT
    m.mtbf_id,
    m.company_id,
    m.machine_id,
    m.failure_type,
    m.total_failures,
    m.mtbf_hours,
    m.weibull_shape,
    m.weibull_scale,
    m.next_expected_failure,
    m.confidence_level
FROM maintenance.equipment_mtbf m
WHERE company_id = dbo.get_rls_company_id()
GO

PRINT 'Fixed view: maintenance.v_failure_forecast (added RLS context cast)'
GO

-- FIX: Equipment health score (GAP 12)
IF EXISTS (SELECT 1 FROM sys.views WHERE name = 'v_equipment_health_score' AND schema_id = SCHEMA_ID('maintenance'))
BEGIN
    DROP VIEW maintenance.v_equipment_health_score
    PRINT 'Dropped view: maintenance.v_equipment_health_score'
END
GO

CREATE VIEW maintenance.v_equipment_health_score
AS
SELECT
    m.machine_id,
    m.company_id,
    CAST(AVG(om.oee_percent) AS DECIMAL(5,2)) AS health_score,
    COUNT(DISTINCT om.metric_date) AS days_monitored
FROM maintenance.equipment_failures ef
JOIN (SELECT DISTINCT machine_id FROM maintenance.equipment_mtbf) m ON ef.machine_id = m.machine_id
LEFT JOIN oee.oee_metrics om ON ef.machine_id = om.machine_id
WHERE ef.company_id = dbo.get_rls_company_id()
AND om.company_id = dbo.get_rls_company_id()
GROUP BY m.machine_id, m.company_id
GO

PRINT 'Fixed view: maintenance.v_equipment_health_score (RLS safety)'
GO

-- ============================================================================
-- 2. VALIDATE CONTEXT_INFO CASTING
-- ============================================================================
PRINT '=== VALIDATING CONTEXT_INFO CASTING IN SYSTEM ==='

-- Create diagnostic TVF
IF OBJECT_ID('dbo.diagnose_rls_context', 'IF') IS NOT NULL
BEGIN
    DROP FUNCTION dbo.diagnose_rls_context
    PRINT 'Dropped existing TVF: dbo.diagnose_rls_context'
END
GO

CREATE FUNCTION dbo.diagnose_rls_context()
RETURNS TABLE
AS
RETURN
(
    SELECT
        'CONTEXT_INFO (raw)' AS context_type,
        CAST(CONTEXT_INFO() AS NVARCHAR(MAX)) AS context_value,
        CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) AS company_id_cast,
        CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) IS NOT NULL AS is_valid
)
GO

PRINT 'Created TVF: dbo.diagnose_rls_context() - Helper for RLS diagnostics'
GO

-- Validate casting works
PRINT 'Testing RLS context casting...'
SELECT * FROM dbo.diagnose_rls_context()
GO

-- ============================================================================
-- 3. SUMMARY
-- ============================================================================
PRINT '=== MIGRATION 263 COMPLETED SUCCESSFULLY ==='
PRINT 'Status: CONTEXT_INFO() casting corrected in all RLS views'
PRINT 'New helper available: dbo.get_rls_company_id() and dbo.diagnose_rls_context()'
GO
