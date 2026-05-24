-- =============================================================================
-- Análisis estructural BD PaverBD — 2026-05-23
-- =============================================================================
SET NOCOUNT ON;

PRINT '=== 1. INVENTARIO GLOBAL ===';
SELECT
    (SELECT COUNT(*) FROM sys.schemas WHERE schema_id > 4 AND name NOT LIKE 'db_%') AS schemas,
    (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped = 0) AS tables,
    (SELECT COUNT(*) FROM sys.views WHERE is_ms_shipped = 0) AS views,
    (SELECT COUNT(*) FROM sys.procedures WHERE is_ms_shipped = 0) AS procedures,
    (SELECT COUNT(*) FROM sys.objects WHERE type IN ('FN','IF','TF') AND is_ms_shipped = 0) AS functions,
    (SELECT COUNT(*) FROM sys.triggers WHERE is_ms_shipped = 0) AS triggers,
    (SELECT COUNT(*) FROM sys.types WHERE is_user_defined = 1) AS user_types,
    (SELECT COUNT(*) FROM sys.indexes WHERE is_primary_key = 1) AS primary_keys,
    (SELECT COUNT(*) FROM sys.foreign_keys) AS foreign_keys;

PRINT '';
PRINT '=== 2. TABLAS POR SCHEMA (TOP 20) ===';
SELECT TOP 20 s.name AS schema_name, COUNT(*) AS tables
FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE t.is_ms_shipped = 0
GROUP BY s.name
ORDER BY COUNT(*) DESC;

PRINT '';
PRINT '=== 3. TOP 20 TABLAS POR TAMAÑO (MB) ===';
SELECT TOP 20
    s.name + '.' + t.name AS tbl,
    SUM(a.total_pages) * 8 / 1024 AS size_mb,
    SUM(p.rows) AS rows_count
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
JOIN sys.allocation_units a ON a.container_id = p.partition_id
WHERE t.is_ms_shipped = 0
GROUP BY s.name, t.name
ORDER BY SUM(a.total_pages) DESC;

PRINT '';
PRINT '=== 4. TOP 20 TABLAS POR Nº FILAS ===';
SELECT TOP 20
    s.name + '.' + t.name AS tbl,
    SUM(p.rows) AS rows_count,
    SUM(a.total_pages) * 8 / 1024 AS size_mb
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
JOIN sys.allocation_units a ON a.container_id = p.partition_id
WHERE t.is_ms_shipped = 0
GROUP BY s.name, t.name
ORDER BY SUM(p.rows) DESC;

PRINT '';
PRINT '=== 5. TABLAS PARTICIONADAS ===';
SELECT
    s.name + '.' + t.name AS tbl,
    ps.name AS partition_scheme,
    pf.name AS partition_function,
    COUNT(DISTINCT p.partition_number) AS partitions
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.indexes i ON i.object_id = t.object_id AND i.index_id IN (0,1)
JOIN sys.partition_schemes ps ON ps.data_space_id = i.data_space_id
JOIN sys.partition_functions pf ON pf.function_id = ps.function_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id = i.index_id
WHERE t.is_ms_shipped = 0
GROUP BY s.name, t.name, ps.name, pf.name
ORDER BY tbl;

PRINT '';
PRINT '=== 6. TEMPORAL TABLES (system-versioned) ===';
SELECT
    s.name + '.' + t.name AS tbl,
    h_s.name + '.' + h_t.name AS history_tbl
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
LEFT JOIN sys.tables h_t ON h_t.object_id = t.history_table_id
LEFT JOIN sys.schemas h_s ON h_s.schema_id = h_t.schema_id
WHERE t.temporal_type = 2  -- system-versioned
ORDER BY tbl;

PRINT '';
PRINT '=== 7. INDEXES SUMMARY ===';
SELECT
    SUM(CASE WHEN i.type = 1 THEN 1 ELSE 0 END) AS [clust],
    SUM(CASE WHEN i.type = 2 THEN 1 ELSE 0 END) AS [nonclust],
    SUM(CASE WHEN i.type = 5 THEN 1 ELSE 0 END) AS [clust_cs],
    SUM(CASE WHEN i.type = 6 THEN 1 ELSE 0 END) AS [nc_cs],
    SUM(CASE WHEN i.is_unique = 1 THEN 1 ELSE 0 END) AS [unq],
    SUM(CASE WHEN i.has_filter = 1 THEN 1 ELSE 0 END) AS [filt]
FROM sys.indexes i
JOIN sys.tables t ON t.object_id = i.object_id
WHERE t.is_ms_shipped = 0 AND i.type > 0;

PRINT '';
PRINT '=== 8. STORAGE FILES ===';
SELECT
    name, type_desc,
    physical_name,
    CAST(size * 8.0 / 1024 AS DECIMAL(10,1)) AS size_mb,
    growth, is_percent_growth
FROM sys.database_files
ORDER BY type_desc, name;

PRINT '';
PRINT '=== 9. TOP 10 ÍNDICES MUY GRANDES (page_count > 10K) ===';
SELECT TOP 10
    OBJECT_SCHEMA_NAME(ips.object_id) + '.' + OBJECT_NAME(ips.object_id) AS tbl,
    i.name AS idx,
    ips.page_count,
    ips.page_count * 8 / 1024 AS size_mb,
    CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,2)) AS frag_pct
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i ON i.object_id = ips.object_id AND i.index_id = ips.index_id
WHERE ips.page_count > 10000
ORDER BY ips.page_count DESC;

PRINT '';
PRINT '=== 10. AI/EVENT BUS HEALTH ===';
SELECT 'ai_events_unprocessed' AS metric, COUNT(*) AS value
FROM ai.events WHERE processed_at IS NULL;
SELECT 'audit_ledger_rows' AS metric, COUNT(*) AS value FROM dbo.audit_ledger;
SELECT 'audit_ledger_archive_rows' AS metric, COUNT(*) AS value FROM maintenance.audit_ledger_archive;
