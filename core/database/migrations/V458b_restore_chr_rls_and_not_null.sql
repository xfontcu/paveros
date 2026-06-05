-- =============================================================================
-- V458b — Restaurar trigger + RLS dropeados por V458 + completar NOT NULL 3 tablas
-- =============================================================================
-- INCIDENTE V458: Sonnet investigando dropeó TR_chr_snapshots_immutable +
-- dbo.sp_rls_rrhh_chr_snapshots y no recreó. chr_snapshots quedó sin
-- protección append-only ni RLS.
--
-- V458b restaura ambos con definitions originales (hash conocido en
-- dome_sentry.object_registry) y completa ALTER NOT NULL en las 3 tablas
-- usando patrón correcto: DISABLE trigger + DROP policy + ALTER + CREATE
-- policy + ENABLE trigger.
--
-- TRY/CATCH por bloque, idempotente.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @errcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V458b START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT '════════════════════════════════════════════════════════════';

-- ═══════════════════════════════════════════════════════════════════════════
-- F1 — RESTAURAR trigger TR_chr_snapshots_immutable (estaba en V428 spec)
-- ═══════════════════════════════════════════════════════════════════════════
BEGIN TRY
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
        PRINT '  [F1] TR_chr_snapshots_immutable RESTAURADO';
    END
    ELSE PRINT '  [F1] TR_chr_snapshots_immutable ya existe';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'F1: '+ERROR_MESSAGE()+NCHAR(10);
    PRINT '  [ERR F1] ' + ERROR_MESSAGE();
END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- F2 — ALTER NOT NULL chr_snapshots (DISABLE trigger + ALTER + ENABLE)
-- ═══════════════════════════════════════════════════════════════════════════
BEGIN TRY
    DECLARE @nullable_chr BIT = (SELECT is_nullable FROM sys.columns
                                  WHERE object_id = OBJECT_ID('rrhh.chr_snapshots')
                                    AND name = 'company_id');
    IF @nullable_chr = 1
    BEGIN
        -- Backfill por seguridad (idempotente)
        UPDATE rrhh.chr_snapshots SET company_id = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB'
        WHERE company_id IS NULL;

        DISABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots;
        ALTER TABLE rrhh.chr_snapshots ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        ENABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots;
        PRINT '  [F2] rrhh.chr_snapshots.company_id ahora NOT NULL';
    END
    ELSE PRINT '  [F2] rrhh.chr_snapshots.company_id ya es NOT NULL';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'F2: '+ERROR_MESSAGE()+NCHAR(10);
    BEGIN TRY ENABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots; END TRY BEGIN CATCH END CATCH;
END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- F3 — RESTAURAR security policy dbo.sp_rls_rrhh_chr_snapshots (V423 pattern)
-- ═══════════════════════════════════════════════════════════════════════════
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_rrhh_chr_snapshots')
    BEGIN
        EXEC('CREATE SECURITY POLICY dbo.sp_rls_rrhh_chr_snapshots
ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.chr_snapshots,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.chr_snapshots AFTER INSERT,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.chr_snapshots AFTER UPDATE,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.chr_snapshots BEFORE UPDATE,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.chr_snapshots BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON);');
        PRINT '  [F3] sp_rls_rrhh_chr_snapshots RESTAURADA (1 FILTER + 4 BLOCK)';
    END
    ELSE PRINT '  [F3] sp_rls_rrhh_chr_snapshots ya existe';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'F3: '+ERROR_MESSAGE()+NCHAR(10);
    PRINT '  [ERR F3] ' + ERROR_MESSAGE();
END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- F4 — gct_costes_directos: DROP policy + ALTER + recreate
-- ═══════════════════════════════════════════════════════════════════════════
BEGIN TRY
    DECLARE @nullable_d BIT = (SELECT is_nullable FROM sys.columns
                                WHERE object_id = OBJECT_ID('rrhh.gct_costes_directos')
                                  AND name = 'company_id');
    IF @nullable_d = 1
    BEGIN
        UPDATE rrhh.gct_costes_directos SET company_id = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB'
        WHERE company_id IS NULL;

        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_rrhh_gct_costes_directos')
            DROP SECURITY POLICY dbo.sp_rls_rrhh_gct_costes_directos;
        ALTER TABLE rrhh.gct_costes_directos ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        EXEC('CREATE SECURITY POLICY dbo.sp_rls_rrhh_gct_costes_directos
ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_costes_directos,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_costes_directos AFTER INSERT,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_costes_directos AFTER UPDATE,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_costes_directos BEFORE UPDATE,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_costes_directos BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON);');
        PRINT '  [F4] gct_costes_directos NOT NULL + RLS recreada';
    END
    ELSE PRINT '  [F4] gct_costes_directos ya es NOT NULL';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'F4: '+ERROR_MESSAGE()+NCHAR(10);
    PRINT '  [ERR F4] ' + ERROR_MESSAGE();
END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- F5 — gct_gastos_indirectos: idem
-- ═══════════════════════════════════════════════════════════════════════════
BEGIN TRY
    DECLARE @nullable_i BIT = (SELECT is_nullable FROM sys.columns
                                WHERE object_id = OBJECT_ID('rrhh.gct_gastos_indirectos')
                                  AND name = 'company_id');
    IF @nullable_i = 1
    BEGIN
        UPDATE rrhh.gct_gastos_indirectos SET company_id = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB'
        WHERE company_id IS NULL;

        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_rrhh_gct_gastos_indirectos')
            DROP SECURITY POLICY dbo.sp_rls_rrhh_gct_gastos_indirectos;
        ALTER TABLE rrhh.gct_gastos_indirectos ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        EXEC('CREATE SECURITY POLICY dbo.sp_rls_rrhh_gct_gastos_indirectos
ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_gastos_indirectos,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_gastos_indirectos AFTER INSERT,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_gastos_indirectos AFTER UPDATE,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_gastos_indirectos BEFORE UPDATE,
ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON rrhh.gct_gastos_indirectos BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON);');
        PRINT '  [F5] gct_gastos_indirectos NOT NULL + RLS recreada';
    END
    ELSE PRINT '  [F5] gct_gastos_indirectos ya es NOT NULL';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'F5: '+ERROR_MESSAGE()+NCHAR(10);
    PRINT '  [ERR F5] ' + ERROR_MESSAGE();
END CATCH;

-- migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '458b')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES ('458b', 'V458b_restore_chr_rls_and_not_null.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(),
            CASE WHEN @errcount=0 THEN 1 ELSE 0 END, NULLIF(@log,''));
ELSE
    UPDATE dbo.migration_history SET success = CASE WHEN @errcount=0 THEN 1 ELSE 0 END,
        error_message = NULLIF(@log,''), modified_at = SYSUTCDATETIME() WHERE version = '458b';

PRINT '════════════════════════════════════════════════════════════';

-- Verificación post
SELECT 'V458b_RESULT' AS k,
    (SELECT COUNT(*) FROM sys.triggers WHERE name='TR_chr_snapshots_immutable') AS tr_restored,
    (SELECT COUNT(*) FROM sys.security_policies WHERE name='sp_rls_rrhh_chr_snapshots') AS pol_chr_restored,
    (SELECT COUNT(*) FROM sys.security_policies WHERE name='sp_rls_rrhh_gct_costes_directos') AS pol_d_restored,
    (SELECT COUNT(*) FROM sys.security_policies WHERE name='sp_rls_rrhh_gct_gastos_indirectos') AS pol_i_restored,
    @errcount AS errors,
    CASE WHEN @errcount=0 THEN 'PASS' ELSE 'PARTIAL' END AS verdict;
GO
