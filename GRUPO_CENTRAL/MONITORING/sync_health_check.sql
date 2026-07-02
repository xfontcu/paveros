-- =====================================================================
-- SYNC HEALTH CHECK
-- Verificar integridad de replicas departamentales
-- Ejecutado diariamente por SQL Agent Job
-- =====================================================================

-- =====================================================================
-- 1. CREATE TABLES (run once for initial setup)
-- =====================================================================

-- Table to track sync status of each department
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'sync_replica_status')
BEGIN
    CREATE TABLE dome_admin.sync_replica_status (
        replica_status_id INT PRIMARY KEY IDENTITY(1,1),
        department_name NVARCHAR(100) NOT NULL UNIQUE,
        schema_hash NVARCHAR(64),
        procs_hash NVARCHAR(64),
        triggers_hash NVARCHAR(64),
        master_schema_hash NVARCHAR(64),
        master_procs_hash NVARCHAR(64),
        master_triggers_hash NVARCHAR(64),
        last_sync_timestamp DATETIME2 DEFAULT GETDATE(),
        sync_status NVARCHAR(20) DEFAULT 'UNKNOWN',  -- HEALTHY, OUT_OF_SYNC, ERROR
        error_message NVARCHAR(MAX),
        created_date DATETIME2 DEFAULT GETDATE(),
        modified_date DATETIME2 DEFAULT GETDATE()
    );

    CREATE NONCLUSTERED INDEX IX_sync_status ON dome_admin.sync_replica_status(sync_status, department_name);
END;

-- Table to track sync events
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'sync_event_log')
BEGIN
    CREATE TABLE dome_admin.sync_event_log (
        event_id BIGINT PRIMARY KEY IDENTITY(1,1),
        department_name NVARCHAR(100) NOT NULL,
        event_type NVARCHAR(50),  -- SYNC_START, SYNC_SUCCESS, SYNC_FAILED, CONFLICT_DETECTED, MANUAL_RESOLUTION
        event_timestamp DATETIME2 DEFAULT GETDATE(),
        details NVARCHAR(MAX),
        resolved_by NVARCHAR(100),
        resolved_timestamp DATETIME2,
        created_date DATETIME2 DEFAULT GETDATE()
    );

    CREATE NONCLUSTERED INDEX IX_sync_events ON dome_admin.sync_event_log(department_name, event_timestamp DESC);
END;

-- Table to track pending changes from offline departments
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'pending_changes_log')
BEGIN
    CREATE TABLE dome_admin.pending_changes_log (
        change_id BIGINT PRIMARY KEY IDENTITY(1,1),
        department_name NVARCHAR(100) NOT NULL,
        change_file_name NVARCHAR(256) NOT NULL,
        change_hash NVARCHAR(64),
        status NVARCHAR(50),  -- PENDING, SYNTAX_ERROR, CONFLICT_DETECTED, APPLIED, EXECUTION_ERROR
        applied_timestamp DATETIME2,
        error_message NVARCHAR(MAX),
        reviewed_by NVARCHAR(100),
        created_date DATETIME2 DEFAULT GETDATE(),
        modified_date DATETIME2 DEFAULT GETDATE()
    );

    CREATE NONCLUSTERED INDEX IX_pending_changes ON dome_admin.pending_changes_log(department_name, status);
END;

-- Table to track department connectivity status
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'department_sync_status')
BEGIN
    CREATE TABLE dome_admin.department_sync_status (
        dept_status_id INT PRIMARY KEY IDENTITY(1,1),
        department_name NVARCHAR(100) NOT NULL UNIQUE,
        status NVARCHAR(20),  -- ONLINE, OFFLINE, RECONNECT_FAILED, ERROR
        last_online_timestamp DATETIME2,
        last_update DATETIME2 DEFAULT GETDATE(),
        minutes_since_sync INT,
        pending_changes_count INT DEFAULT 0,
        created_date DATETIME2 DEFAULT GETDATE()
    );

    CREATE NONCLUSTERED INDEX IX_dept_status ON dome_admin.department_sync_status(status, department_name);
END;

-- =====================================================================
-- 2. HEALTH CHECK QUERIES
-- =====================================================================

-- Query 1: Overall sync health summary
SELECT
    'SYNC_HEALTH_SUMMARY' as report_type,
    COUNT(*) as total_departments,
    SUM(CASE WHEN sync_status = 'HEALTHY' THEN 1 ELSE 0 END) as healthy_depts,
    SUM(CASE WHEN sync_status = 'OUT_OF_SYNC' THEN 1 ELSE 0 END) as out_of_sync_depts,
    SUM(CASE WHEN sync_status = 'ERROR' THEN 1 ELSE 0 END) as error_depts,
    GETDATE() as report_timestamp
FROM dome_admin.sync_replica_status;

-- Query 2: Departments out of sync (requiring attention)
SELECT
    department_name,
    sync_status,
    DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) as minutes_since_sync,
    CASE
        WHEN DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) > 60 THEN 'CRITICAL'
        WHEN DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) > 30 THEN 'WARNING'
        ELSE 'OK'
    END as alert_level,
    last_sync_timestamp,
    error_message
FROM dome_admin.sync_replica_status
WHERE sync_status != 'HEALTHY'
   OR DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) > 30
ORDER BY minutes_since_sync DESC;

-- Query 3: Department connectivity status
SELECT
    department_name,
    status,
    DATEDIFF(MINUTE, last_update, GETDATE()) as minutes_since_last_update,
    pending_changes_count,
    last_online_timestamp,
    CASE
        WHEN status = 'OFFLINE' AND DATEDIFF(MINUTE, last_online_timestamp, GETDATE()) > 120 THEN 'CRITICAL_OFFLINE'
        WHEN status = 'OFFLINE' THEN 'WARNING_OFFLINE'
        ELSE 'NORMAL'
    END as offline_alert
FROM dome_admin.department_sync_status
ORDER BY status, last_update DESC;

-- Query 4: Pending changes requiring action
SELECT
    department_name,
    COUNT(*) as pending_count,
    SUM(CASE WHEN status = 'SYNTAX_ERROR' THEN 1 ELSE 0 END) as syntax_errors,
    SUM(CASE WHEN status = 'CONFLICT_DETECTED' THEN 1 ELSE 0 END) as conflicts,
    MAX(created_date) as latest_change,
    STRING_AGG(DISTINCT status, ', ') as statuses
FROM dome_admin.pending_changes_log
WHERE status IN ('PENDING', 'SYNTAX_ERROR', 'CONFLICT_DETECTED', 'EXECUTION_ERROR')
GROUP BY department_name
ORDER BY pending_count DESC;

-- Query 5: Recent sync events (last 24 hours)
SELECT
    department_name,
    event_type,
    event_timestamp,
    details,
    resolved_by,
    resolved_timestamp
FROM dome_admin.sync_event_log
WHERE event_timestamp >= DATEADD(HOUR, -24, GETDATE())
ORDER BY event_timestamp DESC;

-- Query 6: Sync alert thresholds check
WITH sync_metrics AS (
    SELECT
        department_name,
        DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) as minutes_since_sync,
        CASE
            WHEN DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) > 120 THEN 'CRITICAL_STALE_SYNC'
            WHEN DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) > 60 THEN 'WARNING_STALE_SYNC'
            WHEN sync_status = 'OUT_OF_SYNC' THEN 'WARNING_OUT_OF_SYNC'
            ELSE 'HEALTHY'
        END as alert_status
    FROM dome_admin.sync_replica_status
)
SELECT
    department_name,
    minutes_since_sync,
    alert_status
FROM sync_metrics
WHERE alert_status != 'HEALTHY'
ORDER BY minutes_since_sync DESC;

-- =====================================================================
-- 3. AUTOMATED ALERTS (Stored Procedure)
-- =====================================================================

IF OBJECT_ID('dome_admin.sp_sync_health_check_alerts', 'P') IS NOT NULL
    DROP PROCEDURE dome_admin.sp_sync_health_check_alerts;

GO

CREATE PROCEDURE dome_admin.sp_sync_health_check_alerts
    @AlertThresholdMinutes INT = 30,
    @CriticalThresholdMinutes INT = 60,
    @MaxOfflineDepts INT = 2
AS
BEGIN
    DECLARE @CriticalAlerts NVARCHAR(MAX) = '';
    DECLARE @WarningAlerts NVARCHAR(MAX) = '';
    DECLARE @OfflineDeptCount INT;

    -- Check for stale syncs
    SELECT @CriticalAlerts = @CriticalAlerts + CHAR(13) + CHAR(10) +
        'CRITICAL: ' + department_name + ' - No sync for ' + CAST(DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) AS NVARCHAR) + ' minutes'
    FROM dome_admin.sync_replica_status
    WHERE DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) > @CriticalThresholdMinutes;

    SELECT @WarningAlerts = @WarningAlerts + CHAR(13) + CHAR(10) +
        'WARNING: ' + department_name + ' - No sync for ' + CAST(DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) AS NVARCHAR) + ' minutes'
    FROM dome_admin.sync_replica_status
    WHERE DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) > @AlertThresholdMinutes
      AND DATEDIFF(MINUTE, last_sync_timestamp, GETDATE()) <= @CriticalThresholdMinutes;

    -- Check for multiple offline departments
    SELECT @OfflineDeptCount = COUNT(*)
    FROM dome_admin.department_sync_status
    WHERE status = 'OFFLINE'
      AND DATEDIFF(MINUTE, last_online_timestamp, GETDATE()) > @CriticalThresholdMinutes;

    IF @OfflineDeptCount > @MaxOfflineDepts
    BEGIN
        SET @CriticalAlerts = @CriticalAlerts + CHAR(13) + CHAR(10) +
            'CRITICAL: ' + CAST(@OfflineDeptCount AS NVARCHAR) + ' departments offline for more than ' + CAST(@CriticalThresholdMinutes AS NVARCHAR) + ' minutes';
    END;

    -- Log alerts
    IF @CriticalAlerts != ''
    BEGIN
        INSERT INTO dome_admin.sync_event_log (department_name, event_type, details)
        VALUES ('SYSTEM', 'CRITICAL_ALERT', @CriticalAlerts);
    END;

    IF @WarningAlerts != ''
    BEGIN
        INSERT INTO dome_admin.sync_event_log (department_name, event_type, details)
        VALUES ('SYSTEM', 'WARNING_ALERT', @WarningAlerts);
    END;

    -- Return alert status
    SELECT
        CASE
            WHEN @CriticalAlerts != '' THEN 'CRITICAL'
            WHEN @WarningAlerts != '' THEN 'WARNING'
            ELSE 'OK'
        END as alert_status,
        @CriticalAlerts as critical_alerts,
        @WarningAlerts as warning_alerts;
END;

GO

-- Execute health check with alerts
EXEC dome_admin.sp_sync_health_check_alerts @AlertThresholdMinutes = 30, @CriticalThresholdMinutes = 60;

-- =====================================================================
-- 4. SQL AGENT JOB SETUP (Run this once to schedule daily)
-- =====================================================================

/*
USE msdb;

-- Create job
EXEC sp_add_job
    @job_name = 'SYNC_HEALTH_CHECK_DAILY',
    @enabled = 1,
    @description = 'Daily health check of departmental sync status';

-- Add job step
EXEC sp_add_jobstep
    @job_name = 'SYNC_HEALTH_CHECK_DAILY',
    @step_name = 'Run Health Check',
    @subsystem = 'TSQL',
    @database_name = 'PaverBD_STAGING',
    @command = 'EXEC dome_admin.sp_sync_health_check_alerts @AlertThresholdMinutes=30, @CriticalThresholdMinutes=60;';

-- Schedule daily at 06:00 AM
EXEC sp_add_schedule
    @schedule_name = 'DAILY_0600',
    @freq_type = 4,  -- Daily
    @freq_interval = 1,
    @active_start_time = 060000;

-- Attach schedule to job
EXEC sp_attach_schedule
    @job_name = 'SYNC_HEALTH_CHECK_DAILY',
    @schedule_name = 'DAILY_0600';

-- Enable notification
EXEC sp_update_job
    @job_name = 'SYNC_HEALTH_CHECK_DAILY',
    @notify_email_operator_name = 'DBA_ALERTS_PAVEROS';
*/
