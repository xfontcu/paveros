-- =============================================================================
-- V526 — Fix V525 trigger status='pending' inválido (CK_status admite 'queued')
-- =============================================================================
-- Director 2026-05-27: V525 trigger insertaba status='pending' pero
-- CK constraint admite solo: partial, rejected, approved, reviewing, queued.
-- INSERT silenciosamente fallaba en CHECK → trigger no producía rows.
--
-- Fix raíz: usar 'queued' (correcto significado: encolado para revisión).

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V526 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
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
        LEFT(i.version, 10),  -- VARCHAR(10) hard limit
        LEFT(ISNULL(i.script_name, N''), 500),  -- NVARCHAR(500) limit
        N'-- SQL content loaded by concilio_worker via file path: ' + ISNULL(i.script_name, N'<unknown>'),
        @dir_staff,
        N'queued',  -- V526 fix: CK admite queued/reviewing/approved/rejected/partial
        SYSUTCDATETIME(),
        @co
    FROM inserted i
    WHERE i.success = 1
      AND NOT EXISTS (
          SELECT 1 FROM ai.concilio_review_requests cr
          WHERE cr.migration_version = LEFT(i.version, 10)
      );
END;
GO

PRINT '  [V526 F1] Trigger recreated con status=queued + LEFT() guards';
GO

-- Smoke test post-fix
DECLARE @before INT = (SELECT COUNT(*) FROM ai.concilio_review_requests);
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('V526-S', 'test_v526.sql', 'smoke', SYSUTCDATETIME(), SUSER_SNAME(), 1);
DECLARE @after INT = (SELECT COUNT(*) FROM ai.concilio_review_requests);
PRINT '  [V526 F2] Review_requests delta: ' + CAST(@after - @before AS NVARCHAR(5));

DELETE FROM ai.concilio_review_requests WHERE migration_version='V526-S';
DELETE FROM dbo.migration_history WHERE version='V526-S';
GO

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('526', 'V526_fix_concilio_status_check.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V526 COMMIT ════';
GO
