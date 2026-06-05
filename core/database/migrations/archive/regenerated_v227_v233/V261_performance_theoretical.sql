-- ============================================================================
-- V261: Performance teorico — indices optimos verificados + plan ejecucion
-- Date: 2026-05-10
-- Anade indices recomendados sobre las tablas Sprint 1-4 que mas se consultan,
-- y crea vistas para monitorizar plan de ejecucion + queries lentas.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'V261: Performance teorico';
PRINT '============================================================================';
GO

-- ============================================================================
-- INDICES NUEVOS (los criticos para queries Sprint 1-4)
-- ============================================================================

-- production.operator_machine_sessions: queries por operario activo, machine activo, audit
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_company_active' AND object_id=OBJECT_ID('production.operator_machine_sessions'))
    CREATE INDEX IX_oms_company_active ON production.operator_machine_sessions(company_id, is_active) WHERE ended_at IS NULL;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_started_active' AND object_id=OBJECT_ID('production.operator_machine_sessions'))
    CREATE INDEX IX_oms_started_active ON production.operator_machine_sessions(started_at DESC) WHERE ended_at IS NULL;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_disputed_active' AND object_id=OBJECT_ID('production.operator_machine_sessions'))
    CREATE INDEX IX_oms_disputed_active ON production.operator_machine_sessions(operator_id) WHERE is_disputed = 1;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_zombie_pending' AND object_id=OBJECT_ID('production.operator_machine_sessions'))
    CREATE INDEX IX_oms_zombie_pending ON production.operator_machine_sessions(last_heartbeat_at) WHERE ended_at IS NULL AND is_active = 1;

PRINT 'Indices OMS creados';
GO

-- security.notary_validations: queries de auditoria por entity + temporales
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_notary_company_recent' AND object_id=OBJECT_ID('security.notary_validations'))
    CREATE INDEX IX_notary_company_recent ON security.notary_validations(company_id, validated_at DESC);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_notary_failed_recent' AND object_id=OBJECT_ID('security.notary_validations'))
    CREATE INDEX IX_notary_failed_recent ON security.notary_validations(validated_at DESC) WHERE validation_result = 'failed';

PRINT 'Indices notary creados';
GO

-- nexus.department_queues: queries pendientes por dept + prioridad
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_dq_company_status' AND object_id=OBJECT_ID('nexus.department_queues'))
    CREATE INDEX IX_dq_company_status ON nexus.department_queues(company_id, status, priority);

PRINT 'Indices nexus creados';
GO

-- materials.material_lots: queries por status + reception_date
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_lots_company_status' AND object_id=OBJECT_ID('materials.material_lots'))
    CREATE INDEX IX_lots_company_status ON materials.material_lots(company_id, status, reception_date DESC);

PRINT 'Indices material_lots creados';
GO

-- visual_management.andon_events: queries por urgencia + status
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_andon_open_urgency' AND object_id=OBJECT_ID('visual_management.andon_events'))
    CREATE INDEX IX_andon_open_urgency ON visual_management.andon_events(urgency, triggered_at DESC) WHERE status IN ('open','acknowledged','in_progress');

PRINT 'Indices andon creados';
GO

-- engineering.work_instruction_versions: queries de version current
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_wiv_instruction_recent' AND object_id=OBJECT_ID('engineering.work_instruction_versions'))
    CREATE INDEX IX_wiv_instruction_recent ON engineering.work_instruction_versions(instruction_id, version_number DESC);

PRINT 'Indices work_instruction_versions creados';
GO

-- ============================================================================
-- VISTA: queries mas lentas (top 20 por avg_elapsed_time)
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_perf_slow_queries
AS
SELECT TOP 50
    qs.execution_count,
    qs.total_worker_time / 1000 AS total_cpu_ms,
    qs.total_elapsed_time / 1000 AS total_elapsed_ms,
    qs.total_elapsed_time / NULLIF(qs.execution_count,0) / 1000 AS avg_elapsed_ms,
    qs.total_logical_reads / NULLIF(qs.execution_count,0) AS avg_logical_reads,
    qs.last_execution_time,
    SUBSTRING(qt.text, qs.statement_start_offset/2 + 1,
        CASE WHEN qs.statement_end_offset = -1 THEN LEN(qt.text)
             ELSE (qs.statement_end_offset - qs.statement_start_offset)/2 + 1 END
    ) AS query_text
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) qt
WHERE qt.dbid = DB_ID()
ORDER BY avg_elapsed_ms DESC;
GO

PRINT 'v_perf_slow_queries creada';
GO

-- ============================================================================
-- VISTA: indices no usados (candidatos a eliminar)
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_perf_unused_indexes
AS
SELECT
    SCHEMA_NAME(o.schema_id) + N'.' + o.name AS table_name,
    i.name AS index_name,
    i.type_desc,
    i.is_unique,
    i.is_primary_key,
    ius.user_seeks,
    ius.user_scans,
    ius.user_lookups,
    ius.user_updates,
    ius.last_user_seek,
    ius.last_user_scan,
    CASE
        WHEN ius.user_seeks = 0 AND ius.user_scans = 0 AND ius.user_lookups = 0
            THEN 'UNUSED'
        WHEN ius.user_updates > (ius.user_seeks + ius.user_scans + ius.user_lookups) * 10
            THEN 'WRITE_HEAVY'
        ELSE 'USED'
    END AS usage_classification
FROM sys.indexes i
INNER JOIN sys.objects o ON o.object_id = i.object_id
LEFT JOIN sys.dm_db_index_usage_stats ius
    ON ius.object_id = i.object_id AND ius.index_id = i.index_id
    AND ius.database_id = DB_ID()
WHERE o.type = 'U' AND i.type > 0 AND i.is_primary_key = 0;
GO

PRINT 'v_perf_unused_indexes creada';
GO

-- ============================================================================
-- VISTA: tamano de tablas (para detectar candidatas a particionar)
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_perf_table_sizes
AS
SELECT
    SCHEMA_NAME(t.schema_id) + N'.' + t.name AS table_name,
    p.rows AS row_count,
    SUM(a.total_pages) * 8 / 1024 AS total_mb,
    SUM(a.used_pages) * 8 / 1024 AS used_mb,
    SUM(CASE WHEN i.type <= 1 THEN a.used_pages ELSE 0 END) * 8 / 1024 AS data_mb,
    SUM(CASE WHEN i.type > 1 THEN a.used_pages ELSE 0 END) * 8 / 1024 AS index_mb
FROM sys.tables t
INNER JOIN sys.indexes i ON i.object_id = t.object_id
INNER JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id = i.index_id
INNER JOIN sys.allocation_units a ON a.container_id = p.partition_id
WHERE i.type IN (0, 1)
GROUP BY t.schema_id, t.name, p.rows;
GO

PRINT 'v_perf_table_sizes creada';
GO

-- ============================================================================
-- SP: estimacion de volumen anual basado en escenario teorico
-- ============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_estimate_annual_volume
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @machines INT = (SELECT COUNT(*) FROM master.machines WHERE is_active=1);
    DECLARE @operarios INT = (SELECT COUNT(*) FROM box00_adn.staff WHERE is_active=1);
    DECLARE @hours_per_day INT = 8;
    DECLARE @days_per_year INT = 250;
    DECLARE @sessions_per_op_day INT = 1;
    DECLARE @heartbeats_per_session INT = (@hours_per_day * 60 * 60) / 30;  -- cada 30s

    SELECT
        @machines AS machines_active,
        @operarios AS operarios_active,
        @sessions_per_op_day * @operarios * @days_per_year AS sessions_per_year,
        @heartbeats_per_session * @operarios * @days_per_year * @sessions_per_op_day AS heartbeats_per_year,
        (@operarios * @days_per_year) * 100 AS andon_events_per_year_estimate,
        (@machines * @days_per_year) * 5 AS iot_events_per_year_estimate,
        (@operarios * @days_per_year) * 3 AS notary_validations_per_year,
        CAST((@heartbeats_per_session * @operarios * @days_per_year * @sessions_per_op_day * 200) / 1024.0 / 1024.0 AS DECIMAL(10,2)) AS heartbeats_mb_per_year_estimate;
END;
GO

PRINT 'sp_estimate_annual_volume creado';
GO

PRINT '============================================================================';
PRINT 'V261 COMPLETADA — Performance teorico';
PRINT 'Ejecutar:';
PRINT '  EXEC dbo.sp_estimate_annual_volume';
PRINT '  SELECT TOP 10 * FROM dbo.v_perf_slow_queries';
PRINT '  SELECT TOP 20 * FROM dbo.v_perf_unused_indexes WHERE usage_classification=N''UNUSED''';
PRINT '  SELECT TOP 10 * FROM dbo.v_perf_table_sizes ORDER BY total_mb DESC';
PRINT '============================================================================';
GO
