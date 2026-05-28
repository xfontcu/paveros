-- V512b — Completar SPs faltantes (V512 abortó en F5 por sintaxis batch)
USE PaverBD;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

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
    SELECT @inserted_message_id = id FROM ai.messages WHERE external_message_id = @external_message_id;
    IF @inserted_message_id IS NOT NULL RETURN 0;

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

CREATE OR ALTER PROCEDURE ai.sp_update_capture_state
    @file_path NVARCHAR(400),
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

PRINT 'V512b SPs creados';

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('512.1', 'V512b_session_capture_sps.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);
GO
