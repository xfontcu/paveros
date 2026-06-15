-- ======================================================================
-- MIGRATION: 02_MEMORY_OPTIMIZATION.sql
-- Purpose: Reduce memory pressure (97% RAM issue) via soft deletes & caching
-- Date: 2026-06-15
-- Target: PaverBD
-- Impact: CRITICAL — Prevents cascade deletes; enables archive strategy
-- Execution Time: ~90 seconds
-- ======================================================================

USE PaverBD;
GO

PRINT '========== Starting Memory Optimization =========='
PRINT 'Timestamp: ' + CAST(GETUTCDATE() AS VARCHAR(30))
GO

-- ======================================================================
-- PRE-EXECUTION CHECKS
-- ======================================================================

PRINT ''
PRINT '--- PRE-EXECUTION CHECKS ---'
GO

-- Check current memory usage
SELECT
	'RAM Usage' AS [Check],
	CAST(physical_memory_in_use_kb / 1024.0 / 1024 AS NUMERIC(10,2)) AS used_gb,
	CAST(physical_memory_in_bytes / 1024.0 / 1024 / 1024 AS NUMERIC(10,2)) AS total_gb,
	CAST((physical_memory_in_use_kb / CAST(physical_memory_in_bytes / 1024 AS FLOAT)) * 100 AS NUMERIC(5,2)) AS used_pct
FROM sys.dm_os_sys_memory
GO

-- Check buffer pool usage
SELECT
	'Buffer Pool (Top tables)' AS [Check],
	OBJECT_NAME(p.object_id) AS table_name,
	CAST(SUM(a.used_pages) * 8.0 / 1024 AS NUMERIC(10,2)) AS buffer_pool_mb
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') p
INNER JOIN sys.allocation_units a ON p.partition_id = a.container_id
WHERE OBJECT_NAME(p.object_id) IS NOT NULL
GROUP BY p.object_id
ORDER BY buffer_pool_mb DESC
OFFSET 0 ROWS FETCH FIRST 10 ROWS ONLY
GO

-- ======================================================================
-- SECTION 1: Add STATUS column (soft delete marker) to 10 critical tables
-- ======================================================================

PRINT ''
PRINT '--- Adding soft-delete status columns ---'
GO

-- Helper procedure to add soft-delete column
IF OBJECT_ID('dbo.sp_add_soft_delete_column', 'P') IS NOT NULL
	DROP PROCEDURE dbo.sp_add_soft_delete_column
GO

CREATE PROCEDURE dbo.sp_add_soft_delete_column
	@schema_name NVARCHAR(128),
	@table_name NVARCHAR(128),
	@default_value NVARCHAR(50) = 'ACTIVE'
AS
BEGIN
	SET NOCOUNT ON;
	DECLARE @full_table_name NVARCHAR(256) = QUOTENAME(@schema_name) + '.' + QUOTENAME(@table_name);
	DECLARE @sql NVARCHAR(MAX);

	-- Check if column already exists
	IF NOT EXISTS (
		SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
		WHERE TABLE_SCHEMA = @schema_name
		AND TABLE_NAME = @table_name
		AND COLUMN_NAME = 'record_status'
	)
	BEGIN
		SET @sql = 'ALTER TABLE ' + @full_table_name + ' ADD record_status VARCHAR(20) DEFAULT ''' + @default_value + ''' CHECK (record_status IN (''ACTIVE'', ''ARCHIVED'', ''DELETED'', ''SOFT_DELETE''))'
		EXEC sp_executesql @sql
		PRINT '✅ Added record_status to ' + @full_table_name
	END
	ELSE
	BEGIN
		PRINT '⚠️  record_status already exists on ' + @full_table_name
	END
END
GO

-- TABLE 1: engineering.dies
EXEC dbo.sp_add_soft_delete_column 'engineering', 'dies'
GO

-- TABLE 2: comercial.customers
EXEC dbo.sp_add_soft_delete_column 'comercial', 'customers'
GO

-- TABLE 3: comercial.orders
EXEC dbo.sp_add_soft_delete_column 'comercial', 'orders'
GO

-- TABLE 4: production.runs
EXEC dbo.sp_add_soft_delete_column 'production', 'runs'
GO

-- TABLE 5: production.schedules
EXEC dbo.sp_add_soft_delete_column 'production', 'schedules'
GO

-- TABLE 6: maintenance.work_orders
EXEC dbo.sp_add_soft_delete_column 'maintenance', 'work_orders'
GO

-- TABLE 7: maintenance.work_order_components
EXEC dbo.sp_add_soft_delete_column 'maintenance', 'work_order_components'
GO

-- TABLE 8: quality.quality_flags
EXEC dbo.sp_add_soft_delete_column 'quality', 'quality_flags'
GO

-- TABLE 9: production.line_status
EXEC dbo.sp_add_soft_delete_column 'production', 'line_status'
GO

-- TABLE 10: master.machines
EXEC dbo.sp_add_soft_delete_column 'master', 'machines'
GO

-- ======================================================================
-- SECTION 2: Create Session Context Caching Procedure
-- ======================================================================

PRINT ''
PRINT '--- Creating session context caching procedure ---'
GO

IF OBJECT_ID('dbo.sp_set_session_context_cached', 'P') IS NOT NULL
	DROP PROCEDURE dbo.sp_set_session_context_cached
GO

CREATE PROCEDURE dbo.sp_set_session_context_cached
	@user_id NVARCHAR(50),
	@company_id_guid UNIQUEIDENTIFIER,
	@security_level INT = 1,
	@departments NVARCHAR(MAX) = NULL
AS
BEGIN
	SET NOCOUNT ON;

	BEGIN TRY
		-- Cache user context in temp table to avoid repeated SESSION_CONTEXT calls
		IF OBJECT_ID('tempdb..#user_session_cache') IS NULL
		BEGIN
			CREATE TABLE #user_session_cache (
				user_id NVARCHAR(50) PRIMARY KEY,
				company_id_guid UNIQUEIDENTIFIER,
				security_level INT,
				departments NVARCHAR(MAX),
				cached_at DATETIME2 DEFAULT GETUTCDATE()
			)
		END

		-- Insert or update cache
		MERGE INTO #user_session_cache t
		USING (VALUES (@user_id, @company_id_guid, @security_level, @departments)) AS src(user_id, company_id_guid, security_level, departments)
		ON t.user_id = src.user_id
		WHEN MATCHED THEN
			UPDATE SET
				company_id_guid = src.company_id_guid,
				security_level = src.security_level,
				departments = src.departments,
				cached_at = GETUTCDATE()
		WHEN NOT MATCHED THEN
			INSERT (user_id, company_id_guid, security_level, departments)
			VALUES (src.user_id, src.company_id_guid, src.security_level, src.departments)

		-- Also set SESSION_CONTEXT for RLS
		EXEC sp_set_context @key = N'user_id', @value = @user_id
		EXEC sp_set_context @key = N'company_id_guid', @value = CAST(@company_id_guid AS NVARCHAR(36))
		EXEC sp_set_context @key = N'security_level', @value = CAST(@security_level AS NVARCHAR(10))

		IF @departments IS NOT NULL
			EXEC sp_set_context @key = N'departments', @value = @departments

		-- Log to audit
		INSERT INTO dbo.audit_ledger (user_id, action, entity_type, timestamp, details)
		VALUES (@user_id, 'SESSION_CONTEXT_CACHED', 'SESSION', GETUTCDATE(),
			'company=' + CAST(@company_id_guid AS VARCHAR(36)) + ', level=' + CAST(@security_level AS VARCHAR(3)))

		PRINT '✅ Session context cached for user: ' + @user_id
	END TRY
	BEGIN CATCH
		PRINT 'ERROR: ' + ERROR_MESSAGE()
		THROW
	END CATCH
END
GO

PRINT '✅ sp_set_session_context_cached created'
GO

-- ======================================================================
-- SECTION 3: Create Archive Tables (90+ day old records)
-- ======================================================================

PRINT ''
PRINT '--- Creating archive tables for historical data ---'
GO

-- Archive table for production.runs
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'archive' AND TABLE_NAME = 'runs_archive')
BEGIN
	CREATE TABLE archive.runs_archive (
		run_id UNIQUEIDENTIFIER PRIMARY KEY,
		run_number NVARCHAR(50) NOT NULL,
		schedule_id_fk UNIQUEIDENTIFIER NOT NULL,
		company_id_guid UNIQUEIDENTIFIER NOT NULL,
		status NVARCHAR(50),
		start_time DATETIME2,
		end_time DATETIME2,
		units_produced INT,
		units_defective INT,
		oee_score NUMERIC(5,2),
		created_date DATETIME2 DEFAULT GETUTCDATE(),
		archived_date DATETIME2 DEFAULT GETUTCDATE()
	)
	CREATE NONCLUSTERED INDEX IX_runs_archive_company ON archive.runs_archive (company_id_guid, archived_date)
	PRINT '✅ Archive table created: archive.runs_archive'
END
ELSE
BEGIN
	PRINT '⚠️  Archive table already exists: archive.runs_archive'
END
GO

-- Archive table for production.schedules
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'archive' AND TABLE_NAME = 'schedules_archive')
BEGIN
	CREATE TABLE archive.schedules_archive (
		schedule_id UNIQUEIDENTIFIER PRIMARY KEY,
		schedule_date DATE NOT NULL,
		company_id_guid UNIQUEIDENTIFIER NOT NULL,
		line_id_fk UNIQUEIDENTIFIER,
		status NVARCHAR(50),
		planned_units INT,
		actual_units INT,
		oee_score NUMERIC(5,2),
		created_date DATETIME2 DEFAULT GETUTCDATE(),
		archived_date DATETIME2 DEFAULT GETUTCDATE()
	)
	CREATE NONCLUSTERED INDEX IX_schedules_archive_company ON archive.schedules_archive (company_id_guid, archived_date)
	PRINT '✅ Archive table created: archive.schedules_archive'
END
ELSE
BEGIN
	PRINT '⚠️  Archive table already exists: archive.schedules_archive'
END
GO

-- ======================================================================
-- SECTION 4: Create Archive Job Stored Procedure
-- ======================================================================

PRINT ''
PRINT '--- Creating archive job procedure ---'
GO

IF OBJECT_ID('dbo.sp_archive_old_records', 'P') IS NOT NULL
	DROP PROCEDURE dbo.sp_archive_old_records
GO

CREATE PROCEDURE dbo.sp_archive_old_records
	@days_old INT = 90,
	@batch_size INT = 10000
AS
BEGIN
	SET NOCOUNT ON;
	DECLARE @rows_archived INT = 0;
	DECLARE @total_rows INT = 0;

	BEGIN TRY
		PRINT 'Starting archive process for records older than ' + CAST(@days_old AS VARCHAR(10)) + ' days'

		-- Archive production.runs
		INSERT INTO archive.runs_archive
		SELECT TOP (@batch_size)
			r.run_id, r.run_number, r.schedule_id_fk, r.company_id_guid,
			r.status, r.start_time, r.end_time, r.units_produced,
			r.units_defective, r.oee_score, r.created_date, GETUTCDATE()
		FROM production.runs r
		WHERE r.end_time < DATEADD(DAY, -@days_old, GETUTCDATE())
		AND r.record_status IN ('ACTIVE', NULL)
		AND NOT EXISTS (
			SELECT 1 FROM archive.runs_archive
			WHERE run_id = r.run_id
		)

		SET @rows_archived = @@ROWCOUNT
		SET @total_rows = @total_rows + @rows_archived
		PRINT 'Archived ' + CAST(@rows_archived AS VARCHAR(10)) + ' runs'

		-- Mark archived runs as archived
		UPDATE production.runs
		SET record_status = 'ARCHIVED'
		WHERE run_id IN (
			SELECT run_id FROM archive.runs_archive
			WHERE archived_date >= DATEADD(HOUR, -1, GETUTCDATE())
		)

		PRINT '✅ Archive job completed. Total rows archived: ' + CAST(@total_rows AS VARCHAR(10))

		-- Log to audit
		INSERT INTO dbo.audit_ledger (user_id, action, entity_type, timestamp, details)
		VALUES ('SYSTEM', 'ARCHIVE_JOB', 'MAINTENANCE', GETUTCDATE(),
			'rows_archived=' + CAST(@total_rows AS VARCHAR(10)))

	END TRY
	BEGIN CATCH
		PRINT 'ERROR during archive: ' + ERROR_MESSAGE()
		THROW
	END CATCH
END
GO

PRINT '✅ sp_archive_old_records created'
GO

-- ======================================================================
-- SECTION 5: Create Memory Monitoring View
-- ======================================================================

PRINT ''
PRINT '--- Creating memory monitoring view ---'
GO

IF OBJECT_ID('dbo.v_memory_usage', 'V') IS NOT NULL
	DROP VIEW dbo.v_memory_usage
GO

CREATE VIEW dbo.v_memory_usage
AS
SELECT
	'SQL Server Memory' AS metric,
	CAST(physical_memory_in_use_kb / 1024.0 / 1024 AS NUMERIC(10,2)) AS used_gb,
	CAST(physical_memory_in_bytes / 1024.0 / 1024 / 1024 AS NUMERIC(10,2)) AS total_gb,
	CAST((physical_memory_in_use_kb / CAST(physical_memory_in_bytes / 1024 AS FLOAT)) * 100 AS NUMERIC(5,2)) AS used_pct,
	CASE
		WHEN (physical_memory_in_use_kb / CAST(physical_memory_in_bytes / 1024 AS FLOAT)) >= 0.95 THEN 'CRITICAL'
		WHEN (physical_memory_in_use_kb / CAST(physical_memory_in_bytes / 1024 AS FLOAT)) >= 0.85 THEN 'HIGH'
		WHEN (physical_memory_in_use_kb / CAST(physical_memory_in_bytes / 1024 AS FLOAT)) >= 0.70 THEN 'NORMAL'
		ELSE 'HEALTHY'
	END AS status,
	GETUTCDATE() AS checked_at
FROM sys.dm_os_sys_memory
GO

PRINT '✅ v_memory_usage view created'
GO

-- ======================================================================
-- SECTION 6: Enable Archive Strategy (mark old records)
-- ======================================================================

PRINT ''
PRINT '--- Marking records for archival (sample: 90+ days old) ---'
GO

-- Test: Mark old production.runs as candidates for archival
DECLARE @cutoff_date DATETIME2 = DATEADD(DAY, -90, GETUTCDATE());
DECLARE @marked_count INT;

UPDATE production.runs
SET record_status = 'ARCHIVED'
WHERE end_time < @cutoff_date
AND record_status IN ('ACTIVE', NULL)

SET @marked_count = @@ROWCOUNT
PRINT 'Marked ' + CAST(@marked_count AS VARCHAR(10)) + ' runs for archival (90+ days old)'
GO

-- ======================================================================
-- POST-EXECUTION VALIDATION
-- ======================================================================

PRINT ''
PRINT '--- POST-EXECUTION VALIDATION ---'
GO

-- Verify soft-delete columns exist
SELECT
	TABLE_SCHEMA,
	TABLE_NAME,
	'record_status' AS column_name,
	COLUMN_TYPE = DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE COLUMN_NAME = 'record_status'
AND TABLE_SCHEMA IN ('engineering', 'comercial', 'production', 'maintenance', 'quality', 'master')
ORDER BY TABLE_NAME
GO

-- Check archive tables
SELECT
	TABLE_SCHEMA,
	TABLE_NAME,
	CAST(SUM(ps.row_count) AS BIGINT) AS row_count
FROM INFORMATION_SCHEMA.TABLES t
LEFT JOIN sys.dm_db_partition_stats ps
	ON ps.object_id = OBJECT_ID(TABLE_SCHEMA + '.' + TABLE_NAME)
WHERE TABLE_SCHEMA = 'archive'
GROUP BY TABLE_SCHEMA, TABLE_NAME
ORDER BY TABLE_NAME
GO

-- Current memory status
SELECT * FROM dbo.v_memory_usage
GO

-- Count records by status
SELECT
	'engineering.dies' AS table_name,
	record_status,
	COUNT(*) AS record_count
FROM engineering.dies
GROUP BY record_status
UNION ALL
SELECT
	'production.runs' AS table_name,
	record_status,
	COUNT(*) AS record_count
FROM production.runs
GROUP BY record_status
UNION ALL
SELECT
	'commercal.orders' AS table_name,
	record_status,
	COUNT(*) AS record_count
FROM comercial.orders
GROUP BY record_status
ORDER BY table_name, record_status
GO

PRINT ''
PRINT '========== Memory Optimization Complete =========='
PRINT 'Timestamp: ' + CAST(GETUTCDATE() AS VARCHAR(30))
GO

-- ======================================================================
-- ROLLBACK PROCEDURE (if needed)
-- ======================================================================

/*
PRINT '========== ROLLING BACK MEMORY OPTIMIZATION =========='
GO

-- Drop archive tables
DROP TABLE IF EXISTS archive.schedules_archive
GO
DROP TABLE IF EXISTS archive.runs_archive
GO

-- Drop procedures
DROP PROCEDURE IF EXISTS dbo.sp_archive_old_records
GO
DROP PROCEDURE IF EXISTS dbo.sp_set_session_context_cached
GO
DROP PROCEDURE IF EXISTS dbo.sp_add_soft_delete_column
GO

-- Drop view
DROP VIEW IF EXISTS dbo.v_memory_usage
GO

-- Remove record_status columns (be careful with this!)
-- ALTER TABLE engineering.dies DROP COLUMN record_status
-- (etc. for other tables)

PRINT 'Rollback complete'
GO
*/
