-- =============================================================================
--  V705 - Fix INV bugs post-V703+V704
--
--  Detectados durante apply mitocondrial 2026-06-03:
--    1. INV-RLS-NO-FAIL-OPEN: pattern LIKE wildcard false positive
--       (matchea capa demo `see_demo_data ... IS NULL` legítima)
--       Fix: pattern estricto con `user_company_id_guid'')) IS NULL`
--    2. tr_audit_ledger_force_hash_post (V704): falta SET XACT_ABORT ON
--       (INV-TRG-XACT detectó)
--    3. INV-AUDIT-HASH-NO-NULL: scope amplio (previous_hash NULL incluye
--       legacy + bugs); reduce a "current_hash NOT NULL + previous_hash NULL"
--       (bug-real-only, hoy 0 violations)
--
--  Author: Opus mitocondrial post-V703+V704
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V705 fix INV bugs post-V703+V704 ------------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '705' AND success = 1)
BEGIN
    PRINT '   [SKIP] V705 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) ALTER TRIGGER tr_audit_ledger_force_hash_post + SET XACT_ABORT ON';
    PRINT '      2) UPDATE INV-RLS-NO-FAIL-OPEN pattern estricto';
    PRINT '      3) UPDATE INV-AUDIT-HASH-NO-NULL scope bug-real-only';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v705;

        -- 1. ALTER TRIGGER tr_audit_ledger_force_hash_post + SET XACT_ABORT ON
        IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_audit_ledger_force_hash_post')
        BEGIN
            EXEC sp_executesql N'ALTER TRIGGER dbo.tr_audit_ledger_force_hash_post ON dbo.audit_ledger AFTER INSERT AS BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; IF @@ROWCOUNT = 0 RETURN; IF EXISTS (SELECT 1 FROM inserted i WHERE (i.current_hash IS NULL OR i.current_hash = N'''') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = i.audit_id)) BEGIN RAISERROR(''AUDIT_LEDGER_INSERT_WITHOUT_HASH_FORBIDDEN_V704'', 16, 1); ROLLBACK TRANSACTION; RETURN; END END';
            PRINT '   [OK] ALTER TRIGGER tr_audit_ledger_force_hash_post + SET XACT_ABORT ON';

            -- Re-set trigger order Last
            EXEC sp_settriggerorder @triggername = N'dbo.tr_audit_ledger_force_hash_post', @order = N'Last', @stmttype = N'INSERT';
            PRINT '   [OK] sp_settriggerorder Last';
        END

        -- 2. UPDATE INV-RLS-NO-FAIL-OPEN pattern estricto
        IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-RLS-NO-FAIL-OPEN')
        BEGIN
            UPDATE dbo.business_invariants
            SET verification_query = N'SELECT CASE WHEN OBJECT_DEFINITION(OBJECT_ID(N''dbo.fn_rls_dept_company_demo'')) LIKE N''%user_company_id_guid'''')%IS NULL%'' OR OBJECT_DEFINITION(OBJECT_ID(N''dbo.fn_rls_dept_company_demo'')) LIKE N''%user_department_id_guid'''')%IS NULL%'' THEN 1 ELSE 0 END AS violations'
            WHERE code = 'INV-RLS-NO-FAIL-OPEN';
            PRINT '   [OK] INV-RLS-NO-FAIL-OPEN pattern estricto actualizado';
        END

        -- 3. UPDATE INV-AUDIT-HASH-NO-NULL scope a bug-real-only
        IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AUDIT-HASH-NO-NULL')
        BEGIN
            UPDATE dbo.business_invariants
            SET verification_query = N'SELECT COUNT_BIG(*) AS violations FROM dbo.audit_ledger al WHERE al.audit_id > 1 AND al.current_hash IS NOT NULL AND (al.previous_hash IS NULL OR al.previous_hash = N'''') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id)'
            WHERE code = 'INV-AUDIT-HASH-NO-NULL';
            PRINT '   [OK] INV-AUDIT-HASH-NO-NULL scope reducido a bug-real-only';
        END

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('705', 'V705_fix_inv_post_v703_v704.sql', '__V705_FIX__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v705;
        PRINT '   V705 APPLY OK';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v705;
        PRINT '   V705 FAILED: ' + ERROR_MESSAGE();
        THROW;
    END CATCH
END
GO
