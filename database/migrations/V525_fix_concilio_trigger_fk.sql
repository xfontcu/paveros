-- =============================================================================
-- V525 — Fix bug TR_migration_history_concilio_enqueue (FK target staff)
-- =============================================================================
-- Director 2026-05-27: trigger V523 insertaba dome_iam.users.id en requested_by,
-- pero FK_concilio_rr_staff apunta a box00_adn.staff(id). INSERT silenciosamente
-- falla → trigger no encola nada.
--
-- 10 opciones, chosen: usar Director staff_id directo en lugar de subquery
-- dome_iam.users. requested_by ahora es staff_id real Director (006835F4).

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V525 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

IF EXISTS (SELECT 1 FROM sys.triggers WHERE name='TR_migration_history_concilio_enqueue' AND parent_id=OBJECT_ID('dbo.migration_history'))
    DROP TRIGGER dbo.TR_migration_history_concilio_enqueue;
GO

CREATE TRIGGER dbo.TR_migration_history_concilio_enqueue
ON dbo.migration_history
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @@ROWCOUNT = 0 RETURN;

    DECLARE @co UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';
    DECLARE @dir_staff UNIQUEIDENTIFIER = '006835F4-C0B3-4E04-A417-35DF295F1F5C';

    INSERT INTO ai.concilio_review_requests
        (id, migration_version, migration_path, sql_content, requested_by, status, requested_at, company_id)
    SELECT
        NEWID(),
        i.version,
        ISNULL(i.script_name, N''),
        N'-- SQL content loaded by concilio_worker via file path: ' + ISNULL(i.script_name, N'<unknown>'),
        @dir_staff,  -- V525 fix: era subquery dome_iam.users.id, FK requiere staff(id)
        N'pending',
        SYSUTCDATETIME(),
        @co
    FROM inserted i
    WHERE i.success = 1
      AND NOT EXISTS (
          SELECT 1 FROM ai.concilio_review_requests cr
          WHERE cr.migration_version = i.version
      );
END;
GO

PRINT '  [V525 F1] TRIGGER TR_migration_history_concilio_enqueue recreated (fix FK)';
GO

-- Smoke test inline
DECLARE @before INT = (SELECT COUNT(*) FROM ai.concilio_review_requests);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('V525-SMOKE', 'smoke_test_v525.sql', 'smoke', SYSUTCDATETIME(), SUSER_SNAME(), 1);

DECLARE @after INT = (SELECT COUNT(*) FROM ai.concilio_review_requests);
PRINT '  [V525 F2] Concilio review_requests: ' + CAST(@before AS NVARCHAR(10)) + ' → ' + CAST(@after AS NVARCHAR(10)) + ' (delta=' + CAST(@after - @before AS NVARCHAR(5)) + ')';

-- Cleanup smoke test
DELETE FROM ai.concilio_review_requests WHERE migration_version='V525-SMOKE';
DELETE FROM dbo.migration_history WHERE version='V525-SMOKE';
GO

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('525', 'V525_fix_concilio_trigger_fk.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V525 COMMIT ════';
GO
