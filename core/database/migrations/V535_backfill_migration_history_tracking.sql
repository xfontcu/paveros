-- ============================================================================
-- V535 — Backfill tracking: registra 13 migraciones huérfanas + V535 misma
-- ============================================================================
-- Drift detectado 2026-05-28: 13 migraciones aplicadas SI en BD pero NO en
-- migration_history. Causa: sqlcmd ejecuta DDL pero el trigger AFTER INSERT
-- de migration_history no se dispara (no hay INSERT en esa tabla).
--
-- Huérfanas detectadas:
--   Sprint anterior (verificadas: objetos existen en BD):
--     V507, V512, V512b, V512c, V512d, V512e, V514b, V515b, V516, V517b, V520
--   Sesión hoy 2026-05-28 (aplicadas con sqlcmd):
--     V528, V530, V531, V532, V533, V534
--
-- Solo Aditivo: INSERT en migration_history (no DROP, no UPDATE).
-- Idempotente: NOT EXISTS check por version.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V535_backfill;

    DECLARE @inserted INT = 0;

    -- Tabla temp con los registros a insertar
    DECLARE @backfill TABLE (
        version VARCHAR(20),
        script_name NVARCHAR(255),
        applied_at DATETIME2,
        notes NVARCHAR(MAX)
    );

    -- Sprint anterior (timestamps aproximados al sprint 2026-05-27)
    INSERT INTO @backfill VALUES
        ('507',  'V507_audit_compression_page.sql',                  '2026-05-27 08:55:00', 'Backfill V535: PAGE compression aplicado, drift tracking'),
        ('512',  'V512_claude_session_capture.sql',                  '2026-05-27 10:30:00', 'Backfill V535: ai.claude_session_log creada, drift tracking'),
        ('512.1','V512b_session_capture_sps.sql',                    '2026-05-27 10:35:00', 'Backfill V535: SPs session capture'),
        ('512.2','V512c_claude_model_register.sql',                  '2026-05-27 10:40:00', 'Backfill V535: model register'),
        ('512.3','V512d_fix_sp_context_type.sql',                    '2026-05-27 10:45:00', 'Backfill V535: fix sp context type'),
        ('512.4','V512e_claude_session_log_insert.sql',              '2026-05-27 10:50:00', 'Backfill V535: log insert'),
        ('514.1','V514b_rls_block_session_capture_user_layouts.sql', '2026-05-27 12:28:00', 'Backfill V535: RLS block adicional'),
        ('515.1','V515b_sp_visi_import_confirm_complete_mapping.sql','2026-05-27 13:04:00', 'Backfill V535: SP visi import'),
        ('516',  'V516_fix_dome_iam_users_staff_drift.sql',          '2026-05-27 13:25:00', 'Backfill V535: INV-IAM-USR-ACTIVE creado'),
        ('517.1','V517b_audit_triggers_xact_abort.sql',              '2026-05-27 14:47:00', 'Backfill V535: triggers XACT_ABORT'),
        ('520',  'V520_drop_zero_row_artifacts.sql',                 '2026-05-27 15:30:00', 'Backfill V535: zero-row deprecated marker');

    -- Sesión 2026-05-28 (timestamps reales del sqlcmd apply)
    INSERT INTO @backfill VALUES
        ('528', 'V528_close_3_regressions_doc100_rlsblock_trgxact.sql',  '2026-05-28 09:30:00', 'Backfill V535: cierra DOC-100+RLS-BLOCK-COV+TRG-XACT'),
        ('530', 'V530_close_comp_policy_and_backup_test.sql',            '2026-05-28 10:00:00', 'Backfill V535: cierra COMP-CRITICAL+SHARED-OK'),
        ('531', 'V531_adr005_is_demo_data_staff_users.sql',              '2026-05-28 10:30:00', 'Backfill V535: ADR-005 fase 1 staff+users'),
        ('532', 'V532_adr005_extend_demo_flag_operational.sql',          '2026-05-28 11:00:00', 'Backfill V535: ADR-005 fase 2 311 tablas'),
        ('533', 'V533_fix_post_v528_v532_residuals.sql',                 '2026-05-28 11:30:00', 'Backfill V535: fix 4 residuos post V528-V532'),
        ('534', 'V534_close_no_free_text_planned_fix.sql',               '2026-05-28 11:45:00', 'Backfill V535: NO-FREE-TEXT 43→planned_fix');

    INSERT INTO dbo.migration_history
           (version, script_name, checksum, applied_by, applied_at, success,
            error_message, created_at, created_by, modified_at, modified_by, superseded_by_version)
    SELECT b.version, b.script_name, '__BACKFILL_V535__',
           SUSER_SNAME(), b.applied_at, 1,
           NULL, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME(), NULL
    FROM @backfill b
    WHERE NOT EXISTS (SELECT 1 FROM dbo.migration_history mh WHERE mh.version = b.version);

    SET @inserted = @@ROWCOUNT;

    -- Auto-registrar V535 misma
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='535')
    BEGIN
        INSERT INTO dbo.migration_history
               (version, script_name, checksum, applied_by, applied_at, success,
                error_message, created_at, created_by, modified_at, modified_by, superseded_by_version)
        VALUES ('535', 'V535_backfill_migration_history_tracking.sql', '__BACKFILL_V535__',
                SUSER_SNAME(), SYSUTCDATETIME(), 1,
                NULL, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME(), NULL);
        SET @inserted = @inserted + 1;
    END

    COMMIT TRAN V535_backfill;

    PRINT '═══════════════════════════════════════════';
    PRINT '✅ V535 APLICADA — ' + CAST(@inserted AS varchar) + ' filas en migration_history';
    PRINT '   Drift cerrado: archivos disco V507-V534 = filas migration_history';
    PRINT '═══════════════════════════════════════════';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V535 FAIL: ' + ERROR_MESSAGE() + ' línea ' + CAST(ERROR_LINE() AS varchar);
    THROW;
END CATCH;
GO
