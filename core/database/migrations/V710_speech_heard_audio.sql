-- =============================================================================
--  V710 - STT (Speech-to-Text) schema speech + speech.heard_audio
--
--  Director 2026-06-03: Implementar STT constitucional para Zero-Typing
--  (operarios nunca tipean). Captura audio + transcripcion via faster-whisper
--  small int8 espanol (path F:\PaverOS\GrupoPaver\ai\whisper\models\).
--
--  Estructura V710 (DDL atomico):
--    1) Schema speech
--    2) Tabla speech.heard_audio (temporal SYSTEM_VERSIONING + history)
--    3) Tabla speech.stt_counter (atomic UPDLOCK pattern V609)
--    4) Procedure speech.sp_next_smart_code (formato STT-YYYYMMDD-NNNNNN)
--    5) Security Policy speech.rls_heard_audio (fn_rls_dept_company_demo)
--    6) Indices: status_recorded_at, smart_code, dept_company
--    7) INV-STT-MODEL-AVAILABLE (warn si no hay rows recientes, IA local check)
--    8) INV-STT-AUDIO-PROCESSED-24H (warn si >100 PENDING >24h)
--
--  Trabajo paralelo: Sonnet UU stt_worker.py, Sonnet VV routes/tests.
--
--  Tipos auditados (UNIQUEIDENTIFIER, no INT):
--    - staff_id, department_id, company_id = UNIQUEIDENTIFIER (no INT)
--    - audio_id BIGINT IDENTITY PK
--
--  Pitfalls T-SQL aplicados (memory feedback_sql_server_redaccion_scripts):
--    - 1 SECURITY POLICY por tabla
--    - NO GO dentro TRY/CATCH
--    - TRY/CATCH + BEGIN TRAN/COMMIT por iteracion (no XACT_ABORT global TRAN)
--    - SYSTEM_VERSIONING con history table separada speech.heard_audio_history
--    - ASCII puro en comentarios
--    - @apply BIT = 0 default DRY-RUN
--
--  Author: Sonnet TT + brief Sonnet SS
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V710 STT speech.heard_audio ----------------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '710' AND success = 1)
BEGIN
    PRINT '   [SKIP] V710 ya aplicada.';
END
ELSE IF OBJECT_ID('dbo.fn_rls_dept_company_demo', 'IF') IS NULL
BEGIN
    PRINT '   [ERROR] dbo.fn_rls_dept_company_demo no existe. Requiere V670+.';
    RAISERROR('V710_REQUIRES_FN_RLS_DEPT_COMPANY_DEMO', 16, 1);
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE SCHEMA speech';
    PRINT '      2) CREATE TABLE speech.heard_audio (TEMPORAL SYSTEM_VERSIONING)';
    PRINT '      3) CREATE TABLE speech.stt_counter (atomic UPDLOCK)';
    PRINT '      4) CREATE PROC speech.sp_next_smart_code (STT-YYYYMMDD-NNNNNN)';
    PRINT '      5) CREATE SECURITY POLICY speech.rls_heard_audio';
    PRINT '      6) 3 indices: IX_status_recorded_at, IX_smart_code, IX_dept_company';
    PRINT '      7) INV-STT-MODEL-AVAILABLE + INV-STT-AUDIO-PROCESSED-24H';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v710;

        -- 1) CREATE SCHEMA speech
        IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'speech')
        BEGIN
            EXEC sp_executesql N'CREATE SCHEMA speech AUTHORIZATION dbo;';
            PRINT '   [OK] CREATE SCHEMA speech';
        END
        ELSE PRINT '   [SKIP] schema speech ya existe';

        -- 2) CREATE TABLE speech.heard_audio (temporal SYSTEM_VERSIONING)
        IF OBJECT_ID('speech.heard_audio', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE speech.heard_audio ( audio_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_heard_audio PRIMARY KEY, smart_code NVARCHAR(40) NOT NULL CONSTRAINT UQ_heard_audio_smart_code UNIQUE, recorded_at DATETIME2(3) NOT NULL CONSTRAINT DF_heard_audio_recorded_at DEFAULT SYSUTCDATETIME(), audio_blob VARBINARY(MAX) NULL, file_path NVARCHAR(500) NULL, audio_format NVARCHAR(10) NOT NULL CONSTRAINT DF_heard_audio_format DEFAULT N''wav'', duration_ms INT NULL, sample_rate INT NULL CONSTRAINT DF_heard_audio_sample_rate DEFAULT 16000, transcript NVARCHAR(MAX) NULL, confidence DECIMAL(5,4) NULL, language NCHAR(2) NULL, processing_status NVARCHAR(20) NOT NULL CONSTRAINT DF_heard_audio_status DEFAULT N''PENDING'', error_message NVARCHAR(1000) NULL, retry_count TINYINT NOT NULL CONSTRAINT DF_heard_audio_retry DEFAULT 0, department_id UNIQUEIDENTIFIER NOT NULL, staff_id UNIQUEIDENTIFIER NOT NULL, company_id UNIQUEIDENTIFIER NOT NULL, is_demo_data BIT NOT NULL CONSTRAINT DF_heard_audio_is_demo DEFAULT 0, created_at DATETIME2(3) NOT NULL CONSTRAINT DF_heard_audio_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_heard_audio_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_heard_audio_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_heard_audio_modified_by DEFAULT SUSER_SNAME(), sys_start_time DATETIME2(7) GENERATED ALWAYS AS ROW START HIDDEN CONSTRAINT DF_heard_audio_sys_start DEFAULT SYSUTCDATETIME() NOT NULL, sys_end_time DATETIME2(7) GENERATED ALWAYS AS ROW END HIDDEN CONSTRAINT DF_heard_audio_sys_end DEFAULT CONVERT(DATETIME2(7), ''9999-12-31 23:59:59.9999999'') NOT NULL, PERIOD FOR SYSTEM_TIME (sys_start_time, sys_end_time), CONSTRAINT CK_heard_audio_status CHECK (processing_status IN (N''PENDING'', N''PROCESSING'', N''DONE'', N''FAILED'', N''RETRY'', N''DELETED'')), CONSTRAINT CK_heard_audio_blob_or_path CHECK (audio_blob IS NOT NULL OR file_path IS NOT NULL), CONSTRAINT CK_heard_audio_smart_code_format CHECK (smart_code LIKE N''STT-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]''), CONSTRAINT CK_heard_audio_confidence CHECK (confidence IS NULL OR (confidence >= 0 AND confidence <= 1)), CONSTRAINT CK_heard_audio_retry_count CHECK (retry_count <= 10) );';
            PRINT '   [OK] CREATE TABLE speech.heard_audio (sin SYSTEM_VERSIONING aun)';

            EXEC sp_executesql N'ALTER TABLE speech.heard_audio SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = speech.heard_audio_history));';
            PRINT '   [OK] SYSTEM_VERSIONING ON (history table speech.heard_audio_history)';
        END
        ELSE PRINT '   [SKIP] speech.heard_audio ya existe';

        -- 3) CREATE TABLE speech.stt_counter (atomic UPDLOCK pattern V609)
        IF OBJECT_ID('speech.stt_counter', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE speech.stt_counter ( yyyymmdd CHAR(8) NOT NULL CONSTRAINT PK_stt_counter PRIMARY KEY, seq INT NOT NULL CONSTRAINT DF_stt_counter_seq DEFAULT 0, last_used_at DATETIME2(3) NULL, CONSTRAINT CK_stt_counter_seq_pos CHECK (seq >= 0 AND seq <= 999999) );';
            PRINT '   [OK] CREATE TABLE speech.stt_counter';
        END
        ELSE PRINT '   [SKIP] speech.stt_counter ya existe';

        -- 4) CREATE PROC speech.sp_next_smart_code (atomic UPDLOCK pattern V609)
        IF OBJECT_ID('speech.sp_next_smart_code', 'P') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE PROCEDURE speech.sp_next_smart_code @new_code NVARCHAR(40) OUTPUT AS BEGIN SET NOCOUNT ON; DECLARE @today CHAR(8) = CONVERT(CHAR(8), GETDATE(), 112); DECLARE @n INT; IF NOT EXISTS (SELECT 1 FROM speech.stt_counter WITH (UPDLOCK, HOLDLOCK) WHERE yyyymmdd = @today) INSERT INTO speech.stt_counter (yyyymmdd, seq, last_used_at) VALUES (@today, 0, SYSUTCDATETIME()); UPDATE speech.stt_counter WITH (UPDLOCK, ROWLOCK) SET @n = seq + 1, seq = seq + 1, last_used_at = SYSUTCDATETIME() WHERE yyyymmdd = @today; IF @n IS NULL THROW 50710, ''V710 sp_next_smart_code: counter no encontrado'', 1; SET @new_code = N''STT-'' + @today + N''-'' + RIGHT(N''000000'' + CAST(@n AS NVARCHAR(6)), 6); END';
            PRINT '   [OK] CREATE PROCEDURE speech.sp_next_smart_code';
        END
        ELSE PRINT '   [SKIP] speech.sp_next_smart_code ya existe';

        -- 5) CREATE SECURITY POLICY speech.rls_heard_audio
        IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_heard_audio' AND schema_id = SCHEMA_ID('speech'))
        BEGIN
            EXEC sp_executesql N'CREATE SECURITY POLICY speech.rls_heard_audio ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON speech.heard_audio, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON speech.heard_audio AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON speech.heard_audio AFTER UPDATE WITH (STATE = ON);';
            PRINT '   [OK] CREATE SECURITY POLICY speech.rls_heard_audio (FILTER + BLOCK AFTER INSERT/UPDATE)';
        END
        ELSE PRINT '   [SKIP] policy speech.rls_heard_audio ya existe';

        -- 6) Indices (en tabla principal, no history)
        IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_heard_audio_status_recorded_at' AND object_id = OBJECT_ID('speech.heard_audio'))
        BEGIN
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_heard_audio_status_recorded_at ON speech.heard_audio (processing_status, recorded_at) INCLUDE (audio_id, smart_code, retry_count);';
            PRINT '   [OK] IX_heard_audio_status_recorded_at';
        END

        IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_heard_audio_dept_company' AND object_id = OBJECT_ID('speech.heard_audio'))
        BEGIN
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_heard_audio_dept_company ON speech.heard_audio (department_id, company_id, is_demo_data) INCLUDE (audio_id, processing_status);';
            PRINT '   [OK] IX_heard_audio_dept_company';
        END

        -- 7) INV-STT-MODEL-AVAILABLE
        EXEC dbo.sp_upsert_invariant
            @code = 'INV-STT-MODEL-AVAILABLE',
            @name = N'STT model faster-whisper disponible y schema speech operativo',
            @description = N'V710: schema speech debe existir con tabla heard_audio + counter + procedure smart-code. Worker stt_worker.py (Sonnet UU) carga modelo faster-whisper small int8 espanol desde F:\PaverOS\GrupoPaver\ai\whisper\models\. Verifica solo existencia DDL (modelo en disk verificado por verify_all_invariants.py externamente).',
            @category = 'quality',
            @ers_section = N'Zero-Typing Constitutional + IATF 7.5.3',
            @biblia_reference = N'BIBLIA_STT V710',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT CASE WHEN OBJECT_ID(N''speech.heard_audio'', N''U'') IS NULL OR OBJECT_ID(N''speech.stt_counter'', N''U'') IS NULL OR OBJECT_ID(N''speech.sp_next_smart_code'', N''P'') IS NULL THEN 1 ELSE 0 END AS violations',
            @violation_severity = 'high';
        PRINT '   [OK] INV-STT-MODEL-AVAILABLE registrada';

        -- 8) INV-STT-AUDIO-PROCESSED-24H
        EXEC dbo.sp_upsert_invariant
            @code = 'INV-STT-AUDIO-PROCESSED-24H',
            @name = N'STT audios procesados en menos de 24h (warn si >100 PENDING)',
            @description = N'V710: detecta backlog STT. Si hay >100 audios en processing_status=PENDING durante mas de 24h, indica worker caido o saturacion. Director debe revisar stt_worker.py health.',
            @category = 'operations',
            @ers_section = N'SLA Zero-Typing + IATF 7.5.3',
            @biblia_reference = N'BIBLIA_STT V710',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT CASE WHEN (SELECT COUNT_BIG(*) FROM speech.heard_audio WHERE processing_status = N''PENDING'' AND recorded_at < DATEADD(HOUR, -24, SYSUTCDATETIME())) > 100 THEN 1 ELSE 0 END AS violations',
            @violation_severity = 'medium';
        PRINT '   [OK] INV-STT-AUDIO-PROCESSED-24H registrada';

        -- 9) migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('710', 'V710_speech_heard_audio.sql', '__V710_STT__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v710;
        PRINT '   V710 APPLY OK - schema speech + heard_audio + 2 INV nuevas';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v710;
        PRINT '   V710 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
