-- ======================================================================
-- MIGRATION: 01_RLS_INDEXES.sql
-- Purpose: Create NONCLUSTERED RLS indexes on critical tables
-- Date: 2026-06-15
-- Target: PaverBD
-- Impact: HIGH — Enables efficient RLS filtering; reduces full table scans
-- Execution Time: ~45 seconds
-- ======================================================================

USE PaverBD;
GO

PRINT '========== Starting RLS Index Creation =========='
PRINT 'Timestamp: ' + CAST(GETUTCDATE() AS VARCHAR(30))
GO

-- ======================================================================
-- PRE-EXECUTION CHECKS
-- ======================================================================

PRINT ''
PRINT '--- PRE-EXECUTION CHECKS ---'
GO

-- Check SQL Server version (SQL 2017+)
DECLARE @version INT = @@MICROSOFTVERSION / 0x1000000;
PRINT 'SQL Server Version: ' + CAST(@version AS VARCHAR(10));

IF @version < 14
BEGIN
	RAISERROR('SQL Server 2017+ required for this migration', 16, 1);
END
GO

-- Check current index count
SELECT
	'Pre-Migration Index Count' AS [Check],
	COUNT(*) AS index_count
FROM sys.indexes
WHERE name LIKE 'IX_%RLS%'
GO

-- Check table sizes before indexing
SELECT
	OBJECT_NAME(i.object_id) AS table_name,
	CAST(SUM(a.used_pages) * 8.0 / 1024 AS NUMERIC(10,2)) AS used_mb
FROM sys.indexes i
INNER JOIN sys.partitions p ON i.object_id = p.object_id AND i.index_id = p.index_id
INNER JOIN sys.allocation_units a ON p.partition_id = a.container_id
WHERE OBJECT_NAME(i.object_id) IN (
	'dies', 'customers', 'orders', 'schedules', 'runs',
	'quality_flags', 'work_orders'
)
GROUP BY i.object_id
ORDER BY used_mb DESC
GO

-- ======================================================================
-- TABLE 1: engineering.dies (RLS filter: company_id_guid)
-- ======================================================================

PRINT ''
PRINT '--- Creating index on engineering.dies ---'
GO

IF NOT EXISTS (
	SELECT 1 FROM sys.indexes
	WHERE object_id = OBJECT_ID('engineering.dies')
	AND name = 'IX_dies_RLS_20260615'
)
BEGIN
	CREATE NONCLUSTERED INDEX IX_dies_RLS_20260615
	ON engineering.dies (company_id_guid, die_id)
	INCLUDE (
		die_code,
		die_name,
		status,
		last_maintenance_date,
		next_scheduled_maintenance,
		regrind_count,
		total_lifespan_hours
	)
	WITH (FILLFACTOR = 90)
	GO
	PRINT '✅ Index created: IX_dies_RLS_20260615'
END
ELSE
BEGIN
	PRINT '⚠️  Index already exists: IX_dies_RLS_20260615'
END
GO

-- ======================================================================
-- TABLE 2: comercial.customers (RLS filter: company_id_guid)
-- ======================================================================

PRINT ''
PRINT '--- Creating index on comercial.customers ---'
GO

IF NOT EXISTS (
	SELECT 1 FROM sys.indexes
	WHERE object_id = OBJECT_ID('comercial.customers')
	AND name = 'IX_customers_RLS_20260615'
)
BEGIN
	CREATE NONCLUSTERED INDEX IX_customers_RLS_20260615
	ON comercial.customers (company_id_guid, customer_id)
	INCLUDE (
		customer_code,
		customer_name,
		business_type,
		status,
		credit_limit,
		payment_terms
	)
	WITH (FILLFACTOR = 90)
	GO
	PRINT '✅ Index created: IX_customers_RLS_20260615'
END
ELSE
BEGIN
	PRINT '⚠️  Index already exists: IX_customers_RLS_20260615'
END
GO

-- ======================================================================
-- TABLE 3: comercial.orders (RLS filter: company_id_guid)
-- ======================================================================

PRINT ''
PRINT '--- Creating index on comercial.orders ---'
GO

IF NOT EXISTS (
	SELECT 1 FROM sys.indexes
	WHERE object_id = OBJECT_ID('comercial.orders')
	AND name = 'IX_orders_RLS_20260615'
)
BEGIN
	CREATE NONCLUSTERED INDEX IX_orders_RLS_20260615
	ON comercial.orders (company_id_guid, order_id)
	INCLUDE (
		order_number,
		customer_id_fk,
		order_date,
		status,
		total_amount,
		promised_date
	)
	WITH (FILLFACTOR = 90)
	GO
	PRINT '✅ Index created: IX_orders_RLS_20260615'
END
ELSE
BEGIN
	PRINT '⚠️  Index already exists: IX_orders_RLS_20260615'
END
GO

-- ======================================================================
-- TABLE 4: production.schedules (RLS filter: company_id_guid)
-- ======================================================================

PRINT ''
PRINT '--- Creating index on production.schedules ---'
GO

IF NOT EXISTS (
	SELECT 1 FROM sys.indexes
	WHERE object_id = OBJECT_ID('production.schedules')
	AND name = 'IX_schedules_RLS_20260615'
)
BEGIN
	CREATE NONCLUSTERED INDEX IX_schedules_RLS_20260615
	ON production.schedules (company_id_guid, schedule_id)
	INCLUDE (
		schedule_date,
		status,
		line_id_fk,
		planned_units,
		actual_units,
		oee_score
	)
	WITH (FILLFACTOR = 90)
	GO
	PRINT '✅ Index created: IX_schedules_RLS_20260615'
END
ELSE
BEGIN
	PRINT '⚠️  Index already exists: IX_schedules_RLS_20260615'
END
GO

-- ======================================================================
-- TABLE 5: production.runs (RLS filter: company_id_guid)
-- ======================================================================

PRINT ''
PRINT '--- Creating index on production.runs ---'
GO

IF NOT EXISTS (
	SELECT 1 FROM sys.indexes
	WHERE object_id = OBJECT_ID('production.runs')
	AND name = 'IX_runs_RLS_20260615'
)
BEGIN
	CREATE NONCLUSTERED INDEX IX_runs_RLS_20260615
	ON production.runs (company_id_guid, run_id)
	INCLUDE (
		run_number,
		schedule_id_fk,
		status,
		start_time,
		end_time,
		units_produced,
		units_defective
	)
	WITH (FILLFACTOR = 90)
	GO
	PRINT '✅ Index created: IX_runs_RLS_20260615'
END
ELSE
BEGIN
	PRINT '⚠️  Index already exists: IX_runs_RLS_20260615'
END
GO

-- ======================================================================
-- TABLE 6: quality.quality_flags (RLS filter: company_id_guid)
-- ======================================================================

PRINT ''
PRINT '--- Creating index on quality.quality_flags ---'
GO

IF NOT EXISTS (
	SELECT 1 FROM sys.indexes
	WHERE object_id = OBJECT_ID('quality.quality_flags')
	AND name = 'IX_quality_flags_RLS_20260615'
)
BEGIN
	CREATE NONCLUSTERED INDEX IX_quality_flags_RLS_20260615
	ON quality.quality_flags (company_id_guid, flag_id)
	INCLUDE (
		run_id_fk,
		flag_type,
		severity,
		description,
		created_date,
		resolved_date
	)
	WITH (FILLFACTOR = 90)
	GO
	PRINT '✅ Index created: IX_quality_flags_RLS_20260615'
END
ELSE
BEGIN
	PRINT '⚠️  Index already exists: IX_quality_flags_RLS_20260615'
END
GO

-- ======================================================================
-- TABLE 7: maintenance.work_orders (RLS filter: company_id_guid)
-- ======================================================================

PRINT ''
PRINT '--- Creating index on maintenance.work_orders ---'
GO

IF NOT EXISTS (
	SELECT 1 FROM sys.indexes
	WHERE object_id = OBJECT_ID('maintenance.work_orders')
	AND name = 'IX_work_orders_RLS_20260615'
)
BEGIN
	CREATE NONCLUSTERED INDEX IX_work_orders_RLS_20260615
	ON maintenance.work_orders (company_id_guid, work_order_id)
	INCLUDE (
		work_order_number,
		machine_id_fk,
		maintenance_type,
		status,
		requested_date,
		completed_date,
		technician_id_fk
	)
	WITH (FILLFACTOR = 90)
	GO
	PRINT '✅ Index created: IX_work_orders_RLS_20260615'
END
ELSE
BEGIN
	PRINT '⚠️  Index already exists: IX_work_orders_RLS_20260615'
END
GO

-- ======================================================================
-- SUPPLEMENTARY INDEXES: STATUS + COMPANY_ID (High-frequency filters)
-- ======================================================================

PRINT ''
PRINT '--- Creating supplementary status indexes ---'
GO

-- production.runs status filter
IF NOT EXISTS (
	SELECT 1 FROM sys.indexes
	WHERE object_id = OBJECT_ID('production.runs')
	AND name = 'IX_runs_status_company_20260615'
)
BEGIN
	CREATE NONCLUSTERED INDEX IX_runs_status_company_20260615
	ON production.runs (company_id_guid, status, run_id)
	INCLUDE (run_number, schedule_id_fk, start_time)
	WITH (FILLFACTOR = 90)
	GO
	PRINT '✅ Index created: IX_runs_status_company_20260615'
END
ELSE
BEGIN
	PRINT '⚠️  Index already exists: IX_runs_status_company_20260615'
END
GO

-- ======================================================================
-- POST-EXECUTION VALIDATION
-- ======================================================================

PRINT ''
PRINT '--- POST-EXECUTION VALIDATION ---'
GO

-- Verify all indexes created
SELECT
	OBJECT_NAME(i.object_id) AS table_name,
	i.name AS index_name,
	i.type_desc AS index_type,
	COUNT(*) AS column_count
FROM sys.indexes i
INNER JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
WHERE i.name LIKE 'IX_%RLS%' OR i.name LIKE 'IX_%company%'
GROUP BY i.object_id, i.name, i.type_desc
ORDER BY OBJECT_NAME(i.object_id), i.name
GO

-- Check index statistics
SELECT
	OBJECT_NAME(i.object_id) AS table_name,
	i.name AS index_name,
	s.user_updates AS [Updates],
	s.user_seeks AS [Seeks],
	s.user_scans AS [Scans],
	s.user_lookups AS [Lookups],
	CAST(s.last_user_seek AS VARCHAR(30)) AS last_seek_time
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats s
	ON i.object_id = s.object_id
	AND i.index_id = s.index_id
	AND s.database_id = DB_ID()
WHERE (i.name LIKE 'IX_%RLS%' OR i.name LIKE 'IX_%company%')
	AND OBJECT_NAME(i.object_id) IN (
		'dies', 'customers', 'orders', 'schedules', 'runs',
		'quality_flags', 'work_orders'
	)
ORDER BY OBJECT_NAME(i.object_id)
GO

-- Check index fragmentation
SELECT
	OBJECT_NAME(i.object_id) AS table_name,
	i.name AS index_name,
	CAST(ips.avg_fragmentation_in_percent AS NUMERIC(5,2)) AS fragmentation_pct,
	ips.page_count,
	CASE
		WHEN ips.avg_fragmentation_in_percent < 10 THEN 'Healthy'
		WHEN ips.avg_fragmentation_in_percent < 30 THEN 'Reorganize'
		ELSE 'Rebuild'
	END AS action_needed
FROM sys.indexes i
INNER JOIN sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
	ON i.object_id = ips.object_id
	AND i.index_id = ips.index_id
WHERE (i.name LIKE 'IX_%RLS%' OR i.name LIKE 'IX_%company%')
	AND ips.page_count > 100
ORDER BY fragmentation_pct DESC
GO

PRINT ''
PRINT '========== RLS Index Creation Complete =========='
PRINT 'Timestamp: ' + CAST(GETUTCDATE() AS VARCHAR(30))
GO

-- ======================================================================
-- ROLLBACK PROCEDURE (if needed)
-- ======================================================================

/*
PRINT '========== ROLLING BACK RLS INDEXES =========='
GO

DROP INDEX IF EXISTS IX_dies_RLS_20260615 ON engineering.dies
GO
DROP INDEX IF EXISTS IX_customers_RLS_20260615 ON comercial.customers
GO
DROP INDEX IF EXISTS IX_orders_RLS_20260615 ON comercial.orders
GO
DROP INDEX IF EXISTS IX_schedules_RLS_20260615 ON production.schedules
GO
DROP INDEX IF EXISTS IX_runs_RLS_20260615 ON production.runs
GO
DROP INDEX IF EXISTS IX_quality_flags_RLS_20260615 ON quality.quality_flags
GO
DROP INDEX IF EXISTS IX_work_orders_RLS_20260615 ON maintenance.work_orders
GO
DROP INDEX IF EXISTS IX_runs_status_company_20260615 ON production.runs
GO

PRINT 'Rollback complete'
GO
*/
