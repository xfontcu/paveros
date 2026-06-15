-- ======================================================================
-- MIGRATION: 04_POOL_HEALTH.sql
-- Purpose: Monitor and manage connection pool health
-- Date: 2026-06-15
-- Target: PaverBD
-- Impact: MEDIUM — Enables proactive connection pool monitoring
-- Execution Time: ~30 seconds
-- ======================================================================

USE PaverBD;
GO

PRINT '========== Starting Connection Pool Health Setup =========='
PRINT 'Timestamp: ' + CAST(GETUTCDATE() AS VARCHAR(30))
GO

-- ======================================================================
-- PRE-EXECUTION CHECKS
-- ======================================================================

PRINT ''
PRINT '--- PRE-EXECUTION CHECKS ---'
GO

-- Check current connection count
SELECT
	'Current Connections' AS [Check],
	COUNT(*) AS active_connections,
	CAST(AVG(DATEDIFF(SECOND, login_time, GETUTCDATE())) AS INT) AS avg_session_age_seconds
FROM sys.dm_exec_sessions
WHERE database_id = DB_ID()
AND session_id > 50 -- Exclude system sessions
GO

-- Check for connection leaks
SELECT
	'Connection Status' AS [Check],
	s.status AS connection_status,
	COUNT(*) AS connection_count
FROM sys.dm_exec_sessions s
WHERE s.database_id = DB_ID()
AND s.session_id > 50
GROUP BY s.status
ORDER BY connection_count DESC
GO

-- ======================================================================
-- SECTION 1: Create Pool Metrics Table
-- ======================================================================

PRINT ''
PRINT '--- Creating connection pool metrics table ---'
GO

IF OBJECT_ID('dbo.connection_pool_metrics', 'U') IS NULL
BEGIN
	CREATE TABLE dbo.connection_pool_metrics (
		metric_id BIGINT IDENTITY(1,1) PRIMARY KEY,
		pool_name NVARCHAR(128) NOT NULL,
		application_name NVARCHAR(256),
		total_connections INT,
		active_connections INT,
		idle_connections INT,
		waiting_connections INT,
		max_pool_size INT,
		min_pool_size INT,
		avg_checkout_time_ms NUMERIC(10,2),
		max_checkout_time_ms INT,
		checkout_timeout_errors INT,
		total_checkouts BIGINT,
		failed_checkouts INT,
		pool_fragmentation_pct NUMERIC(5,2),
		health_status NVARCHAR(50),
		captured_at DATETIME2 DEFAULT GETUTCDATE(),
		captured_by NVARCHAR(128) DEFAULT SUSER_NAME()
	)

	-- Create indexes
	CREATE NONCLUSTERED INDEX IX_pool_metrics_timestamp ON dbo.connection_pool_metrics (captured_at, pool_name)
	CREATE NONCLUSTERED INDEX IX_pool_metrics_name ON dbo.connection_pool_metrics (pool_name, captured_at DESC)

	PRINT '✅ Table created: connection_pool_metrics'
END
ELSE
BEGIN
	PRINT '⚠️  Table already exists: connection_pool_metrics'
END
GO

-- ======================================================================
-- SECTION 2: Create Session Duration Tracking Table
-- ======================================================================

PRINT ''
PRINT '--- Creating session duration tracking table ---'
GO

IF OBJECT_ID('dbo.session_duration_tracking', 'U') IS NULL
BEGIN
	CREATE TABLE dbo.session_duration_tracking (
		tracking_id BIGINT IDENTITY(1,1) PRIMARY KEY,
		session_id INT,
		host_name NVARCHAR(256),
		login_name NVARCHAR(256),
		application_name NVARCHAR(256),
		session_start_time DATETIME2,
		session_end_time DATETIME2 NULL,
		duration_seconds INT,
		queries_executed INT,
		total_cpu_ms BIGINT,
		total_memory_mb INT,
		total_io_reads BIGINT,
		total_io_writes BIGINT,
		status NVARCHAR(50),
		recorded_at DATETIME2 DEFAULT GETUTCDATE()
	)

	CREATE NONCLUSTERED INDEX IX_session_tracking_duration ON dbo.session_duration_tracking (duration_seconds DESC, recorded_at)
	CREATE NONCLUSTERED INDEX IX_session_tracking_login ON dbo.session_duration_tracking (login_name, recorded_at)

	PRINT '✅ Table created: session_duration_tracking'
END
ELSE
BEGIN
	PRINT '⚠️  Table already exists: session_duration_tracking'
END
GO

-- ======================================================================
-- SECTION 3: Connection Pool Health Check Procedure
-- ======================================================================

PRINT ''
PRINT '--- Creating connection pool health check procedure ---'
GO

IF OBJECT_ID('dbo.sp_check_pool_health', 'P') IS NOT NULL
	DROP PROCEDURE dbo.sp_check_pool_health
GO

CREATE PROCEDURE dbo.sp_check_pool_health
	@pool_name NVARCHAR(128) = 'PaverBD_AppPool',
	@alert_threshold_pct NUMERIC(5,2) = 85.0
AS
BEGIN
	SET NOCOUNT ON;

	DECLARE @total_connections INT
	DECLARE @active_connections INT
	DECLARE @idle_connections INT
	DECLARE @max_pool_size INT = 100 -- Typical max pool size
	DECLARE @min_pool_size INT = 10  -- Typical min pool size
	DECLARE @utilization_pct NUMERIC(5,2)
	DECLARE @health_status NVARCHAR(50)
	DECLARE @avg_checkout_ms NUMERIC(10,2) = 0
	DECLARE @message NVARCHAR(MAX)

	BEGIN TRY
		-- Get current connection stats
		SELECT
			@total_connections = COUNT(*),
			@active_connections = SUM(CASE WHEN status = 'running' THEN 1 ELSE 0 END),
			@idle_connections = SUM(CASE WHEN status = 'sleeping' THEN 1 ELSE 0 END)
		FROM sys.dm_exec_sessions
		WHERE database_id = DB_ID()
		AND session_id > 50 -- Exclude system sessions

		-- Calculate utilization
		SET @utilization_pct = CAST((@active_connections * 100.0) / @max_pool_size AS NUMERIC(5,2))

		-- Determine health status
		IF @utilization_pct >= 95
			SET @health_status = 'CRITICAL'
		ELSE IF @utilization_pct >= @alert_threshold_pct
			SET @health_status = 'HIGH'
		ELSE IF @utilization_pct >= 70
			SET @health_status = 'NORMAL'
		ELSE
			SET @health_status = 'HEALTHY'

		-- Record metrics
		INSERT INTO dbo.connection_pool_metrics (
			pool_name,
			application_name,
			total_connections,
			active_connections,
			idle_connections,
			waiting_connections,
			max_pool_size,
			min_pool_size,
			avg_checkout_time_ms,
			pool_fragmentation_pct,
			health_status
		)
		VALUES (
			@pool_name,
			'PaverOS Backend',
			@total_connections,
			@active_connections,
			@idle_connections,
			0,
			@max_pool_size,
			@min_pool_size,
			@avg_checkout_ms,
			@utilization_pct,
			@health_status
		)

		-- Build status message
		SET @message = 'Pool: ' + @pool_name +
					   ' | Total: ' + CAST(@total_connections AS VARCHAR(5)) +
					   ' | Active: ' + CAST(@active_connections AS VARCHAR(5)) +
					   ' | Idle: ' + CAST(@idle_connections AS VARCHAR(5)) +
					   ' | Utilization: ' + CAST(@utilization_pct AS VARCHAR(10)) + '%' +
					   ' | Status: ' + @health_status

		-- Log to audit
		INSERT INTO dbo.audit_ledger (user_id, action, entity_type, timestamp, details)
		VALUES ('SYSTEM', 'POOL_HEALTH_CHECK', 'MONITORING', GETUTCDATE(), @message)

		-- Alert if threshold exceeded
		IF @health_status IN ('HIGH', 'CRITICAL')
		BEGIN
			PRINT 'WARNING: ' + @message
			-- Could trigger email alert here in production
		END
		ELSE
		BEGIN
			PRINT 'OK: ' + @message
		END

		RETURN 0

	END TRY
	BEGIN CATCH
		SET @message = 'ERROR in sp_check_pool_health: ' + ERROR_MESSAGE()
		PRINT @message
		INSERT INTO dbo.audit_ledger (user_id, action, entity_type, timestamp, details)
		VALUES ('SYSTEM', 'POOL_HEALTH_CHECK_ERROR', 'MONITORING', GETUTCDATE(), @message)
		RETURN 1
	END CATCH
END
GO

PRINT '✅ sp_check_pool_health created'
GO

-- ======================================================================
-- SECTION 4: Session Duration Tracking Procedure
-- ======================================================================

PRINT ''
PRINT '--- Creating session duration tracking procedure ---'
GO

IF OBJECT_ID('dbo.sp_track_session_durations', 'P') IS NOT NULL
	DROP PROCEDURE dbo.sp_track_session_durations
GO

CREATE PROCEDURE dbo.sp_track_session_durations
	@idle_timeout_minutes INT = 60,
	@log_long_sessions BIT = 1
AS
BEGIN
	SET NOCOUNT ON;

	DECLARE @cutoff_time DATETIME2
	DECLARE @long_session_minutes INT = 120

	BEGIN TRY
		SET @cutoff_time = DATEADD(MINUTE, -@idle_timeout_minutes, GETUTCDATE())

		-- Track active sessions
		INSERT INTO dbo.session_duration_tracking (
			session_id,
			host_name,
			login_name,
			application_name,
			session_start_time,
			duration_seconds,
			queries_executed,
			total_cpu_ms,
			total_memory_mb,
			status
		)
		SELECT
			s.session_id,
			s.host_name,
			s.login_name,
			s.program_name,
			s.login_time,
			DATEDIFF(SECOND, s.login_time, GETUTCDATE()),
			r.command,
			ses.cpu_time,
			CAST(ses.memory_usage * 8 / 1024 AS INT),
			s.status
		FROM sys.dm_exec_sessions s
		LEFT JOIN sys.dm_exec_requests r ON s.session_id = r.session_id
		LEFT JOIN sys.dm_os_tasks t ON r.task_address = t.task_address
		CROSS APPLY (
			SELECT TOP 1 cpu_time, memory_usage
			FROM sys.dm_exec_sessions
			WHERE session_id = s.session_id
		) ses
		WHERE s.database_id = DB_ID()
		AND s.session_id > 50
		AND s.login_time >= @cutoff_time

		-- Alert if long session detected
		IF @log_long_sessions = 1
		BEGIN
			SELECT TOP 10
				'Long Session Alert' AS alert_type,
				s.session_id,
				s.login_name,
				s.host_name,
				DATEDIFF(MINUTE, s.login_time, GETUTCDATE()) AS idle_minutes,
				s.program_name
			FROM sys.dm_exec_sessions s
			WHERE s.database_id = DB_ID()
			AND s.session_id > 50
			AND DATEDIFF(MINUTE, s.login_time, GETUTCDATE()) > @long_session_minutes
			AND s.status = 'sleeping'

			PRINT '⚠️  Found long-running idle sessions (see results)'
		END

		PRINT '✅ Session duration tracking completed'
		RETURN 0

	END TRY
	BEGIN CATCH
		PRINT 'ERROR in sp_track_session_durations: ' + ERROR_MESSAGE()
		RETURN 1
	END CATCH
END
GO

PRINT '✅ sp_track_session_durations created'
GO

-- ======================================================================
-- SECTION 5: Create Pool Health Monitoring View
-- ======================================================================

PRINT ''
PRINT '--- Creating pool health monitoring view ---'
GO

IF OBJECT_ID('dbo.v_pool_health_summary', 'V') IS NOT NULL
	DROP VIEW dbo.v_pool_health_summary
GO

CREATE VIEW dbo.v_pool_health_summary
AS
SELECT
	pool_name,
	MAX(captured_at) AS last_check,
	AVG(CAST(total_connections AS NUMERIC(10,2))) AS avg_total_connections,
	MAX(active_connections) AS peak_active_connections,
	AVG(CAST(active_connections AS NUMERIC(10,2))) AS avg_active_connections,
	AVG(pool_fragmentation_pct) AS avg_utilization_pct,
	MAX(health_status) AS latest_status,
	COUNT(*) AS check_count,
	MAX(CAST(captured_at AS DATE)) AS last_check_date
FROM dbo.connection_pool_metrics
WHERE captured_at >= DATEADD(DAY, -7, GETUTCDATE())
GROUP BY pool_name
GO

PRINT '✅ v_pool_health_summary created'
GO

-- ======================================================================
-- SECTION 6: Create Alert Triggers
-- ======================================================================

PRINT ''
PRINT '--- Creating pool health alert trigger ---'
GO

IF OBJECT_ID('dbo.trg_pool_health_alert', 'TR') IS NOT NULL
	DROP TRIGGER dbo.trg_pool_health_alert
GO

CREATE TRIGGER dbo.trg_pool_health_alert
ON dbo.connection_pool_metrics
AFTER INSERT
AS
BEGIN
	SET NOCOUNT ON;

	DECLARE @health_status NVARCHAR(50)
	DECLARE @pool_name NVARCHAR(128)
	DECLARE @utilization_pct NUMERIC(5,2)
	DECLARE @active_connections INT

	SELECT TOP 1
		@health_status = health_status,
		@pool_name = pool_name,
		@utilization_pct = pool_fragmentation_pct,
		@active_connections = active_connections
	FROM inserted
	ORDER BY metric_id DESC

	-- Alert on CRITICAL status
	IF @health_status = 'CRITICAL'
	BEGIN
		INSERT INTO dbo.audit_ledger (user_id, action, entity_type, timestamp, details)
		VALUES (
			'SYSTEM',
			'POOL_CRITICAL_ALERT',
			'ALERT',
			GETUTCDATE(),
			'CRITICAL pool status for ' + @pool_name + ': ' + CAST(@active_connections AS VARCHAR(5)) + ' active connections (' + CAST(@utilization_pct AS VARCHAR(10)) + '%)'
		)
		PRINT '🚨 ALERT: CRITICAL pool health status detected for ' + @pool_name
	END

	-- Alert on HIGH status (warning)
	IF @health_status = 'HIGH'
	BEGIN
		INSERT INTO dbo.audit_ledger (user_id, action, entity_type, timestamp, details)
		VALUES (
			'SYSTEM',
			'POOL_HIGH_ALERT',
			'ALERT',
			GETUTCDATE(),
			'HIGH pool utilization for ' + @pool_name + ': ' + CAST(@active_connections AS VARCHAR(5)) + ' active connections (' + CAST(@utilization_pct AS VARCHAR(10)) + '%)'
		)
	END
END
GO

PRINT '✅ trg_pool_health_alert created'
GO

-- ======================================================================
-- SECTION 7: Run Initial Health Check
-- ======================================================================

PRINT ''
PRINT '--- Running initial pool health check ---'
GO

EXEC dbo.sp_check_pool_health @pool_name = 'PaverBD_AppPool', @alert_threshold_pct = 85.0
GO

EXEC dbo.sp_track_session_durations @idle_timeout_minutes = 60, @log_long_sessions = 1
GO

-- ======================================================================
-- POST-EXECUTION VALIDATION
-- ======================================================================

PRINT ''
PRINT '--- POST-EXECUTION VALIDATION ---'
GO

-- Check pool metrics table
SELECT
	'Pool Metrics Summary' AS [Check],
	COUNT(*) AS metric_records,
	MAX(captured_at) AS latest_check,
	COUNT(DISTINCT pool_name) AS unique_pools
FROM dbo.connection_pool_metrics
GO

-- View pool health summary
SELECT * FROM dbo.v_pool_health_summary
GO

-- Check recent session tracking
SELECT TOP 20
	'Active Sessions' AS metric,
	session_id,
	login_name,
	application_name,
	duration_seconds,
	status
FROM dbo.session_duration_tracking
WHERE recorded_at >= DATEADD(HOUR, -1, GETUTCDATE())
ORDER BY recorded_at DESC
GO

-- Check for connection alerts
SELECT
	'Recent Alerts' AS [Check],
	action,
	details,
	timestamp
FROM dbo.audit_ledger
WHERE action LIKE '%POOL%ALERT%'
OR action = 'POOL_HEALTH_CHECK'
ORDER BY timestamp DESC
OFFSET 0 ROWS FETCH FIRST 20 ROWS ONLY
GO

PRINT ''
PRINT '========== Connection Pool Health Setup Complete =========='
PRINT 'Timestamp: ' + CAST(GETUTCDATE() AS VARCHAR(30))
PRINT 'Next Steps:'
PRINT '  1. Schedule sp_check_pool_health to run every 5-15 minutes'
PRINT '  2. Schedule sp_track_session_durations to run every hour'
PRINT '  3. Monitor v_pool_health_summary for trends'
PRINT '  4. Set up SQL Agent alerts for CRITICAL status'
GO

-- ======================================================================
-- ROLLBACK PROCEDURE (if needed)
-- ======================================================================

/*
PRINT '========== ROLLING BACK POOL HEALTH SETUP =========='
GO

-- Drop triggers
DROP TRIGGER IF EXISTS dbo.trg_pool_health_alert
GO

-- Drop views
DROP VIEW IF EXISTS dbo.v_pool_health_summary
GO

-- Drop procedures
DROP PROCEDURE IF EXISTS dbo.sp_track_session_durations
GO
DROP PROCEDURE IF EXISTS dbo.sp_check_pool_health
GO

-- Drop tables
DROP TABLE IF EXISTS dbo.session_duration_tracking
GO
DROP TABLE IF EXISTS dbo.connection_pool_metrics
GO

PRINT 'Rollback complete'
GO
*/
