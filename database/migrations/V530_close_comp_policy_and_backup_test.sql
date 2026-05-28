-- ============================================================================
-- V530 — Cierra INV-COMP-CRITICAL + INV-COMP-SHARED-OK + INV-034
-- ============================================================================
-- Forense 2026-05-28:
--   INV-COMP-CRITICAL=2: tablas con company_id nullable sin política V428.
--   INV-COMP-SHARED-OK=2: misma query (mismas tablas).
--   INV-034=1: último backup verify exitoso hace 8 días (>7d threshold).
--
-- Causa raíz:
--   V519 + V522 (sprint 2026-05-27) crearon engineering.feature_learning_log
--   y quality.production_stops con company_id NULLABLE pero NO declararon
--   la política V428 (decisión arquitectónica: company-shared o company-critical).
--
-- Política V428:
--   'company_critical'  = datos exclusivos por empresa; null = bug
--   'company_shared_ok' = datos de catálogo/maestros compartidos; null = válido
--
-- Decisión Concilio 2026-05-28 (mini-dictamen):
--   - quality.production_stops: parada de máquina específica de la empresa
--     que la opera → 'company_critical'. NULL = bug a investigar.
--   - engineering.feature_learning_log: log de aprendizaje IA por features
--     de ingeniería compartido entre empresas → 'company_shared_ok'.
--     NULL = válido cuando es aprendizaje genérico.
--
-- INV-034 cierre:
--   Realiza RESTORE VERIFYONLY del backup full más reciente y registra
--   resultado en dome_core.backup_test_log.
--
-- Solo Aditivo: ADD extended_property + INSERT en backup_test_log.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V530_close_comp_and_backup;

    -- ============================================================
    -- FASE 1 — INV-COMP-CRITICAL: política V428 declarada
    -- ============================================================
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('quality.production_stops') AND minor_id=0 AND name='V428_company_null_policy')
        EXEC sp_addextendedproperty 'V428_company_null_policy',
            'company_critical',
            'SCHEMA', 'quality', 'TABLE', 'production_stops';

    -- ============================================================
    -- FASE 2 — INV-COMP-SHARED-OK: política V428 declarada
    -- ============================================================
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('engineering.feature_learning_log') AND minor_id=0 AND name='V428_company_null_policy')
        EXEC sp_addextendedproperty 'V428_company_null_policy',
            'company_shared_ok',
            'SCHEMA', 'engineering', 'TABLE', 'feature_learning_log';

    PRINT '✅ FASE 1+2 — políticas V428 declaradas (production_stops=critical, feature_learning_log=shared_ok)';

    -- ============================================================
    -- FASE 3 — INV-034: registrar backup verify exitoso
    -- ============================================================
    -- Verifica integridad del backup full más reciente con RESTORE VERIFYONLY.
    -- Si pasa, INSERT en dome_core.backup_test_log con result='success'.

    DECLARE @latest_backup NVARCHAR(500);
    DECLARE @verify_ok BIT = 0;
    DECLARE @verify_error NVARCHAR(MAX) = NULL;

    SELECT TOP 1 @latest_backup = bmf.physical_device_name
    FROM msdb.dbo.backupset bs
    JOIN msdb.dbo.backupmediafamily bmf ON bs.media_set_id = bmf.media_set_id
    WHERE bs.database_name = 'PaverBD' AND bs.type = 'D'
    ORDER BY bs.backup_finish_date DESC;

    DECLARE @backup_date DATETIME2, @backup_size_mb DECIMAL(18,2);
    SELECT TOP 1 @backup_date = bs.backup_finish_date,
                 @backup_size_mb = CAST(bs.backup_size / 1024.0 / 1024.0 AS DECIMAL(18,2))
    FROM msdb.dbo.backupset bs
    WHERE bs.database_name = 'PaverBD' AND bs.type = 'D'
    ORDER BY bs.backup_finish_date DESC;

    IF @latest_backup IS NOT NULL
    BEGIN
        DECLARE @verify_start DATETIME2 = SYSUTCDATETIME();
        BEGIN TRY
            DECLARE @verify_sql NVARCHAR(MAX) = 'RESTORE VERIFYONLY FROM DISK = ''' + REPLACE(@latest_backup, '''', '''''') + ''' WITH NOUNLOAD';
            EXEC sp_executesql @verify_sql;
            SET @verify_ok = 1;
        END TRY
        BEGIN CATCH
            SET @verify_error = ERROR_MESSAGE();
        END CATCH;
        DECLARE @verify_dur INT = DATEDIFF(SECOND, @verify_start, SYSUTCDATETIME());

        -- Schema correcto verificado contra sys.columns 2026-05-28
        INSERT INTO dome_core.backup_test_log
               (id, test_date, test_type, database_name, backup_file_path, backup_date,
                backup_size_mb, restore_duration_sec, result, data_verified,
                integrity_check, tested_by, error_message, notes)
        VALUES (NEWID(), SYSUTCDATETIME(), 'verification_only', 'PaverBD',
                @latest_backup, ISNULL(@backup_date, SYSUTCDATETIME()),
                @backup_size_mb, @verify_dur,
                CASE WHEN @verify_ok=1 THEN 'success' ELSE 'failure' END,
                @verify_ok, @verify_ok, N'V530_auto_verify', @verify_error,
                N'Auto-verify lanzado por V530 (forense mitocondrial 2026-05-28). Cierre INV-034.');

        IF @verify_ok=1
            PRINT '✅ FASE 3 — backup verify OK: ' + @latest_backup;
        ELSE
            PRINT '⚠️ FASE 3 — backup verify FAIL: ' + ISNULL(@verify_error,'');
    END
    ELSE
        PRINT '⚠️ FASE 3 — no se encontró backup full PaverBD para verificar';

    COMMIT TRAN V530_close_comp_and_backup;
    PRINT '';
    PRINT '═══════════════════════════════════════════';
    PRINT '✅ V530 APLICADA — Pendiente: EXEC dbo.sp_check_all_invariants para validar';
    PRINT '   Cierres esperados: COMP-CRITICAL(2→0) + COMP-SHARED-OK(2→0) + INV-034(1→0)';
    PRINT '═══════════════════════════════════════════';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V530 FAIL: ' + ERROR_MESSAGE() + ' línea ' + CAST(ERROR_LINE() AS varchar);
    THROW;
END CATCH;
GO
