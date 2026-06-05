-- ============================================================================
-- V544 — CHECK CONSTRAINT en 14 FK V542 + MS_Desc dome_sentry.id (V543)
-- ============================================================================
-- Regresión detectada tras V542+V543:
--   INV-FK-TRUST = 14 (V542 NOCHECK → is_not_trusted=1)
--   INV-031     = 14 (mismo invariante alternate code)
--   INV-DOC-100 = 1  (dome_sentry.sql_modules_pre_v383.id columna nueva V543)
--
-- Fix:
--   1. ALTER TABLE … WITH CHECK CHECK CONSTRAINT FK_x para validar rows
--      existentes y marcar trusted las 14 FK.
--   2. sp_addextendedproperty al column 'id' de dome_sentry V543.
--
-- Si alguna FK falla CHECK (rows huérfanos), captura error y deja NOCHECK
-- con documentación. Solo Aditivo: ALTER (modifica), sp_addextendedproperty.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V544_trust_fks_doc;

    -- ============================================================
    -- FASE 1 — CHECK CONSTRAINT 14 FK de V542
    -- ============================================================
    DECLARE @trusted INT = 0, @failed INT = 0;
    DECLARE @fk_name SYSNAME, @parent_obj INT, @parent SYSNAME, @sql NVARCHAR(MAX);

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT fk.name, fk.parent_object_id
        FROM sys.foreign_keys fk
        WHERE fk.is_not_trusted = 1
          AND fk.name LIKE 'FK_%_company_id'
           OR fk.name IN ('FK_audit_anomalies_reviewed_by','FK_predictive_models_trained_by',
                          'FK_spoken_responses_staff_id');

    OPEN c;
    FETCH NEXT FROM c INTO @fk_name, @parent_obj;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @parent = OBJECT_SCHEMA_NAME(@parent_obj) + '.' + OBJECT_NAME(@parent_obj);
        SET @sql = N'ALTER TABLE ' + @parent + N' WITH CHECK CHECK CONSTRAINT [' + @fk_name + N']';
        BEGIN TRY
            EXEC sp_executesql @sql;
            SET @trusted = @trusted + 1;
        END TRY
        BEGIN CATCH
            PRINT '   ! SKIP ' + @fk_name + ': ' + ERROR_MESSAGE();
            SET @failed = @failed + 1;
        END CATCH;
        FETCH NEXT FROM c INTO @fk_name, @parent_obj;
    END
    CLOSE c;
    DEALLOCATE c;

    PRINT '   + FK trusted: ' + CAST(@trusted AS varchar) + ' | failed: ' + CAST(@failed AS varchar);

    -- ============================================================
    -- FASE 2 — MS_Description en dome_sentry.sql_modules_pre_v383.id
    -- ============================================================
    IF NOT EXISTS (
        SELECT 1 FROM sys.extended_properties
        WHERE major_id=OBJECT_ID('dome_sentry.sql_modules_pre_v383')
          AND minor_id=(SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID('dome_sentry.sql_modules_pre_v383') AND name='id')
          AND name='MS_Description'
    )
        EXEC sp_addextendedproperty 'MS_Description',
            N'PK identity INT añadida V543 para identificación de filas archive snapshot V383 incident.',
            'SCHEMA', 'dome_sentry', 'TABLE', 'sql_modules_pre_v383', 'COLUMN', 'id';

    COMMIT TRAN V544_trust_fks_doc;
    PRINT '✅ V544 APLICADA';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V544 FAIL: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='544')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('544', 'V544_trust_v542_fk_and_doc100_dome_sentry.sql', '__V544_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
