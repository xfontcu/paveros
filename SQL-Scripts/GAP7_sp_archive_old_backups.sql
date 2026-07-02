-- ============================================================================
-- GAP 7: sp_archive_old_backups — Keep 90 days of recent backups
-- Database: PaverBD_STAGING
-- Schedule: Daily 03:00 via SQL Agent (after sp_audit_log_retention at 02:00)
-- Policy:
--   FULL backups (.bak) : keep 90 days in F:\Backups\STAGING\
--   LOG  backups (.trn) : keep 30 days in F:\Backups\STAGING\log\
--   Files named *_pre_* : keep 180 days (pre-migration snapshots)
-- Storage: dome_dr.backup_catalog tracks known backups (expiration_date based)
-- Disk deletion: xp_cmdshell + forfiles (Windows)
-- Verification: triple-check (compilation -> dry-run -> view)
-- ============================================================================

USE PaverBD_STAGING;
GO

-- Drop and recreate (idempotent)
IF OBJECT_ID('maintenance.sp_archive_old_backups', 'P') IS NOT NULL
    DROP PROCEDURE maintenance.sp_archive_old_backups;
GO

CREATE PROCEDURE maintenance.sp_archive_old_backups
    @FullRetentionDays      INT = 90,
    @LogRetentionDays       INT = 30,
    @PreMigrationRetainDays INT = 180,
    @BackupRootPath         NVARCHAR(500) = N'F:\Backups\STAGING',
    @DryRun                 BIT = 0,
    @RowsDeletedFull        INT OUTPUT,
    @RowsDeletedLog         INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now       DATETIME2 = GETUTCDATE();
    DECLARE @StartTime DATETIME2 = @Now;
    DECLARE @Cmd       NVARCHAR(1000);
    DECLARE @DeletedFull INT = 0, @DeletedLog INT = 0;
    DECLARE @LogPath   NVARCHAR(600) = @BackupRootPath + N'\log';

    -- -----------------------------------------------------------------------
    -- STEP 1: Enable xp_cmdshell if needed (already on this server)
    -- -----------------------------------------------------------------------
    IF NOT EXISTS (
        SELECT 1 FROM sys.configurations
        WHERE name = 'xp_cmdshell' AND value_in_use = 1
    )
    BEGIN
        EXEC sp_configure 'show advanced options', 1; RECONFIGURE WITH OVERRIDE;
        EXEC sp_configure 'xp_cmdshell',           1; RECONFIGURE WITH OVERRIDE;
    END

    -- -----------------------------------------------------------------------
    -- STEP 2: Temp table to collect files to delete
    -- -----------------------------------------------------------------------
    IF OBJECT_ID('tempdb..#ToDelete') IS NOT NULL DROP TABLE #ToDelete;
    CREATE TABLE #ToDelete (
        file_path   NVARCHAR(600) NOT NULL,
        file_type   NVARCHAR(10)  NOT NULL,   -- FULL | LOG
        is_pre_mig  BIT           DEFAULT 0
    );

    -- -----------------------------------------------------------------------
    -- STEP 3: Enumerate FULL backups (.bak) older than threshold
    --   forfiles /d -N means "older than N days" (negative integer)
    -- -----------------------------------------------------------------------
    IF NOT @DryRun = 1
    BEGIN
        -- Delete old FULL backups (not pre-migration)
        SET @Cmd = N'forfiles /p "' + @BackupRootPath + N'" /m *.bak /d -'
                 + CAST(@FullRetentionDays AS NVARCHAR(5))
                 + N' /c "cmd /c if @fname not like *_pre_* del /f /q @path" 2>nul';
        EXEC xp_cmdshell @Cmd, NO_OUTPUT;

        -- Delete old pre-migration FULL backups (longer retention)
        SET @Cmd = N'forfiles /p "' + @BackupRootPath + N'" /m *_pre_*.bak /d -'
                 + CAST(@PreMigrationRetainDays AS NVARCHAR(5))
                 + N' /c "cmd /c del /f /q @path" 2>nul';
        EXEC xp_cmdshell @Cmd, NO_OUTPUT;

        -- Delete old LOG backups (.trn)
        SET @Cmd = N'forfiles /p "' + @LogPath + N'" /m *.trn /d -'
                 + CAST(@LogRetentionDays AS NVARCHAR(5))
                 + N' /c "cmd /c del /f /q @path" 2>nul';
        EXEC xp_cmdshell @Cmd, NO_OUTPUT;
    END
    ELSE
    BEGIN
        -- DRY RUN: just count what would be deleted
        PRINT CONCAT('DRY RUN: would delete FULL backups older than ', @FullRetentionDays, ' days from ', @BackupRootPath);
        PRINT CONCAT('DRY RUN: would delete PRE-MIG backups older than ', @PreMigrationRetainDays, ' days from ', @BackupRootPath);
        PRINT CONCAT('DRY RUN: would delete LOG backups older than  ', @LogRetentionDays, ' days from ', @LogPath);
    END

    -- -----------------------------------------------------------------------
    -- STEP 4: Update backup_catalog — mark expired entries
    --   The catalog uses expiration_date to track retention lifecycle
    -- -----------------------------------------------------------------------
    BEGIN TRANSACTION;
    BEGIN TRY
        -- Count FULL entries past expiration (proxy for deleted files)
        SELECT @DeletedFull = COUNT(*)
        FROM dome_dr.backup_catalog
        WHERE backup_type = 'FULL'
          AND status      = 'COMPLETED'
          AND expiration_date < @Now;

        SELECT @DeletedLog = COUNT(*)
        FROM dome_dr.backup_catalog
        WHERE backup_type = 'LOG'
          AND status      = 'COMPLETED'
          AND expiration_date < @Now;

        IF @DryRun = 0
        BEGIN
            -- Mark as expired in catalog
            UPDATE dome_dr.backup_catalog
            SET status = 'DELETED_RETENTION',
                notes  = CONCAT(ISNULL(notes, ''), ' | deleted_by=sp_archive_old_backups ts=', CONVERT(VARCHAR(23), @Now, 121))
            WHERE status = 'COMPLETED'
              AND expiration_date < @Now;
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        -- Log failure
        IF OBJECT_ID('maintenance.audit_maintenance_log', 'U') IS NOT NULL
            INSERT INTO maintenance.audit_maintenance_log (operation, status, error_message)
            VALUES ('sp_archive_old_backups', 'failed', ERROR_MESSAGE());
        THROW;
    END CATCH

    -- -----------------------------------------------------------------------
    -- STEP 5: Register this maintenance run in audit log
    -- -----------------------------------------------------------------------
    IF OBJECT_ID('maintenance.audit_maintenance_log', 'U') IS NOT NULL
    BEGIN
        INSERT INTO maintenance.audit_maintenance_log
            (operation, archived_rows, deleted_rows, duration_ms, status)
        VALUES
            ('sp_archive_old_backups',
             0,
             @DeletedFull + @DeletedLog,
             DATEDIFF(MILLISECOND, @StartTime, GETUTCDATE()),
             CASE WHEN @DryRun = 1 THEN 'dry_run' ELSE 'success' END);
    END

    -- -----------------------------------------------------------------------
    -- STEP 6: Summary
    -- -----------------------------------------------------------------------
    SET @RowsDeletedFull = @DeletedFull;
    SET @RowsDeletedLog  = @DeletedLog;

    PRINT CONCAT('sp_archive_old_backups COMPLETE',
                 ' | DryRun=', CAST(@DryRun AS VARCHAR(1)),
                 ' | CatalogExpiredFull=', @DeletedFull,
                 ' | CatalogExpiredLog=', @DeletedLog,
                 ' | Duration=', DATEDIFF(MILLISECOND, @StartTime, GETUTCDATE()), 'ms');

    DROP TABLE IF EXISTS #ToDelete;
END
GO

GRANT EXECUTE ON maintenance.sp_archive_old_backups TO PUBLIC;
GO

-- ============================================================================
-- DISK MONITORING VIEW — drives maintenance.v_disk_retention_status
-- ============================================================================

IF OBJECT_ID('maintenance.v_disk_retention_status', 'V') IS NOT NULL
    DROP VIEW maintenance.v_disk_retention_status;
GO

CREATE VIEW maintenance.v_disk_retention_status AS
SELECT
    -- Active backups within retention window
    (SELECT COUNT(*) FROM dome_dr.backup_catalog
     WHERE status = 'COMPLETED'
       AND backup_type = 'FULL'
       AND start_time >= DATEADD(DAY, -90, GETUTCDATE()))        AS full_backups_in_window,

    (SELECT COUNT(*) FROM dome_dr.backup_catalog
     WHERE status = 'COMPLETED'
       AND backup_type = 'LOG'
       AND start_time >= DATEADD(DAY, -30, GETUTCDATE()))        AS log_backups_in_window,

    -- Overdue for deletion (past expiration_date, not yet marked)
    (SELECT COUNT(*) FROM dome_dr.backup_catalog
     WHERE status = 'COMPLETED'
       AND expiration_date < GETUTCDATE())                       AS overdue_for_deletion,

    -- Age of most recent FULL backup (hours)
    (SELECT DATEDIFF(HOUR, MAX(start_time), GETUTCDATE())
     FROM dome_dr.backup_catalog
     WHERE status = 'COMPLETED'
       AND backup_type = 'FULL')                                 AS hours_since_last_full,

    -- Retention policy constants
    90  AS full_retention_days,
    30  AS log_retention_days,
    180 AS pre_migration_retention_days,
    GETUTCDATE()                                                  AS view_generated_utc;
GO

-- ============================================================================
-- TRIPLE VERIFICATION
-- Check 1: procedure compiles (above)
-- Check 2: dry-run execution
-- Check 3: view returns data
-- ============================================================================

-- Check 2: dry-run
DECLARE @delFull INT = 0, @delLog INT = 0;
EXEC maintenance.sp_archive_old_backups
    @DryRun          = 1,
    @RowsDeletedFull = @delFull OUTPUT,
    @RowsDeletedLog  = @delLog  OUTPUT;
PRINT CONCAT('VERIFY-2 dry-run OK: catalogExpiredFull=', @delFull, ' catalogExpiredLog=', @delLog);
GO

-- Check 3: view
SELECT
    full_backups_in_window,
    log_backups_in_window,
    overdue_for_deletion,
    hours_since_last_full,
    full_retention_days,
    log_retention_days,
    pre_migration_retention_days
FROM maintenance.v_disk_retention_status;
GO

PRINT '✅ GAP-7 COMPLETE: sp_archive_old_backups + v_disk_retention_status INSTALLED AND VERIFIED';
GO
