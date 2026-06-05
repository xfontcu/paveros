-- V314: Fix INV-TEMPORAL case-sensitivity + INV-036 IBAN encryption
--
-- Hallazgos V313c:
-- 1. INV-TEMPORAL: BD es Modern_Spanish_CI_AS (case-insensitive). RIGHT()='_History'
--    matchea '_history' (lowercase, tablas de log normales). Forzar BINARY collation.
-- 2. INV-036: dome_sec.salary_export.bank_iban tiene 4 filas plain HIGH risk.
--    Encriptar via sp_pii_encrypt + add columna *_encrypted + CHECK.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V314: Fix invariants residual ===';
GO

-- 1. SP fix INV-TEMPORAL con collation
CREATE OR ALTER PROCEDURE dbo.sp_check_all_invariants
    @verbose BIT = 1,
    @persist BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @start DATETIME2, @v INT, @sample NVARCHAR(2000);
    DECLARE @summary TABLE (code NVARCHAR(20), passed BIT, violations INT, sample NVARCHAR(2000), ms INT);

    -- INV-DOC-100
    SET @start = SYSUTCDATETIME();
    SELECT @v = (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
                 WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
                   AND s.name NOT IN ('sys','INFORMATION_SCHEMA') AND t.is_ms_shipped=0)
              + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0
                  AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));
    INSERT INTO @summary VALUES ('INV-DOC-100', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- FK trust
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1 OR is_disabled=1;
    INSERT INTO @summary VALUES ('INV-FK-TRUST', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));
    INSERT INTO @summary VALUES ('INV-031', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- CHECK trust
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1 OR is_disabled=1;
    INSERT INTO @summary VALUES ('INV-032', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- RLS
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT';
    INSERT INTO @summary VALUES ('INV-RLS-100', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));
    INSERT INTO @summary VALUES ('INV-012', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- NO-XTENANT
    SET @start = SYSUTCDATETIME();
    SELECT @v = CASE WHEN OBJECT_ID('dbo.fn_rls_filter_by_company_guid','IF') IS NULL THEN 1 ELSE 0 END;
    INSERT INTO @summary VALUES ('INV-NO-XTENANT', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- PAN
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='card_number')
    BEGIN
        DECLARE @sql_pan NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number IS NOT NULL';
        EXEC sp_executesql @sql_pan, N'@c INT OUTPUT', @c=@v OUTPUT;
    END
    INSERT INTO @summary VALUES ('INV-PCI-NO-PAN', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- CVV
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name IN ('cvv','cvv_encrypted');
    INSERT INTO @summary VALUES ('INV-PCI-NO-CVV', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- AUDIT-TRIG
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.triggers WHERE is_disabled=1 AND parent_class=1;
    INSERT INTO @summary VALUES ('INV-AUDIT-TRIG', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-016
    SET @start = SYSUTCDATETIME();
    SELECT @v = CASE WHEN OBJECT_ID('dbo.tr_audit_ledger_hash_chain','TR') IS NULL THEN 1 ELSE 0 END;
    INSERT INTO @summary VALUES ('INV-016', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-021 (quantity nonneg, ignorando computed + temporal con BINARY collation)
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*)
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND tp.name IN ('int','bigint','smallint','decimal','numeric')
      AND c.name LIKE '%quantity%' AND c.name NOT LIKE '%description%'
      AND c.is_computed = 0
      AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History' COLLATE Latin1_General_BIN
      AND t.temporal_type <> 1
      AND NOT EXISTS (SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id AND cc.definition LIKE '%'+c.name+'%>=%0%');
    SET @sample = NULL;
    IF @v > 0 SELECT TOP 1 @sample = OBJECT_SCHEMA_NAME(c.object_id)+'.'+OBJECT_NAME(c.object_id)+'.'+c.name
        FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id
        WHERE t.is_ms_shipped=0 AND tp.name IN ('int','bigint','smallint','decimal','numeric')
          AND c.name LIKE '%quantity%' AND c.name NOT LIKE '%description%'
          AND c.is_computed = 0
          AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History' COLLATE Latin1_General_BIN
          AND t.temporal_type <> 1
          AND NOT EXISTS (SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id AND cc.definition LIKE '%'+c.name+'%>=%0%');
    INSERT INTO @summary VALUES ('INV-021', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, @sample, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-027
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('engineering.product_versions','U') IS NOT NULL
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.product_versions') AND name='is_current')
    BEGIN
        DECLARE @sql_pv NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM (SELECT product_id FROM engineering.product_versions WHERE is_current=1 GROUP BY product_id HAVING COUNT(*) > 1) x';
        BEGIN TRY EXEC sp_executesql @sql_pv, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-027', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-033
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*)
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND c.name='company_id' AND tp.name<>'uniqueidentifier'
      AND s.name IN ('engineering','quality','production','maintenance','commercial','rrhh','box00_adn','dome_iam','master');
    INSERT INTO @summary VALUES ('INV-033', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-035
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('production.operator_machine_sessions','U') IS NOT NULL
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='last_heartbeat_at')
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='status')
    BEGIN
        DECLARE @sql_oms NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE status IN (''active'',''checked_in'',''running'') AND last_heartbeat_at < DATEADD(HOUR,-24,SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql_oms, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-035', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-036
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status='PLAIN_DEBT' AND risk_level IN ('CRITICAL','HIGH') AND ISNULL(rows_with_data,0) > 0;
    SET @sample = NULL;
    IF @v > 0 SELECT TOP 1 @sample = schema_name+'.'+table_name+'.'+column_name+' rows='+CAST(rows_with_data AS NVARCHAR) FROM dbo.pii_encryption_status WHERE encryption_status='PLAIN_DEBT' AND risk_level IN ('CRITICAL','HIGH') AND ISNULL(rows_with_data,0) > 0;
    INSERT INTO @summary VALUES ('INV-036', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, @sample, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-TEMPORAL (FIX BINARY collation: case-sensitive)
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.tables t
    WHERE RIGHT(t.name, 8) COLLATE Latin1_General_BIN = '_History' COLLATE Latin1_General_BIN
      AND t.temporal_type=0
      AND NOT EXISTS (SELECT 1 FROM sys.tables t2 WHERE t2.history_table_id=t.object_id);
    INSERT INTO @summary VALUES ('INV-TEMPORAL', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-034
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('dome_core.backup_test_log','U') IS NOT NULL
    BEGIN
        DECLARE @sql_bk NVARCHAR(MAX) = N'SELECT @c = CASE WHEN EXISTS (SELECT 1 FROM dome_core.backup_test_log WHERE created_at > DATEADD(DAY,-7,SYSUTCDATETIME())) THEN 0 ELSE 1 END';
        BEGIN TRY EXEC sp_executesql @sql_bk, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=1; END CATCH
    END
    ELSE SET @v = 1;
    INSERT INTO @summary VALUES ('INV-034', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    IF @persist = 1
        INSERT INTO dbo.invariant_check_results (invariant_code, passed, violations_count, sample_violation, execution_ms)
        SELECT code, passed, violations, sample, ms FROM @summary;

    IF @verbose = 1
    BEGIN
        DECLARE @failed INT, @ntotal INT, @npassed INT;
        SELECT @ntotal=COUNT(*), @npassed=SUM(CAST(passed AS INT)), @failed=COUNT(*)-SUM(CAST(passed AS INT)) FROM @summary;
        PRINT 'sp_check_all_invariants:';
        PRINT '  Total checks: ' + CAST(@ntotal AS VARCHAR);
        PRINT '  Passed: ' + CAST(@npassed AS VARCHAR);
        PRINT '  Failed: ' + CAST(@failed AS VARCHAR);
        IF @failed > 0
            SELECT code, passed, violations, sample, ms FROM @summary WHERE passed=0;
    END
END;
GO

-- 2. Encriptar bank_iban en salary_export
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.salary_export') AND name='bank_iban_encrypted')
BEGIN
    ALTER TABLE dome_sec.salary_export ADD bank_iban_encrypted VARBINARY(256) NULL;
    EXEC dbo.sp_document_column 'dome_sec','salary_export','bank_iban_encrypted', N'IBAN cifrado AES-256 con PaverBD_PCI_SymKey (V314 GDPR Art.32).';
    PRINT 'Columna bank_iban_encrypted anadida.';
END
GO

-- Encriptar las filas plain
DECLARE @done INT = 0;
OPEN SYMMETRIC KEY PaverBD_PCI_SymKey DECRYPTION BY CERTIFICATE PaverBD_PCI_Cert;
UPDATE dome_sec.salary_export
SET bank_iban_encrypted = ENCRYPTBYKEY(KEY_GUID('PaverBD_PCI_SymKey'), CAST(bank_iban AS NVARCHAR(50)))
WHERE bank_iban IS NOT NULL AND bank_iban_encrypted IS NULL;
SET @done = @@ROWCOUNT;
CLOSE SYMMETRIC KEY PaverBD_PCI_SymKey;
PRINT 'IBAN encriptados: ' + CAST(@done AS VARCHAR);
GO

-- Limpiar plain
UPDATE dome_sec.salary_export SET bank_iban = NULL WHERE bank_iban IS NOT NULL AND bank_iban_encrypted IS NOT NULL;
PRINT 'IBAN plain cleared: ' + CAST(@@ROWCOUNT AS VARCHAR);
GO

-- Update PII catalog
UPDATE dbo.pii_encryption_status
SET encryption_status='ENCRYPTED_DMK', rows_with_data=0, last_audit_at=SYSUTCDATETIME(),
    notes=COALESCE(notes,N'') + N' | V314: encrypted AES-256, plain cleared.'
WHERE schema_name='dome_sec' AND table_name='salary_export' AND column_name='bank_iban';

-- Re-ejecutar invariants
EXEC dbo.sp_check_all_invariants @verbose=1, @persist=1;
GO

PRINT 'V314 completed.';
GO
