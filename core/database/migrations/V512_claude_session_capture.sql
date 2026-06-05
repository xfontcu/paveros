-- =============================================================================
-- V512 — Captura 100% conversaciones Claude para training futuro
-- =============================================================================
-- Director 2026-05-27: "todas las conversaciones y acciones dentro de la BD
-- se quedan registradas para que las IAs locales ya estén aprendidas en el
-- futuro" (doctrina bootstrap teacher-student).
--
-- Mini-dictamen Concilio (Claude bootstrap):
--   • Data Engineer: usar el JSONL nativo de Claude Code como source of truth —
--     ya persiste cada turn automáticamente sin código adicional. Worker polls
--     incremental basado en file offset.
--   • IA Architect: cross-link ai.conversations.external_session_id ↔ JSONL
--     UUID permite training futuro saber qué sesión causó qué acciones BD
--     (vía audit_ledger.user_name = staff_id + timestamp join).
--   • IATF: append-only, no UPDATE/DELETE de mensajes históricos.
--   • Storage: 5 JSONL previos = ~50MB. ai.messages crecerá ~50K rows.
--
-- Esquema:
--   • CREATE TABLE ai.session_capture_state (tracking offset per file)
--   • ALTER TABLE ai.conversations ADD external_session_id UNIQUEIDENTIFIER
--   • ALTER TABLE ai.messages ADD external_message_id UNIQUEIDENTIFIER (idemp)
--   • UNIQUE INDEX en ambos external_*_id
--   • SP ai.sp_capture_session_message para INSERT idempotente

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V512 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. ai.session_capture_state ──────────────────────────────────────────
IF OBJECT_ID('ai.session_capture_state') IS NULL
BEGIN
    CREATE TABLE ai.session_capture_state (
        file_path NVARCHAR(400) NOT NULL PRIMARY KEY,
        external_session_id UNIQUEIDENTIFIER NULL,
        file_size_bytes BIGINT NOT NULL DEFAULT 0,
        last_offset_bytes BIGINT NOT NULL DEFAULT 0,
        lines_processed INT NOT NULL DEFAULT 0,
        messages_inserted INT NOT NULL DEFAULT 0,
        last_seen_at DATETIME2(7) NULL,
        last_processed_at DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        is_active BIT NOT NULL DEFAULT 1,
        company_id UNIQUEIDENTIFIER NOT NULL DEFAULT '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',
        created_at DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_at DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME()
    );
    PRINT '  [V512 F1] ai.session_capture_state creada';
END
ELSE PRINT '  [V512 F1] ai.session_capture_state ya existe';

-- ─── F2. external_session_id en ai.conversations ──────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('ai.conversations') AND name='external_session_id')
BEGIN
    ALTER TABLE ai.conversations ADD external_session_id UNIQUEIDENTIFIER NULL;
    PRINT '  [V512 F2.1] ALTER conversations ADD external_session_id';
END
ELSE PRINT '  [V512 F2.1] external_session_id ya existe';
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='UQ_ai_conversations_external_session_id')
BEGIN
    CREATE UNIQUE INDEX UQ_ai_conversations_external_session_id
    ON ai.conversations (external_session_id)
    WHERE external_session_id IS NOT NULL;
    PRINT '  [V512 F2.2] UNIQUE INDEX en external_session_id';
END
ELSE PRINT '  [V512 F2.2] UQ_external_session_id ya existe';
GO

-- ─── F3. external_message_id en ai.messages ───────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('ai.messages') AND name='external_message_id')
BEGIN
    ALTER TABLE ai.messages ADD external_message_id UNIQUEIDENTIFIER NULL;
    PRINT '  [V512 F3.1] ALTER messages ADD external_message_id';
END
ELSE PRINT '  [V512 F3.1] external_message_id ya existe';
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='UQ_ai_messages_external_message_id')
BEGIN
    CREATE UNIQUE INDEX UQ_ai_messages_external_message_id
    ON ai.messages (external_message_id)
    WHERE external_message_id IS NOT NULL;
    PRINT '  [V512 F3.2] UNIQUE INDEX en external_message_id';
END
ELSE PRINT '  [V512 F3.2] UQ_external_message_id ya existe';
GO

-- ─── F4. SP capture message idempotente ───────────────────────────────────
CREATE OR ALTER PROCEDURE ai.sp_capture_session_message
    @external_session_id UNIQUEIDENTIFIER,
    @external_message_id UNIQUEIDENTIFIER,
    @role VARCHAR(15),
    @content NVARCHAR(MAX),
    @model_used NVARCHAR(200) = NULL,
    @tokens_prompt INT = NULL,
    @tokens_response INT = NULL,
    @staff_id UNIQUEIDENTIFIER = '006835F4-C0B3-4E04-A417-35DF295F1F5C',  -- Director default
    @company_id UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',
    @inserted_message_id UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Idempotencia: si external_message_id ya existe, retornar el id existente
    SELECT @inserted_message_id = id FROM ai.messages WHERE external_message_id = @external_message_id;
    IF @inserted_message_id IS NOT NULL RETURN 0;

    -- Resolver o crear conversation
    DECLARE @conv_id UNIQUEIDENTIFIER;
    SELECT @conv_id = id FROM ai.conversations WHERE external_session_id = @external_session_id;

    IF @conv_id IS NULL
    BEGIN
        SET @conv_id = NEWID();
        INSERT INTO ai.conversations (id, staff_id, title, context_type, is_active, company_id,
            external_session_id, total_messages, total_tokens, message_count, created_at, last_message_at)
        VALUES (@conv_id, @staff_id, CONCAT('Claude Code session ', LEFT(CAST(@external_session_id AS NVARCHAR(36)), 8)),
                'claude_code', 1, @company_id, @external_session_id, 0, 0, 0,
                SYSUTCDATETIME(), SYSUTCDATETIME());
    END

    -- INSERT message
    SET @inserted_message_id = NEWID();
    INSERT INTO ai.messages (id, conversation_id, role, content, model_used, model_name,
        tokens_prompt, tokens_response, tokens_used, external_message_id, created_at)
    VALUES (@inserted_message_id, @conv_id, @role, @content,
            ISNULL(@model_used, 'claude_opus_4_7_interim'),
            ISNULL(@model_used, 'claude_opus_4_7_interim'),
            @tokens_prompt, @tokens_response,
            ISNULL(@tokens_prompt, 0) + ISNULL(@tokens_response, 0),
            @external_message_id, SYSUTCDATETIME());

    -- Update conversation counters
    UPDATE ai.conversations
       SET total_messages = total_messages + 1,
           message_count = message_count + 1,
           total_tokens = total_tokens + ISNULL(@tokens_prompt, 0) + ISNULL(@tokens_response, 0),
           last_message_at = SYSUTCDATETIME()
     WHERE id = @conv_id;

    RETURN 0;
END;
GO

PRINT '  [V512 F4] ai.sp_capture_session_message created/altered';

-- ─── F5. SP update capture state offset ───────────────────────────────────
CREATE OR ALTER PROCEDURE ai.sp_update_capture_state
    @file_path NVARCHAR(500),
    @external_session_id UNIQUEIDENTIFIER,
    @file_size_bytes BIGINT,
    @last_offset_bytes BIGINT,
    @lines_processed INT,
    @messages_inserted INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    MERGE ai.session_capture_state AS tgt
    USING (SELECT @file_path AS file_path) AS src
    ON tgt.file_path = src.file_path
    WHEN MATCHED THEN UPDATE SET
        external_session_id = @external_session_id,
        file_size_bytes = @file_size_bytes,
        last_offset_bytes = @last_offset_bytes,
        lines_processed = tgt.lines_processed + @lines_processed,
        messages_inserted = tgt.messages_inserted + @messages_inserted,
        last_seen_at = SYSUTCDATETIME(),
        last_processed_at = SYSUTCDATETIME(),
        modified_at = SYSUTCDATETIME()
    WHEN NOT MATCHED THEN INSERT (file_path, external_session_id, file_size_bytes,
        last_offset_bytes, lines_processed, messages_inserted, last_seen_at, last_processed_at)
        VALUES (@file_path, @external_session_id, @file_size_bytes, @last_offset_bytes,
                @lines_processed, @messages_inserted, SYSUTCDATETIME(), SYSUTCDATETIME());
END;
GO

PRINT '  [V512 F5] ai.sp_update_capture_state created/altered';

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('512', 'V512_claude_session_capture.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V512 COMMIT ════';
GO
