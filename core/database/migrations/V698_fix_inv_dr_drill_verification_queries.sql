-- =============================================================================
--  V698 - Fix INV-DR-DRILL-SCHEDULE-COMPLETE + INV-DR-DRILL-LAST-12-MONTHS
--
--  Sonnet JJ detectó: verification_query usa columnas inexistentes status/drill_date.
--  Schema real compliance.dr_drills usa verdict/scheduled_at/executed_at/is_active.
--  V698 UPDATE las verification_query a schema correcto.
--
--  Author: Opus Concilio 4 expertos (Rol 1/4/19/22)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V698 fix INV-DR-DRILL verification_queries ---------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '698' AND success = 1)
BEGIN
    PRINT '   [SKIP] V698 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1 UPDATE 2 verification_query INV-DR-DRILL-*';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v698;

        UPDATE dbo.business_invariants
        SET verification_query = N'SELECT CASE WHEN (SELECT COUNT_BIG(*) FROM compliance.dr_drills WHERE is_active = 1 AND executed_at IS NULL AND scheduled_at > SYSUTCDATETIME()) >= 4 THEN 0 ELSE 1 END AS violations'        WHERE code = 'INV-DR-DRILL-SCHEDULE-COMPLETE';
        PRINT '   [OK] INV-DR-DRILL-SCHEDULE-COMPLETE query actualizada';

        UPDATE dbo.business_invariants
        SET verification_query = N'SELECT CASE WHEN EXISTS (SELECT 1 FROM compliance.dr_drills WHERE executed_at IS NOT NULL AND verdict IN (N''PASS'', N''PASS_WITH_OBS'') AND executed_at >= DATEADD(MONTH, -12, SYSUTCDATETIME())) THEN 0 ELSE 1 END AS violations'        WHERE code = 'INV-DR-DRILL-LAST-12-MONTHS';
        PRINT '   [OK] INV-DR-DRILL-LAST-12-MONTHS query actualizada';

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('698', 'V698_fix_inv_dr_drill_verification_queries.sql', '__V698_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v698;
        PRINT '   V698 APPLY OK';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v698;
        PRINT '   V698 FAILED: ' + ERROR_MESSAGE();
        THROW;
    END CATCH
END
GO
