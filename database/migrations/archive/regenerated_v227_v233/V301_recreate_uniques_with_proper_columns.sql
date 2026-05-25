-- V301: Re-crear UNIQUE constraints con columnas correctas tras V300
--
-- V300 cambió INT->UUID pero falló recreando UQ por columnas inferidas mal.
-- Aquí re-crear con las columnas reales detectadas en SSMS.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V301: Recrear UNIQUE post-V300 ===';
GO

-- 1. biometric_threshold_config: UQ(user_id, metric_name) - permite NULL en user_id
-- SQL Server permite múltiples NULLs en UQ a partir de 2008
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='UQ_biometric_user_metric' AND object_id=OBJECT_ID('dome_iam.biometric_threshold_config'))
BEGIN
    BEGIN TRY
        -- Filtered unique index: solo aplica si user_id IS NOT NULL
        CREATE UNIQUE NONCLUSTERED INDEX UQ_biometric_user_metric
        ON dome_iam.biometric_threshold_config (user_id, metric_name)
        WHERE user_id IS NOT NULL;
        PRINT 'OK UQ_biometric_user_metric (filtered: user_id NOT NULL)';
    END TRY
    BEGIN CATCH PRINT 'ERR biometric UQ: ' + ERROR_MESSAGE(); END CATCH
END

-- Aplicar FK si no existe
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_biometric_threshold_config_user_id')
BEGIN
    BEGIN TRY
        ALTER TABLE dome_iam.biometric_threshold_config
            WITH CHECK ADD CONSTRAINT FK_biometric_threshold_config_user_id
            FOREIGN KEY (user_id) REFERENCES dome_iam.users(id);
        DELETE FROM dbo.fk_exclusions_catalog WHERE schema_name='dome_iam' AND table_name='biometric_threshold_config' AND column_name='user_id';
        PRINT 'OK FK biometric.user_id -> users.id';
    END TRY
    BEGIN CATCH PRINT 'ERR FK biometric: ' + ERROR_MESSAGE(); END CATCH
END
GO

-- 2. supplier_performance: UQ(supplier_id, period_year, period_month) filtered
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='UQ_supplier_perf_period' AND object_id=OBJECT_ID('supply.supplier_performance'))
BEGIN
    BEGIN TRY
        CREATE UNIQUE NONCLUSTERED INDEX UQ_supplier_perf_period
        ON supply.supplier_performance (supplier_id, period_year, period_month)
        WHERE supplier_id IS NOT NULL;
        PRINT 'OK UQ_supplier_perf_period (filtered)';
    END TRY BEGIN CATCH PRINT 'ERR perf UQ: ' + ERROR_MESSAGE(); END CATCH
END

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_supplier_performance_supplier_id')
BEGIN
    BEGIN TRY
        ALTER TABLE supply.supplier_performance
            WITH CHECK ADD CONSTRAINT FK_supplier_performance_supplier_id
            FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id);
        DELETE FROM dbo.fk_exclusions_catalog WHERE schema_name='supply' AND table_name='supplier_performance' AND column_name='supplier_id';
        PRINT 'OK FK supplier_performance.supplier_id';
    END TRY BEGIN CATCH PRINT 'ERR FK perf: ' + ERROR_MESSAGE(); END CATCH
END
GO

-- 3. supplier_esg_scores: UQ(supplier_id, assessment_year) filtered
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='UQ_supplier_esg_year' AND object_id=OBJECT_ID('sustainability.supplier_esg_scores'))
BEGIN
    BEGIN TRY
        CREATE UNIQUE NONCLUSTERED INDEX UQ_supplier_esg_year
        ON sustainability.supplier_esg_scores (supplier_id, assessment_year)
        WHERE supplier_id IS NOT NULL;
        PRINT 'OK UQ_supplier_esg_year (filtered)';
    END TRY BEGIN CATCH PRINT 'ERR esg UQ: ' + ERROR_MESSAGE(); END CATCH
END

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_supplier_esg_scores_supplier_id')
BEGIN
    BEGIN TRY
        ALTER TABLE sustainability.supplier_esg_scores
            WITH CHECK ADD CONSTRAINT FK_supplier_esg_scores_supplier_id
            FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id);
        DELETE FROM dbo.fk_exclusions_catalog WHERE schema_name='sustainability' AND table_name='supplier_esg_scores' AND column_name='supplier_id';
        PRINT 'OK FK supplier_esg_scores.supplier_id';
    END TRY BEGIN CATCH PRINT 'ERR FK esg: ' + ERROR_MESSAGE(); END CATCH
END
GO

DECLARE @td INT, @fks INT;
SELECT @td=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='TYPE_MISMATCH_DEBT';
SELECT @fks=COUNT(*) FROM sys.foreign_keys;
PRINT '';
PRINT '=== V301 final ===';
PRINT '  Type debt residual: ' + CAST(@td AS VARCHAR);
PRINT '  FKs total: ' + CAST(@fks AS VARCHAR);
GO
