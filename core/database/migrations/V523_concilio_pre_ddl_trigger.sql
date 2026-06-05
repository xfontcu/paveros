-- =============================================================================
-- V523 — TRIGGER migration_history → concilio_review_requests (acción 5 Concilio)
-- =============================================================================
-- Director 2026-05-27: 47 expertos NO se consultan tras DDL hoy. Cada migración
-- aplicada queda sin evaluación arquitectónica retrospectiva. Concilio worker
-- 11 corre cola vacía típica.
--
-- 10 opciones evaluadas, chosen 1: TRIGGER AFTER INSERT en dbo.migration_history
-- → INSERT en ai.concilio_review_requests con sql_content placeholder (PaverOS
-- ya tiene script_name + checksum, SQL real se carga via worker concilio).
-- Cierra loop básico sin bloquear DDL (post-hoc analysis). Para preventivo
-- real: deuda futura SP wrapper sp_apply_migration_with_concilio.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V523 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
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

    -- Default company Pàver (Director default scope)
    DECLARE @co UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';

    INSERT INTO ai.concilio_review_requests
        (id, migration_version, migration_path, sql_content, requested_by, status, requested_at, company_id)
    SELECT
        NEWID(),
        i.version,
        ISNULL(i.script_name, N''),
        N'-- SQL content loaded by concilio_worker via file path: ' + ISNULL(i.script_name, N'<unknown>'),
        (SELECT TOP 1 id FROM dome_iam.users WHERE staff_id = '006835F4-C0B3-4E04-A417-35DF295F1F5C'),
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

PRINT '  [V523 F1] TRIGGER TR_migration_history_concilio_enqueue creado';
GO

-- Post-flight verify
DECLARE @ok INT;
SELECT @ok = COUNT(*) FROM sys.triggers
WHERE name = 'TR_migration_history_concilio_enqueue'
  AND parent_id = OBJECT_ID('dbo.migration_history')
  AND is_disabled = 0;
PRINT '  [V523 F2] Trigger activos: ' + CAST(@ok AS NVARCHAR(10)) + '/1';

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('523', 'V523_concilio_pre_ddl_trigger.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

-- El propio V523 dispara el trigger sobre sí mismo — verify
DECLARE @new_req INT = (SELECT COUNT(*) FROM ai.concilio_review_requests WHERE migration_version = '523');
PRINT '  [V523 F3] Review requests creadas para V523: ' + CAST(@new_req AS NVARCHAR(10));

PRINT '════ V523 COMMIT ════';
GO
