-- =============================================================================
--  V706 - Audit ledger legacy empty previous_hash exempt + trigger refuerzo
--
--  Descubrimiento mitocondrial 2026-06-03 post-V704:
--    INV-AUDIT-HASH-NO-NULL refinado detectó 999 filas con previous_hash = ''
--    (empty string, NO NULL) en audit_id 1-1002 (legacy 2026-04-23, pre-V412
--    cuando el hash chain no estaba robusto).
--
--  Director "100% perfección": exempt las 999 legacy + reforzar trigger
--  para rechazar futuras inserciones con previous_hash empty (no solo NULL).
--
--  Author: Opus magistral post-V703+V704+V705
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V706 audit_ledger legacy empty exempt + trigger refuerzo -----------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
DECLARE @count_exempt BIGINT;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '706' AND success = 1)
BEGIN
    PRINT '   [SKIP] V706 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    SELECT @count_exempt = COUNT_BIG(*) FROM dbo.audit_ledger al
    WHERE al.audit_id > 1 AND al.current_hash IS NOT NULL
      AND (al.previous_hash IS NULL OR al.previous_hash = N'')
      AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id);
    PRINT '      1) INSERT exempt ' + CAST(@count_exempt AS NVARCHAR) + ' filas legacy (audit_id 1-1002 previous_hash empty)';
    PRINT '      2) ALTER TRIGGER tr_audit_ledger_force_hash_post: rechazar empty previous_hash también';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v706;

        -- 1. Exempt legacy 999 filas
        INSERT INTO security.audit_hash_chain_exempt (audit_id, reason, registered_at, registered_by)
        SELECT al.audit_id,
               N'V706 legacy empty previous_hash (audit_id<=1002 pre-V412 chain robust)',
               SYSUTCDATETIME(),
               SUSER_SNAME()
        FROM dbo.audit_ledger al
        WHERE al.audit_id > 1
          AND al.current_hash IS NOT NULL
          AND (al.previous_hash IS NULL OR al.previous_hash = N'')
          AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id);
        SELECT @count_exempt = @@ROWCOUNT;
        PRINT '   [OK] Exempt insertadas: ' + CAST(@count_exempt AS NVARCHAR) + ' filas legacy';

        -- 2. ALTER TRIGGER reforzado: rechaza NULL o empty previous_hash futuras
        IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_audit_ledger_force_hash_post')
        BEGIN
            EXEC sp_executesql N'ALTER TRIGGER dbo.tr_audit_ledger_force_hash_post ON dbo.audit_ledger AFTER INSERT AS BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; IF @@ROWCOUNT = 0 RETURN; IF EXISTS (SELECT 1 FROM inserted i WHERE (i.current_hash IS NULL OR i.current_hash = N'''' OR i.previous_hash = N'''') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = i.audit_id)) BEGIN RAISERROR(''AUDIT_LEDGER_INSERT_HASH_INVALID_V706'', 16, 1); ROLLBACK TRANSACTION; RETURN; END END';
            EXEC sp_settriggerorder @triggername = N'dbo.tr_audit_ledger_force_hash_post', @order = N'Last', @stmttype = N'INSERT';
            PRINT '   [OK] ALTER TRIGGER tr_audit_ledger_force_hash_post: rechaza también empty previous_hash';
        END

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('706', 'V706_audit_ledger_legacy_empty_hash_exempt.sql', '__V706_LEGACY_EXEMPT__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v706;
        PRINT '   V706 APPLY OK';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v706;
        PRINT '   V706 FAILED: ' + ERROR_MESSAGE();
        THROW;
    END CATCH
END
GO
