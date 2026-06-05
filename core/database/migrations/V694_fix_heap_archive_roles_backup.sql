-- =============================================================================
--  V694 - Fix heap archive.roles_backup_v671_archived_20260603
--
--  V691 SELECT INTO no copio PK. Heap residual detectado por
--  INV-NO-HEAP-TABLES-USER post V689.
--
--  Author: Opus Concilio 4 expertos (Rol 1/19/35/38)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V694 fix heap archive.roles_backup_v671_archived_20260603 -----------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '694' AND success = 1)
BEGIN
    PRINT '   [SKIP] V694 ya aplicada.';
END
ELSE IF OBJECT_ID('archive.roles_backup_v671_archived_20260603') IS NULL
BEGIN
    PRINT '   [SKIP] archive.roles_backup_v671_archived_20260603 NO existe.';
    IF @apply = 1
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('694', 'V694_fix_heap_archive_roles_backup.sql', '__V694_NOOP__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
END
ELSE
BEGIN
    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se anade PK CLUSTERED (id) a tabla archive.';
    END
    ELSE
    BEGIN
        BEGIN TRY
            BEGIN TRANSACTION v694;

            -- Tabla archive read-only -> PK CLUSTERED suficiente, sin RLS (archive es admin-only).
            EXEC sp_executesql N'ALTER TABLE archive.roles_backup_v671_archived_20260603 ADD CONSTRAINT PK_archive_roles_backup_v671 PRIMARY KEY CLUSTERED (id);';
            PRINT '   [OK] PK CLUSTERED anadida (columna id UNIQUEIDENTIFIER)';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('694', 'V694_fix_heap_archive_roles_backup.sql', '__V694_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

            COMMIT TRANSACTION v694;
            PRINT '   V694 APPLY OK';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v694;
            PRINT '   V694 FAILED: ' + ERROR_MESSAGE();
            THROW;
        END CATCH
    END
END
GO
