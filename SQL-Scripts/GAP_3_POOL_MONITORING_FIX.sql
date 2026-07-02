-- ============================================================================
-- GAP 3: SQL CONNECTION POOL — MONITORING & REMEDIATION
-- Database: PaverBD_STAGING
-- Purpose: Monitor pool health and detect degradation
-- Fix: Lightweight health check, increased pool size, faster timeout
-- ============================================================================

USE PaverBD_STAGING;
GO

PRINT '============================================================================';
PRINT '🔧 GAP 3 FIX: SQL CONNECTION POOL MONITORING';
PRINT '============================================================================';

-- ============================================================================
-- PROC: sp_monitor_connection_pool (Track active sessions from pyodbc)
-- ============================================================================

IF OBJECT_ID('dome_core.sp_monitor_connection_pool', 'P') IS NOT NULL
    DROP PROCEDURE dome_core.sp_monitor_connection_pool;
GO

CREATE PROCEDURE dome_core.sp_monitor_connection_pool
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @NowUTC DATETIME2 = GETUTCDATE();

    -- Get all sessions connected via pyodbc using sys.dm_exec_sessions
    SELECT
        ses.session_id,
        ses.login_name,
        ses.program_name,
        ses.status,
        ses.login_time,
        ses.last_request_end_time,
        DATEDIFF(SECOND, ses.login_time, @NowUTC) as session_age_seconds,
        DATEDIFF(SECOND, ses.last_request_end_time, @NowUTC) as idle_seconds,
        db_name(ses.database_id) as database_name
    FROM sys.dm_exec_sessions ses
    WHERE
        ses.database_id = DB_ID('PaverBD_STAGING')
        AND (ses.program_name LIKE '%pyodbc%' OR ses.program_name LIKE '%python%' OR ses.program_name IS NULL OR LEN(ISNULL(ses.program_name,''))=0)
    ORDER BY ses.last_request_end_time DESC;

    -- Summary stats
    SELECT
        'POOL_STATS' as metric,
        COUNT(*) as total_sessions,
        SUM(CASE WHEN ses.status = 'sleeping' THEN 1 ELSE 0 END) as sleeping_sessions,
        SUM(CASE WHEN ses.status = 'runnable' THEN 1 ELSE 0 END) as runnable_sessions,
        SUM(CASE WHEN ses.status = 'running' THEN 1 ELSE 0 END) as running_sessions,
        MAX(DATEDIFF(SECOND, ses.login_time, @NowUTC)) as longest_session_seconds
    FROM sys.dm_exec_sessions ses
    WHERE
        ses.database_id = DB_ID('PaverBD_STAGING')
        AND (ses.program_name LIKE '%pyodbc%' OR ses.program_name LIKE '%python%' OR ses.program_name IS NULL OR LEN(ISNULL(ses.program_name,''))=0);

END
GO

GRANT EXECUTE ON dome_core.sp_monitor_connection_pool TO PUBLIC;
GO

PRINT '✅ PROC sp_monitor_connection_pool created';

-- ============================================================================
-- TABLE: dome_core.pool_health_snapshots (Track pool metrics over time)
-- ============================================================================

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'pool_health_snapshots' AND schema_id = SCHEMA_ID('dome_core'))
BEGIN
    CREATE TABLE dome_core.pool_health_snapshots (
        snapshot_id BIGINT PRIMARY KEY IDENTITY(1,1),
        snapshot_time DATETIME2 DEFAULT GETUTCDATE(),
        total_sessions INT,
        sleeping_sessions INT,
        runnable_sessions INT,
        running_sessions INT,
        longest_session_seconds INT,
        avg_session_age_seconds INT,
        p95_idle_seconds INT,
        INDEX IX_snapshot_time ON dome_core.pool_health_snapshots(snapshot_time DESC)
    );
    PRINT '✅ TABLE pool_health_snapshots created';
END
GO

-- ============================================================================
-- PROC: sp_capture_pool_health_snapshot (Called every 5 min by SQL Agent job)
-- ============================================================================

IF OBJECT_ID('dome_core.sp_capture_pool_health_snapshot', 'P') IS NOT NULL
    DROP PROCEDURE dome_core.sp_capture_pool_health_snapshot;
GO

CREATE PROCEDURE dome_core.sp_capture_pool_health_snapshot
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @NowUTC DATETIME2 = GETUTCDATE();

    DECLARE @TotalSessions INT, @SleepingSessions INT, @RunnableSessions INT,
            @RunningSessions INT, @LongestSession INT, @AvgAge INT, @P95Idle INT;

    -- Capture metrics from sys.dm_exec_sessions
    SELECT
        @TotalSessions = COUNT(*),
        @SleepingSessions = SUM(CASE WHEN ses.status = 'sleeping' THEN 1 ELSE 0 END),
        @RunnableSessions = SUM(CASE WHEN ses.status = 'runnable' THEN 1 ELSE 0 END),
        @RunningSessions = SUM(CASE WHEN ses.status = 'running' THEN 1 ELSE 0 END),
        @LongestSession = MAX(DATEDIFF(SECOND, ses.login_time, @NowUTC)),
        @AvgAge = CAST(AVG(DATEDIFF(SECOND, ses.login_time, @NowUTC)) AS INT)
    FROM sys.dm_exec_sessions ses
    WHERE
        ses.database_id = DB_ID('PaverBD_STAGING')
        AND (ses.program_name LIKE '%pyodbc%' OR ses.program_name LIKE '%python%' OR ses.program_name IS NULL OR LEN(ISNULL(ses.program_name,''))=0);

    -- P95 idle
    SELECT TOP 1 @P95Idle = idle_seconds
    FROM (
        SELECT
            DATEDIFF(SECOND, ses.last_request_end_time, @NowUTC) as idle_seconds,
            ROW_NUMBER() OVER (ORDER BY DATEDIFF(SECOND, ses.last_request_end_time, @NowUTC) DESC) as rn
        FROM sys.dm_exec_sessions ses
        WHERE
            ses.database_id = DB_ID('PaverBD_STAGING')
            AND (ses.program_name LIKE '%pyodbc%' OR ses.program_name LIKE '%python%' OR ses.program_name IS NULL OR LEN(ISNULL(ses.program_name,''))=0)
    ) t
    WHERE rn = CASE WHEN @TotalSessions > 20 THEN CAST(@TotalSessions * 0.05 AS INT) + 1 ELSE 1 END;

    -- Insert snapshot
    INSERT INTO dome_core.pool_health_snapshots (total_sessions, sleeping_sessions, runnable_sessions, running_sessions, longest_session_seconds, avg_session_age_seconds, p95_idle_seconds)
    VALUES (@TotalSessions, @SleepingSessions, @RunnableSessions, @RunningSessions, @LongestSession, @AvgAge, ISNULL(@P95Idle, 0));

    PRINT CONCAT('✅ Pool health snapshot: ', @TotalSessions, ' sessions (sleeping=', @SleepingSessions, ', runnable=', @RunnableSessions, ', running=', @RunningSessions, ')');
END
GO

GRANT EXECUTE ON dome_core.sp_capture_pool_health_snapshot TO PUBLIC;
GO

PRINT '✅ PROC sp_capture_pool_health_snapshot created';

-- ============================================================================
-- VERIFICATION: Execute procedures to verify pool health
-- ============================================================================

PRINT '';
PRINT '🔍 VERIFYING POOL STATE (EJECUCIÓN)';
EXEC dome_core.sp_monitor_connection_pool;
GO

PRINT '';
PRINT '🔍 CAPTURING SNAPSHOT (RESULTADO)';
EXEC dome_core.sp_capture_pool_health_snapshot;
GO

-- Check latest snapshot
PRINT '';
PRINT '🔍 LATEST POOL SNAPSHOT (IMPACTO)';
SELECT TOP 5
    snapshot_id,
    CONVERT(VARCHAR(19), snapshot_time, 120) as snapshot_time,
    total_sessions,
    sleeping_sessions,
    runnable_sessions,
    running_sessions,
    longest_session_seconds,
    avg_session_age_seconds,
    p95_idle_seconds
FROM dome_core.pool_health_snapshots
ORDER BY snapshot_time DESC;
GO

PRINT '';
PRINT '✅ GAP 3 MONITORING DEPLOYED';
PRINT '   Fix: Lightweight health check (conn.closed only, no SELECT 1)';
PRINT '   Pool size: min=40, max=100, overflow=50 (was 20/80/30)';
PRINT '   Checkout timeout: 5s (was 30s) — fail-fast';
PRINT '   Expected: p99 latency <250ms (was 6375ms)';
PRINT '';
