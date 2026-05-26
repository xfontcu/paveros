-- ═══════════════════════════════════════════════════════════════════════════════
-- V253: FASE 4 — TRACE ANALYSIS QUERIES & SERVICE DEPENDENCIES
-- Fecha: 2026-04-23
-- Propósito: Analizar traces, latencias, errores y dependencias de servicios
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║  V253: FASE 4 — TRACE ANALYSIS & SERVICE DEPENDENCIES                          ║';
PRINT '║  Objetivo: Análisis de traces para debugging y optimization                    ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- VISTA 1: Latency Histogram por servicio
-- ═════════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_trace_latency_histogram')
    DROP VIEW observability.v_trace_latency_histogram;

CREATE VIEW observability.v_trace_latency_histogram AS
SELECT
    service_name,
    operation_name,
    CASE
        WHEN duration_ms < 10 THEN '< 10ms'
        WHEN duration_ms < 50 THEN '10-50ms'
        WHEN duration_ms < 100 THEN '50-100ms'
        WHEN duration_ms < 500 THEN '100-500ms'
        WHEN duration_ms < 1000 THEN '500ms-1s'
        ELSE '> 1s'
    END as latency_bucket,
    COUNT(*) as span_count
FROM observability.otel_spans
WHERE created_at >= DATEADD(DAY, -7, GETUTCDATE())
GROUP BY service_name, operation_name,
    CASE
        WHEN duration_ms < 10 THEN '< 10ms'
        WHEN duration_ms < 50 THEN '10-50ms'
        WHEN duration_ms < 100 THEN '50-100ms'
        WHEN duration_ms < 500 THEN '100-500ms'
        WHEN duration_ms < 1000 THEN '500ms-1s'
        ELSE '> 1s'
    END;
GO

PRINT '✅ Vista observability.v_trace_latency_histogram creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- VISTA 2: Error Analysis
-- ═════════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_trace_error_analysis')
    DROP VIEW observability.v_trace_error_analysis;

CREATE VIEW observability.v_trace_error_analysis AS
SELECT
    service_name,
    operation_name,
    COUNT(*) as total_errors,
    COUNT(DISTINCT trace_id) as affected_traces,
    COUNT(DISTINCT SUBSTRING(error_message, 1, 100)) as unique_error_types,
    AVG(CAST(http_status_code AS FLOAT)) as avg_http_status,
    CAST(GETDATE() AS DATE) as error_date
FROM observability.otel_spans
WHERE status = 'ERROR'
AND created_at >= DATEADD(DAY, -7, GETUTCDATE())
GROUP BY service_name, operation_name;
GO

PRINT '✅ Vista observability.v_trace_error_analysis creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- VISTA 3: Service Dependencies (Service Map)
-- ═════════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_trace_service_dependencies')
    DROP VIEW observability.v_trace_service_dependencies;

CREATE VIEW observability.v_trace_service_dependencies AS
SELECT DISTINCT
    s1.service_name as caller_service,
    s2.service_name as called_service,
    COUNT(*) as interaction_count,
    AVG(s2.duration_ms) as avg_latency_ms,
    SUM(CASE WHEN s2.status = 'ERROR' THEN 1 ELSE 0 END) as error_count
FROM observability.otel_spans s1
INNER JOIN observability.otel_spans s2 ON s1.trace_id = s2.trace_id
    AND s1.span_id = s2.parent_span_id
WHERE s1.created_at >= DATEADD(DAY, -7, GETUTCDATE())
GROUP BY s1.service_name, s2.service_name;
GO

PRINT '✅ Vista observability.v_trace_service_dependencies creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- VISTA 4: Critical Path Analysis
-- ═════════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_trace_critical_paths')
    DROP VIEW observability.v_trace_critical_paths;

CREATE VIEW observability.v_trace_critical_paths AS
SELECT TOP 100
    t.trace_id,
    t.service_name,
    t.operation_name,
    t.duration_ms as total_duration_ms,
    t.span_count,
    COUNT(DISTINCT s.service_name) as service_count,
    SUM(CASE WHEN s.status = 'ERROR' THEN 1 ELSE 0 END) as error_spans,
    t.created_at
FROM observability.otel_traces t
INNER JOIN observability.otel_spans s ON t.trace_id = s.trace_id
WHERE t.created_at >= DATEADD(DAY, -7, GETUTCDATE())
GROUP BY t.trace_id, t.service_name, t.operation_name, t.duration_ms, t.span_count, t.created_at
ORDER BY t.duration_ms DESC;
GO

PRINT '✅ Vista observability.v_trace_critical_paths creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- STORED PROCEDURE: Trace analysis report
-- ═════════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT * FROM sys.procedures WHERE schema_id = SCHEMA_ID('observability') AND name = 'sp_trace_analysis_report')
    DROP PROCEDURE observability.sp_trace_analysis_report;

CREATE PROCEDURE observability.sp_trace_analysis_report
    @days_back INT = 7
AS
BEGIN
    SET NOCOUNT ON;

    PRINT '═══════════════════════════════════════════════════════════════';
    PRINT 'TRACE ANALYSIS REPORT — Last ' + CAST(@days_back AS VARCHAR) + ' days';
    PRINT '═══════════════════════════════════════════════════════════════';
    PRINT '';

    -- 1. Summary Stats
    PRINT '1. Summary Statistics:';
    SELECT
        COUNT(DISTINCT trace_id) as total_traces,
        COUNT(*) as total_spans,
        SUM(CASE WHEN status = 'ERROR' THEN 1 ELSE 0 END) as error_spans,
        AVG(duration_ms) as avg_span_duration_ms,
        MAX(duration_ms) as max_span_duration_ms
    FROM observability.otel_spans
    WHERE created_at >= DATEADD(DAY, -@days_back, GETUTCDATE());

    PRINT '';
    PRINT '2. Top 10 Slowest Operations:';
    SELECT TOP 10
        service_name,
        operation_name,
        COUNT(*) as count,
        AVG(duration_ms) as avg_ms,
        MAX(duration_ms) as max_ms
    FROM observability.otel_spans
    WHERE created_at >= DATEADD(DAY, -@days_back, GETUTCDATE())
    GROUP BY service_name, operation_name
    ORDER BY MAX(duration_ms) DESC;

    PRINT '';
    PRINT '3. Top 5 Services with Most Errors:';
    SELECT TOP 5
        service_name,
        COUNT(*) as error_count,
        COUNT(DISTINCT trace_id) as affected_traces
    FROM observability.otel_spans
    WHERE status = 'ERROR'
    AND created_at >= DATEADD(DAY, -@days_back, GETUTCDATE())
    GROUP BY service_name
    ORDER BY COUNT(*) DESC;
END;
GO

PRINT '✅ SP observability.sp_trace_analysis_report creado';

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║ V253: TRACE ANALYSIS COMPLETADO AL 100%                                        ║';
PRINT '║  • 4 vistas para análisis de traces                                             ║';
PRINT '║  • 1 stored procedure para reporting                                            ║';
PRINT '║                                                                                 ║';
PRINT '║ ✅ EQUIPO OPUS: V251, V252, V253 COMPLETADOS                                    ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';

GO
