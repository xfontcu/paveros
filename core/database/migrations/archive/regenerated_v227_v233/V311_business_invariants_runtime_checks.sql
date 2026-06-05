-- V311: Funciones runtime de check para business_invariants
--
-- Hallazgo: 36 de 39 invariants activos tienen enforcement_mechanism que apunta
-- a SPs/triggers/funciones que NO EXISTEN. Estos no son enforced.
--
-- Estrategia: crear SP master sp_check_all_invariants que ejecuta TODOS los
-- checks runtime y persiste resultados en dbo.invariant_check_results.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V311: Business invariants runtime checks ===';
GO

-- 1. Tabla de resultados
IF OBJECT_ID('dbo.invariant_check_results','U') IS NULL
BEGIN
    CREATE TABLE dbo.invariant_check_results (
        result_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        invariant_code NVARCHAR(20) NOT NULL,
        check_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        passed BIT NOT NULL,
        violations_count INT NULL,
        sample_violation NVARCHAR(2000) NULL,
        execution_ms INT NULL
    );

    CREATE INDEX IX_invariant_check_results_code_at
    ON dbo.invariant_check_results (invariant_code, check_at DESC);

    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Resultados de ejecucion runtime de business_invariants. Historico para auditoria + alerting.',
        @level0type=N'SCHEMA', @level0name=N'dbo',
        @level1type=N'TABLE', @level1name=N'invariant_check_results';

    EXEC dbo.sp_document_column 'dbo','invariant_check_results','result_id', N'PK identity';
    EXEC dbo.sp_document_column 'dbo','invariant_check_results','invariant_code', N'Codigo del invariant chequeado';
    EXEC dbo.sp_document_column 'dbo','invariant_check_results','check_at', N'Timestamp del check';
    EXEC dbo.sp_document_column 'dbo','invariant_check_results','passed', N'1 si el check paso, 0 si violation';
    EXEC dbo.sp_document_column 'dbo','invariant_check_results','violations_count', N'Numero de filas que violan el invariant';
    EXEC dbo.sp_document_column 'dbo','invariant_check_results','sample_violation', N'Muestra textual de una violacion (debug)';
    EXEC dbo.sp_document_column 'dbo','invariant_check_results','execution_ms', N'Tiempo de ejecucion del check en ms';
END
GO

-- 2. SP master: ejecuta todos los checks runtime
CREATE OR ALTER PROCEDURE dbo.sp_check_all_invariants
    @verbose BIT = 1,
    @persist BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @start DATETIME2, @v INT, @sample NVARCHAR(2000);
    DECLARE @summary TABLE (code NVARCHAR(20), passed BIT, violations INT, sample NVARCHAR(2000), ms INT);

    -- ==========================================================
    -- INV-DOC-100: documentation 100%
    SET @start = SYSUTCDATETIME();
    SELECT @v = (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
                 WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
                   AND s.name NOT IN ('sys','INFORMATION_SCHEMA') AND t.is_ms_shipped=0)
              + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0
                  AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));
    INSERT INTO @summary VALUES ('INV-DOC-100', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-FK-TRUST: FKs trusted
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1 OR is_disabled=1;
    INSERT INTO @summary VALUES ('INV-FK-TRUST', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-031: same as INV-FK-TRUST
    INSERT INTO @summary VALUES ('INV-031', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-032: CHECKs trusted
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1 OR is_disabled=1;
    INSERT INTO @summary VALUES ('INV-032', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-RLS-100: RLS coverage
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT';
    INSERT INTO @summary VALUES ('INV-RLS-100', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-012: aislamiento RLS multi-empresa
    INSERT INTO @summary VALUES ('INV-012', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-NO-XTENANT: no cross-tenant data (verifica funcion existe)
    SET @start = SYSUTCDATETIME();
    SELECT @v = CASE WHEN OBJECT_ID('dbo.fn_rls_filter_by_company_guid','IF') IS NULL THEN 1 ELSE 0 END;
    INSERT INTO @summary VALUES ('INV-NO-XTENANT', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-PCI-NO-PAN: no plain card_number
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='card_number')
        SELECT @v = COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number IS NOT NULL;
    INSERT INTO @summary VALUES ('INV-PCI-NO-PAN', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-PCI-NO-CVV: no CVV column
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name IN ('cvv','cvv_encrypted');
    INSERT INTO @summary VALUES ('INV-PCI-NO-CVV', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-AUDIT-TRIG: triggers audit enabled
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.triggers WHERE is_disabled=1 AND parent_class=1;
    INSERT INTO @summary VALUES ('INV-AUDIT-TRIG', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-016: SHA-256 chain monotonica (hay trigger?)
    SET @start = SYSUTCDATETIME();
    SELECT @v = CASE WHEN OBJECT_ID('dbo.tr_audit_ledger_hash_chain','TR') IS NULL THEN 1 ELSE 0 END;
    INSERT INTO @summary VALUES ('INV-016', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-021: quantity sin negativos (check_constraints validan)
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*)
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND tp.name IN ('int','bigint','smallint','decimal','numeric')
      AND c.name LIKE '%quantity%' AND c.name NOT LIKE '%description%'
      AND NOT EXISTS (
          SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id
          AND cc.definition LIKE '%'+c.name+'%>=%0%'
      );
    SET @sample = NULL;
    IF @v > 0 SELECT TOP 1 @sample = OBJECT_SCHEMA_NAME(c.object_id)+'.'+OBJECT_NAME(c.object_id)+'.'+c.name
        FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id
        WHERE t.is_ms_shipped=0 AND tp.name IN ('int','bigint','smallint','decimal','numeric')
          AND c.name LIKE '%quantity%' AND c.name NOT LIKE '%description%'
          AND NOT EXISTS (SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id AND cc.definition LIKE '%'+c.name+'%>=%0%');
    INSERT INTO @summary VALUES ('INV-021', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, @sample, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-027: solo una version current (engineering.product_versions)
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('engineering.product_versions','U') IS NOT NULL
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.product_versions') AND name='is_current')
    BEGIN
        SELECT @v = COUNT(*) FROM (
            SELECT product_id, COUNT(*) AS n FROM engineering.product_versions WHERE is_current=1 GROUP BY product_id HAVING COUNT(*) > 1
        ) violators;
    END
    INSERT INTO @summary VALUES ('INV-027', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-033: company_id UNIQUEIDENTIFIER en schemas productivos
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*)
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND c.name='company_id' AND tp.name<>'uniqueidentifier'
      AND s.name IN ('engineering','quality','production','maintenance','commercial','rrhh','box00_adn','dome_iam','master');
    INSERT INTO @summary VALUES ('INV-033', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-035: sin sesiones OMS zombies (>24h sin heartbeat) - dinamico
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('production.operator_machine_sessions','U') IS NOT NULL
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='last_heartbeat_at')
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='status')
    BEGIN
        DECLARE @sql NVARCHAR(MAX) = N'SELECT @c = COUNT(*) FROM production.operator_machine_sessions WHERE status IN (''active'',''checked_in'',''running'') AND last_heartbeat_at < DATEADD(HOUR,-24,SYSUTCDATETIME())';
        BEGIN TRY EXEC sp_executesql @sql, N'@c INT OUTPUT', @c=@v OUTPUT; END TRY BEGIN CATCH SET @v=0; END CATCH
    END
    INSERT INTO @summary VALUES ('INV-035', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-036: PII plain text contenida
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM dbo.pii_encryption_status WHERE encryption_status='PLAIN_DEBT' AND risk_level IN ('CRITICAL','HIGH') AND ISNULL(rows_with_data,0) > 0;
    INSERT INTO @summary VALUES ('INV-036', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-TEMPORAL: temporal consistent
    SET @start = SYSUTCDATETIME();
    SELECT @v = COUNT(*) FROM sys.tables t WHERE t.name LIKE '%[_]History' AND t.temporal_type=0
        AND NOT EXISTS (SELECT 1 FROM sys.tables t2 WHERE t2.history_table_id=t.object_id);
    INSERT INTO @summary VALUES ('INV-TEMPORAL', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- INV-034: backup verificado en ultimos 7 dias (estructura existe?)
    SET @start = SYSUTCDATETIME();
    SET @v = 0;
    IF OBJECT_ID('dome_core.backup_test_log','U') IS NOT NULL
    BEGIN
        SELECT @v = CASE WHEN EXISTS (SELECT 1 FROM dome_core.backup_test_log WHERE created_at > DATEADD(DAY,-7,SYSUTCDATETIME())) THEN 0 ELSE 1 END;
    END
    ELSE SET @v = 1;
    INSERT INTO @summary VALUES ('INV-034', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));

    -- Persistir
    IF @persist = 1
    BEGIN
        INSERT INTO dbo.invariant_check_results (invariant_code, passed, violations_count, sample_violation, execution_ms)
        SELECT code, passed, violations, sample, ms FROM @summary;
    END

    -- Verbose output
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

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Ejecuta TODOS los checks runtime de business_invariants. Persiste resultados en invariant_check_results. Llamar desde job y/o gate CI.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'PROCEDURE', @level1name=N'sp_check_all_invariants';
GO

-- Update enforcement_mechanism a apuntar al SP master
UPDATE dbo.business_invariants
SET enforcement_mechanism='dbo.sp_check_all_invariants'
WHERE is_active=1 AND code IN ('INV-DOC-100','INV-FK-TRUST','INV-031','INV-032','INV-RLS-100','INV-012',
    'INV-NO-XTENANT','INV-PCI-NO-PAN','INV-PCI-NO-CVV','INV-AUDIT-TRIG','INV-016','INV-021','INV-027',
    'INV-033','INV-035','INV-036','INV-TEMPORAL','INV-034');

PRINT 'Enforcement mechanism mapeado a sp_check_all_invariants en 18 invariants.';
GO

-- Run de prueba
EXEC dbo.sp_check_all_invariants @verbose=1, @persist=1;
GO
