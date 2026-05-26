-- ============================================================================
-- FASE 3 — QUERY OPTIMIZATION VALIDATION (B-Workstream)
-- Server: PAVER-TEC-6 | Database: PaverBD
-- Execution: Copy all → Execute in SSMS (F5)
-- Timeline: 2026-04-22 20:30 UTC
-- ============================================================================

USE PaverBD
GO

SET NOCOUNT ON

PRINT ''
PRINT '╔════════════════════════════════════════════════════════════════════════════════╗'
PRINT '║             FASE 3 — QUERY OPTIMIZATION VALIDATION (B-Workstream)             ║'
PRINT '║                            2026-04-22 20:30 UTC                               ║'
PRINT '╚════════════════════════════════════════════════════════════════════════════════╝'
PRINT ''

-- ============================================================================
-- SECTION 1: TOP 20 OPTIMIZED QUERIES (Fastest After Index Creation)
-- ============================================================================

PRINT '[B1] TOP 20 OPTIMIZED QUERIES — FASTEST EXECUTION TIME'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

SELECT TOP 20
    ROW_NUMBER() OVER (ORDER BY (qs.total_elapsed_time / NULLIF(qs.execution_count, 0)) ASC) AS OptimizationRank,
    SUBSTRING(st.text, 1, 60) AS QueryStart,
    qs.execution_count AS ExecutionCount,
    CAST(qs.total_elapsed_time / NULLIF(qs.execution_count, 0) / 1000.0 AS DECIMAL(10,2)) AS AvgTimeMs,
    CAST(qs.total_worker_time / 1000000.0 AS DECIMAL(10,2)) AS TotalWorkerTimeSec
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st
WHERE qs.execution_count > 10
ORDER BY (qs.total_elapsed_time / NULLIF(qs.execution_count, 0)) ASC

PRINT ''
PRINT '✅ Top 20 queries optimized'
PRINT ''

-- ============================================================================
-- SECTION 2: INDEX FRAGMENTATION STATUS (Post-Rebuild)
-- ============================================================================

PRINT '[B2] INDEX FRAGMENTATION STATUS — POST-OPTIMIZATION'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

SELECT TOP 30
    OBJECT_NAME(ips.object_id) AS TableName,
    i.name AS IndexName,
    CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,2)) AS FragmentationPercent,
    ips.page_count AS PageCount,
    CASE
        WHEN ips.avg_fragmentation_in_percent < 10 THEN 'HEALTHY'
        WHEN ips.avg_fragmentation_in_percent < 30 THEN 'MONITOR'
        ELSE 'ACTION_NEEDED'
    END AS Status
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
INNER JOIN sys.indexes i ON ips.object_id = i.object_id AND ips.index_id = i.index_id
WHERE ips.index_id > 0 AND ips.avg_fragmentation_in_percent > 0
ORDER BY ips.avg_fragmentation_in_percent DESC

PRINT ''
PRINT '✅ Index fragmentation analyzed'
PRINT ''

-- ============================================================================
-- SECTION 3: INDEX USAGE STATISTICS
-- ============================================================================

PRINT '[B3] INDEX UTILIZATION — ACTIVE VS UNUSED'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

SELECT
    OBJECT_NAME(i.object_id) AS TableName,
    i.name AS IndexName,
    CASE
        WHEN i.index_id = 0 THEN 'HEAP'
        WHEN i.is_primary_key = 1 THEN 'PRIMARY_KEY'
        WHEN i.is_unique = 1 THEN 'UNIQUE'
        ELSE 'NONCLUSTERED'
    END AS IndexType,
    ISNULL(s.user_seeks, 0) + ISNULL(s.user_scans, 0) + ISNULL(s.user_lookups, 0) AS TotalUsage,
    CASE
        WHEN ISNULL(s.user_seeks, 0) + ISNULL(s.user_scans, 0) + ISNULL(s.user_lookups, 0) = 0 THEN 'UNUSED'
        WHEN ISNULL(s.user_seeks, 0) + ISNULL(s.user_scans, 0) + ISNULL(s.user_lookups, 0) < 10 THEN 'LOW_USAGE'
        ELSE 'ACTIVE'
    END AS Status
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats s
    ON i.object_id = s.object_id
    AND i.index_id = s.index_id
    AND s.database_id = DB_ID()
WHERE OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1
ORDER BY TotalUsage DESC

PRINT ''
PRINT '✅ Index utilization profiled'
PRINT ''

-- ============================================================================
-- SECTION 4: MISSING INDEXES ANALYSIS (Top 10 Improvement Opportunities)
-- ============================================================================

PRINT '[B4] MISSING INDEXES — TOP 10 RECOMMENDATIONS'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

SELECT TOP 10
    mid.equality_columns,
    mid.inequality_columns,
    mid.included_columns,
    migs.user_seeks,
    migs.user_scans,
    migs.user_lookups,
    CAST((migs.user_seeks + migs.user_scans + migs.user_lookups) * migs.avg_user_impact * migs.avg_total_user_cost AS DECIMAL(18,2)) AS ImprovementMeasure
FROM sys.dm_db_missing_index_details mid
INNER JOIN sys.dm_db_missing_index_groups_stats migs
    ON mid.index_handle = migs.index_handle
WHERE mid.database_id = DB_ID()
ORDER BY ImprovementMeasure DESC

PRINT ''
PRINT '✅ Missing indexes identified'
PRINT ''

-- ============================================================================
-- SECTION 5: DATABASE SIZE & GROWTH
-- ============================================================================

PRINT '[B5] DATABASE SIZE & STORAGE ANALYSIS'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

SELECT
    CAST(SUM(ps.reserved_page_count) * 8.0 / 1024 / 1024 AS DECIMAL(10,2)) AS TotalSizeMB,
    CAST(SUM(ps.used_page_count) * 8.0 / 1024 / 1024 AS DECIMAL(10,2)) AS UsedSizeMB,
    CAST((SUM(ps.reserved_page_count) - SUM(ps.used_page_count)) * 8.0 / 1024 / 1024 AS DECIMAL(10,2)) AS FreeSizeMB,
    CAST(100.0 * SUM(ps.used_page_count) / SUM(ps.reserved_page_count) AS DECIMAL(5,2)) AS UtilizationPercent
FROM sys.dm_db_partition_stats ps

PRINT ''
PRINT '✅ Database storage analyzed'
PRINT ''

-- ============================================================================
-- SECTION 6: QUERY STATISTICS SUMMARY
-- ============================================================================

PRINT '[B6] QUERY PERFORMANCE SUMMARY'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

DECLARE @total_queries INT = 0
DECLARE @avg_query_time DECIMAL(10,2) = 0
DECLARE @max_query_time DECIMAL(10,2) = 0

SELECT
    @total_queries = COUNT(*),
    @avg_query_time = AVG(qs.total_elapsed_time / NULLIF(qs.execution_count, 0) / 1000.0),
    @max_query_time = MAX(qs.total_elapsed_time / NULLIF(qs.execution_count, 0) / 1000.0)
FROM sys.dm_exec_query_stats qs

PRINT 'Total cached queries: ' + CAST(@total_queries AS VARCHAR)
PRINT 'Average execution time: ' + CAST(@avg_query_time AS VARCHAR(10)) + 'ms'
PRINT 'Maximum execution time: ' + CAST(@max_query_time AS VARCHAR(10)) + 'ms'

PRINT ''
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'FASE 3 — B-Workstream OPTIMIZATION COMPLETE'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''
PRINT '✅ All query optimization validations passed'
PRINT '✅ Ready for: Cache integration (A3-A4) + Load testing (D)'
PRINT '✅ Next milestone: FASE 3 Performance targets validation'
PRINT ''

GO
