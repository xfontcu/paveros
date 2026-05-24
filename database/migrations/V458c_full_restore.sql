-- =============================================================================
-- V458c — Restauración completa incidente V458/V458b
-- =============================================================================
-- 1. DELETE entrada huérfana dome_sentry trigger TR_chr_snapshots_immutable
-- 2. CREATE TRIGGER restored
-- 3. RECREATE policies gct_costes_directos + gct_gastos_indirectos (V458 las dropeó)
-- 4. ALTER NOT NULL chr_snapshots (con DISABLE trigger pattern)
-- 5. Para gct: investigar IX_*_company_id_fk como posible bloqueante. Si lo es:
--    DROP INDEX + ALTER NOT NULL + CREATE INDEX
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;

DECLARE @errcount INT = 0; DECLARE @log NVARCHAR(MAX) = N'';
PRINT '════ V458c START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';

-- F1 — Cleanup dome_sentry huérfana + recreate trigger
BEGIN TRY
    DELETE FROM dome_sentry.object_registry
    WHERE schema_name = 'rrhh' AND object_name = 'TR_chr_snapshots_immutable';
    PRINT '  [F1a] dome_sentry huérfana eliminada (' + CAST(@@ROWCOUNT AS VARCHAR) + ' rows)';

    IF OBJECT_ID('rrhh.TR_chr_snapshots_immutable','TR') IS NULL
    BEGIN
        EXEC('CREATE TRIGGER [rrhh].[TR_chr_snapshots_immutable]
ON [rrhh].[chr_snapshots]
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;
    RAISERROR(''chr_snapshots es append-only. No se permiten UPDATE ni DELETE.'', 16, 1);
    RETURN;
END');
        PRINT '  [F1b] TR_chr_snapshots_immutable RESTAURADO';
    END
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F1: '+ERROR_MESSAGE()+NCHAR(10); PRINT '  [ERR F1] ' + ERROR_MESSAGE(); END CATCH;

-- F2 — ALTER NOT NULL chr_snapshots (trigger restaurado, pattern DISABLE/ENABLE)
BEGIN TRY
    DECLARE @nul_c BIT = (SELECT is_nullable FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.chr_snapshots') AND name='company_id');
    IF @nul_c = 1
    BEGIN
        UPDATE rrhh.chr_snapshots SET company_id='1960BF0D-541E-F111-BD92-3CE9F7C1ABEB' WHERE company_id IS NULL;
        IF OBJECT_ID('rrhh.TR_chr_snapshots_immutable','TR') IS NOT NULL
            DISABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots;
        ALTER TABLE rrhh.chr_snapshots ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        IF OBJECT_ID('rrhh.TR_chr_snapshots_immutable','TR') IS NOT NULL
            ENABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots;
        PRINT '  [F2] chr_snapshots.company_id ahora NOT NULL';
    END
    ELSE PRINT '  [F2] chr_snapshots ya NOT NULL';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'F2: '+ERROR_MESSAGE()+NCHAR(10);
    BEGIN TRY ENABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots; END TRY BEGIN CATCH END CATCH;
    PRINT '  [ERR F2] ' + ERROR_MESSAGE();
END CATCH;

-- F3 — gct_costes_directos: DROP INDEX + ALTER + RECREATE INDEX + RLS
BEGIN TRY
    DECLARE @nul_d BIT = (SELECT is_nullable FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.gct_costes_directos') AND name='company_id');
    IF @nul_d = 1
    BEGIN
        UPDATE rrhh.gct_costes_directos SET company_id='1960BF0D-541E-F111-BD92-3CE9F7C1ABEB' WHERE company_id IS NULL;

        -- DROP index company_id_fk (puede bloquear ALTER nullable→NOT NULL)
        IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('rrhh.gct_costes_directos') AND name='IX_gct_costes_directos_company_id_fk')
            DROP INDEX IX_gct_costes_directos_company_id_fk ON rrhh.gct_costes_directos;

        ALTER TABLE rrhh.gct_costes_directos ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;

        -- Recreate index
        CREATE NONCLUSTERED INDEX IX_gct_costes_directos_company_id_fk ON rrhh.gct_costes_directos(company_id);

        -- Recreate RLS policy
        EXEC('CREATE SECURITY POLICY dbo.sp_rls_rrhh_gct_costes_directos
ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_costes_directos,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_costes_directos AFTER INSERT,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_costes_directos AFTER UPDATE,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_costes_directos BEFORE UPDATE,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_costes_directos BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON);');
        PRINT '  [F3] gct_costes_directos NOT NULL + index + RLS recreados';
    END
    ELSE PRINT '  [F3] gct_costes_directos ya NOT NULL';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F3: '+ERROR_MESSAGE()+NCHAR(10); PRINT '  [ERR F3] ' + ERROR_MESSAGE(); END CATCH;

-- F4 — gct_gastos_indirectos: idem
BEGIN TRY
    DECLARE @nul_i BIT = (SELECT is_nullable FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.gct_gastos_indirectos') AND name='company_id');
    IF @nul_i = 1
    BEGIN
        UPDATE rrhh.gct_gastos_indirectos SET company_id='1960BF0D-541E-F111-BD92-3CE9F7C1ABEB' WHERE company_id IS NULL;
        IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('rrhh.gct_gastos_indirectos') AND name='IX_gct_gastos_indirectos_company_id_fk')
            DROP INDEX IX_gct_gastos_indirectos_company_id_fk ON rrhh.gct_gastos_indirectos;
        ALTER TABLE rrhh.gct_gastos_indirectos ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        CREATE NONCLUSTERED INDEX IX_gct_gastos_indirectos_company_id_fk ON rrhh.gct_gastos_indirectos(company_id);
        EXEC('CREATE SECURITY POLICY dbo.sp_rls_rrhh_gct_gastos_indirectos
ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_gastos_indirectos,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_gastos_indirectos AFTER INSERT,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_gastos_indirectos AFTER UPDATE,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_gastos_indirectos BEFORE UPDATE,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_gastos_indirectos BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON);');
        PRINT '  [F4] gct_gastos_indirectos NOT NULL + index + RLS recreados';
    END
    ELSE PRINT '  [F4] gct_gastos_indirectos ya NOT NULL';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F4: '+ERROR_MESSAGE()+NCHAR(10); PRINT '  [ERR F4] ' + ERROR_MESSAGE(); END CATCH;

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='458c')
    INSERT INTO dbo.migration_history (version,script_name,checksum,applied_by,applied_at,success,error_message)
    VALUES ('458c','V458c_full_restore.sql','sha256:pending',SUSER_SNAME(),SYSDATETIME(),CASE WHEN @errcount=0 THEN 1 ELSE 0 END,NULLIF(@log,''));
ELSE
    UPDATE dbo.migration_history SET success=CASE WHEN @errcount=0 THEN 1 ELSE 0 END, error_message=NULLIF(@log,''), modified_at=SYSUTCDATETIME() WHERE version='458c';

SELECT 'V458c_RESULT' AS k,
    (SELECT COUNT(*) FROM sys.triggers WHERE name='TR_chr_snapshots_immutable') AS tr_ok,
    (SELECT COUNT(*) FROM sys.security_policies WHERE name IN ('sp_rls_rrhh_chr_snapshots','sp_rls_rrhh_gct_costes_directos','sp_rls_rrhh_gct_gastos_indirectos')) AS pol_ok_3,
    (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.chr_snapshots') AND name='company_id' AND is_nullable=0) AS chr_notnull,
    (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.gct_costes_directos') AND name='company_id' AND is_nullable=0) AS gct_d_notnull,
    (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.gct_gastos_indirectos') AND name='company_id' AND is_nullable=0) AS gct_i_notnull,
    @errcount AS errors,
    CASE WHEN @errcount=0 THEN 'PASS' ELSE 'PARTIAL' END AS verdict;
GO
