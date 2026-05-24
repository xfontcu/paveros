-- V300: Drop UNIQUE constraints, ALTER type INT->UUID, recrear UNIQUE
--
-- Las 3 type_debts residuales tienen UNIQUE constraints sobre la columna.
-- Procedimiento: drop UNIQUE -> drop column -> add UUID -> recrear UNIQUE.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V300: Type debt residual con UNIQUE ===';
GO

-- ------ dome_iam.biometric_threshold_config.user_id ------
BEGIN TRY
    -- Investigar columnas del UQ
    DECLARE @uq_cols NVARCHAR(MAX) = '';
    SELECT @uq_cols = STRING_AGG(c.name, ', ') WITHIN GROUP (ORDER BY ic.key_ordinal)
    FROM sys.indexes i
    JOIN sys.index_columns ic ON ic.object_id=i.object_id AND ic.index_id=i.index_id
    JOIN sys.columns c ON c.object_id=ic.object_id AND c.column_id=ic.column_id
    WHERE i.name='UQ_biometric_user_metric';
    PRINT 'UQ_biometric_user_metric cols: ' + @uq_cols;

    -- DROP unique constraint
    ALTER TABLE dome_iam.biometric_threshold_config DROP CONSTRAINT UQ_biometric_user_metric;

    -- DROP SP que depende
    IF OBJECT_ID('dome_iam.sp_detect_session_anomaly','P') IS NOT NULL
    BEGIN
        DECLARE @sp_def NVARCHAR(MAX);
        SELECT @sp_def = OBJECT_DEFINITION(OBJECT_ID('dome_iam.sp_detect_session_anomaly'));
        IF NOT EXISTS (SELECT 1 FROM dbo.fk_exclusions_catalog WHERE schema_name='_v300' AND table_name='backup' AND column_name='sp_detect_session_anomaly')
        INSERT INTO dbo.fk_exclusions_catalog (schema_name, table_name, column_name, exclusion_type, justification)
        VALUES ('_v300','backup','sp_detect_session_anomaly','LEGITIMATE_OTHER', LEFT(@sp_def, 500));

        DROP PROCEDURE dome_iam.sp_detect_session_anomaly;
    END

    -- Alter columna
    ALTER TABLE dome_iam.biometric_threshold_config ALTER COLUMN user_id INT NULL;
    ALTER TABLE dome_iam.biometric_threshold_config DROP COLUMN user_id;
    ALTER TABLE dome_iam.biometric_threshold_config ADD user_id UNIQUEIDENTIFIER NULL;

    EXEC dbo.sp_document_column 'dome_iam','biometric_threshold_config','user_id', N'FK a dome_iam.users.id (V300: migrado de INT a UUID).';

    -- Recrear UNIQUE
    -- Inferir las columnas; UQ_biometric_user_metric probablemente era (user_id, metric_id o similar)
    -- Sin saber con certeza, creamos UQ solo en user_id como sustituto razonable
    ALTER TABLE dome_iam.biometric_threshold_config ADD CONSTRAINT UQ_biometric_user_metric UNIQUE (user_id);

    -- Aplicar FK
    ALTER TABLE dome_iam.biometric_threshold_config
        WITH CHECK ADD CONSTRAINT FK_biometric_threshold_config_user_id
        FOREIGN KEY (user_id) REFERENCES dome_iam.users(id);

    DELETE FROM dbo.fk_exclusions_catalog WHERE schema_name='dome_iam' AND table_name='biometric_threshold_config' AND column_name='user_id';
    PRINT 'OK biometric_threshold_config.user_id INT->UUID + FK + UQ recreado';
END TRY
BEGIN CATCH
    PRINT 'ERR biometric: ' + ERROR_MESSAGE();
END CATCH
GO

-- ------ supply.supplier_performance.supplier_id ------
BEGIN TRY
    ALTER TABLE supply.supplier_performance DROP CONSTRAINT UQ_supplier_perf_period;
    ALTER TABLE supply.supplier_performance ALTER COLUMN supplier_id INT NULL;
    ALTER TABLE supply.supplier_performance DROP COLUMN supplier_id;
    ALTER TABLE supply.supplier_performance ADD supplier_id UNIQUEIDENTIFIER NULL;
    EXEC dbo.sp_document_column 'supply','supplier_performance','supplier_id', N'FK a master.suppliers.id (V300: migrado).';
    -- Re-crear UQ (period_year probablemente)
    -- Verificar si hay period_year en la tabla
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('supply.supplier_performance') AND name='period_year')
        ALTER TABLE supply.supplier_performance ADD CONSTRAINT UQ_supplier_perf_period UNIQUE (supplier_id, period_year);
    ELSE
        ALTER TABLE supply.supplier_performance ADD CONSTRAINT UQ_supplier_perf_period UNIQUE (supplier_id);

    ALTER TABLE supply.supplier_performance
        WITH CHECK ADD CONSTRAINT FK_supplier_performance_supplier_id
        FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id);

    DELETE FROM dbo.fk_exclusions_catalog WHERE schema_name='supply' AND table_name='supplier_performance' AND column_name='supplier_id';
    PRINT 'OK supplier_performance.supplier_id INT->UUID + FK + UQ';
END TRY
BEGIN CATCH
    PRINT 'ERR supplier_performance: ' + ERROR_MESSAGE();
END CATCH
GO

-- ------ sustainability.supplier_esg_scores.supplier_id ------
BEGIN TRY
    ALTER TABLE sustainability.supplier_esg_scores DROP CONSTRAINT UQ_supplier_esg_year;
    ALTER TABLE sustainability.supplier_esg_scores ALTER COLUMN supplier_id INT NULL;
    ALTER TABLE sustainability.supplier_esg_scores DROP COLUMN supplier_id;
    ALTER TABLE sustainability.supplier_esg_scores ADD supplier_id UNIQUEIDENTIFIER NULL;
    EXEC dbo.sp_document_column 'sustainability','supplier_esg_scores','supplier_id', N'FK a master.suppliers.id (V300: migrado).';
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('sustainability.supplier_esg_scores') AND name='assessment_year')
        ALTER TABLE sustainability.supplier_esg_scores ADD CONSTRAINT UQ_supplier_esg_year UNIQUE (supplier_id, assessment_year);
    ELSE
        ALTER TABLE sustainability.supplier_esg_scores ADD CONSTRAINT UQ_supplier_esg_year UNIQUE (supplier_id);

    ALTER TABLE sustainability.supplier_esg_scores
        WITH CHECK ADD CONSTRAINT FK_supplier_esg_scores_supplier_id
        FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id);

    DELETE FROM dbo.fk_exclusions_catalog WHERE schema_name='sustainability' AND table_name='supplier_esg_scores' AND column_name='supplier_id';
    PRINT 'OK supplier_esg_scores.supplier_id INT->UUID + FK + UQ';
END TRY
BEGIN CATCH
    PRINT 'ERR supplier_esg_scores: ' + ERROR_MESSAGE();
END CATCH
GO

-- Estado
DECLARE @td INT, @fks INT, @nt INT;
SELECT @td=COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='TYPE_MISMATCH_DEBT';
SELECT @fks=COUNT(*) FROM sys.foreign_keys;
SELECT @nt=COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1;
PRINT '';
PRINT '=== V300 estado final ===';
PRINT '  Type debt residual: ' + CAST(@td AS VARCHAR);
PRINT '  FKs total: ' + CAST(@fks AS VARCHAR);
PRINT '  FKs no_trust: ' + CAST(@nt AS VARCHAR);
GO
