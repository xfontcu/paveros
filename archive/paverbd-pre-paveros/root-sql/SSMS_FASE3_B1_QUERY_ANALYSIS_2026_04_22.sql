-- ============================================================================
-- FASE 3 WORKSTREAM B1: QUERY ANALYSIS
-- Identificar top 60 queries más lentas y candidatas para optimización
-- ============================================================================

USE PaverBD
GO

SET NOCOUNT ON

PRINT 'FASE 3 WORKSTREAM B1: QUERY PERFORMANCE ANALYSIS'
PRINT '=============================================='
PRINT ''
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETDATE(), 121)
PRINT 'Purpose: Identify optimization candidates for FASE 3 performance tuning'
PRINT ''

-- ============================================================================
-- SECCIÓN 1: TOP 60 SLOWEST QUERIES (by average execution time)
-- ============================================================================

PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT 'SECCION 1: TOP 60 SLOWEST QUERIES (Average Execution Time)'
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT ''

SELECT TOP 60
    ROW_NUMBER() OVER (ORDER BY (qs.total_elapsed_time / NULLIF(qs.execution_count, 0)) DESC) AS QueryRank,
    SUBSTRING(st.text, (qs.statement_start_offset/2)+1, ((ISNULL(qs.statement_end_offset, -1)-qs.statement_start_offset)/2)+1) AS QueryText,
    qs.execution_count AS ExecutionCount,
    qs.total_elapsed_time / 1000000.0 AS TotalTimeSeconds,
    qs.total_elapsed_time / NULLIF(qs.execution_count, 0) / 1000.0 AS AvgTimeMs,
    qs.total_worker_time / 1000000.0 AS TotalWorkerTimeSeconds,
    qs.total_physical_reads AS PhysicalReads,
    qs.total_logical_reads AS LogicalReads
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st
WHERE qs.execution_count > 0
ORDER BY (qs.total_elapsed_time / NULLIF(qs.execution_count, 0)) DESC
GO

-- ============================================================================
-- SECCIÓN 2: QUERIES CAUSING MOST I/O (Physical Reads)
-- ============================================================================

PRINT ''
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT 'SECCION 2: TOP 30 QUERIES BY PHYSICAL READS (I/O Intensive)'
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT ''

SELECT TOP 30
    ROW_NUMBER() OVER (ORDER BY qs.total_physical_reads DESC) AS IORank,
    SUBSTRING(st.text, (qs.statement_start_offset/2)+1, 100) AS QueryPrefix,
    qs.total_physical_reads AS PhysicalReads,
    qs.total_logical_reads AS LogicalReads,
    CAST((qs.total_physical_reads * 100.0) / NULLIF(qs.total_logical_reads, 0) AS DECIMAL(5,2)) AS PhysicalReadPercent,
    qs.execution_count
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st
ORDER BY qs.total_physical_reads DESC
GO

-- ============================================================================
-- SECCIÓN 3: QUERIES WITH MOST LOGICAL READS (Memory Pressure)
-- ============================================================================

PRINT ''
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT 'SECCION 3: TOP 30 QUERIES BY LOGICAL READS (Memory Cache Pressure)'
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT ''

SELECT TOP 30
    ROW_NUMBER() OVER (ORDER BY qs.total_logical_reads DESC) AS MemoryRank,
    SUBSTRING(st.text, (qs.statement_start_offset/2)+1, 100) AS QueryPrefix,
    qs.total_logical_reads AS LogicalReads,
    qs.execution_count,
    qs.total_logical_reads / NULLIF(qs.execution_count, 0) AS AvgLogicalReadsPerExecution,
    qs.total_elapsed_time / NULLIF(qs.execution_count, 0) / 1000.0 AS AvgTimeMs
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st
ORDER BY qs.total_logical_reads DESC
GO

-- ============================================================================
-- SECCIÓN 4: CRITICAL TABLES FOR OPTIMIZATION
-- ============================================================================

PRINT ''
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT 'SECCION 4: CRITICAL TABLES (Most referenced in slow queries)'
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT ''

-- Analyze key tables
DECLARE @critical_tables TABLE (
    SchemaName NVARCHAR(128),
    TableName NVARCHAR(128),
    RowCount BIGINT,
    ReservedMB DECIMAL(10,2)
)

INSERT INTO @critical_tables
SELECT
    SCHEMA_NAME(t.schema_id) AS SchemaName,
    t.name AS TableName,
    (SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id = t.object_id AND p.index_id IN (0,1)) AS RowCount,
    (SELECT CAST(SUM(ps.reserved_page_count) * 8.0 / 1024 AS DECIMAL(10,2)) FROM sys.dm_db_partition_stats ps WHERE ps.object_id = t.object_id) AS ReservedMB
FROM sys.tables t
WHERE SCHEMA_NAME(t.schema_id) IN ('rrhh', 'engineering', 'maintenance', 'commercial', 'quality')
  AND t.name IN (
    'staff', 'dies', 'work_orders', 'cost_estimates', 'non_conformities',
    'orders', 'quotations', 'invoices', 'suppliers', 'customers'
  )

SELECT * FROM @critical_tables ORDER BY RowCount DESC
GO

-- ============================================================================
-- SECCIÓN 5: MISSING INDEX ANALYSIS
-- ============================================================================

PRINT ''
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT 'SECCION 5: MISSING INDEX ANALYSIS (Potential Performance Gains)'
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT ''

SELECT TOP 30
    mid.equality_columns,
    mid.inequality_columns,
    mid.included_columns,
    migs.user_seeks,
    migs.user_scans,
    migs.user_lookups,
    migs.avg_total_user_cost,
    migs.avg_user_impact,
    migs.user_updates,
    CAST((migs.user_seeks + migs.user_scans + migs.user_lookups) * migs.avg_user_impact * (migs.avg_total_user_cost) AS DECIMAL(18,0)) AS ImprovementMeasure
FROM sys.dm_db_missing_index_details mid
INNER JOIN sys.dm_db_missing_index_groups_stats migs ON mid.index_handle = migs.index_handle
WHERE database_id = DB_ID()
ORDER BY ImprovementMeasure DESC
GO

-- ============================================================================
-- SECCIÓN 6: INDEX FRAGMENTATION STATUS
-- ============================================================================

PRINT ''
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT 'SECCION 6: INDEX FRAGMENTATION (Candidates for Rebuild)'
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT ''

SELECT TOP 30
    OBJECT_NAME(ips.object_id) AS TableName,
    i.name AS IndexName,
    CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,2)) AS FragmentationPercent,
    CAST(ips.page_count AS INT) AS PageCount,
    CASE
        WHEN ips.avg_fragmentation_in_percent < 10 THEN 'OK - No action'
        WHEN ips.avg_fragmentation_in_percent < 30 THEN 'REORGANIZE (ALTER INDEX REORGANIZE)'
        ELSE 'REBUILD (ALTER INDEX REBUILD)'
    END AS RecommendedAction
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
INNER JOIN sys.indexes i ON ips.object_id = i.object_id AND ips.index_id = i.index_id
WHERE ips.avg_fragmentation_in_percent > 5
  AND ips.page_count > 1000
  AND ips.index_id > 0
ORDER BY ips.avg_fragmentation_in_percent DESC
GO

-- ============================================================================
-- SECCIÓN 7: EXECUTION PLAN RECOMMENDATIONS
-- ============================================================================

PRINT ''
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT 'SECCION 7: OPTIMIZATION RECOMMENDATIONS'
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT ''

PRINT 'TOP OPTIMIZATION OPPORTUNITIES:'
PRINT ''
PRINT '[1] REBUILD FRAGMENTED INDEXES (> 30% fragmentation)'
PRINT '    Estimated Improvement: 15-25% latency reduction'
PRINT '    Execution Time: 2-3 hours'
PRINT ''
PRINT '[2] CREATE MISSING INDEXES (based on migs analysis)'
PRINT '    Estimated Improvement: 20-40% latency reduction'
PRINT '    Execution Time: 1-2 hours'
PRINT ''
PRINT '[3] ADD COVERING INDEXES for SELECT queries'
PRINT '    Pattern: SELECT col1, col2 FROM table WHERE col3 = ?'
PRINT '    Estimated Improvement: 30-50% for covered queries'
PRINT ''
PRINT '[4] IMPLEMENT REDIS CACHING (FASE 3 Workstream A)'
PRINT '    Estimated Improvement: 60-80% latency reduction'
PRINT '    Execution Time: 4-6 hours'
PRINT ''
PRINT '[5] UPDATE STATISTICS (sp_update_statistics)'
PRINT '    Estimated Improvement: 10-15% from better execution plans'
PRINT '    Execution Time: 30 minutes'
PRINT ''
PRINT '[6] REVIEW MATERIALIZED VIEWS (already created)'
PRINT '    Estimated Improvement: 40-70% for aggregate queries'
PRINT ''

PRINT ''
PRINT '════════════════════════════════════════════════════════════════════════════════'
PRINT 'FIN ANALISIS DE QUERIES - B1'
PRINT 'Preparado para: B2 (Index optimization), B3 (Statistics update), B4 (Plan review)'
PRINT '════════════════════════════════════════════════════════════════════════════════'
GO
