-- =============================================================================
--  V711 - Fix V710 regressions: INV-AUTO-IS-DEMO-DEFAULT + INV-DOC-100
--
--  Detectados post-V710 apply:
--    1. speech.heard_audio.is_demo_data default = ((0)) -> debe ser
--       dbo.fn_resolve_is_demo_from_session() (memoria ADR-005 Big Bang).
--    2. 3 tablas speech sin MS_Description (heard_audio, heard_audio_history,
--       stt_counter) -> INV-DOC-100 3 violations critical.
--
--  Cero parches. Solucion de raiz.
--
--  Author: Opus mitocondrial post-V710
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V711 fix V710 regressions ------------------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
DECLARE @dc_name NVARCHAR(200);
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '711' AND success = 1)
BEGIN
    PRINT '   [SKIP] V711 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) DROP + ADD DEFAULT speech.heard_audio.is_demo_data = fn_resolve_is_demo_from_session()';
    PRINT '      2) ADD MS_Description speech.heard_audio';
    PRINT '      3) ADD MS_Description speech.heard_audio_history';
    PRINT '      4) ADD MS_Description speech.stt_counter';
    PRINT '      5) INSERT migration_history V711';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v711;

        -- 0. DROP SECURITY POLICY (impide ALTER TABLE via SCHEMABINDING)
        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_heard_audio')
        BEGIN
            DROP SECURITY POLICY speech.rls_heard_audio;
            PRINT '   [OK] DROP SECURITY POLICY speech.rls_heard_audio (temporal)';
        END

        -- 1. SYSTEM_VERSIONING OFF temporal para permitir alter constraint
        ALTER TABLE speech.heard_audio SET (SYSTEM_VERSIONING = OFF);

        -- 1.a DROP DEFAULT actual ((0))
        SELECT @dc_name = dc.name
        FROM sys.default_constraints dc
        JOIN sys.columns c ON c.object_id = dc.parent_object_id AND c.column_id = dc.parent_column_id
        WHERE dc.parent_object_id = OBJECT_ID('speech.heard_audio')
          AND c.name = 'is_demo_data';

        IF @dc_name IS NOT NULL
        BEGIN
            DECLARE @drop_sql NVARCHAR(500) = N'ALTER TABLE speech.heard_audio DROP CONSTRAINT [' + @dc_name + N']';
            EXEC sp_executesql @drop_sql;
            PRINT '   [OK] DROP CONSTRAINT ' + @dc_name;
        END

        -- 1.b ADD nuevo DEFAULT que invoca fn_resolve_is_demo_from_session()
        ALTER TABLE speech.heard_audio
            ADD CONSTRAINT DF_heard_audio_is_demo_data
            DEFAULT (dbo.fn_resolve_is_demo_from_session()) FOR is_demo_data;
        PRINT '   [OK] ADD DEFAULT DF_heard_audio_is_demo_data = fn_resolve_is_demo_from_session()';

        -- 1.c SYSTEM_VERSIONING ON de nuevo
        ALTER TABLE speech.heard_audio SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = speech.heard_audio_history));
        PRINT '   [OK] SYSTEM_VERSIONING ON restaurado';

        -- 1.d CREATE SECURITY POLICY (recreate identico a V710: FILTER + BLOCK AFTER INSERT + BLOCK AFTER UPDATE)
        EXEC sp_executesql N'CREATE SECURITY POLICY speech.rls_heard_audio ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON speech.heard_audio, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON speech.heard_audio AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON speech.heard_audio AFTER UPDATE WITH (STATE = ON);';
        PRINT '   [OK] CREATE SECURITY POLICY speech.rls_heard_audio (recreada identica)';

        -- 2. MS_Description speech.heard_audio
        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('speech.heard_audio') AND minor_id = 0 AND name = 'MS_Description')
        BEGIN
            EXEC sp_addextendedproperty
                @name = N'MS_Description',
                @value = N'STT Speech-to-Text cola audios recibidos. V710. Auto-resuelve dept/staff/company desde SESSION_CONTEXT. faster-whisper transcribe a transcript NVARCHAR(MAX). RLS dept_company_demo aplicado.',
                @level0type = N'SCHEMA', @level0name = N'speech',
                @level1type = N'TABLE',  @level1name = N'heard_audio';
            PRINT '   [OK] MS_Description speech.heard_audio';
        END

        -- 3. MS_Description speech.heard_audio_history
        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('speech.heard_audio_history') AND minor_id = 0 AND name = 'MS_Description')
        BEGIN
            EXEC sp_addextendedproperty
                @name = N'MS_Description',
                @value = N'History table SYSTEM_VERSIONING de speech.heard_audio. Audit trail completo PII voice biometric (acceso log V667 sensitive_access_logs).',
                @level0type = N'SCHEMA', @level0name = N'speech',
                @level1type = N'TABLE',  @level1name = N'heard_audio_history';
            PRINT '   [OK] MS_Description speech.heard_audio_history';
        END

        -- 4. MS_Description speech.stt_counter
        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('speech.stt_counter') AND minor_id = 0 AND name = 'MS_Description')
        BEGIN
            EXEC sp_addextendedproperty
                @name = N'MS_Description',
                @value = N'Counter atomico para smart_code STT-YYYYMMDD-NNNNNN. Patron V609 PAV-N-NNNNNN con UPDLOCK. Usado por SP speech.sp_next_smart_code.',
                @level0type = N'SCHEMA', @level0name = N'speech',
                @level1type = N'TABLE',  @level1name = N'stt_counter';
            PRINT '   [OK] MS_Description speech.stt_counter';
        END

        -- 5. migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('711', 'V711_fix_v710_regressions_demo_default_doc100.sql', '__V711_FIX_V710__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v711;
        PRINT '   V711 APPLY OK';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v711;
        -- Try restore SYSTEM_VERSIONING ON si quedo OFF
        IF EXISTS (SELECT 1 FROM sys.tables WHERE name='heard_audio' AND schema_id=SCHEMA_ID('speech') AND temporal_type=0)
        BEGIN
            BEGIN TRY
                ALTER TABLE speech.heard_audio SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = speech.heard_audio_history));
                PRINT '   [RECOVERY] SYSTEM_VERSIONING ON restaurado tras rollback';
            END TRY BEGIN CATCH END CATCH
        END
        -- Try restore SECURITY POLICY si quedo dropped
        IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='rls_heard_audio')
        BEGIN
            BEGIN TRY
                EXEC sp_executesql N'CREATE SECURITY POLICY speech.rls_heard_audio ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON speech.heard_audio, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON speech.heard_audio AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON speech.heard_audio AFTER UPDATE WITH (STATE = ON);';
                PRINT '   [RECOVERY] SECURITY POLICY recreada tras rollback';
            END TRY BEGIN CATCH END CATCH
        END
        PRINT '   V711 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
