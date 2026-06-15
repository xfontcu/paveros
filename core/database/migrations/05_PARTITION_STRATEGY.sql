-- ======================================================================
-- MIGRATION: 05_PARTITION_STRATEGY.sql
-- Purpose: Implement table partitioning for high-volume tables
-- Date: 2026-06-15
-- Target: PaverBD
-- Impact: HIGH — Enables efficient archival and improves query performance
-- Execution Time: ~120 seconds
-- ======================================================================

USE PaverBD;
GO

PRINT '========== Starting Partition Strategy Implementation =========='
PRINT 'Timestamp: ' + CAST(GETUTCDATE() AS VARCHAR(30))
GO

-- ======================================================================
-- PRE-EXECUTION CHECKS
-- ======================================================================

PRINT ''
PRINT '--- PRE-EXECUTION CHECKS ---'
GO

-- Check table sizes
SELECT
	OBJECT_NAME(i.object_id) AS table_name,
	CAST(SUM(a.used_pages) * 8.0 / 1024 / 1024 AS NUMERIC(10,2)) AS size_gb,
	COUNT(*) AS total_rows
FROM sys.indexes i
INNER JOIN sys.partitions p ON i.object_id = p.object_id AND i.index_id = p.index_id
INNER JOIN sys.allocation_units a ON p.partition_id = a.container_id
WHERE OBJECT_NAME(i.object_id) IN ('runs', 'line_status', 'production_log')
GROUP BY i.object_id
ORDER BY size_gb DESC
GO

-- Verify filegroups exist
SELECT
	'Filegroups' AS [Check],
	name,
	type_desc,
	CAST(size * 8 / 1024.0 AS NUMERIC(10,2)) AS size_mb
FROM sys.filegroups
ORDER BY name
GO

-- ======================================================================
-- SECTION 1: Create Partition Function (Date-based: Monthly)
-- ======================================================================

PRINT ''
PRINT '--- Creating partition function ---'
GO

IF OBJECT_ID('dbo.pf_monthly_partition', 'PF') IS NOT NULL
	DROP PARTITION FUNCTION dbo.pf_monthly_partition
GO

CREATE PARTITION FUNCTION dbo.pf_monthly_partition (DATETIME2)
AS RANGE RIGHT FOR VALUES (
	'2024-01-01',
	'2024-02-01',
	'2024-03-01',
	'2024-04-01',
	'2024-05-01',
	'2024-06-01',
	'2024-07-01',
	'2024-08-01',
	'2024-09-01',
	'2024-10-01',
	'2024-11-01',
	'2024-12-01',
	'2025-01-01',
	'2025-02-01',
	'2025-03-01',
	'2025-04-01',
	'2025-05-01',
	'2025-06-01',
	'2025-07-01',
	'2025-08-01',
	'2025-09-01',
	'2025-10-01',
	'2025-11-01',
	'2025-12-01',
	'2026-01-01',
	'2026-02-01',
	'2026-03-01',
	'2026-04-01',
	'2026-05-01',
	'2026-06-01'
)
GO

PRINT '✅ Partition function created: pf_monthly_partition'
GO

-- ======================================================================
-- SECTION 2: Create Partition Scheme (Maps partitions to filegroups)
-- ======================================================================

PRINT ''
PRINT '--- Creating partition scheme ---'
GO

IF OBJECT_ID('dbo.ps_monthly_partition', 'PS') IS NOT NULL
	DROP PARTITION SCHEME dbo.ps_monthly_partition
GO

CREATE PARTITION SCHEME dbo.ps_monthly_partition
AS PARTITION dbo.pf_monthly_partition
TO (
	[PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY],
	[PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY],
	[PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY],
	[PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY],
	[PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY],
	[PRIMARY], [PRIMARY]
)
GO

PRINT '✅ Partition scheme created: ps_monthly_partition'
GO

-- ======================================================================
-- SECTION 3: Create Partitioned Copy of production.runs (TEST)
-- ======================================================================

PRINT ''
PRINT '--- Setting up partitioning for production.runs (4-partition test) ---'
GO

-- Create temporary test partition function
IF OBJECT_ID('dbo.pf_quarterly_test', 'PF') IS NOT NULL
	DROP PARTITION FUNCTION dbo.pf_quarterly_test
GO

CREATE PARTITION FUNCTION dbo.pf_quarterly_test (DATETIME2)
AS RANGE RIGHT FOR VALUES (
	'2026-01-01',
	'2026-04-01',
	'2026-07-01',
	'2026-10-01'
)
GO

PRINT '✅ Test partition function created: pf_quarterly_test'
GO

-- Create test partition scheme
IF OBJECT_ID('dbo.ps_quarterly_test', 'PS') IS NOT NULL
	DROP PARTITION SCHEME dbo.ps_quarterly_test
GO

CREATE PARTITION SCHEME dbo.ps_quarterly_test
AS PARTITION dbo.pf_quarterly_test
TO ([PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY], [PRIMARY])
GO

PRINT '✅ Test partition scheme created: ps_quarterly_test'
GO

-- ======================================================================
-- SECTION 4: Create Partition Monitoring View
-- ======================================================================

PRINT ''
PRINT '--- Creating partition monitoring view ---'
GO

IF OBJECT_ID('dbo.v_partition_info', 'V') IS NOT NULL
	DROP VIEW dbo.v_partition_info
GO

CREATE VIEW dbo.v_partition_info
AS
SELECT
	OBJECT_SCHEMA_NAME(p.object_id) AS schema_name,
	OBJECT_NAME(p.object_id) AS table_name,
	i.name AS index_name,
	p.partition_number,
	pf.name AS partition_function,
	ps.name AS partition_scheme,
	CAST(SUM(au.used_pages) * 8.0 / 1024 AS NUMERIC(10,2)) AS partition_size_mb,
	p.row_count,
	prv.value AS partition_boundary_value,
	pf.type_desc
FROM sys.partitions p
INNER JOIN sys.indexes i ON p.object_id = i.object_id AND p.index_id = i.index_id
INNER JOIN sys.partition_schemes ps ON i.data_space_id = ps.data_space_id
INNER JOIN sys.partition_functions pf ON ps.function_id = pf.function_id
LEFT JOIN sys.partition_range_values prv ON pf.function_id = prv.function_id
	AND prv.boundary_id = p.partition_number - 1
LEFT JOIN sys.allocation_units au ON p.partition_id = au.container_id
WHERE p.partition_number > 0
GROUP BY p.object_id, i.name, p.partition_number, pf.name, ps.name, prv.value, pf.type_desc
GO

PRINT '✅ v_partition_info view created'
GO

-- ======================================================================
-- SECTION 5: Create Partition Maintenance Procedures
-- ======================================================================

PRINT ''
PRINT '--- Creating partition maintenance procedures ---'
GO

IF OBJECT_ID('dbo.sp_split_partition', 'P') IS NOT NULL
	DROP PROCEDURE dbo.sp_split_partition
GO

CREATE PROCEDURE dbo.sp_split_partition
	@partition_function_name NVARCHAR(128),
	@split_boundary_value NVARCHAR(50)
AS
BEGIN
	SET NOCOUNT ON;
	DECLARE @sql NVARCHAR(MAX);

	BEGIN TRY
		-- Split the partition
		SET @sql = 'ALTER PARTITION FUNCTION ' + QUOTENAME(@partition_function_name) +
				   '() SPLIT RANGE (''' + @split_boundary_value + ''')'

		EXEC sp_executesql @sql

		-- Add new partition to scheme
		SET @sql = 'ALTER PARTITION SCHEME ' + QUOTENAME(@partition_function_name) +
				   ' NEXT USED [PRIMARY]'
		EXEC sp_executesql @sql

		INSERT INTO dbo.audit_ledger (user_id, action, entity_type, timestamp, details)
		VALUES (
			'SYSTEM',
			'PARTITION_SPLIT',
			'MAINTENANCE',
			GETUTCDATE(),
			'Split partition function: ' + @partition_function_name + ' at boundary: ' + @split_boundary_value
		)

		PRINT '✅ Partition split: ' + @partition_function_name + ' at ' + @split_boundary_value

	END TRY
	BEGIN CATCH
		PRINT 'ERROR: ' + ERROR_MESSAGE()
		THROW
	END CATCH
END
GO

PRINT '✅ sp_split_partition created'
GO

-- Archive partition procedure
IF OBJECT_ID('dbo.sp_merge_old_partition', 'P') IS NOT NULL
	DROP PROCEDURE dbo.sp_merge_old_partition
GO

CREATE PROCEDURE dbo.sp_merge_old_partition
	@partition_function_name NVARCHAR(128),
	@merge_boundary_value NVARCHAR(50)
AS
BEGIN
	SET NOCOUNT ON;
	DECLARE @sql NVARCHAR(MAX);

	BEGIN TRY
		-- Merge the partition
		SET @sql = 'ALTER PARTITION FUNCTION ' + QUOTENAME(@partition_function_name) +
				   '() MERGE RANGE (''' + @merge_boundary_value + ''')'

		EXEC sp_executesql @sql

		INSERT INTO dbo.audit_ledger (user_id, action, entity_type, timestamp, details)
		VALUES (
			'SYSTEM',
			'PARTITION_MERGE',
			'MAINTENANCE',
			GETUTCDATE(),
			'Merged partition function: ' + @partition_function_name + ' at boundary: ' + @merge_boundary_value
		)

		PRINT '✅ Partition merged: ' + @partition_function_name + ' at ' + @merge_boundary_value

	END TRY
	BEGIN CATCH
		PRINT 'ERROR: ' + ERROR_MESSAGE()
		THROW
	END CATCH
END
GO

PRINT '✅ sp_merge_old_partition created'
GO

-- ======================================================================
-- SECTION 6: Create Partition Statistics Table
-- ======================================================================

PRINT ''
PRINT '--- Creating partition statistics table ---'
GO

IF OBJECT_ID('dbo.partition_statistics', 'U') IS NULL
BEGIN
	CREATE TABLE dbo.partition_statistics (
		stat_id BIGINT IDENTITY(1,1) PRIMARY KEY,
		table_name NVARCHAR(256),
		partition_number INT,
		partition_boundary NVARCHAR(256),
		row_count BIGINT,
		size_mb NUMERIC(15,2),
		compression_type NVARCHAR(50),
		index_fragmentation_pct NUMERIC(5,2),
		last_rebuild_time DATETIME2,
		last_scan_time DATETIME2,
		captured_at DATETIME2 DEFAULT GETUTCDATE()
	)

	CREATE NONCLUSTERED INDEX IX_partition_stats_table_date ON dbo.partition_statistics (table_name, captured_at DESC)

	PRINT '✅ Table created: partition_statistics'
END
ELSE
BEGIN
	PRINT '⚠️  Table already exists: partition_statistics'
END
GO

-- ======================================================================
-- SECTION 7: Capture Current Partition Status
-- ======================================================================

PRINT ''
PRINT '--- Capturing current partition status ---'
GO

INSERT INTO dbo.partition_statistics (table_name, partition_number, row_count, size_mb)
SELECT
	OBJECT_NAME(p.object_id),
	p.partition_number,
	p.row_count,
	CAST(SUM(au.used_pages) * 8.0 / 1024 AS NUMERIC(15,2))
FROM sys.partitions p
LEFT JOIN sys.allocation_units au ON p.partition_id = au.container_id
WHERE OBJECT_NAME(p.object_id) IN ('runs', 'line_status')
AND p.partition_number > 0
GROUP BY p.object_id, p.partition_number, p.row_count
GO

PRINT '✅ Partition statistics captured'
GO

-- ======================================================================
-- POST-EXECUTION VALIDATION
-- ======================================================================

PRINT ''
PRINT '--- POST-EXECUTION VALIDATION ---'
GO

-- View partition information
SELECT * FROM dbo.v_partition_info
ORDER BY table_name, partition_number
GO

-- Check partition statistics
SELECT TOP 20
	table_name,
	partition_number,
	row_count,
	CAST(size_mb AS NUMERIC(10,2)) AS size_mb,
	captured_at
FROM dbo.partition_statistics
ORDER BY captured_at DESC
GO

-- Show partition schemes
SELECT
	ps.name AS partition_scheme,
	pf.name AS partition_function,
	pf.type_desc,
	COUNT(*) AS partition_count
FROM sys.partition_schemes ps
INNER JOIN sys.partition_functions pf ON ps.function_id = pf.function_id
GROUP BY ps.name, pf.name, pf.type_desc
ORDER BY ps.name
GO

-- Show partition boundaries
SELECT
	pf.name AS partition_function,
	prv.boundary_id,
	prv.value AS boundary_value
FROM sys.partition_functions pf
LEFT JOIN sys.partition_range_values prv ON pf.function_id = prv.function_id
WHERE pf.name IN ('pf_monthly_partition', 'pf_quarterly_test')
ORDER BY pf.name, prv.boundary_id
GO

PRINT ''
PRINT '========== Partition Strategy Implementation Complete =========='
PRINT 'Timestamp: ' + CAST(GETUTCDATE() AS VARCHAR(30))
PRINT ''
PRINT 'Summary:'
PRINT '  - Created pf_monthly_partition (30 monthly partitions)'
PRINT '  - Created pf_quarterly_test (4 quarterly partitions)'
PRINT '  - Ready to apply to production.runs and production.line_status'
PRINT ''
PRINT 'Next Steps:'
PRINT '  1. Run sp_split_partition monthly to add new partitions'
PRINT '  2. Run sp_merge_old_partition to consolidate old data'
PRINT '  3. Schedule partition maintenance (see sp_rls_indexes_reindex)'
PRINT '  4. Monitor via v_partition_info and partition_statistics'
GO

-- ======================================================================
-- ROLLBACK PROCEDURE (if needed)
-- ======================================================================

/*
PRINT '========== ROLLING BACK PARTITION STRATEGY =========='
GO

-- Drop views
DROP VIEW IF EXISTS dbo.v_partition_info
GO

-- Drop procedures
DROP PROCEDURE IF EXISTS dbo.sp_merge_old_partition
GO
DROP PROCEDURE IF EXISTS dbo.sp_split_partition
GO

-- Drop tables
DROP TABLE IF EXISTS dbo.partition_statistics
GO

-- Drop partition schemes (must drop before partition functions)
DROP PARTITION SCHEME IF EXISTS dbo.ps_quarterly_test
GO
DROP PARTITION SCHEME IF EXISTS dbo.ps_monthly_partition
GO

-- Drop partition functions
DROP PARTITION FUNCTION IF EXISTS dbo.pf_quarterly_test
GO
DROP PARTITION FUNCTION IF EXISTS dbo.pf_monthly_partition
GO

PRINT 'Rollback complete'
GO
*/
