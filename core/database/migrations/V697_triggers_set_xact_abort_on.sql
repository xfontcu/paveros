-- =============================================================================
--  V697 - Fix INV-TRG-XACT: 5 triggers retention sin SET XACT_ABORT ON
--
--  Sonnet JJ detectó:
--    - dome_dr.tr_oc_deny_delete_7y (V688)
--    - quality.tr_ppap_submissions_retention_5y (V683)
--    - quality.tr_ppap_elements_retention_5y (V683)
--    - quality.tr_ppap_spc_evidence_retention_5y (V683)
--    - engineering.tr_spa_deny_delete (V682)
--
--  CREATE OR ALTER recrear con SET XACT_ABORT ON al inicio del trigger body.
--
--  Author: Opus Concilio 4 expertos (Rol 1/3/19/38)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V697 triggers SET XACT_ABORT ON -----------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '697' AND success = 1)
BEGIN
    PRINT '   [SKIP] V697 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1 ALTER 5 triggers con SET XACT_ABORT ON.';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v697;

        EXEC sp_executesql N'ALTER TRIGGER dome_dr.tr_oc_deny_delete_7y ON dome_dr.offsite_custody INSTEAD OF DELETE AS BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; IF EXISTS (SELECT 1 FROM deleted d WHERE DATEDIFF(YEAR, d.created_at, SYSUTCDATETIME()) < 7) BEGIN RAISERROR(''V688_OFFSITE_CUSTODY_DELETE_FORBIDDEN_RETENTION_7Y'', 16, 1); ROLLBACK TRANSACTION; RETURN; END; DELETE FROM dome_dr.offsite_custody WHERE custody_id IN (SELECT custody_id FROM deleted); END';
        PRINT '   [OK] tr_oc_deny_delete_7y';

        EXEC sp_executesql N'ALTER TRIGGER quality.tr_ppap_submissions_retention_5y ON quality.ppap_submissions INSTEAD OF DELETE AS BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; IF EXISTS (SELECT 1 FROM deleted d WHERE DATEDIFF(MONTH, d.created_at, SYSUTCDATETIME()) < 60 AND NOT EXISTS (SELECT 1 FROM quality.ppap_retention_overrides o WHERE o.table_name = N''quality.ppap_submissions'' AND o.row_pk = CONVERT(NVARCHAR(80), d.id) AND o.is_active = 1 AND (o.expires_at IS NULL OR o.expires_at > SYSUTCDATETIME()))) BEGIN RAISERROR(''V683_PPAP_RETENTION_5Y_VIOLATION_SUBMISSIONS'', 16, 1); ROLLBACK TRANSACTION; RETURN; END; DELETE FROM quality.ppap_submissions WHERE id IN (SELECT id FROM deleted); END';
        PRINT '   [OK] tr_ppap_submissions_retention_5y';

        EXEC sp_executesql N'ALTER TRIGGER quality.tr_ppap_elements_retention_5y ON quality.ppap_elements INSTEAD OF DELETE AS BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; IF EXISTS (SELECT 1 FROM deleted d WHERE DATEDIFF(MONTH, d.created_at, SYSUTCDATETIME()) < 60 AND NOT EXISTS (SELECT 1 FROM quality.ppap_retention_overrides o WHERE o.table_name = N''quality.ppap_elements'' AND o.row_pk = CONVERT(NVARCHAR(80), d.id) AND o.is_active = 1 AND (o.expires_at IS NULL OR o.expires_at > SYSUTCDATETIME()))) BEGIN RAISERROR(''V683_PPAP_RETENTION_5Y_VIOLATION_ELEMENTS'', 16, 1); ROLLBACK TRANSACTION; RETURN; END; DELETE FROM quality.ppap_elements WHERE id IN (SELECT id FROM deleted); END';
        PRINT '   [OK] tr_ppap_elements_retention_5y';

        EXEC sp_executesql N'ALTER TRIGGER quality.tr_ppap_spc_evidence_retention_5y ON quality.ppap_spc_evidence INSTEAD OF DELETE AS BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; IF EXISTS (SELECT 1 FROM deleted d WHERE DATEDIFF(MONTH, d.created_at, SYSUTCDATETIME()) < 60 AND NOT EXISTS (SELECT 1 FROM quality.ppap_retention_overrides o WHERE o.table_name = N''quality.ppap_spc_evidence'' AND o.row_pk = CONVERT(NVARCHAR(80), d.id) AND o.is_active = 1 AND (o.expires_at IS NULL OR o.expires_at > SYSUTCDATETIME()))) BEGIN RAISERROR(''V683_PPAP_RETENTION_5Y_VIOLATION_SPC'', 16, 1); ROLLBACK TRANSACTION; RETURN; END; DELETE FROM quality.ppap_spc_evidence WHERE id IN (SELECT id FROM deleted); END';
        PRINT '   [OK] tr_ppap_spc_evidence_retention_5y';

        EXEC sp_executesql N'ALTER TRIGGER engineering.tr_spa_deny_delete ON engineering.spare_part_approvals INSTEAD OF DELETE AS BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; RAISERROR(''V682_R9_DELETE_FORBIDDEN_RETENTION_5Y'', 16, 1); ROLLBACK TRANSACTION; END';
        PRINT '   [OK] tr_spa_deny_delete';

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('697', 'V697_triggers_set_xact_abort_on.sql', '__V697_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v697;
        PRINT '   V697 APPLY OK';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v697;
        PRINT '   V697 FAILED: ' + ERROR_MESSAGE();
        THROW;
    END CATCH
END
GO
