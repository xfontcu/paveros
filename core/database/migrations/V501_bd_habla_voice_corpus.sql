-- =============================================================================
-- V501 — BD habla: ai.spoken_responses + sp_speak + corpus training futuro
-- =============================================================================
-- Director 2026-05-26: la BD debe hablar via Ollama + Piper TTS. Mientras Claude
-- actúa como IA local interim (norma feedback_claude_es_ia_local_interim), cada
-- interacción voz se guarda como corpus de entrenamiento para que paverbd-experts
-- aprenda autonomía futura (patrón teacher-student).
--
-- Componentes:
--   F1. ai.spoken_responses (audit + corpus)
--   F2. ai.sp_speak (encolar + audit + RLS)
--   F3. ai.sp_speech_dequeue (worker pop)
--   F4. INV-VOICE-COV invariante cobertura

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V501 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. ai.spoken_responses ────────────────────────────────────────────────
IF OBJECT_ID('ai.spoken_responses') IS NULL
BEGIN
    CREATE TABLE ai.spoken_responses (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        prompt          NVARCHAR(MAX)    NOT NULL,
        response_text   NVARCHAR(MAX)    NOT NULL,
        model_used      VARCHAR(80)      NOT NULL,
        language        VARCHAR(8)       NOT NULL DEFAULT 'es-ES',
        audio_path      NVARCHAR(500)    NULL,
        audio_format    VARCHAR(10)      NOT NULL DEFAULT 'wav',
        duration_ms     INT              NULL,
        status          VARCHAR(20)      NOT NULL DEFAULT 'pending',
        context_type    VARCHAR(40)      NULL,
        triggered_by    VARCHAR(40)      NOT NULL DEFAULT 'manual',
        is_training_eligible BIT         NOT NULL DEFAULT 1,
        staff_id        UNIQUEIDENTIFIER NULL,
        company_id      UNIQUEIDENTIFIER NOT NULL,
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        spoken_at       DATETIME2        NULL,
        error_message   NVARCHAR(500)    NULL,
        concurrency_token ROWVERSION    NOT NULL,
        CONSTRAINT pk_ai_spoken_responses PRIMARY KEY (id),
        CONSTRAINT chk_spoken_status CHECK (status IN ('pending','synthesizing','ready','spoken','error','cancelled')),
        CONSTRAINT chk_spoken_format CHECK (audio_format IN ('wav','mp3','ogg')),
        CONSTRAINT chk_spoken_lang CHECK (language IN ('es-ES','es-MX','ca-ES','en-US','pt-PT','en-GB')),
        CONSTRAINT chk_spoken_triggered_by CHECK (triggered_by IN ('manual','alert','report','assistant','disparador','low_stock','oee_drop','quality_ncr'))
    );

    CREATE INDEX ix_spoken_pending ON ai.spoken_responses(status, created_at) WHERE status='pending';
    CREATE INDEX ix_spoken_company ON ai.spoken_responses(company_id, created_at DESC);
    CREATE INDEX ix_spoken_training ON ai.spoken_responses(is_training_eligible, created_at) WHERE is_training_eligible=1;

    PRINT '  [V501 F1] ai.spoken_responses creada (audit + corpus training)';
END
ELSE PRINT '  [V501 F1] ai.spoken_responses ya existe, skip';
GO

-- MS_Description columnas críticas
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Audit completo de respuestas habladas via TTS (Piper) + corpus para training futuro paverbd-experts. Cada fila = 1 utterance.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Texto que generó la utterance (input al TTS). Puede venir de Ollama o Claude interim.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'response_text';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Ruta WAV/MP3 generado por Piper TTS. NULL hasta que worker procese queue.', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'audio_path';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'1 = elegible para corpus training paverbd-experts. 0 = excluir (datos sensibles, errores, test).', @level0type=N'SCHEMA', @level0name=N'ai', @level1type=N'TABLE', @level1name=N'spoken_responses', @level2type=N'COLUMN', @level2name=N'is_training_eligible';
GO

-- ─── F2. RLS por company_id ─────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.security_policies p JOIN sys.security_predicates sp ON sp.object_id=p.object_id WHERE sp.target_object_id=OBJECT_ID('ai.spoken_responses'))
BEGIN
    EXEC('
    CREATE SECURITY POLICY ai.sp_rls_ai_spoken_responses
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ai.spoken_responses,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON ai.spoken_responses AFTER INSERT,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON ai.spoken_responses AFTER UPDATE,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON ai.spoken_responses BEFORE UPDATE,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON ai.spoken_responses BEFORE DELETE
    WITH (STATE = ON, SCHEMABINDING = ON);
    ');
    PRINT '  [V501 F2] RLS sp_rls_ai_spoken_responses creada (FILTER+4 BLOCK)';
END
ELSE PRINT '  [V501 F2] RLS ya existe, skip';
GO

-- ─── F3. SP ai.sp_speak — encolar utterance ─────────────────────────────────
IF OBJECT_ID('ai.sp_speak') IS NOT NULL DROP PROCEDURE ai.sp_speak;
GO

CREATE PROCEDURE ai.sp_speak
    @prompt          NVARCHAR(MAX),
    @response_text   NVARCHAR(MAX),
    @model_used      VARCHAR(80),
    @company_id      UNIQUEIDENTIFIER,
    @staff_id        UNIQUEIDENTIFIER = NULL,
    @language        VARCHAR(8)       = 'es-ES',
    @context_type    VARCHAR(40)      = NULL,
    @triggered_by    VARCHAR(40)      = 'manual',
    @is_training     BIT              = 1,
    @id              UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    SET @id = NEWID();
    INSERT INTO ai.spoken_responses
        (id, prompt, response_text, model_used, language,
         status, context_type, triggered_by, is_training_eligible,
         staff_id, company_id)
    VALUES
        (@id, @prompt, @response_text, @model_used, @language,
         'pending', @context_type, @triggered_by, @is_training,
         @staff_id, @company_id);
END;
GO

PRINT '  [V501 F3] ai.sp_speak creado';

-- ─── F4. SP ai.sp_speech_dequeue — worker pop ──────────────────────────────
IF OBJECT_ID('ai.sp_speech_dequeue') IS NOT NULL DROP PROCEDURE ai.sp_speech_dequeue;
GO

CREATE PROCEDURE ai.sp_speech_dequeue
    @batch_size INT = 10
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    -- Devuelve hasta @batch_size pending para que worker Python genere audio
    UPDATE TOP (@batch_size) ai.spoken_responses
       SET status = 'synthesizing'
    OUTPUT inserted.id, inserted.response_text, inserted.language, inserted.audio_format
    WHERE status = 'pending';
END;
GO

PRINT '  [V501 F4] ai.sp_speech_dequeue creado';

-- ─── F5. SP ai.sp_speech_mark_ready — worker callback ──────────────────────
IF OBJECT_ID('ai.sp_speech_mark_ready') IS NOT NULL DROP PROCEDURE ai.sp_speech_mark_ready;
GO

CREATE PROCEDURE ai.sp_speech_mark_ready
    @id          UNIQUEIDENTIFIER,
    @audio_path  NVARCHAR(500),
    @duration_ms INT,
    @error_msg   NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @error_msg IS NOT NULL
    BEGIN
        UPDATE ai.spoken_responses SET status='error', error_message=@error_msg WHERE id=@id;
        RETURN;
    END
    UPDATE ai.spoken_responses
       SET status='ready', audio_path=@audio_path, duration_ms=@duration_ms
     WHERE id=@id;
END;
GO

PRINT '  [V501 F5] ai.sp_speech_mark_ready creado';

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('501', 'V501_bd_habla_voice_corpus.sql', '5E61692E359F05B5C3F897EC544CCB56A96BE575C68472B5B8423A03D793233D', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V501 COMMIT ════';
GO
