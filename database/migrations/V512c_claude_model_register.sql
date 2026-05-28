-- V512c — Registrar modelo Claude bootstrap en ai.models + SP fix model_id resolución
USE PaverBD;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

DECLARE @claude_model_id UNIQUEIDENTIFIER;

-- F1. INSERT modelo claude_opus_4_7_interim si no existe
SELECT @claude_model_id = id FROM ai.models WHERE model_name = 'claude_opus_4_7_interim';
IF @claude_model_id IS NULL
BEGIN
    SET @claude_model_id = NEWID();
    INSERT INTO ai.models (id, model_name, model_family, model_size, capability,
        ollama_endpoint, max_context, temperature, timeout_seconds, is_active,
        description, created_at, is_default)
    VALUES (@claude_model_id, 'claude_opus_4_7_interim', 'anthropic_claude', '4.7-200k', 'general',
            'https://api.anthropic.com', 1000000, 0.7, 600, 1,
            'Claude Opus 4.7 (1M context) — IA local interim teacher bootstrap mientras paverbd-experts se entrena. Director 2026-05-27.',
            SYSUTCDATETIME(), 0);
    PRINT '  [V512c F1] ai.models claude_opus_4_7_interim creado';
END
ELSE PRINT '  [V512c F1] claude_opus_4_7_interim ya existe';

PRINT CONCAT('  [V512c] claude_model_id = ', CAST(@claude_model_id AS NVARCHAR(36)));
GO

-- F2. Refactor SP capture para resolver model_id desde model_used string
CREATE OR ALTER PROCEDURE ai.sp_capture_session_message
    @external_session_id UNIQUEIDENTIFIER,
    @external_message_id UNIQUEIDENTIFIER,
    @role VARCHAR(15),
    @content NVARCHAR(MAX),
    @model_used NVARCHAR(200) = NULL,
    @tokens_prompt INT = NULL,
    @tokens_response INT = NULL,
    @staff_id UNIQUEIDENTIFIER = '006835F4-C0B3-4E04-A417-35DF295F1F5C',
    @company_id UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',
    @inserted_message_id UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Idempotencia
    SELECT @inserted_message_id = id FROM ai.messages WHERE external_message_id = @external_message_id;
    IF @inserted_message_id IS NOT NULL RETURN 0;

    -- Resolver model_id: match exacto o fallback a claude_opus_4_7_interim
    DECLARE @model_id UNIQUEIDENTIFIER;
    IF @model_used IS NOT NULL
        SELECT @model_id = id FROM ai.models WHERE model_name = @model_used;
    IF @model_id IS NULL
        SELECT @model_id = id FROM ai.models WHERE model_name = 'claude_opus_4_7_interim';

    -- Resolver o crear conversation
    DECLARE @conv_id UNIQUEIDENTIFIER;
    SELECT @conv_id = id FROM ai.conversations WHERE external_session_id = @external_session_id;

    IF @conv_id IS NULL
    BEGIN
        SET @conv_id = NEWID();
        INSERT INTO ai.conversations (id, staff_id, model_id, title, context_type, is_active, company_id,
            external_session_id, total_messages, total_tokens, message_count, created_at, last_message_at)
        VALUES (@conv_id, @staff_id, @model_id,
                CONCAT('Claude Code session ', LEFT(CAST(@external_session_id AS NVARCHAR(36)), 8)),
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

    UPDATE ai.conversations
       SET total_messages = total_messages + 1,
           message_count = message_count + 1,
           total_tokens = total_tokens + ISNULL(@tokens_prompt, 0) + ISNULL(@tokens_response, 0),
           last_message_at = SYSUTCDATETIME()
     WHERE id = @conv_id;

    RETURN 0;
END;
GO

PRINT '  [V512c F2] SP sp_capture_session_message refactor model_id resolution';

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('512.2', 'V512c_claude_model_register.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);
GO
