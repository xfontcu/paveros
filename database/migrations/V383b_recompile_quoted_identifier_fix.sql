/*
V383b - Fix recompilacion QI ON con regex robusta (multiples espacios)
Generado por tooling/generate_v383b_recompile.py
Objetos a recompilar: 1115
*/
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ANSI_WARNINGS ON;
SET ANSI_PADDING ON;
SET ARITHABORT ON;
GO

PRINT '==> V383b inicio';
GO

-- [1] dome_sec.v_customer_credit_cards_decrypted (VIEW)

CREATE OR ALTER VIEW dome_sec.v_customer_credit_cards_decrypted AS
SELECT
    id,
    customer_name,
    CASE WHEN card_number_encrypted IS NOT NULL
        THEN CONVERT(VARCHAR(19), DecryptByKey(card_number_encrypted))
        ELSE card_number
    END AS card_number,
    expiry_date,
    CASE WHEN cvv_encrypted IS NOT NULL
        THEN CONVERT(VARCHAR(4), DecryptByKey(cvv_encrypted))
        ELSE cvv
    END AS cvv,
    created_at,
    company_id,
    is_active,
    created_by,
    modified_at,
    modified_by
FROM dome_sec.customer_credit_cards
GO

-- [2] dbo.sp_load_test_single_company (PROCEDURE)

CREATE OR ALTER PROCEDURE [dbo].[sp_load_test_single_company]
    @company_id INT,
    @iterations INT = 100
AS
BEGIN
    SET NOCOUNT ON
    DECLARE @i INT = 0
    WHILE @i < @iterations
    BEGIN
        SELECT COUNT(*) FROM financial.payments WHERE company_id = @company_id
        SET @i = @i + 1
    END
    PRINT 'Load test completed: ' + CAST(@iterations AS NVARCHAR(3)) + ' iterations on company ' + CAST(@company_id AS NVARCHAR(2))
END
GO

-- [3] dbo.sp_set_rls_context (PROCEDURE)

CREATE OR ALTER PROCEDURE dbo.sp_set_rls_context
    @user_id NVARCHAR(128),
    @company_id INT,
    @department_id INT = NULL,
    @access_level NVARCHAR(50) = 'USER'
AS
BEGIN
    SET NOCOUNT ON

    -- Set session context variables
    EXEC sp_set_session_context 'user_id', @user_id
    EXEC sp_set_session_context 'company_id', @company_id
    IF @department_id IS NOT NULL
        EXEC sp_set_session_context 'department_id', @department_id
    EXEC sp_set_session_context 'access_level', @access_level

    -- Record session in compliance log
    INSERT INTO compliance.rls_session_context (session_id, user_id, company_id, department_id, access_level)
    VALUES (CAST(@@SPID AS NVARCHAR(20)), @user_id, @company_id, @department_id, @access_level)

    -- Log event
    EXEC dbo.sp_log_rls_event 'SESSION_CONTEXT_SET', 'session', @user_id, @company_id, 'RLS context initialized'
END
GO

-- [4] dome_biometric.sp_register_webauthn_credential (PROCEDURE)

-- SP: Register WebAuthn credential
CREATE OR ALTER PROCEDURE dome_biometric.sp_register_webauthn_credential
    @company_id INT,
    @user_id INT,
    @webauthn_id VARCHAR(500),
    @public_key VARBINARY(MAX),
    @public_key_hash CHAR(64),
    @transports VARCHAR(500),
    @attestation_type VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    IF @public_key_hash IS NULL OR LEN(@public_key_hash) != 64
        RAISERROR('Invalid public key hash (must be 64 chars SHA-256)', 16, 1);

    INSERT INTO dome_biometric.fido2_credentials (
        company_id, user_id, webauthn_id, public_key, public_key_hash,
        transports, attestation_type, verified_at
    )
    VALUES (
        @company_id, @user_id, @webauthn_id, @public_key, @public_key_hash,
        @transports, @attestation_type, GETUTCDATE()
    );

    SELECT SCOPE_IDENTITY() AS credential_id;
END;

PRINT '  âœ… SP: sp_register_webauthn_credential';
PRINT '     - Registers FIDO2/WebAuthn key with SHA-256 public key hash';
PRINT '     - Supports: transports (USB, NFC, BLE), attestation types';
PRINT '     - RLS: company_id enforced, multi-tenant isolation guaranteed';
PRINT ''
GO

-- [5] dome_biometric.sp_verify_biometric_match (PROCEDURE)

-- SP: Verify biometric match (authentication)
CREATE OR ALTER PROCEDURE dome_biometric.sp_verify_biometric_match
    @company_id INT,
    @user_id INT,
    @biometric_type VARCHAR(50),
    @match_vector VARBINARY(MAX),
    @match_hash CHAR(64)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP 1
        enrollment_id,
        quality_score,
        enrollment_date,
        CASE WHEN @match_hash = enrollment_hash THEN 1 ELSE 0 END AS hash_match
    FROM dome_biometric.biometric_enrollments
    WHERE company_id = @company_id
        AND user_id = @user_id
        AND biometric_type = @biometric_type
        AND is_active = 1
        AND is_primary = 1
    ORDER BY quality_score DESC;
END;

PRINT '  âœ… SP: sp_verify_biometric_match';
PRINT '     - Authenticates user via biometric (hash-based comparison)';
PRINT '     - Parameterized: @company_id, @user_id, @match_hash';
PRINT '     - Returns: Enrollment info + hash match result (1=match, 0=no match)';
PRINT ''
GO

-- [6] accounting.tr_asiento_audit (TRIGGER)
CREATE OR ALTER TRIGGER [accounting].[tr_asiento_audit] ON [accounting].[asiento]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('asiento', 'accounting', @operation, CURRENT_USER)
    END
GO

-- [7] accounting.tr_plan_cuentas_audit (TRIGGER)
CREATE OR ALTER TRIGGER [accounting].[tr_plan_cuentas_audit] ON [accounting].[plan_cuentas]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('plan_cuentas', 'accounting', @operation, CURRENT_USER)
    END
GO

-- [8] accounting.trg_audit_accounting_asiento (TRIGGER)

        CREATE OR ALTER TRIGGER [accounting].[trg_audit_accounting_asiento] ON [accounting].[asiento]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'accounting.asiento',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [9] accounting.trg_audit_accounting_plan_cuentas (TRIGGER)

        CREATE OR ALTER TRIGGER [accounting].[trg_audit_accounting_plan_cuentas] ON [accounting].[plan_cuentas]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'accounting.plan_cuentas',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [10] ai.tr_action_proposals_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_action_proposals_audit] ON [ai].[action_proposals]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('action_proposals', 'ai', @operation, CURRENT_USER)
    END
GO

-- [11] ai.tr_causal_patterns_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_causal_patterns_audit] ON [ai].[causal_patterns]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('causal_patterns', 'ai', @operation, CURRENT_USER)
    END
GO

-- [12] ai.tr_claude_session_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_claude_session_log_audit] ON [ai].[claude_session_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('claude_session_log', 'ai', @operation, CURRENT_USER)
    END
GO

-- [13] ai.tr_conversations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_conversations_audit] ON [ai].[conversations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('conversations', 'ai', @operation, CURRENT_USER)
    END
GO

-- [14] ai.tr_copilot_audit_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_copilot_audit_log_audit] ON [ai].[copilot_audit_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('copilot_audit_log', 'ai', @operation, CURRENT_USER)
    END
GO

-- [15] ai.tr_decision_rationales_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_decision_rationales_audit] ON [ai].[decision_rationales]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('decision_rationales', 'ai', @operation, CURRENT_USER)
    END
GO

-- [16] ai.tr_explainability_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_explainability_log_audit] ON [ai].[explainability_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('explainability_log', 'ai', @operation, CURRENT_USER)
    END
GO

-- [17] ai.tr_few_shot_examples_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_few_shot_examples_audit] ON [ai].[few_shot_examples]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('few_shot_examples', 'ai', @operation, CURRENT_USER)
    END
GO

-- [18] ai.tr_learning_feedback_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_learning_feedback_audit] ON [ai].[learning_feedback]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('learning_feedback', 'ai', @operation, CURRENT_USER)
    END
GO

-- [19] ai.tr_messages_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_messages_audit] ON [ai].[messages]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('messages', 'ai', @operation, CURRENT_USER)
    END
GO

-- [20] ai.tr_model_knowledge_state_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_model_knowledge_state_audit] ON [ai].[model_knowledge_state]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('model_knowledge_state', 'ai', @operation, CURRENT_USER)
    END
GO

-- [21] ai.tr_models_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_models_audit] ON [ai].[models]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('models', 'ai', @operation, CURRENT_USER)
    END
GO

-- [22] ai.tr_norm_alerts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_norm_alerts_audit] ON [ai].[norm_alerts]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('norm_alerts', 'ai', @operation, CURRENT_USER)
    END
GO

-- [23] ai.tr_norm_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_norm_rules_audit] ON [ai].[norm_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('norm_rules', 'ai', @operation, CURRENT_USER)
    END
GO

-- [24] ai.tr_predictions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_predictions_audit] ON [ai].[predictions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('predictions', 'ai', @operation, CURRENT_USER)
    END
GO

-- [25] ai.tr_predictive_models_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_predictive_models_audit] ON [ai].[predictive_models]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('predictive_models', 'ai', @operation, CURRENT_USER)
    END
GO

-- [26] ai.tr_proposal_approvals_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_proposal_approvals_audit] ON [ai].[proposal_approvals]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('proposal_approvals', 'ai', @operation, CURRENT_USER)
    END
GO

-- [27] ai.tr_query_audit_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_query_audit_log_audit] ON [ai].[query_audit_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('query_audit_log', 'ai', @operation, CURRENT_USER)
    END
GO

-- [28] ai.tr_response_metrics_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_response_metrics_audit] ON [ai].[response_metrics]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('response_metrics', 'ai', @operation, CURRENT_USER)
    END
GO

-- [29] ai.tr_schema_access_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_schema_access_rules_audit] ON [ai].[schema_access_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('schema_access_rules', 'ai', @operation, CURRENT_USER)
    END
GO

-- [30] ai.tr_schema_catalog_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_schema_catalog_audit] ON [ai].[schema_catalog]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('schema_catalog', 'ai', @operation, CURRENT_USER)
    END
GO

-- [31] ai.tr_sql_sandbox_sessions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_sql_sandbox_sessions_audit] ON [ai].[sql_sandbox_sessions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sql_sandbox_sessions', 'ai', @operation, CURRENT_USER)
    END
GO

-- [32] ai.tr_tutorial_progress_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_tutorial_progress_audit] ON [ai].[tutorial_progress]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('tutorial_progress', 'ai', @operation, CURRENT_USER)
    END
GO

-- [33] ai.tr_tutorials_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_tutorials_audit] ON [ai].[tutorials]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('tutorials', 'ai', @operation, CURRENT_USER)
    END
GO

-- [34] ai.tr_user_memory_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_user_memory_audit] ON [ai].[user_memory]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('user_memory', 'ai', @operation, CURRENT_USER)
    END
GO

-- [35] ai.tr_vision_defect_patterns_audit (TRIGGER)
CREATE OR ALTER TRIGGER [ai].[tr_vision_defect_patterns_audit] ON [ai].[vision_defect_patterns]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('vision_defect_patterns', 'ai', @operation, CURRENT_USER)
    END
GO

-- [36] ai.trg_audit_ai_action_proposals (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_action_proposals] ON [ai].[action_proposals]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.action_proposals',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [37] ai.trg_audit_ai_causal_patterns (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_causal_patterns] ON [ai].[causal_patterns]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.causal_patterns',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [38] ai.trg_audit_ai_claude_session_log (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_claude_session_log] ON [ai].[claude_session_log]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.claude_session_log',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [39] ai.trg_audit_ai_conversations (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_conversations] ON [ai].[conversations]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.conversations',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [40] ai.trg_audit_ai_copilot_audit_log (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_copilot_audit_log] ON [ai].[copilot_audit_log]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.copilot_audit_log',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [41] ai.trg_audit_ai_decision_rationales (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_decision_rationales] ON [ai].[decision_rationales]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.decision_rationales',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [42] ai.trg_audit_ai_explainability_log (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_explainability_log] ON [ai].[explainability_log]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.explainability_log',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [43] ai.trg_audit_ai_few_shot_examples (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_few_shot_examples] ON [ai].[few_shot_examples]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.few_shot_examples',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [44] ai.trg_audit_ai_learning_feedback (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_learning_feedback] ON [ai].[learning_feedback]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.learning_feedback',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [45] ai.trg_audit_ai_messages (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_messages] ON [ai].[messages]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.messages',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [46] ai.trg_audit_ai_model_knowledge_state (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_model_knowledge_state] ON [ai].[model_knowledge_state]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.model_knowledge_state',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [47] ai.trg_audit_ai_models (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_models] ON [ai].[models]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.models',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [48] ai.trg_audit_ai_norm_alerts (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_norm_alerts] ON [ai].[norm_alerts]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.norm_alerts',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [49] ai.trg_audit_ai_norm_rules (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_norm_rules] ON [ai].[norm_rules]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.norm_rules',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [50] ai.trg_audit_ai_predictions (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_predictions] ON [ai].[predictions]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.predictions',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [51] ai.trg_audit_ai_predictive_models (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_predictive_models] ON [ai].[predictive_models]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.predictive_models',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [52] ai.trg_audit_ai_proposal_approvals (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_proposal_approvals] ON [ai].[proposal_approvals]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.proposal_approvals',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [53] ai.trg_audit_ai_query_audit_log (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_query_audit_log] ON [ai].[query_audit_log]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.query_audit_log',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [54] ai.trg_audit_ai_response_metrics (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_response_metrics] ON [ai].[response_metrics]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.response_metrics',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [55] ai.trg_audit_ai_schema_access_rules (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_schema_access_rules] ON [ai].[schema_access_rules]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.schema_access_rules',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [56] ai.trg_audit_ai_schema_catalog (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_schema_catalog] ON [ai].[schema_catalog]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.schema_catalog',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [57] ai.trg_audit_ai_sql_sandbox_sessions (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_sql_sandbox_sessions] ON [ai].[sql_sandbox_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.sql_sandbox_sessions',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [58] ai.trg_audit_ai_system_prompts (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_system_prompts] ON [ai].[system_prompts]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.system_prompts',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [59] ai.trg_audit_ai_tutorial_progress (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_tutorial_progress] ON [ai].[tutorial_progress]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.tutorial_progress',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [60] ai.trg_audit_ai_tutorials (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_tutorials] ON [ai].[tutorials]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.tutorials',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [61] ai.trg_audit_ai_user_memory (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_user_memory] ON [ai].[user_memory]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.user_memory',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [62] ai.trg_audit_ai_vision_defect_patterns (TRIGGER)

        CREATE OR ALTER TRIGGER [ai].[trg_audit_ai_vision_defect_patterns] ON [ai].[vision_defect_patterns]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'ai.vision_defect_patterns',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [63] audit.trg_audit_audit_audit_ledger (TRIGGER)

        CREATE OR ALTER TRIGGER [audit].[trg_audit_audit_audit_ledger] ON [audit].[audit_ledger]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'audit.audit_ledger',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [64] automation.tr_five_s_zone_scores_audit (TRIGGER)
CREATE OR ALTER TRIGGER [automation].[tr_five_s_zone_scores_audit] ON [automation].[five_s_zone_scores]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('five_s_zone_scores', 'automation', @operation, CURRENT_USER)
    END
GO

-- [65] automation.trg_audit_automation_five_s_zone_scores (TRIGGER)

        CREATE OR ALTER TRIGGER [automation].[trg_audit_automation_five_s_zone_scores] ON [automation].[five_s_zone_scores]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'automation.five_s_zone_scores',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [66] banking.tr_cuenta_bancaria_audit (TRIGGER)
CREATE OR ALTER TRIGGER [banking].[tr_cuenta_bancaria_audit] ON [banking].[cuenta_bancaria]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('cuenta_bancaria', 'banking', @operation, CURRENT_USER)
    END
GO

-- [67] banking.trg_audit_banking_cuenta_bancaria (TRIGGER)

        CREATE OR ALTER TRIGGER [banking].[trg_audit_banking_cuenta_bancaria] ON [banking].[cuenta_bancaria]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'banking.cuenta_bancaria',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [68] baseline.tr_test_access_audit (TRIGGER)
CREATE OR ALTER TRIGGER [baseline].[tr_test_access_audit] ON [baseline].[test_access]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('test_access', 'baseline', @operation, CURRENT_USER)
    END
GO

-- [69] baseline.trg_audit_baseline_test_access (TRIGGER)

        CREATE OR ALTER TRIGGER [baseline].[trg_audit_baseline_test_access] ON [baseline].[test_access]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'baseline.test_access',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [70] box00_adn.tr_companies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [box00_adn].[tr_companies_audit] ON [box00_adn].[companies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('companies', 'box00_adn', @operation, CURRENT_USER)
    END
GO

-- [71] box00_adn.tr_department_relations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [box00_adn].[tr_department_relations_audit] ON [box00_adn].[department_relations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('department_relations', 'box00_adn', @operation, CURRENT_USER)
    END
GO

-- [72] box00_adn.tr_departments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [box00_adn].[tr_departments_audit] ON [box00_adn].[departments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('departments', 'box00_adn', @operation, CURRENT_USER)
    END
GO

-- [73] box00_adn.tr_staff_assignments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [box00_adn].[tr_staff_assignments_audit] ON [box00_adn].[staff_assignments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('staff_assignments', 'box00_adn', @operation, CURRENT_USER)
    END
GO

-- [74] box00_adn.tr_staff_biometrics_audit (TRIGGER)
CREATE OR ALTER TRIGGER [box00_adn].[tr_staff_biometrics_audit] ON [box00_adn].[staff_biometrics]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('staff_biometrics', 'box00_adn', @operation, CURRENT_USER)
    END
GO

-- [75] box00_adn.tr_staff_medical_profile_audit (TRIGGER)
CREATE OR ALTER TRIGGER [box00_adn].[tr_staff_medical_profile_audit] ON [box00_adn].[staff_medical_profile]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('staff_medical_profile', 'box00_adn', @operation, CURRENT_USER)
    END
GO

-- [76] box00_adn.trg_audit_box00_adn_companies (TRIGGER)

        CREATE OR ALTER TRIGGER [box00_adn].[trg_audit_box00_adn_companies] ON [box00_adn].[companies]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'box00_adn.companies',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [77] box00_adn.trg_audit_box00_adn_department_relations (TRIGGER)

        CREATE OR ALTER TRIGGER [box00_adn].[trg_audit_box00_adn_department_relations] ON [box00_adn].[department_relations]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'box00_adn.department_relations',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [78] box00_adn.trg_audit_box00_adn_departments (TRIGGER)

        CREATE OR ALTER TRIGGER [box00_adn].[trg_audit_box00_adn_departments] ON [box00_adn].[departments]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'box00_adn.departments',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [79] box00_adn.trg_audit_box00_adn_staff (TRIGGER)

        CREATE OR ALTER TRIGGER [box00_adn].[trg_audit_box00_adn_staff] ON [box00_adn].[staff]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'box00_adn.staff',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [80] box00_adn.trg_audit_box00_adn_staff_assignments (TRIGGER)

        CREATE OR ALTER TRIGGER [box00_adn].[trg_audit_box00_adn_staff_assignments] ON [box00_adn].[staff_assignments]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'box00_adn.staff_assignments',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [81] box00_adn.trg_audit_box00_adn_staff_biometrics (TRIGGER)

        CREATE OR ALTER TRIGGER [box00_adn].[trg_audit_box00_adn_staff_biometrics] ON [box00_adn].[staff_biometrics]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'box00_adn.staff_biometrics',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [82] box00_adn.trg_audit_box00_adn_staff_medical_profile (TRIGGER)

        CREATE OR ALTER TRIGGER [box00_adn].[trg_audit_box00_adn_staff_medical_profile] ON [box00_adn].[staff_medical_profile]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'box00_adn.staff_medical_profile',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [83] commercial.tr_contact_roles_audit (TRIGGER)
CREATE OR ALTER TRIGGER [commercial].[tr_contact_roles_audit] ON [commercial].[contact_roles]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'contact_roles', ISNULL(@id, 0), @op, SYSTEM_USER, N'commercial')
        END
GO

-- [84] commercial.tr_die_cost_breakdown_audit (TRIGGER)
CREATE OR ALTER TRIGGER [commercial].[tr_die_cost_breakdown_audit] ON [commercial].[die_cost_breakdown]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_cost_breakdown', @id, @op, SYSTEM_USER, N'commercial')
        END
GO

-- [85] commercial.tr_internal_invoices_audit (TRIGGER)
CREATE OR ALTER TRIGGER [commercial].[tr_internal_invoices_audit] ON [commercial].[internal_invoices]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'internal_invoices', @id, @op, SYSTEM_USER, N'commercial')
        END
GO

-- [86] commercial.tr_opportunities_audit (TRIGGER)
CREATE OR ALTER TRIGGER [commercial].[tr_opportunities_audit] ON [commercial].[opportunities]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'opportunities', @id, @op, SYSTEM_USER, N'commercial')
        END
GO

-- [87] commercial.tr_orders_audit (TRIGGER)
CREATE OR ALTER TRIGGER [commercial].[tr_orders_audit] ON [commercial].[orders]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'orders', @id, @op, SYSTEM_USER, N'commercial')
        END
GO

-- [88] commercial.tr_payment_entries_audit (TRIGGER)
CREATE OR ALTER TRIGGER [commercial].[tr_payment_entries_audit] ON [commercial].[payment_entries]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'payment_entries', @id, @op, SYSTEM_USER, N'commercial')
        END
GO

-- [89] commercial.tr_piece_cost_breakdown_audit (TRIGGER)
CREATE OR ALTER TRIGGER [commercial].[tr_piece_cost_breakdown_audit] ON [commercial].[piece_cost_breakdown]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'piece_cost_breakdown', @id, @op, SYSTEM_USER, N'commercial')
        END
GO

-- [90] commercial.tr_profitability_analysis_audit (TRIGGER)
CREATE OR ALTER TRIGGER [commercial].[tr_profitability_analysis_audit] ON [commercial].[profitability_analysis]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'profitability_analysis', @id, @op, SYSTEM_USER, N'commercial')
        END
GO

-- [91] commercial.tr_quotation_lines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [commercial].[tr_quotation_lines_audit] ON [commercial].[quotation_lines]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'quotation_lines', @id, @op, SYSTEM_USER, N'commercial')
        END
GO

-- [92] commercial.tr_quotations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [commercial].[tr_quotations_audit] ON [commercial].[quotations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'quotations', @id, @op, SYSTEM_USER, N'commercial')
        END
GO

-- [93] commercial.trg_audit_commercial_activity_log (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_activity_log] ON [commercial].[activity_log]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.activity_log',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [94] commercial.trg_audit_commercial_client_claims (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_client_claims] ON [commercial].[client_claims]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.client_claims',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [95] commercial.trg_audit_commercial_client_orders (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_client_orders] ON [commercial].[client_orders]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.client_orders',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [96] commercial.trg_audit_commercial_contact_roles (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_contact_roles] ON [commercial].[contact_roles]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.contact_roles',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [97] commercial.trg_audit_commercial_customer_contacts (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_customer_contacts] ON [commercial].[customer_contacts]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.customer_contacts',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [98] commercial.trg_audit_commercial_delivery_notes (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_delivery_notes] ON [commercial].[delivery_notes]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.delivery_notes',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [99] commercial.trg_audit_commercial_die_cost_breakdown (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_die_cost_breakdown] ON [commercial].[die_cost_breakdown]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.die_cost_breakdown',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [100] commercial.trg_audit_commercial_dna_match_criteria (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_dna_match_criteria] ON [commercial].[dna_match_criteria]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.dna_match_criteria',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [101] commercial.trg_audit_commercial_dna_match_results (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_dna_match_results] ON [commercial].[dna_match_results]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.dna_match_results',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [102] commercial.trg_audit_commercial_internal_invoices (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_internal_invoices] ON [commercial].[internal_invoices]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.internal_invoices',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [103] commercial.trg_audit_commercial_invoices (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_invoices] ON [commercial].[invoices]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.invoices',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [104] commercial.trg_audit_commercial_opportunities (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_opportunities] ON [commercial].[opportunities]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.opportunities',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [105] commercial.trg_audit_commercial_orders (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_orders] ON [commercial].[orders]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.orders',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [106] commercial.trg_audit_commercial_payment_entries (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_payment_entries] ON [commercial].[payment_entries]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.payment_entries',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [107] commercial.trg_audit_commercial_piece_cost_breakdown (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_piece_cost_breakdown] ON [commercial].[piece_cost_breakdown]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.piece_cost_breakdown',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [108] commercial.trg_audit_commercial_profitability_analysis (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_profitability_analysis] ON [commercial].[profitability_analysis]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.profitability_analysis',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [109] commercial.trg_audit_commercial_project_milestones (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_project_milestones] ON [commercial].[project_milestones]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.project_milestones',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [110] commercial.trg_audit_commercial_projects (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_projects] ON [commercial].[projects]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.projects',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [111] commercial.trg_audit_commercial_quotation_lines (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_quotation_lines] ON [commercial].[quotation_lines]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.quotation_lines',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [112] commercial.trg_audit_commercial_quotations (TRIGGER)

        CREATE OR ALTER TRIGGER [commercial].[trg_audit_commercial_quotations] ON [commercial].[quotations]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'commercial.quotations',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [113] compliance.tr_audit_findings_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_audit_findings_audit] ON [compliance].[audit_findings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('audit_findings', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [114] compliance.tr_audit_results_2026_03_24_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_audit_results_2026_03_24_audit] ON [compliance].[audit_results_2026_03_24]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('audit_results_2026_03_24', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [115] compliance.tr_audit_team_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_audit_team_audit] ON [compliance].[audit_team]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('audit_team', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [116] compliance.tr_auditors_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_auditors_audit] ON [compliance].[auditors]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('auditors', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [117] compliance.tr_audits_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_audits_audit] ON [compliance].[audits]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('audits', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [118] compliance.tr_compliance_matrix_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_compliance_matrix_audit] ON [compliance].[compliance_matrix]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('compliance_matrix', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [119] compliance.tr_data_consents_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_data_consents_audit] ON [compliance].[data_consents]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('data_consents', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [120] compliance.tr_data_processing_registry_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_data_processing_registry_audit] ON [compliance].[data_processing_registry]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('data_processing_registry', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [121] compliance.tr_data_retention_policies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_data_retention_policies_audit] ON [compliance].[data_retention_policies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('data_retention_policies', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [122] compliance.tr_data_rights_requests_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_data_rights_requests_audit] ON [compliance].[data_rights_requests]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('data_rights_requests', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [123] compliance.tr_environment_records_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_environment_records_audit] ON [compliance].[environment_records]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('environment_records', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [124] compliance.tr_gdpr_consent_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_gdpr_consent_log_audit] ON [compliance].[gdpr_consent_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('gdpr_consent_log', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [125] compliance.tr_gdpr_dpia_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_gdpr_dpia_audit] ON [compliance].[gdpr_dpia]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('gdpr_dpia', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [126] compliance.tr_is_incidents_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_is_incidents_audit] ON [compliance].[is_incidents]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('is_incidents', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [127] compliance.tr_is_policies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_is_policies_audit] ON [compliance].[is_policies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('is_policies', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [128] compliance.tr_is_training_plan_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_is_training_plan_audit] ON [compliance].[is_training_plan]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('is_training_plan', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [129] compliance.tr_it_health_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_it_health_log_audit] ON [compliance].[it_health_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('it_health_log', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [130] compliance.tr_key_management_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_key_management_audit] ON [compliance].[key_management]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('key_management', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [131] compliance.tr_reach_rohs_declarations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_reach_rohs_declarations_audit] ON [compliance].[reach_rohs_declarations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('reach_rohs_declarations', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [132] compliance.tr_restricted_substances_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_restricted_substances_audit] ON [compliance].[restricted_substances]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('restricted_substances', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [133] compliance.tr_rls_audit_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_rls_audit_log_audit] ON [compliance].[rls_audit_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('rls_audit_log', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [134] compliance.tr_rls_policies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_rls_policies_audit] ON [compliance].[rls_policies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('rls_policies', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [135] compliance.tr_rls_session_context_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_rls_session_context_audit] ON [compliance].[rls_session_context]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('rls_session_context', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [136] compliance.tr_standards_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_standards_audit] ON [compliance].[standards]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('standards', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [137] compliance.tr_supplier_is_assessments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_supplier_is_assessments_audit] ON [compliance].[supplier_is_assessments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_is_assessments', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [138] compliance.tr_supplier_is_checklist_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_supplier_is_checklist_audit] ON [compliance].[supplier_is_checklist]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_is_checklist', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [139] compliance.tr_tisax_controls_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_tisax_controls_audit] ON [compliance].[tisax_controls]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('tisax_controls', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [140] compliance.tr_vda_audit_scores_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_vda_audit_scores_audit] ON [compliance].[vda_audit_scores]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('vda_audit_scores', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [141] compliance.tr_vda_process_elements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_vda_process_elements_audit] ON [compliance].[vda_process_elements]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('vda_process_elements', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [142] compliance.tr_vda_questions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [compliance].[tr_vda_questions_audit] ON [compliance].[vda_questions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('vda_questions', 'compliance', @operation, CURRENT_USER)
    END
GO

-- [143] compliance.trg_audit_compliance_audit_findings (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_audit_findings] ON [compliance].[audit_findings]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.audit_findings',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [144] compliance.trg_audit_compliance_audit_results_2026_03_24 (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_audit_results_2026_03_24] ON [compliance].[audit_results_2026_03_24]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.audit_results_2026_03_24',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [145] compliance.trg_audit_compliance_audit_team (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_audit_team] ON [compliance].[audit_team]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.audit_team',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [146] compliance.trg_audit_compliance_auditors (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_auditors] ON [compliance].[auditors]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.auditors',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [147] compliance.trg_audit_compliance_audits (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_audits] ON [compliance].[audits]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.audits',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [148] compliance.trg_audit_compliance_compliance_matrix (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_compliance_matrix] ON [compliance].[compliance_matrix]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.compliance_matrix',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [149] compliance.trg_audit_compliance_data_consents (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_data_consents] ON [compliance].[data_consents]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.data_consents',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [150] compliance.trg_audit_compliance_data_processing_registry (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_data_processing_registry] ON [compliance].[data_processing_registry]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.data_processing_registry',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [151] compliance.trg_audit_compliance_data_retention_policies (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_data_retention_policies] ON [compliance].[data_retention_policies]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.data_retention_policies',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [152] compliance.trg_audit_compliance_data_rights_requests (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_data_rights_requests] ON [compliance].[data_rights_requests]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.data_rights_requests',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [153] compliance.trg_audit_compliance_environment_records (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_environment_records] ON [compliance].[environment_records]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.environment_records',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [154] compliance.trg_audit_compliance_gdpr_consent_log (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_gdpr_consent_log] ON [compliance].[gdpr_consent_log]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.gdpr_consent_log',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [155] compliance.trg_audit_compliance_gdpr_dpia (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_gdpr_dpia] ON [compliance].[gdpr_dpia]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.gdpr_dpia',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [156] compliance.trg_audit_compliance_is_incidents (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_is_incidents] ON [compliance].[is_incidents]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.is_incidents',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [157] compliance.trg_audit_compliance_is_policies (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_is_policies] ON [compliance].[is_policies]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.is_policies',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [158] compliance.trg_audit_compliance_is_training_plan (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_is_training_plan] ON [compliance].[is_training_plan]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.is_training_plan',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [159] compliance.trg_audit_compliance_it_health_log (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_it_health_log] ON [compliance].[it_health_log]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.it_health_log',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [160] compliance.trg_audit_compliance_key_management (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_key_management] ON [compliance].[key_management]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.key_management',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [161] compliance.trg_audit_compliance_reach_rohs_declarations (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_reach_rohs_declarations] ON [compliance].[reach_rohs_declarations]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.reach_rohs_declarations',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [162] compliance.trg_audit_compliance_restricted_substances (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_restricted_substances] ON [compliance].[restricted_substances]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.restricted_substances',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [163] compliance.trg_audit_compliance_rls_audit_log (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_rls_audit_log] ON [compliance].[rls_audit_log]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.rls_audit_log',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [164] compliance.trg_audit_compliance_rls_policies (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_rls_policies] ON [compliance].[rls_policies]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.rls_policies',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [165] compliance.trg_audit_compliance_rls_session_context (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_rls_session_context] ON [compliance].[rls_session_context]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.rls_session_context',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [166] compliance.trg_audit_compliance_standards (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_standards] ON [compliance].[standards]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.standards',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [167] compliance.trg_audit_compliance_supplier_is_assessments (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_supplier_is_assessments] ON [compliance].[supplier_is_assessments]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.supplier_is_assessments',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [168] compliance.trg_audit_compliance_supplier_is_checklist (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_supplier_is_checklist] ON [compliance].[supplier_is_checklist]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.supplier_is_checklist',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [169] compliance.trg_audit_compliance_tisax_controls (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_tisax_controls] ON [compliance].[tisax_controls]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.tisax_controls',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [170] compliance.trg_audit_compliance_vda_audit_scores (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_vda_audit_scores] ON [compliance].[vda_audit_scores]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.vda_audit_scores',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [171] compliance.trg_audit_compliance_vda_process_elements (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_vda_process_elements] ON [compliance].[vda_process_elements]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.vda_process_elements',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [172] compliance.trg_audit_compliance_vda_questions (TRIGGER)

        CREATE OR ALTER TRIGGER [compliance].[trg_audit_compliance_vda_questions] ON [compliance].[vda_questions]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'compliance.vda_questions',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [173] costing.tr_annual_expenses_audit (TRIGGER)
CREATE OR ALTER TRIGGER [costing].[tr_annual_expenses_audit] ON [costing].[annual_expenses]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('annual_expenses', 'costing', @operation, CURRENT_USER)
    END
GO

-- [174] costing.tr_cost_centers_audit (TRIGGER)
CREATE OR ALTER TRIGGER [costing].[tr_cost_centers_audit] ON [costing].[cost_centers]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('cost_centers', 'costing', @operation, CURRENT_USER)
    END
GO

-- [175] costing.tr_gct_assets_audit (TRIGGER)
CREATE OR ALTER TRIGGER [costing].[tr_gct_assets_audit] ON [costing].[gct_assets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('gct_assets', 'costing', @operation, CURRENT_USER)
    END
GO

-- [176] costing.tr_gct_config_audit (TRIGGER)
CREATE OR ALTER TRIGGER [costing].[tr_gct_config_audit] ON [costing].[gct_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('gct_config', 'costing', @operation, CURRENT_USER)
    END
GO

-- [177] costing.tr_gct_expenses_audit (TRIGGER)
CREATE OR ALTER TRIGGER [costing].[tr_gct_expenses_audit] ON [costing].[gct_expenses]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('gct_expenses', 'costing', @operation, CURRENT_USER)
    END
GO

-- [178] costing.tr_gct_staff_costs_audit (TRIGGER)
CREATE OR ALTER TRIGGER [costing].[tr_gct_staff_costs_audit] ON [costing].[gct_staff_costs]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('gct_staff_costs', 'costing', @operation, CURRENT_USER)
    END
GO

-- [179] costing.tr_hourly_rate_config_audit (TRIGGER)
CREATE OR ALTER TRIGGER [costing].[tr_hourly_rate_config_audit] ON [costing].[hourly_rate_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('hourly_rate_config', 'costing', @operation, CURRENT_USER)
    END
GO

-- [180] costing.tr_machining_rate_factors_audit (TRIGGER)
CREATE OR ALTER TRIGGER [costing].[tr_machining_rate_factors_audit] ON [costing].[machining_rate_factors]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machining_rate_factors', 'costing', @operation, CURRENT_USER)
    END
GO

-- [181] costing.tr_rate_factor_feedback_audit (TRIGGER)
CREATE OR ALTER TRIGGER [costing].[tr_rate_factor_feedback_audit] ON [costing].[rate_factor_feedback]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('rate_factor_feedback', 'costing', @operation, CURRENT_USER)
    END
GO

-- [182] costing.tr_salary_components_audit (TRIGGER)
CREATE OR ALTER TRIGGER [costing].[tr_salary_components_audit] ON [costing].[salary_components]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('salary_components', 'costing', @operation, CURRENT_USER)
    END
GO

-- [183] costing.trg_audit_costing_annual_expenses (TRIGGER)

        CREATE OR ALTER TRIGGER [costing].[trg_audit_costing_annual_expenses] ON [costing].[annual_expenses]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'costing.annual_expenses',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [184] costing.trg_audit_costing_cost_centers (TRIGGER)

        CREATE OR ALTER TRIGGER [costing].[trg_audit_costing_cost_centers] ON [costing].[cost_centers]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'costing.cost_centers',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [185] costing.trg_audit_costing_gct_assets (TRIGGER)

        CREATE OR ALTER TRIGGER [costing].[trg_audit_costing_gct_assets] ON [costing].[gct_assets]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'costing.gct_assets',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [186] costing.trg_audit_costing_gct_config (TRIGGER)

        CREATE OR ALTER TRIGGER [costing].[trg_audit_costing_gct_config] ON [costing].[gct_config]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'costing.gct_config',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [187] costing.trg_audit_costing_gct_expenses (TRIGGER)

        CREATE OR ALTER TRIGGER [costing].[trg_audit_costing_gct_expenses] ON [costing].[gct_expenses]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'costing.gct_expenses',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [188] costing.trg_audit_costing_gct_staff_costs (TRIGGER)

        CREATE OR ALTER TRIGGER [costing].[trg_audit_costing_gct_staff_costs] ON [costing].[gct_staff_costs]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'costing.gct_staff_costs',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [189] costing.trg_audit_costing_hourly_rate_config (TRIGGER)

        CREATE OR ALTER TRIGGER [costing].[trg_audit_costing_hourly_rate_config] ON [costing].[hourly_rate_config]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'costing.hourly_rate_config',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [190] costing.trg_audit_costing_machining_rate_factors (TRIGGER)

        CREATE OR ALTER TRIGGER [costing].[trg_audit_costing_machining_rate_factors] ON [costing].[machining_rate_factors]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'costing.machining_rate_factors',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [191] costing.trg_audit_costing_rate_factor_feedback (TRIGGER)

        CREATE OR ALTER TRIGGER [costing].[trg_audit_costing_rate_factor_feedback] ON [costing].[rate_factor_feedback]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'costing.rate_factor_feedback',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [192] costing.trg_audit_costing_salary_components (TRIGGER)

        CREATE OR ALTER TRIGGER [costing].[trg_audit_costing_salary_components] ON [costing].[salary_components]
        AFTER INSERT, UPDATE, DELETE
        AS
        BEGIN
            IF @@ROWCOUNT = 0 RETURN;
            SET NOCOUNT ON;

            DECLARE @Operation NVARCHAR(10);

            IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                SET @Operation = 'UPDATE';
            ELSE IF EXISTS(SELECT 1 FROM inserted)
                SET @Operation = 'INSERT';
            ELSE
                SET @Operation = 'DELETE';

            INSERT INTO dome_audit.audit_log
                (table_name, operation, operation_timestamp, affected_row_count, audit_user)
            SELECT
                'costing.salary_components',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
GO

-- [193] dms.tr_format_registry_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dms].[tr_format_registry_audit] ON [dms].[format_registry]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('format_registry', 'dms', @operation, CURRENT_USER)
    END
GO

-- [194] dms.tr_storage_volumes_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dms].[tr_storage_volumes_audit] ON [dms].[storage_volumes]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('storage_volumes', 'dms', @operation, CURRENT_USER)
    END
GO

-- [195] dms.trg_audit_dms_format_registry (TRIGGER)

            CREATE OR ALTER TRIGGER [dms].[trg_audit_dms_format_registry] ON [dms].[format_registry]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dms.format_registry',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [196] dms.trg_audit_dms_storage_volumes (TRIGGER)

            CREATE OR ALTER TRIGGER [dms].[trg_audit_dms_storage_volumes] ON [dms].[storage_volumes]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dms.storage_volumes',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [197] docvault.tr_approval_workflow_audit (TRIGGER)
CREATE OR ALTER TRIGGER [docvault].[tr_approval_workflow_audit] ON [docvault].[approval_workflow]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('approval_workflow', 'docvault', @operation, CURRENT_USER)
    END
GO

-- [198] docvault.tr_document_links_audit (TRIGGER)
CREATE OR ALTER TRIGGER [docvault].[tr_document_links_audit] ON [docvault].[document_links]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('document_links', 'docvault', @operation, CURRENT_USER)
    END
GO

-- [199] docvault.tr_document_tags_audit (TRIGGER)
CREATE OR ALTER TRIGGER [docvault].[tr_document_tags_audit] ON [docvault].[document_tags]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('document_tags', 'docvault', @operation, CURRENT_USER)
    END
GO

-- [200] docvault.tr_document_versions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [docvault].[tr_document_versions_audit] ON [docvault].[document_versions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('document_versions', 'docvault', @operation, CURRENT_USER)
    END
GO

-- [201] docvault.tr_generated_reports_audit (TRIGGER)
CREATE OR ALTER TRIGGER [docvault].[tr_generated_reports_audit] ON [docvault].[generated_reports]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('generated_reports', 'docvault', @operation, CURRENT_USER)
    END
GO

-- [202] docvault.tr_report_templates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [docvault].[tr_report_templates_audit] ON [docvault].[report_templates]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('report_templates', 'docvault', @operation, CURRENT_USER)
    END
GO

-- [203] docvault.tr_repositories_audit (TRIGGER)
CREATE OR ALTER TRIGGER [docvault].[tr_repositories_audit] ON [docvault].[repositories]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('repositories', 'docvault', @operation, CURRENT_USER)
    END
GO

-- [204] docvault.trg_audit_docvault_approval_workflow (TRIGGER)

            CREATE OR ALTER TRIGGER [docvault].[trg_audit_docvault_approval_workflow] ON [docvault].[approval_workflow]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'docvault.approval_workflow',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [205] docvault.trg_audit_docvault_document_links (TRIGGER)

            CREATE OR ALTER TRIGGER [docvault].[trg_audit_docvault_document_links] ON [docvault].[document_links]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'docvault.document_links',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [206] docvault.trg_audit_docvault_document_tags (TRIGGER)

            CREATE OR ALTER TRIGGER [docvault].[trg_audit_docvault_document_tags] ON [docvault].[document_tags]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'docvault.document_tags',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [207] docvault.trg_audit_docvault_document_versions (TRIGGER)

            CREATE OR ALTER TRIGGER [docvault].[trg_audit_docvault_document_versions] ON [docvault].[document_versions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'docvault.document_versions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [208] docvault.trg_audit_docvault_generated_reports (TRIGGER)

            CREATE OR ALTER TRIGGER [docvault].[trg_audit_docvault_generated_reports] ON [docvault].[generated_reports]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'docvault.generated_reports',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [209] docvault.trg_audit_docvault_report_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [docvault].[trg_audit_docvault_report_templates] ON [docvault].[report_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'docvault.report_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [210] docvault.trg_audit_docvault_repositories (TRIGGER)

            CREATE OR ALTER TRIGGER [docvault].[trg_audit_docvault_repositories] ON [docvault].[repositories]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'docvault.repositories',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [211] dome_audit.trg_audit_dome_audit_audit_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_audit].[trg_audit_dome_audit_audit_log] ON [dome_audit].[audit_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_audit.audit_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [212] dome_audit.trg_audit_dome_audit_audit_log_archive (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_audit].[trg_audit_dome_audit_audit_log_archive] ON [dome_audit].[audit_log_archive]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_audit.audit_log_archive',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [213] dome_core.tr_ai_communication_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_ai_communication_audit] ON [dome_core].[ai_communication]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ai_communication', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [214] dome_core.tr_automation_rule_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_automation_rule_log_audit] ON [dome_core].[automation_rule_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('automation_rule_log', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [215] dome_core.tr_automation_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_automation_rules_audit] ON [dome_core].[automation_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('automation_rules', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [216] dome_core.tr_backup_test_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_backup_test_log_audit] ON [dome_core].[backup_test_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('backup_test_log', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [217] dome_core.tr_business_impact_analysis_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_business_impact_analysis_audit] ON [dome_core].[business_impact_analysis]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('business_impact_analysis', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [218] dome_core.tr_calculation_engines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_calculation_engines_audit] ON [dome_core].[calculation_engines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('calculation_engines', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [219] dome_core.tr_continuity_plans_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_continuity_plans_audit] ON [dome_core].[continuity_plans]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('continuity_plans', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [220] dome_core.tr_daily_seals_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_daily_seals_audit] ON [dome_core].[daily_seals]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('daily_seals', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [221] dome_core.tr_decision_pipelines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_decision_pipelines_audit] ON [dome_core].[decision_pipelines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('decision_pipelines', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [222] dome_core.tr_engine_dependencies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_engine_dependencies_audit] ON [dome_core].[engine_dependencies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('engine_dependencies', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [223] dome_core.tr_engine_execution_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_engine_execution_log_audit] ON [dome_core].[engine_execution_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('engine_execution_log', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [224] dome_core.tr_escalation_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_escalation_rules_audit] ON [dome_core].[escalation_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('escalation_rules', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [225] dome_core.tr_health_status_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_health_status_audit] ON [dome_core].[health_status]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('health_status', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [226] dome_core.tr_i18n_labels_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_i18n_labels_audit] ON [dome_core].[i18n_labels]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('i18n_labels', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [227] dome_core.tr_nexus_mirror_config_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_nexus_mirror_config_audit] ON [dome_core].[nexus_mirror_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('nexus_mirror_config', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [228] dome_core.tr_nexus_mirror_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_nexus_mirror_log_audit] ON [dome_core].[nexus_mirror_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('nexus_mirror_log', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [229] dome_core.tr_notifications_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_notifications_audit] ON [dome_core].[notifications]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('notifications', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [230] dome_core.tr_pipeline_execution_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_pipeline_execution_log_audit] ON [dome_core].[pipeline_execution_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('pipeline_execution_log', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [231] dome_core.tr_quorum_approvals_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_quorum_approvals_audit] ON [dome_core].[quorum_approvals]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('quorum_approvals', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [232] dome_core.tr_quorum_requests_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_quorum_requests_audit] ON [dome_core].[quorum_requests]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('quorum_requests', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [233] dome_core.tr_resilience_tokens_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_resilience_tokens_audit] ON [dome_core].[resilience_tokens]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('resilience_tokens', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [234] dome_core.tr_scenario_results_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_scenario_results_audit] ON [dome_core].[scenario_results]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('scenario_results', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [235] dome_core.tr_schema_version_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_schema_version_audit] ON [dome_core].[schema_version]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('schema_version', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [236] dome_core.tr_shadow_component_instances_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_shadow_component_instances_audit] ON [dome_core].[shadow_component_instances]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('shadow_component_instances', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [237] dome_core.tr_shadow_stock_levels_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_shadow_stock_levels_audit] ON [dome_core].[shadow_stock_levels]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('shadow_stock_levels', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [238] dome_core.tr_shadow_work_orders_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_shadow_work_orders_audit] ON [dome_core].[shadow_work_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('shadow_work_orders', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [239] dome_core.tr_simulation_scenarios_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_simulation_scenarios_audit] ON [dome_core].[simulation_scenarios]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('simulation_scenarios', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [240] dome_core.tr_survival_journal_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_survival_journal_audit] ON [dome_core].[survival_journal]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('survival_journal', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [241] dome_core.tr_table_registry_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_core].[tr_table_registry_audit] ON [dome_core].[table_registry]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('table_registry', 'dome_core', @operation, CURRENT_USER)
    END
GO

-- [242] dome_core.trg_audit_dome_core_ai_communication (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_ai_communication] ON [dome_core].[ai_communication]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.ai_communication',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [243] dome_core.trg_audit_dome_core_automation_rule_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_automation_rule_log] ON [dome_core].[automation_rule_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.automation_rule_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [244] dome_core.trg_audit_dome_core_automation_rules (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_automation_rules] ON [dome_core].[automation_rules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.automation_rules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [245] dome_core.trg_audit_dome_core_backup_test_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_backup_test_log] ON [dome_core].[backup_test_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.backup_test_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [246] dome_core.trg_audit_dome_core_business_impact_analysis (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_business_impact_analysis] ON [dome_core].[business_impact_analysis]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.business_impact_analysis',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [247] dome_core.trg_audit_dome_core_calculation_engines (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_calculation_engines] ON [dome_core].[calculation_engines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.calculation_engines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [248] dome_core.trg_audit_dome_core_continuity_plans (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_continuity_plans] ON [dome_core].[continuity_plans]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.continuity_plans',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [249] dome_core.trg_audit_dome_core_cupula_audit_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_cupula_audit_log] ON [dome_core].[cupula_audit_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.cupula_audit_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [250] dome_core.trg_audit_dome_core_daily_seals (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_daily_seals] ON [dome_core].[daily_seals]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.daily_seals',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [251] dome_core.trg_audit_dome_core_decision_pipelines (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_decision_pipelines] ON [dome_core].[decision_pipelines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.decision_pipelines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [252] dome_core.trg_audit_dome_core_engine_dependencies (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_engine_dependencies] ON [dome_core].[engine_dependencies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.engine_dependencies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [253] dome_core.trg_audit_dome_core_engine_execution_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_engine_execution_log] ON [dome_core].[engine_execution_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.engine_execution_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [254] dome_core.trg_audit_dome_core_escalation_rules (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_escalation_rules] ON [dome_core].[escalation_rules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.escalation_rules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [255] dome_core.trg_audit_dome_core_health_status (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_health_status] ON [dome_core].[health_status]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.health_status',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [256] dome_core.trg_audit_dome_core_i18n_labels (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_i18n_labels] ON [dome_core].[i18n_labels]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.i18n_labels',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [257] dome_core.trg_audit_dome_core_nexus_mirror_config (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_nexus_mirror_config] ON [dome_core].[nexus_mirror_config]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.nexus_mirror_config',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [258] dome_core.trg_audit_dome_core_nexus_mirror_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_nexus_mirror_log] ON [dome_core].[nexus_mirror_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.nexus_mirror_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [259] dome_core.trg_audit_dome_core_notifications (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_notifications] ON [dome_core].[notifications]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.notifications',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [260] dome_core.trg_audit_dome_core_pipeline_execution_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_pipeline_execution_log] ON [dome_core].[pipeline_execution_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.pipeline_execution_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [261] dome_core.trg_audit_dome_core_quorum_approvals (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_quorum_approvals] ON [dome_core].[quorum_approvals]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.quorum_approvals',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [262] dome_core.trg_audit_dome_core_quorum_requests (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_quorum_requests] ON [dome_core].[quorum_requests]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.quorum_requests',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [263] dome_core.trg_audit_dome_core_resilience_tokens (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_resilience_tokens] ON [dome_core].[resilience_tokens]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.resilience_tokens',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [264] dome_core.trg_audit_dome_core_scenario_results (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_scenario_results] ON [dome_core].[scenario_results]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.scenario_results',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [265] dome_core.trg_audit_dome_core_schema_version (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_schema_version] ON [dome_core].[schema_version]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.schema_version',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [266] dome_core.trg_audit_dome_core_shadow_component_instances (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_shadow_component_instances] ON [dome_core].[shadow_component_instances]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.shadow_component_instances',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [267] dome_core.trg_audit_dome_core_shadow_stock_levels (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_shadow_stock_levels] ON [dome_core].[shadow_stock_levels]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.shadow_stock_levels',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [268] dome_core.trg_audit_dome_core_shadow_work_orders (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_shadow_work_orders] ON [dome_core].[shadow_work_orders]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.shadow_work_orders',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [269] dome_core.trg_audit_dome_core_simulation_scenarios (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_simulation_scenarios] ON [dome_core].[simulation_scenarios]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.simulation_scenarios',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [270] dome_core.trg_audit_dome_core_survival_journal (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_survival_journal] ON [dome_core].[survival_journal]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.survival_journal',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [271] dome_core.trg_audit_dome_core_system_state (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_system_state] ON [dome_core].[system_state]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.system_state',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [272] dome_core.trg_audit_dome_core_table_registry (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_core].[trg_audit_dome_core_table_registry] ON [dome_core].[table_registry]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_core.table_registry',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [273] dome_iam.tr_api_tokens_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_api_tokens_audit] ON [dome_iam].[api_tokens]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('api_tokens', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [274] dome_iam.tr_behavioral_profiles_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_behavioral_profiles_audit] ON [dome_iam].[behavioral_profiles]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('behavioral_profiles', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [275] dome_iam.tr_biometric_credentials_audit (TRIGGER)

CREATE OR ALTER TRIGGER [dome_iam].[tr_biometric_credentials_audit] ON dome_iam.biometric_credentials AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON
    IF EXISTS (SELECT 1 FROM inserted)
        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name, operation_date)
        SELECT 'biometric_credentials', 'dome_iam',
               CASE WHEN EXISTS (SELECT 1 FROM deleted) THEN 'UPDATE' ELSE 'INSERT' END,
               CAST(SESSION_CONTEXT(N'user_id') AS NVARCHAR(256)), GETDATE()
        FROM inserted
    IF EXISTS (SELECT 1 FROM deleted) AND NOT EXISTS (SELECT 1 FROM inserted)
        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name, operation_date)
        SELECT 'biometric_credentials', 'dome_iam', 'DELETE',
               CAST(SESSION_CONTEXT(N'user_id') AS NVARCHAR(256)), GETDATE()
        FROM deleted
END
GO

-- [276] dome_iam.tr_biometric_threshold_config_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_biometric_threshold_config_audit] ON [dome_iam].[biometric_threshold_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('biometric_threshold_config', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [277] dome_iam.tr_device_fingerprints_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_device_fingerprints_audit] ON [dome_iam].[device_fingerprints]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('device_fingerprints', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [278] dome_iam.tr_login_attempts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_login_attempts_audit] ON [dome_iam].[login_attempts]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('login_attempts', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [279] dome_iam.tr_mfa_challenge_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_mfa_challenge_log_audit] ON [dome_iam].[mfa_challenge_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('mfa_challenge_log', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [280] dome_iam.tr_mfa_enrollments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_mfa_enrollments_audit] ON [dome_iam].[mfa_enrollments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('mfa_enrollments', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [281] dome_iam.tr_permissions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_permissions_audit] ON [dome_iam].[permissions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('permissions', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [282] dome_iam.tr_rag_permission_topics_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_rag_permission_topics_audit] ON [dome_iam].[rag_permission_topics]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('rag_permission_topics', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [283] dome_iam.tr_rag_user_permissions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_rag_user_permissions_audit] ON [dome_iam].[rag_user_permissions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('rag_user_permissions', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [284] dome_iam.tr_role_templates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_role_templates_audit] ON [dome_iam].[role_templates]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('role_templates', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [285] dome_iam.tr_session_anomaly_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_session_anomaly_log_audit] ON [dome_iam].[session_anomaly_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('session_anomaly_log', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [286] dome_iam.tr_threshold_history_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_threshold_history_audit] ON [dome_iam].[threshold_history]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('threshold_history', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [287] dome_iam.tr_user_departments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_user_departments_audit] ON [dome_iam].[user_departments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('user_departments', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [288] dome_iam.tr_users_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_iam].[tr_users_audit] ON [dome_iam].[users]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('users', 'dome_iam', @operation, CURRENT_USER)
    END
GO

-- [289] dome_iam.trg_audit_dome_iam_api_tokens (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_api_tokens] ON [dome_iam].[api_tokens]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.api_tokens',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [290] dome_iam.trg_audit_dome_iam_audit_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_audit_log] ON [dome_iam].[audit_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.audit_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [291] dome_iam.trg_audit_dome_iam_behavioral_profiles (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_behavioral_profiles] ON [dome_iam].[behavioral_profiles]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.behavioral_profiles',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [292] dome_iam.trg_audit_dome_iam_biometric_credentials (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_biometric_credentials] ON [dome_iam].[biometric_credentials]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.biometric_credentials',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [293] dome_iam.trg_audit_dome_iam_biometric_threshold_config (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_biometric_threshold_config] ON [dome_iam].[biometric_threshold_config]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.biometric_threshold_config',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [294] dome_iam.trg_audit_dome_iam_cache_strategy_metadata (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_cache_strategy_metadata] ON [dome_iam].[cache_strategy_metadata]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.cache_strategy_metadata',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [295] dome_iam.trg_audit_dome_iam_company_permissions (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_company_permissions] ON [dome_iam].[company_permissions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.company_permissions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [296] dome_iam.trg_audit_dome_iam_company_roles (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_company_roles] ON [dome_iam].[company_roles]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.company_roles',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [297] dome_iam.trg_audit_dome_iam_device_fingerprints (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_device_fingerprints] ON [dome_iam].[device_fingerprints]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.device_fingerprints',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [298] dome_iam.trg_audit_dome_iam_login_attempts (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_login_attempts] ON [dome_iam].[login_attempts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.login_attempts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [299] dome_iam.trg_audit_dome_iam_mfa_challenge_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_mfa_challenge_log] ON [dome_iam].[mfa_challenge_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.mfa_challenge_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [300] dome_iam.trg_audit_dome_iam_mfa_enrollments (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_mfa_enrollments] ON [dome_iam].[mfa_enrollments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.mfa_enrollments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [301] dome_iam.trg_audit_dome_iam_permissions (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_permissions] ON [dome_iam].[permissions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.permissions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [302] dome_iam.trg_audit_dome_iam_rag_permission_topics (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_rag_permission_topics] ON [dome_iam].[rag_permission_topics]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.rag_permission_topics',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [303] dome_iam.trg_audit_dome_iam_rag_user_permissions (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_rag_user_permissions] ON [dome_iam].[rag_user_permissions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.rag_user_permissions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [304] dome_iam.trg_audit_dome_iam_role_permissions (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_role_permissions] ON [dome_iam].[role_permissions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.role_permissions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [305] dome_iam.trg_audit_dome_iam_role_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_role_templates] ON [dome_iam].[role_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.role_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [306] dome_iam.trg_audit_dome_iam_roles (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_roles] ON [dome_iam].[roles]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.roles',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [307] dome_iam.trg_audit_dome_iam_session_anomaly_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_session_anomaly_log] ON [dome_iam].[session_anomaly_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.session_anomaly_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [308] dome_iam.trg_audit_dome_iam_user_departments (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_user_departments] ON [dome_iam].[user_departments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.user_departments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [309] dome_iam.trg_audit_dome_iam_user_roles (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_user_roles] ON [dome_iam].[user_roles]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.user_roles',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [310] dome_iam.trg_audit_dome_iam_users (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_iam].[trg_audit_dome_iam_users] ON [dome_iam].[users]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_iam.users',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [311] dome_legal.tr_audit_trail_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_legal].[tr_audit_trail_audit] ON [dome_legal].[audit_trail]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('audit_trail', 'dome_legal', @operation, CURRENT_USER)
    END
GO

-- [312] dome_legal.tr_escrow_audit_trail_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_legal].[tr_escrow_audit_trail_audit] ON [dome_legal].[escrow_audit_trail]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('escrow_audit_trail', 'dome_legal', @operation, CURRENT_USER)
    END
GO

-- [313] dome_legal.tr_escrow_deposits_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_legal].[tr_escrow_deposits_audit] ON [dome_legal].[escrow_deposits]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('escrow_deposits', 'dome_legal', @operation, CURRENT_USER)
    END
GO

-- [314] dome_legal.trg_audit_dome_legal_audit_trail (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_legal].[trg_audit_dome_legal_audit_trail] ON [dome_legal].[audit_trail]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_legal.audit_trail',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [315] dome_legal.trg_audit_dome_legal_escrow_audit_trail (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_legal].[trg_audit_dome_legal_escrow_audit_trail] ON [dome_legal].[escrow_audit_trail]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_legal.escrow_audit_trail',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [316] dome_legal.trg_audit_dome_legal_escrow_deposits (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_legal].[trg_audit_dome_legal_escrow_deposits] ON [dome_legal].[escrow_deposits]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_legal.escrow_deposits',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [317] dome_sec.tr_admin_credentials_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_admin_credentials_audit] ON [dome_sec].[admin_credentials]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('admin_credentials', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [318] dome_sec.tr_aegis_alerts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_aegis_alerts_audit] ON [dome_sec].[aegis_alerts]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('aegis_alerts', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [319] dome_sec.tr_aegis_threat_patterns_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_aegis_threat_patterns_audit] ON [dome_sec].[aegis_threat_patterns]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('aegis_threat_patterns', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [320] dome_sec.tr_api_request_signatures_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_api_request_signatures_audit] ON [dome_sec].[api_request_signatures]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('api_request_signatures', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [321] dome_sec.tr_behavioral_profiles_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_behavioral_profiles_audit] ON [dome_sec].[behavioral_profiles]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('behavioral_profiles', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [322] dome_sec.tr_biometric_threshold_config_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_biometric_threshold_config_audit] ON [dome_sec].[biometric_threshold_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('biometric_threshold_config', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [323] dome_sec.tr_customer_credit_cards_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_customer_credit_cards_audit] ON [dome_sec].[customer_credit_cards]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('customer_credit_cards', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [324] dome_sec.tr_data_access_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_data_access_log_audit] ON [dome_sec].[data_access_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('data_access_log', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [325] dome_sec.tr_ddl_audit_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_ddl_audit_log_audit] ON [dome_sec].[ddl_audit_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ddl_audit_log', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [326] dome_sec.tr_ddl_maintenance_windows_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_ddl_maintenance_windows_audit] ON [dome_sec].[ddl_maintenance_windows]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ddl_maintenance_windows', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [327] dome_sec.tr_financial_transfers_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_financial_transfers_audit] ON [dome_sec].[financial_transfers]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('financial_transfers', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [328] dome_sec.tr_geofencing_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_geofencing_rules_audit] ON [dome_sec].[geofencing_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('geofencing_rules', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [329] dome_sec.tr_permission_changes_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_permission_changes_audit] ON [dome_sec].[permission_changes]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('permission_changes', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [330] dome_sec.tr_rate_limit_tracking_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_rate_limit_tracking_audit] ON [dome_sec].[rate_limit_tracking]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('rate_limit_tracking', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [331] dome_sec.tr_salary_export_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_salary_export_audit] ON [dome_sec].[salary_export]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('salary_export', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [332] dome_sec.tr_security_baselines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_security_baselines_audit] ON [dome_sec].[security_baselines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('security_baselines', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [333] dome_sec.tr_session_anomaly_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_session_anomaly_log_audit] ON [dome_sec].[session_anomaly_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('session_anomaly_log', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [334] dome_sec.tr_threat_patterns_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_threat_patterns_audit] ON [dome_sec].[threat_patterns]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('threat_patterns', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [335] dome_sec.tr_vulnerability_scans_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_sec].[tr_vulnerability_scans_audit] ON [dome_sec].[vulnerability_scans]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('vulnerability_scans', 'dome_sec', @operation, CURRENT_USER)
    END
GO

-- [336] dome_sec.trg_audit_dome_sec_admin_credentials (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_admin_credentials] ON [dome_sec].[admin_credentials]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.admin_credentials',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [337] dome_sec.trg_audit_dome_sec_aegis_alerts (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_aegis_alerts] ON [dome_sec].[aegis_alerts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.aegis_alerts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [338] dome_sec.trg_audit_dome_sec_aegis_threat_patterns (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_aegis_threat_patterns] ON [dome_sec].[aegis_threat_patterns]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.aegis_threat_patterns',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [339] dome_sec.trg_audit_dome_sec_api_request_signatures (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_api_request_signatures] ON [dome_sec].[api_request_signatures]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.api_request_signatures',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [340] dome_sec.trg_audit_dome_sec_behavioral_profiles (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_behavioral_profiles] ON [dome_sec].[behavioral_profiles]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.behavioral_profiles',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [341] dome_sec.trg_audit_dome_sec_biometric_threshold_config (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_biometric_threshold_config] ON [dome_sec].[biometric_threshold_config]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.biometric_threshold_config',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [342] dome_sec.trg_audit_dome_sec_customer_credit_cards (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_customer_credit_cards] ON [dome_sec].[customer_credit_cards]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.customer_credit_cards',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [343] dome_sec.trg_audit_dome_sec_data_access_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_data_access_log] ON [dome_sec].[data_access_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.data_access_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [344] dome_sec.trg_audit_dome_sec_ddl_audit_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_ddl_audit_log] ON [dome_sec].[ddl_audit_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.ddl_audit_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [345] dome_sec.trg_audit_dome_sec_ddl_maintenance_windows (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_ddl_maintenance_windows] ON [dome_sec].[ddl_maintenance_windows]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.ddl_maintenance_windows',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [346] dome_sec.trg_audit_dome_sec_financial_transfers (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_financial_transfers] ON [dome_sec].[financial_transfers]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.financial_transfers',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [347] dome_sec.trg_audit_dome_sec_geofencing_rules (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_geofencing_rules] ON [dome_sec].[geofencing_rules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.geofencing_rules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [348] dome_sec.trg_audit_dome_sec_permission_changes (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_permission_changes] ON [dome_sec].[permission_changes]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.permission_changes',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [349] dome_sec.trg_audit_dome_sec_rate_limit_tracking (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_rate_limit_tracking] ON [dome_sec].[rate_limit_tracking]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.rate_limit_tracking',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [350] dome_sec.trg_audit_dome_sec_salary_export (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_salary_export] ON [dome_sec].[salary_export]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.salary_export',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [351] dome_sec.trg_audit_dome_sec_security_baselines (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_security_baselines] ON [dome_sec].[security_baselines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.security_baselines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [352] dome_sec.trg_audit_dome_sec_session_anomaly_log (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_session_anomaly_log] ON [dome_sec].[session_anomaly_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.session_anomaly_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [353] dome_sec.trg_audit_dome_sec_threat_patterns (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_threat_patterns] ON [dome_sec].[threat_patterns]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.threat_patterns',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [354] dome_sec.trg_audit_dome_sec_vulnerability_scans (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_sec].[trg_audit_dome_sec_vulnerability_scans] ON [dome_sec].[vulnerability_scans]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_sec.vulnerability_scans',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [355] dome_time.tr_clock_anomalies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_time].[tr_clock_anomalies_audit] ON [dome_time].[clock_anomalies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('clock_anomalies', 'dome_time', @operation, CURRENT_USER)
    END
GO

-- [356] dome_time.tr_heartbeat_audit (TRIGGER)
CREATE OR ALTER TRIGGER [dome_time].[tr_heartbeat_audit] ON [dome_time].[heartbeat]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('heartbeat', 'dome_time', @operation, CURRENT_USER)
    END
GO

-- [357] dome_time.trg_audit_dome_time_clock_anomalies (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_time].[trg_audit_dome_time_clock_anomalies] ON [dome_time].[clock_anomalies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_time.clock_anomalies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [358] dome_time.trg_audit_dome_time_heartbeat (TRIGGER)

            CREATE OR ALTER TRIGGER [dome_time].[trg_audit_dome_time_heartbeat] ON [dome_time].[heartbeat]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'dome_time.heartbeat',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [359] engineering.tr_adjustment_diaries_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_adjustment_diaries_audit] ON [engineering].[adjustment_diaries]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'adjustment_diaries', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [360] engineering.tr_cam_executions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_cam_executions_audit] ON [engineering].[cam_executions]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'cam_executions', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [361] engineering.tr_cam_templates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_cam_templates_audit] ON [engineering].[cam_templates]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'cam_templates', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [362] engineering.tr_change_orders_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_change_orders_audit] ON [engineering].[change_orders]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'change_orders', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [363] engineering.tr_component_3d_models_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_component_3d_models_audit] ON [engineering].[component_3d_models]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_3d_models', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [364] engineering.tr_component_instances_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_component_instances_audit] ON [engineering].[component_instances]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_instances', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [365] engineering.tr_component_interchangeable_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_component_interchangeable_audit] ON [engineering].[component_interchangeable]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_interchangeable', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [366] engineering.tr_component_phase_templates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_component_phase_templates_audit] ON [engineering].[component_phase_templates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_phase_templates', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [367] engineering.tr_customers_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_customers_audit] ON [engineering].[customers]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'customers', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [368] engineering.tr_design_projects_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_design_projects_audit] ON [engineering].[design_projects]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'design_projects', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [369] engineering.tr_design_review_items_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_design_review_items_audit] ON [engineering].[design_review_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'design_review_items', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [370] engineering.tr_design_reviews_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_design_reviews_audit] ON [engineering].[design_reviews]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'design_reviews', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [371] engineering.tr_design_tasks_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_design_tasks_audit] ON [engineering].[design_tasks]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'design_tasks', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [372] engineering.tr_design_time_entries_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_design_time_entries_audit] ON [engineering].[design_time_entries]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'design_time_entries', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [373] engineering.tr_detected_features_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_detected_features_audit] ON [engineering].[detected_features]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'detected_features', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [374] engineering.tr_die_bom_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_bom_audit] ON [engineering].[die_bom]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_bom', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [375] engineering.tr_die_budgets_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_budgets_audit] ON [engineering].[die_budgets]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'die_budgets', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [376] engineering.tr_die_components_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_components_audit] ON [engineering].[die_components]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_components', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [377] engineering.tr_die_drawings_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_drawings_audit] ON [engineering].[die_drawings]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_drawings', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [378] engineering.tr_die_improvement_actions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_improvement_actions_audit] ON [engineering].[die_improvement_actions]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'die_improvement_actions', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [379] engineering.tr_die_modification_tasks_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_modification_tasks_audit] ON [engineering].[die_modification_tasks]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'die_modification_tasks', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [380] engineering.tr_die_modifications_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_modifications_audit] ON [engineering].[die_modifications]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_modifications', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [381] engineering.tr_die_production_map_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_production_map_audit] ON [engineering].[die_production_map]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_production_map', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [382] engineering.tr_die_revisions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_revisions_audit] ON [engineering].[die_revisions]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'die_revisions', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [383] engineering.tr_die_station_operations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_station_operations_audit] ON [engineering].[die_station_operations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_station_operations', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [384] engineering.tr_die_wear_counters_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_die_wear_counters_audit] ON [engineering].[die_wear_counters]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_wear_counters', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [385] engineering.tr_dies_versions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_dies_versions_audit] ON [engineering].[dies_versions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'dies_versions', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [386] engineering.tr_engineering_reviews_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_engineering_reviews_audit] ON [engineering].[engineering_reviews]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'engineering_reviews', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [387] engineering.tr_external_project_costs_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_external_project_costs_audit] ON [engineering].[external_project_costs]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'external_project_costs', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [388] engineering.tr_external_project_documents_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_external_project_documents_audit] ON [engineering].[external_project_documents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'external_project_documents', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [389] engineering.tr_external_project_milestones_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_external_project_milestones_audit] ON [engineering].[external_project_milestones]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'external_project_milestones', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [390] engineering.tr_external_projects_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_external_projects_audit] ON [engineering].[external_projects]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'external_projects', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [391] engineering.tr_feasibility_studies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_feasibility_studies_audit] ON [engineering].[feasibility_studies]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'feasibility_studies', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [392] engineering.tr_feature_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_feature_rules_audit] ON [engineering].[feature_rules]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'feature_rules', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [393] engineering.tr_geometry_analysis_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_geometry_analysis_audit] ON [engineering].[geometry_analysis]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'geometry_analysis', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [394] engineering.tr_machining_phase_estimates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_machining_phase_estimates_audit] ON [engineering].[machining_phase_estimates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machining_phase_estimates', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [395] engineering.tr_machining_template_phases_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_machining_template_phases_audit] ON [engineering].[machining_template_phases]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machining_template_phases', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [396] engineering.tr_machining_templates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_machining_templates_audit] ON [engineering].[machining_templates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machining_templates', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [397] engineering.tr_manufacturing_template_phases_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_manufacturing_template_phases_audit] ON [engineering].[manufacturing_template_phases]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'manufacturing_template_phases', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [398] engineering.tr_manufacturing_templates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_manufacturing_templates_audit] ON [engineering].[manufacturing_templates]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'manufacturing_templates', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [399] engineering.tr_material_certificates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_material_certificates_audit] ON [engineering].[material_certificates]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'material_certificates', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [400] engineering.tr_material_norms_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_material_norms_audit] ON [engineering].[material_norms]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'material_norms', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [401] engineering.tr_normalized_component_attachments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_normalized_component_attachments_audit] ON [engineering].[normalized_component_attachments]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'normalized_component_attachments', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [402] engineering.tr_normalized_components_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_normalized_components_audit] ON [engineering].[normalized_components]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'normalized_components', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [403] engineering.tr_packaging_specs_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_packaging_specs_audit] ON [engineering].[packaging_specs]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'packaging_specs', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [404] engineering.tr_part_analysis_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_part_analysis_audit] ON [engineering].[part_analysis]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'part_analysis', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [405] engineering.tr_press_lines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_press_lines_audit] ON [engineering].[press_lines]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'press_lines', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [406] engineering.tr_press_setup_recipes_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_press_setup_recipes_audit] ON [engineering].[press_setup_recipes]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'press_setup_recipes', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [407] engineering.tr_process_parameters_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_process_parameters_audit] ON [engineering].[process_parameters]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'process_parameters', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [408] engineering.tr_process_types_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_process_types_audit] ON [engineering].[process_types]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'process_types', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [409] engineering.tr_product_versions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_product_versions_audit] ON [engineering].[product_versions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'product_versions', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [410] engineering.tr_products_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_products_audit] ON [engineering].[products]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'products', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [411] engineering.tr_raw_material_lots_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_raw_material_lots_audit] ON [engineering].[raw_material_lots]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'raw_material_lots', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [412] engineering.tr_raw_materials_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_raw_materials_audit] ON [engineering].[raw_materials]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'raw_materials', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [413] engineering.tr_rejected_dies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_rejected_dies_audit] ON [engineering].[rejected_dies]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'rejected_dies', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [414] engineering.tr_simulation_results_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_simulation_results_audit] ON [engineering].[simulation_results]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'simulation_results', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [415] engineering.tr_stamping_material_library_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_stamping_material_library_audit] ON [engineering].[stamping_material_library]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'stamping_material_library', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [416] engineering.tr_strip_designs_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_strip_designs_audit] ON [engineering].[strip_designs]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'strip_designs', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [417] engineering.tr_strip_studies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_strip_studies_audit] ON [engineering].[strip_studies]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'strip_studies', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [418] engineering.tr_strip_study_results_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_strip_study_results_audit] ON [engineering].[strip_study_results]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'strip_study_results', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [419] engineering.tr_tolerance_feedback_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_tolerance_feedback_audit] ON [engineering].[tolerance_feedback]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'tolerance_feedback', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [420] engineering.tr_toollife_stats_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_toollife_stats_audit] ON [engineering].[toollife_stats]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'toollife_stats', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [421] engineering.tr_tryout_adjustments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_tryout_adjustments_audit] ON [engineering].[tryout_adjustments]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'tryout_adjustments', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [422] engineering.tr_tryout_measurements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_tryout_measurements_audit] ON [engineering].[tryout_measurements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'tryout_measurements', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [423] engineering.tr_tryout_sessions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_tryout_sessions_audit] ON [engineering].[tryout_sessions]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'tryout_sessions', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [424] engineering.tr_visi_color_standards_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_visi_color_standards_audit] ON [engineering].[visi_color_standards]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'visi_color_standards', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [425] engineering.tr_visi_sync_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_visi_sync_log_audit] ON [engineering].[visi_sync_log]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'visi_sync_log', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [426] engineering.tr_wear_model_params_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_wear_model_params_audit] ON [engineering].[wear_model_params]
            AFTER INSERT, UPDATE, DELETE
            AS BEGIN
                INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
                SELECT 'wear_model_params', 0, 'INSERT', SYSTEM_USER, 'engineering'
                WHERE EXISTS (SELECT 1 FROM inserted)
            END
GO

-- [427] engineering.tr_wire_edm_calculations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_wire_edm_calculations_audit] ON [engineering].[wire_edm_calculations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'wire_edm_calculations', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [428] engineering.tr_wire_edm_machine_speeds_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_wire_edm_machine_speeds_audit] ON [engineering].[wire_edm_machine_speeds]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'wire_edm_machine_speeds', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [429] engineering.tr_wire_edm_speed_presets_audit (TRIGGER)
CREATE OR ALTER TRIGGER [engineering].[tr_wire_edm_speed_presets_audit] ON [engineering].[wire_edm_speed_presets]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'wire_edm_speed_presets', @id, @op, SYSTEM_USER, N'engineering')
        END
GO

-- [430] engineering.trg_audit_engineering_adjustment_diaries (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_adjustment_diaries] ON [engineering].[adjustment_diaries]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.adjustment_diaries',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [431] engineering.trg_audit_engineering_cam_executions (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_cam_executions] ON [engineering].[cam_executions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.cam_executions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [432] engineering.trg_audit_engineering_cam_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_cam_templates] ON [engineering].[cam_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.cam_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [433] engineering.trg_audit_engineering_change_orders (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_change_orders] ON [engineering].[change_orders]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.change_orders',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [434] engineering.trg_audit_engineering_component_3d_models (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_component_3d_models] ON [engineering].[component_3d_models]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.component_3d_models',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [435] engineering.trg_audit_engineering_component_instances (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_component_instances] ON [engineering].[component_instances]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.component_instances',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [436] engineering.trg_audit_engineering_component_interchangeable (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_component_interchangeable] ON [engineering].[component_interchangeable]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.component_interchangeable',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [437] engineering.trg_audit_engineering_component_phase_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_component_phase_templates] ON [engineering].[component_phase_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.component_phase_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [438] engineering.trg_audit_engineering_customers (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_customers] ON [engineering].[customers]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.customers',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [439] engineering.trg_audit_engineering_design_projects (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_design_projects] ON [engineering].[design_projects]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.design_projects',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [440] engineering.trg_audit_engineering_design_review_items (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_design_review_items] ON [engineering].[design_review_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.design_review_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [441] engineering.trg_audit_engineering_design_reviews (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_design_reviews] ON [engineering].[design_reviews]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.design_reviews',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [442] engineering.trg_audit_engineering_design_tasks (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_design_tasks] ON [engineering].[design_tasks]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.design_tasks',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [443] engineering.trg_audit_engineering_design_time_entries (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_design_time_entries] ON [engineering].[design_time_entries]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.design_time_entries',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [444] engineering.trg_audit_engineering_detected_features (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_detected_features] ON [engineering].[detected_features]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.detected_features',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [445] engineering.trg_audit_engineering_die_bom (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_bom] ON [engineering].[die_bom]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_bom',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [446] engineering.trg_audit_engineering_die_budgets (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_budgets] ON [engineering].[die_budgets]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_budgets',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [447] engineering.trg_audit_engineering_die_components (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_components] ON [engineering].[die_components]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_components',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [448] engineering.trg_audit_engineering_die_drawings (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_drawings] ON [engineering].[die_drawings]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_drawings',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [449] engineering.trg_audit_engineering_die_improvement_actions (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_improvement_actions] ON [engineering].[die_improvement_actions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_improvement_actions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [450] engineering.trg_audit_engineering_die_modification_tasks (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_modification_tasks] ON [engineering].[die_modification_tasks]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_modification_tasks',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [451] engineering.trg_audit_engineering_die_modifications (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_modifications] ON [engineering].[die_modifications]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_modifications',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [452] engineering.trg_audit_engineering_die_production_map (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_production_map] ON [engineering].[die_production_map]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_production_map',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [453] engineering.trg_audit_engineering_die_revisions (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_revisions] ON [engineering].[die_revisions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_revisions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [454] engineering.trg_audit_engineering_die_station_operations (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_station_operations] ON [engineering].[die_station_operations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_station_operations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [455] engineering.trg_audit_engineering_die_wear_counters (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_die_wear_counters] ON [engineering].[die_wear_counters]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.die_wear_counters',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [456] engineering.trg_audit_engineering_dies (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_dies] ON [engineering].[dies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.dies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [457] engineering.trg_audit_engineering_dies_versions (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_dies_versions] ON [engineering].[dies_versions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.dies_versions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [458] engineering.trg_audit_engineering_engineering_reviews (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_engineering_reviews] ON [engineering].[engineering_reviews]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.engineering_reviews',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [459] engineering.trg_audit_engineering_external_project_costs (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_external_project_costs] ON [engineering].[external_project_costs]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.external_project_costs',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [460] engineering.trg_audit_engineering_external_project_documents (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_external_project_documents] ON [engineering].[external_project_documents]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.external_project_documents',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [461] engineering.trg_audit_engineering_external_project_milestones (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_external_project_milestones] ON [engineering].[external_project_milestones]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.external_project_milestones',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [462] engineering.trg_audit_engineering_external_projects (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_external_projects] ON [engineering].[external_projects]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.external_projects',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [463] engineering.trg_audit_engineering_feasibility_studies (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_feasibility_studies] ON [engineering].[feasibility_studies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.feasibility_studies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [464] engineering.trg_audit_engineering_feature_rules (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_feature_rules] ON [engineering].[feature_rules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.feature_rules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [465] engineering.trg_audit_engineering_geometry_analysis (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_geometry_analysis] ON [engineering].[geometry_analysis]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.geometry_analysis',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [466] engineering.trg_audit_engineering_machining_phase_estimates (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_machining_phase_estimates] ON [engineering].[machining_phase_estimates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.machining_phase_estimates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [467] engineering.trg_audit_engineering_machining_template_phases (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_machining_template_phases] ON [engineering].[machining_template_phases]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.machining_template_phases',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [468] engineering.trg_audit_engineering_machining_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_machining_templates] ON [engineering].[machining_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.machining_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [469] engineering.trg_audit_engineering_manufacturing_template_phases (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_manufacturing_template_phases] ON [engineering].[manufacturing_template_phases]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.manufacturing_template_phases',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [470] engineering.trg_audit_engineering_manufacturing_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_manufacturing_templates] ON [engineering].[manufacturing_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.manufacturing_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [471] engineering.trg_audit_engineering_material_certificates (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_material_certificates] ON [engineering].[material_certificates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.material_certificates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [472] engineering.trg_audit_engineering_material_norms (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_material_norms] ON [engineering].[material_norms]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.material_norms',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [473] engineering.trg_audit_engineering_normalized_component_attachments (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_normalized_component_attachments] ON [engineering].[normalized_component_attachments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.normalized_component_attachments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [474] engineering.trg_audit_engineering_normalized_components (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_normalized_components] ON [engineering].[normalized_components]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.normalized_components',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [475] engineering.trg_audit_engineering_packaging_specs (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_packaging_specs] ON [engineering].[packaging_specs]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.packaging_specs',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [476] engineering.trg_audit_engineering_part_analysis (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_part_analysis] ON [engineering].[part_analysis]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.part_analysis',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [477] engineering.trg_audit_engineering_press_lines (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_press_lines] ON [engineering].[press_lines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.press_lines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [478] engineering.trg_audit_engineering_press_setup_recipes (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_press_setup_recipes] ON [engineering].[press_setup_recipes]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.press_setup_recipes',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [479] engineering.trg_audit_engineering_process_parameters (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_process_parameters] ON [engineering].[process_parameters]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.process_parameters',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [480] engineering.trg_audit_engineering_process_types (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_process_types] ON [engineering].[process_types]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.process_types',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [481] engineering.trg_audit_engineering_product_versions (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_product_versions] ON [engineering].[product_versions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.product_versions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [482] engineering.trg_audit_engineering_products (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_products] ON [engineering].[products]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.products',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [483] engineering.trg_audit_engineering_raw_material_lots (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_raw_material_lots] ON [engineering].[raw_material_lots]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.raw_material_lots',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [484] engineering.trg_audit_engineering_raw_materials (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_raw_materials] ON [engineering].[raw_materials]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.raw_materials',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [485] engineering.trg_audit_engineering_rejected_dies (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_rejected_dies] ON [engineering].[rejected_dies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.rejected_dies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [486] engineering.trg_audit_engineering_simulation_results (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_simulation_results] ON [engineering].[simulation_results]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.simulation_results',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [487] engineering.trg_audit_engineering_stamping_material_library (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_stamping_material_library] ON [engineering].[stamping_material_library]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.stamping_material_library',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [488] engineering.trg_audit_engineering_strip_designs (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_strip_designs] ON [engineering].[strip_designs]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.strip_designs',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [489] engineering.trg_audit_engineering_strip_studies (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_strip_studies] ON [engineering].[strip_studies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.strip_studies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [490] engineering.trg_audit_engineering_strip_study_results (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_strip_study_results] ON [engineering].[strip_study_results]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.strip_study_results',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [491] engineering.trg_audit_engineering_tolerance_feedback (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_tolerance_feedback] ON [engineering].[tolerance_feedback]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.tolerance_feedback',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [492] engineering.trg_audit_engineering_toollife_stats (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_toollife_stats] ON [engineering].[toollife_stats]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.toollife_stats',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [493] engineering.trg_audit_engineering_tryout_adjustments (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_tryout_adjustments] ON [engineering].[tryout_adjustments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.tryout_adjustments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [494] engineering.trg_audit_engineering_tryout_measurements (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_tryout_measurements] ON [engineering].[tryout_measurements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.tryout_measurements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [495] engineering.trg_audit_engineering_tryout_sessions (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_tryout_sessions] ON [engineering].[tryout_sessions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.tryout_sessions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [496] engineering.trg_audit_engineering_visi_color_standards (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_visi_color_standards] ON [engineering].[visi_color_standards]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.visi_color_standards',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [497] engineering.trg_audit_engineering_visi_sync_log (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_visi_sync_log] ON [engineering].[visi_sync_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.visi_sync_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [498] engineering.trg_audit_engineering_wear_model_params (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_wear_model_params] ON [engineering].[wear_model_params]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.wear_model_params',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [499] engineering.trg_audit_engineering_wire_edm_calculations (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_wire_edm_calculations] ON [engineering].[wire_edm_calculations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.wire_edm_calculations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [500] engineering.trg_audit_engineering_wire_edm_machine_speeds (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_wire_edm_machine_speeds] ON [engineering].[wire_edm_machine_speeds]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.wire_edm_machine_speeds',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [501] engineering.trg_audit_engineering_wire_edm_speed_presets (TRIGGER)

            CREATE OR ALTER TRIGGER [engineering].[trg_audit_engineering_wire_edm_speed_presets] ON [engineering].[wire_edm_speed_presets]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'engineering.wire_edm_speed_presets',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [502] financial.trg_audit_financial_invoice_lines (TRIGGER)

            CREATE OR ALTER TRIGGER [financial].[trg_audit_financial_invoice_lines] ON [financial].[invoice_lines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'financial.invoice_lines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [503] financial.trg_audit_financial_payments (TRIGGER)

            CREATE OR ALTER TRIGGER [financial].[trg_audit_financial_payments] ON [financial].[payments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'financial.payments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [504] financial.trg_audit_financial_project_profitability (TRIGGER)

            CREATE OR ALTER TRIGGER [financial].[trg_audit_financial_project_profitability] ON [financial].[project_profitability]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'financial.project_profitability',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [505] financial.trg_audit_financial_project_risk_scenarios (TRIGGER)

            CREATE OR ALTER TRIGGER [financial].[trg_audit_financial_project_risk_scenarios] ON [financial].[project_risk_scenarios]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'financial.project_risk_scenarios',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [506] fiscal.tr_modelo_303_audit (TRIGGER)
CREATE OR ALTER TRIGGER [fiscal].[tr_modelo_303_audit] ON [fiscal].[modelo_303]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('modelo_303', 'fiscal', @operation, CURRENT_USER)
    END
GO

-- [507] fiscal.trg_audit_fiscal_modelo_303 (TRIGGER)

            CREATE OR ALTER TRIGGER [fiscal].[trg_audit_fiscal_modelo_303] ON [fiscal].[modelo_303]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'fiscal.modelo_303',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [508] integration.tr_ai_escalation_config_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_ai_escalation_config_audit] ON [integration].[ai_escalation_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ai_escalation_config', 'integration', @operation, CURRENT_USER)
    END
GO

-- [509] integration.tr_ai_escalation_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_ai_escalation_log_audit] ON [integration].[ai_escalation_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ai_escalation_log', 'integration', @operation, CURRENT_USER)
    END
GO

-- [510] integration.tr_ai_interactions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_ai_interactions_audit] ON [integration].[ai_interactions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ai_interactions', 'integration', @operation, CURRENT_USER)
    END
GO

-- [511] integration.tr_api_exposure_config_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_api_exposure_config_audit] ON [integration].[api_exposure_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('api_exposure_config', 'integration', @operation, CURRENT_USER)
    END
GO

-- [512] integration.tr_chronos_capacity_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_chronos_capacity_audit] ON [integration].[chronos_capacity]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('chronos_capacity', 'integration', @operation, CURRENT_USER)
    END
GO

-- [513] integration.tr_chronos_schedule_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_chronos_schedule_audit] ON [integration].[chronos_schedule]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('chronos_schedule', 'integration', @operation, CURRENT_USER)
    END
GO

-- [514] integration.tr_connectors_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_connectors_audit] ON [integration].[connectors]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('connectors', 'integration', @operation, CURRENT_USER)
    END
GO

-- [515] integration.tr_email_index_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_email_index_audit] ON [integration].[email_index]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('email_index', 'integration', @operation, CURRENT_USER)
    END
GO

-- [516] integration.tr_m365_email_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_m365_email_log_audit] ON [integration].[m365_email_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('m365_email_log', 'integration', @operation, CURRENT_USER)
    END
GO

-- [517] integration.tr_m365_email_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_m365_email_rules_audit] ON [integration].[m365_email_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('m365_email_rules', 'integration', @operation, CURRENT_USER)
    END
GO

-- [518] integration.tr_sage_entity_map_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_sage_entity_map_audit] ON [integration].[sage_entity_map]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sage_entity_map', 'integration', @operation, CURRENT_USER)
    END
GO

-- [519] integration.tr_sage_pending_exports_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_sage_pending_exports_audit] ON [integration].[sage_pending_exports]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sage_pending_exports', 'integration', @operation, CURRENT_USER)
    END
GO

-- [520] integration.tr_sage_sync_config_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_sage_sync_config_audit] ON [integration].[sage_sync_config]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sage_sync_config', 'integration', @operation, CURRENT_USER)
    END
GO

-- [521] integration.tr_sage_sync_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_sage_sync_log_audit] ON [integration].[sage_sync_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sage_sync_log', 'integration', @operation, CURRENT_USER)
    END
GO

-- [522] integration.tr_warehouse_movements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_warehouse_movements_audit] ON [integration].[warehouse_movements]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('warehouse_movements', 'integration', @operation, CURRENT_USER)
    END
GO

-- [523] integration.tr_warehouse_zones_audit (TRIGGER)
CREATE OR ALTER TRIGGER [integration].[tr_warehouse_zones_audit] ON [integration].[warehouse_zones]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('warehouse_zones', 'integration', @operation, CURRENT_USER)
    END
GO

-- [524] integration.trg_audit_integration_ai_escalation_config (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_ai_escalation_config] ON [integration].[ai_escalation_config]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.ai_escalation_config',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [525] integration.trg_audit_integration_ai_escalation_log (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_ai_escalation_log] ON [integration].[ai_escalation_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.ai_escalation_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [526] integration.trg_audit_integration_ai_interactions (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_ai_interactions] ON [integration].[ai_interactions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.ai_interactions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [527] integration.trg_audit_integration_api_exposure_config (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_api_exposure_config] ON [integration].[api_exposure_config]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.api_exposure_config',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [528] integration.trg_audit_integration_chronos_capacity (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_chronos_capacity] ON [integration].[chronos_capacity]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.chronos_capacity',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [529] integration.trg_audit_integration_chronos_schedule (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_chronos_schedule] ON [integration].[chronos_schedule]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.chronos_schedule',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [530] integration.trg_audit_integration_connectors (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_connectors] ON [integration].[connectors]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.connectors',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [531] integration.trg_audit_integration_email_index (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_email_index] ON [integration].[email_index]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.email_index',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [532] integration.trg_audit_integration_m365_email_log (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_m365_email_log] ON [integration].[m365_email_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.m365_email_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [533] integration.trg_audit_integration_m365_email_rules (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_m365_email_rules] ON [integration].[m365_email_rules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.m365_email_rules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [534] integration.trg_audit_integration_sage_entity_map (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_sage_entity_map] ON [integration].[sage_entity_map]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.sage_entity_map',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [535] integration.trg_audit_integration_sage_pending_exports (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_sage_pending_exports] ON [integration].[sage_pending_exports]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.sage_pending_exports',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [536] integration.trg_audit_integration_sage_sync_config (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_sage_sync_config] ON [integration].[sage_sync_config]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.sage_sync_config',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [537] integration.trg_audit_integration_sage_sync_log (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_sage_sync_log] ON [integration].[sage_sync_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.sage_sync_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [538] integration.trg_audit_integration_warehouse_movements (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_warehouse_movements] ON [integration].[warehouse_movements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.warehouse_movements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [539] integration.trg_audit_integration_warehouse_zones (TRIGGER)

            CREATE OR ALTER TRIGGER [integration].[trg_audit_integration_warehouse_zones] ON [integration].[warehouse_zones]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'integration.warehouse_zones',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [540] isa95.tr_equipment_hierarchy_audit (TRIGGER)
CREATE OR ALTER TRIGGER [isa95].[tr_equipment_hierarchy_audit] ON [isa95].[equipment_hierarchy]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('equipment_hierarchy', 'isa95', @operation, CURRENT_USER)
    END
GO

-- [541] isa95.trg_audit_isa95_equipment_hierarchy (TRIGGER)

            CREATE OR ALTER TRIGGER [isa95].[trg_audit_isa95_equipment_hierarchy] ON [isa95].[equipment_hierarchy]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'isa95.equipment_hierarchy',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [542] it.tr_tickets_audit (TRIGGER)
CREATE OR ALTER TRIGGER [it].[tr_tickets_audit] ON [it].[tickets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('tickets', 'it', @operation, CURRENT_USER)
    END
GO

-- [543] it.trg_audit_it_tickets (TRIGGER)

            CREATE OR ALTER TRIGGER [it].[trg_audit_it_tickets] ON [it].[tickets]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'it.tickets',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [544] knowledge.tr_acta_decisions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_acta_decisions_audit] ON [knowledge].[acta_decisions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('acta_decisions', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [545] knowledge.tr_entries_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_entries_audit] ON [knowledge].[entries]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('entries', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [546] knowledge.tr_entry_attachments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_entry_attachments_audit] ON [knowledge].[entry_attachments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('entry_attachments', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [547] knowledge.tr_entry_links_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_entry_links_audit] ON [knowledge].[entry_links]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('entry_links', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [548] knowledge.tr_entry_ratings_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_entry_ratings_audit] ON [knowledge].[entry_ratings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('entry_ratings', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [549] knowledge.tr_meeting_actions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_meeting_actions_audit] ON [knowledge].[meeting_actions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_actions', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [550] knowledge.tr_meeting_agenda_items_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_meeting_agenda_items_audit] ON [knowledge].[meeting_agenda_items]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_agenda_items', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [551] knowledge.tr_meeting_agreements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_meeting_agreements_audit] ON [knowledge].[meeting_agreements]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_agreements', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [552] knowledge.tr_meeting_attendees_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_meeting_attendees_audit] ON [knowledge].[meeting_attendees]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_attendees', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [553] knowledge.tr_meeting_links_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_meeting_links_audit] ON [knowledge].[meeting_links]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_links', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [554] knowledge.tr_meeting_templates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_meeting_templates_audit] ON [knowledge].[meeting_templates]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meeting_templates', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [555] knowledge.tr_meetings_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_meetings_audit] ON [knowledge].[meetings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('meetings', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [556] knowledge.tr_taxonomy_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_taxonomy_audit] ON [knowledge].[taxonomy]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('taxonomy', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [557] knowledge.tr_template_agenda_items_audit (TRIGGER)
CREATE OR ALTER TRIGGER [knowledge].[tr_template_agenda_items_audit] ON [knowledge].[template_agenda_items]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('template_agenda_items', 'knowledge', @operation, CURRENT_USER)
    END
GO

-- [558] knowledge.trg_audit_knowledge_acta_decisions (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_acta_decisions] ON [knowledge].[acta_decisions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.acta_decisions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [559] knowledge.trg_audit_knowledge_entries (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_entries] ON [knowledge].[entries]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.entries',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [560] knowledge.trg_audit_knowledge_entry_attachments (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_entry_attachments] ON [knowledge].[entry_attachments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.entry_attachments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [561] knowledge.trg_audit_knowledge_entry_links (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_entry_links] ON [knowledge].[entry_links]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.entry_links',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [562] knowledge.trg_audit_knowledge_entry_ratings (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_entry_ratings] ON [knowledge].[entry_ratings]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.entry_ratings',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [563] knowledge.trg_audit_knowledge_meeting_actions (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_meeting_actions] ON [knowledge].[meeting_actions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.meeting_actions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [564] knowledge.trg_audit_knowledge_meeting_agenda_items (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_meeting_agenda_items] ON [knowledge].[meeting_agenda_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.meeting_agenda_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [565] knowledge.trg_audit_knowledge_meeting_agreements (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_meeting_agreements] ON [knowledge].[meeting_agreements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.meeting_agreements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [566] knowledge.trg_audit_knowledge_meeting_attendees (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_meeting_attendees] ON [knowledge].[meeting_attendees]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.meeting_attendees',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [567] knowledge.trg_audit_knowledge_meeting_links (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_meeting_links] ON [knowledge].[meeting_links]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.meeting_links',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [568] knowledge.trg_audit_knowledge_meeting_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_meeting_templates] ON [knowledge].[meeting_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.meeting_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [569] knowledge.trg_audit_knowledge_meetings (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_meetings] ON [knowledge].[meetings]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.meetings',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [570] knowledge.trg_audit_knowledge_taxonomy (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_taxonomy] ON [knowledge].[taxonomy]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.taxonomy',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [571] knowledge.trg_audit_knowledge_template_agenda_items (TRIGGER)

            CREATE OR ALTER TRIGGER [knowledge].[trg_audit_knowledge_template_agenda_items] ON [knowledge].[template_agenda_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'knowledge.template_agenda_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [572] logistics.tr_container_tracking_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_container_tracking_audit] ON [logistics].[container_tracking]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('container_tracking', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [573] logistics.tr_delivery_schedules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_delivery_schedules_audit] ON [logistics].[delivery_schedules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('delivery_schedules', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [574] logistics.tr_finished_goods_inventory_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_finished_goods_inventory_audit] ON [logistics].[finished_goods_inventory]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('finished_goods_inventory', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [575] logistics.tr_packing_lists_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_packing_lists_audit] ON [logistics].[packing_lists]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('packing_lists', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [576] logistics.tr_picking_orders_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_picking_orders_audit] ON [logistics].[picking_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('picking_orders', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [577] logistics.tr_returns_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_returns_audit] ON [logistics].[returns]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('returns', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [578] logistics.tr_shipment_lines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_shipment_lines_audit] ON [logistics].[shipment_lines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('shipment_lines', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [579] logistics.tr_shipment_orders_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_shipment_orders_audit] ON [logistics].[shipment_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('shipment_orders', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [580] logistics.tr_shipments_v2_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_shipments_v2_audit] ON [logistics].[shipments_v2]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('shipments_v2', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [581] logistics.tr_stock_inventory_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_stock_inventory_audit] ON [logistics].[stock_inventory]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('stock_inventory', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [582] logistics.tr_warehouse_locations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [logistics].[tr_warehouse_locations_audit] ON [logistics].[warehouse_locations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('warehouse_locations', 'logistics', @operation, CURRENT_USER)
    END
GO

-- [583] logistics.trg_audit_logistics_container_tracking (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_container_tracking] ON [logistics].[container_tracking]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.container_tracking',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [584] logistics.trg_audit_logistics_delivery_schedules (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_delivery_schedules] ON [logistics].[delivery_schedules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.delivery_schedules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [585] logistics.trg_audit_logistics_finished_goods_inventory (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_finished_goods_inventory] ON [logistics].[finished_goods_inventory]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.finished_goods_inventory',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [586] logistics.trg_audit_logistics_packing_lists (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_packing_lists] ON [logistics].[packing_lists]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.packing_lists',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [587] logistics.trg_audit_logistics_picking_orders (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_picking_orders] ON [logistics].[picking_orders]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.picking_orders',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [588] logistics.trg_audit_logistics_returns (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_returns] ON [logistics].[returns]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.returns',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [589] logistics.trg_audit_logistics_shipment_lines (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_shipment_lines] ON [logistics].[shipment_lines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.shipment_lines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [590] logistics.trg_audit_logistics_shipment_orders (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_shipment_orders] ON [logistics].[shipment_orders]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.shipment_orders',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [591] logistics.trg_audit_logistics_shipments_v2 (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_shipments_v2] ON [logistics].[shipments_v2]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.shipments_v2',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [592] logistics.trg_audit_logistics_stock_inventory (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_stock_inventory] ON [logistics].[stock_inventory]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.stock_inventory',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [593] logistics.trg_audit_logistics_warehouse_locations (TRIGGER)

            CREATE OR ALTER TRIGGER [logistics].[trg_audit_logistics_warehouse_locations] ON [logistics].[warehouse_locations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'logistics.warehouse_locations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [594] maintenance.tr_approval_comments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_approval_comments_audit] ON [maintenance].[approval_comments]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'approval_comments', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [595] maintenance.tr_approval_proposals_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_approval_proposals_audit] ON [maintenance].[approval_proposals]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'approval_proposals', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [596] maintenance.tr_asset_condition_assessments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_asset_condition_assessments_audit] ON [maintenance].[asset_condition_assessments]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'asset_condition_assessments', ISNULL(@id, 0), @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [597] maintenance.tr_asset_register_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_asset_register_audit] ON [maintenance].[asset_register]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'asset_register', ISNULL(@id, 0), @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [598] maintenance.tr_audit_ledger_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_audit_ledger_audit] ON [maintenance].[audit_ledger]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'audit_ledger', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [599] maintenance.tr_bd_alerts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_bd_alerts_audit] ON [maintenance].[bd_alerts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'bd_alerts', ISNULL(@id, 0), @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [600] maintenance.tr_calibration_instruments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_calibration_instruments_audit] ON [maintenance].[calibration_instruments]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'calibration_instruments', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [601] maintenance.tr_cell_assignments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_cell_assignments_audit] ON [maintenance].[cell_assignments]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'cell_assignments', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [602] maintenance.tr_checklist_executions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_checklist_executions_audit] ON [maintenance].[checklist_executions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'checklist_executions', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [603] maintenance.tr_checklist_responses_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_checklist_responses_audit] ON [maintenance].[checklist_responses]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'checklist_responses', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [604] maintenance.tr_checklist_template_items_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_checklist_template_items_audit] ON [maintenance].[checklist_template_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'checklist_template_items', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [605] maintenance.tr_checklist_templates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_checklist_templates_audit] ON [maintenance].[checklist_templates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'checklist_templates', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [606] maintenance.tr_cnc_programs_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_cnc_programs_audit] ON [maintenance].[cnc_programs]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'cnc_programs', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [607] maintenance.tr_component_cannibalism_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_component_cannibalism_audit] ON [maintenance].[component_cannibalism]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_cannibalism', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [608] maintenance.tr_component_lifecycle_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_component_lifecycle_log_audit] ON [maintenance].[component_lifecycle_log]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_lifecycle_log', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [609] maintenance.tr_component_price_history_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_component_price_history_audit] ON [maintenance].[component_price_history]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'component_price_history', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [610] maintenance.tr_die_checklist_items_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_die_checklist_items_audit] ON [maintenance].[die_checklist_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'die_checklist_items', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [611] maintenance.tr_document_templates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_document_templates_audit] ON [maintenance].[document_templates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'document_templates', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [612] maintenance.tr_documents_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_documents_audit] ON [maintenance].[documents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'documents', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [613] maintenance.tr_emergency_codes_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_emergency_codes_audit] ON [maintenance].[emergency_codes]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'emergency_codes', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [614] maintenance.tr_file_submissions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_file_submissions_audit] ON [maintenance].[file_submissions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'file_submissions', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [615] maintenance.tr_him_approvals_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_him_approvals_audit] ON [maintenance].[him_approvals]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'him_approvals', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [616] maintenance.tr_him_document_versions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_him_document_versions_audit] ON [maintenance].[him_document_versions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'him_document_versions', ISNULL(@id, 0), @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [617] maintenance.tr_him_interventions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_him_interventions_audit] ON [maintenance].[him_interventions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'him_interventions', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [618] maintenance.tr_him_verifications_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_him_verifications_audit] ON [maintenance].[him_verifications]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'him_verifications', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [619] maintenance.tr_incident_rca_analysis_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_incident_rca_analysis_audit] ON [maintenance].[incident_rca_analysis]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'incident_rca_analysis', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [620] maintenance.tr_incident_rca_nodes_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_incident_rca_nodes_audit] ON [maintenance].[incident_rca_nodes]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'incident_rca_nodes', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [621] maintenance.tr_inventory_cycle_counts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_inventory_cycle_counts_audit] ON [maintenance].[inventory_cycle_counts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'inventory_cycle_counts', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [622] maintenance.tr_iot_heartbeats_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_iot_heartbeats_audit] ON [maintenance].[iot_heartbeats]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'iot_heartbeats', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [623] maintenance.tr_machine_calibrations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_machine_calibrations_audit] ON [maintenance].[machine_calibrations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machine_calibrations', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [624] maintenance.tr_machine_maintenance_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_machine_maintenance_log_audit] ON [maintenance].[machine_maintenance_log]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machine_maintenance_log', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [625] maintenance.tr_machine_oee_snapshots_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_machine_oee_snapshots_audit] ON [maintenance].[machine_oee_snapshots]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'machine_oee_snapshots', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [626] maintenance.tr_maintenance_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_maintenance_rules_audit] ON [maintenance].[maintenance_rules]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'maintenance_rules', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [627] maintenance.tr_maintenance_task_standards_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_maintenance_task_standards_audit] ON [maintenance].[maintenance_task_standards]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'maintenance_task_standards', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [628] maintenance.tr_manufacturing_orders_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_manufacturing_orders_audit] ON [maintenance].[manufacturing_orders]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'manufacturing_orders', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [629] maintenance.tr_material_traceability_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_material_traceability_audit] ON [maintenance].[material_traceability]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'material_traceability', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [630] maintenance.tr_oee_snapshots_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_oee_snapshots_audit] ON [maintenance].[oee_snapshots]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'oee_snapshots', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [631] maintenance.tr_of_component_phases_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_of_component_phases_audit] ON [maintenance].[of_component_phases]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'of_component_phases', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [632] maintenance.tr_of_components_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_of_components_audit] ON [maintenance].[of_components]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'of_components', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [633] maintenance.tr_of_incidents_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_of_incidents_audit] ON [maintenance].[of_incidents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'of_incidents', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [634] maintenance.tr_of_time_sessions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_of_time_sessions_audit] ON [maintenance].[of_time_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'of_time_sessions', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [635] maintenance.tr_phase_consumables_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_phase_consumables_audit] ON [maintenance].[phase_consumables]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'phase_consumables', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [636] maintenance.tr_phase_time_logs_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_phase_time_logs_audit] ON [maintenance].[phase_time_logs]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'phase_time_logs', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [637] maintenance.tr_predictive_alerts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_predictive_alerts_audit] ON [maintenance].[predictive_alerts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'predictive_alerts', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [638] maintenance.tr_purchase_order_drafts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_purchase_order_drafts_audit] ON [maintenance].[purchase_order_drafts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'purchase_order_drafts', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [639] maintenance.tr_quality_flags_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_quality_flags_audit] ON [maintenance].[quality_flags]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'quality_flags', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [640] maintenance.tr_sharpening_records_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_sharpening_records_audit] ON [maintenance].[sharpening_records]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'sharpening_records', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [641] maintenance.tr_spare_obsolescence_reviews_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_spare_obsolescence_reviews_audit] ON [maintenance].[spare_obsolescence_reviews]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_obsolescence_reviews', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [642] maintenance.tr_spare_part_cost_entries_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_spare_part_cost_entries_audit] ON [maintenance].[spare_part_cost_entries]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_part_cost_entries', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [643] maintenance.tr_spare_part_inventory_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_spare_part_inventory_audit] ON [maintenance].[spare_part_inventory]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_part_inventory', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [644] maintenance.tr_spare_part_locations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_spare_part_locations_audit] ON [maintenance].[spare_part_locations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_part_locations', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [645] maintenance.tr_spare_part_minimum_stock_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_spare_part_minimum_stock_audit] ON [maintenance].[spare_part_minimum_stock]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_part_minimum_stock', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [646] maintenance.tr_spare_part_movements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_spare_part_movements_audit] ON [maintenance].[spare_part_movements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spare_part_movements', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [647] maintenance.tr_stock_levels_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_stock_levels_audit] ON [maintenance].[stock_levels]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'stock_levels', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [648] maintenance.tr_stock_movements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_stock_movements_audit] ON [maintenance].[stock_movements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'stock_movements', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [649] maintenance.tr_subcontract_tracking_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_subcontract_tracking_audit] ON [maintenance].[subcontract_tracking]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'subcontract_tracking', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [650] maintenance.tr_task_queue_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_task_queue_audit] ON [maintenance].[task_queue]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'task_queue', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [651] maintenance.tr_wo_escalation_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_wo_escalation_rules_audit] ON [maintenance].[wo_escalation_rules]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'wo_escalation_rules', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [652] maintenance.tr_work_cells_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_work_cells_audit] ON [maintenance].[work_cells]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_cells', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [653] maintenance.tr_work_order_components_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_work_order_components_audit] ON [maintenance].[work_order_components]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_order_components', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [654] maintenance.tr_work_order_operation_staff_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_work_order_operation_staff_audit] ON [maintenance].[work_order_operation_staff]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_order_operation_staff', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [655] maintenance.tr_work_order_operations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_work_order_operations_audit] ON [maintenance].[work_order_operations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_order_operations', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [656] maintenance.tr_work_orders_audit (TRIGGER)
CREATE OR ALTER TRIGGER [maintenance].[tr_work_orders_audit] ON [maintenance].[work_orders]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_orders', @id, @op, SYSTEM_USER, N'maintenance')
        END
GO

-- [657] maintenance.trg_audit_maintenance_approval_comments (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_approval_comments] ON [maintenance].[approval_comments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.approval_comments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [658] maintenance.trg_audit_maintenance_approval_proposals (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_approval_proposals] ON [maintenance].[approval_proposals]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.approval_proposals',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [659] maintenance.trg_audit_maintenance_asset_condition_assessments (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_asset_condition_assessments] ON [maintenance].[asset_condition_assessments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.asset_condition_assessments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [660] maintenance.trg_audit_maintenance_asset_register (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_asset_register] ON [maintenance].[asset_register]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.asset_register',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [661] maintenance.trg_audit_maintenance_audit_ledger (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_audit_ledger] ON [maintenance].[audit_ledger]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.audit_ledger',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [662] maintenance.trg_audit_maintenance_bd_alerts (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_bd_alerts] ON [maintenance].[bd_alerts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.bd_alerts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [663] maintenance.trg_audit_maintenance_calibration_instruments (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_calibration_instruments] ON [maintenance].[calibration_instruments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.calibration_instruments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [664] maintenance.trg_audit_maintenance_cell_assignments (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_cell_assignments] ON [maintenance].[cell_assignments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.cell_assignments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [665] maintenance.trg_audit_maintenance_checklist_executions (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_checklist_executions] ON [maintenance].[checklist_executions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.checklist_executions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [666] maintenance.trg_audit_maintenance_checklist_responses (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_checklist_responses] ON [maintenance].[checklist_responses]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.checklist_responses',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [667] maintenance.trg_audit_maintenance_checklist_template_items (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_checklist_template_items] ON [maintenance].[checklist_template_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.checklist_template_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [668] maintenance.trg_audit_maintenance_checklist_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_checklist_templates] ON [maintenance].[checklist_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.checklist_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [669] maintenance.trg_audit_maintenance_cnc_programs (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_cnc_programs] ON [maintenance].[cnc_programs]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.cnc_programs',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [670] maintenance.trg_audit_maintenance_component_cannibalism (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_component_cannibalism] ON [maintenance].[component_cannibalism]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.component_cannibalism',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [671] maintenance.trg_audit_maintenance_component_lifecycle_log (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_component_lifecycle_log] ON [maintenance].[component_lifecycle_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.component_lifecycle_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [672] maintenance.trg_audit_maintenance_die_checklist_items (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_die_checklist_items] ON [maintenance].[die_checklist_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.die_checklist_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [673] maintenance.trg_audit_maintenance_document_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_document_templates] ON [maintenance].[document_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.document_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [674] maintenance.trg_audit_maintenance_documents (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_documents] ON [maintenance].[documents]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.documents',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [675] maintenance.trg_audit_maintenance_emergency_codes (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_emergency_codes] ON [maintenance].[emergency_codes]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.emergency_codes',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [676] maintenance.trg_audit_maintenance_file_submissions (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_file_submissions] ON [maintenance].[file_submissions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.file_submissions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [677] maintenance.trg_audit_maintenance_him_approvals (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_him_approvals] ON [maintenance].[him_approvals]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.him_approvals',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [678] maintenance.trg_audit_maintenance_him_document_versions (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_him_document_versions] ON [maintenance].[him_document_versions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.him_document_versions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [679] maintenance.trg_audit_maintenance_him_interventions (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_him_interventions] ON [maintenance].[him_interventions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.him_interventions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [680] maintenance.trg_audit_maintenance_him_verifications (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_him_verifications] ON [maintenance].[him_verifications]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.him_verifications',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [681] maintenance.trg_audit_maintenance_incident_rca_analysis (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_incident_rca_analysis] ON [maintenance].[incident_rca_analysis]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.incident_rca_analysis',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [682] maintenance.trg_audit_maintenance_incident_rca_nodes (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_incident_rca_nodes] ON [maintenance].[incident_rca_nodes]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.incident_rca_nodes',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [683] maintenance.trg_audit_maintenance_inventory_cycle_counts (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_inventory_cycle_counts] ON [maintenance].[inventory_cycle_counts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.inventory_cycle_counts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [684] maintenance.trg_audit_maintenance_iot_heartbeats (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_iot_heartbeats] ON [maintenance].[iot_heartbeats]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.iot_heartbeats',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [685] maintenance.trg_audit_maintenance_machine_calibrations (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_machine_calibrations] ON [maintenance].[machine_calibrations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.machine_calibrations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [686] maintenance.trg_audit_maintenance_machine_maintenance_log (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_machine_maintenance_log] ON [maintenance].[machine_maintenance_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.machine_maintenance_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [687] maintenance.trg_audit_maintenance_machine_oee_snapshots (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_machine_oee_snapshots] ON [maintenance].[machine_oee_snapshots]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.machine_oee_snapshots',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [688] maintenance.trg_audit_maintenance_maintenance_rules (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_maintenance_rules] ON [maintenance].[maintenance_rules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.maintenance_rules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [689] maintenance.trg_audit_maintenance_maintenance_schedules (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_maintenance_schedules] ON [maintenance].[maintenance_schedules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.maintenance_schedules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [690] maintenance.trg_audit_maintenance_maintenance_task_standards (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_maintenance_task_standards] ON [maintenance].[maintenance_task_standards]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.maintenance_task_standards',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [691] maintenance.trg_audit_maintenance_manufacturing_orders (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_manufacturing_orders] ON [maintenance].[manufacturing_orders]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.manufacturing_orders',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [692] maintenance.trg_audit_maintenance_material_traceability (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_material_traceability] ON [maintenance].[material_traceability]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.material_traceability',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [693] maintenance.trg_audit_maintenance_oee_snapshots (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_oee_snapshots] ON [maintenance].[oee_snapshots]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.oee_snapshots',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [694] maintenance.trg_audit_maintenance_of_component_phases (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_of_component_phases] ON [maintenance].[of_component_phases]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.of_component_phases',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [695] maintenance.trg_audit_maintenance_of_components (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_of_components] ON [maintenance].[of_components]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.of_components',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [696] maintenance.trg_audit_maintenance_of_incidents (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_of_incidents] ON [maintenance].[of_incidents]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.of_incidents',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [697] maintenance.trg_audit_maintenance_of_time_sessions (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_of_time_sessions] ON [maintenance].[of_time_sessions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.of_time_sessions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [698] maintenance.trg_audit_maintenance_phase_consumables (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_phase_consumables] ON [maintenance].[phase_consumables]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.phase_consumables',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [699] maintenance.trg_audit_maintenance_phase_time_logs (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_phase_time_logs] ON [maintenance].[phase_time_logs]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.phase_time_logs',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [700] maintenance.trg_audit_maintenance_predictive_alerts (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_predictive_alerts] ON [maintenance].[predictive_alerts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.predictive_alerts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [701] maintenance.trg_audit_maintenance_purchase_order_drafts (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_purchase_order_drafts] ON [maintenance].[purchase_order_drafts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.purchase_order_drafts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [702] maintenance.trg_audit_maintenance_quality_flags (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_quality_flags] ON [maintenance].[quality_flags]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.quality_flags',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [703] maintenance.trg_audit_maintenance_sharpening_records (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_sharpening_records] ON [maintenance].[sharpening_records]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.sharpening_records',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [704] maintenance.trg_audit_maintenance_spare_obsolescence_reviews (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_spare_obsolescence_reviews] ON [maintenance].[spare_obsolescence_reviews]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.spare_obsolescence_reviews',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [705] maintenance.trg_audit_maintenance_spare_part_cost_entries (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_spare_part_cost_entries] ON [maintenance].[spare_part_cost_entries]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.spare_part_cost_entries',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [706] maintenance.trg_audit_maintenance_spare_part_inventory (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_spare_part_inventory] ON [maintenance].[spare_part_inventory]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.spare_part_inventory',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [707] maintenance.trg_audit_maintenance_spare_part_locations (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_spare_part_locations] ON [maintenance].[spare_part_locations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.spare_part_locations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [708] maintenance.trg_audit_maintenance_spare_part_minimum_stock (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_spare_part_minimum_stock] ON [maintenance].[spare_part_minimum_stock]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.spare_part_minimum_stock',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [709] maintenance.trg_audit_maintenance_spare_part_movements (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_spare_part_movements] ON [maintenance].[spare_part_movements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.spare_part_movements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [710] maintenance.trg_audit_maintenance_stock_levels (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_stock_levels] ON [maintenance].[stock_levels]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.stock_levels',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [711] maintenance.trg_audit_maintenance_stock_movements (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_stock_movements] ON [maintenance].[stock_movements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.stock_movements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [712] maintenance.trg_audit_maintenance_subcontract_tracking (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_subcontract_tracking] ON [maintenance].[subcontract_tracking]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.subcontract_tracking',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [713] maintenance.trg_audit_maintenance_task_queue (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_task_queue] ON [maintenance].[task_queue]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.task_queue',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [714] maintenance.trg_audit_maintenance_wo_escalation_rules (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_wo_escalation_rules] ON [maintenance].[wo_escalation_rules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.wo_escalation_rules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [715] maintenance.trg_audit_maintenance_work_cells (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_work_cells] ON [maintenance].[work_cells]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.work_cells',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [716] maintenance.trg_audit_maintenance_work_order_components (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_work_order_components] ON [maintenance].[work_order_components]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.work_order_components',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [717] maintenance.trg_audit_maintenance_work_order_operation_staff (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_work_order_operation_staff] ON [maintenance].[work_order_operation_staff]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.work_order_operation_staff',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [718] maintenance.trg_audit_maintenance_work_order_operations (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_work_order_operations] ON [maintenance].[work_order_operations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.work_order_operations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [719] maintenance.trg_audit_maintenance_work_orders (TRIGGER)

            CREATE OR ALTER TRIGGER [maintenance].[trg_audit_maintenance_work_orders] ON [maintenance].[work_orders]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'maintenance.work_orders',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [720] maintenance.trg_him_interventions_immutable (TRIGGER)

-- TRIGGER 1: INMUTABILIDAD him_interventions (PROMPT 9)
CREATE OR ALTER TRIGGER [maintenance].[trg_him_interventions_immutable]
ON maintenance.him_interventions
INSTEAD OF DELETE
AS
BEGIN
    RAISERROR('ERROR: No se pueden borrar intervenciones (auditoría inmutable). Contactar DBA.', 16, 1)
    ROLLBACK TRANSACTION
END
GO

-- [721] master.tr_asset_lifecycle_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_asset_lifecycle_audit] ON [master].[asset_lifecycle]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('asset_lifecycle', 'master', @operation, CURRENT_USER)
    END
GO

-- [722] master.tr_coatings_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_coatings_audit] ON [master].[coatings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('coatings', 'master', @operation, CURRENT_USER)
    END
GO

-- [723] master.tr_component_price_history_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_component_price_history_audit] ON [master].[component_price_history]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('component_price_history', 'master', @operation, CURRENT_USER)
    END
GO

-- [724] master.tr_component_suppliers_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_component_suppliers_audit] ON [master].[component_suppliers]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('component_suppliers', 'master', @operation, CURRENT_USER)
    END
GO

-- [725] master.tr_currencies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_currencies_audit] ON [master].[currencies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('currencies', 'master', @operation, CURRENT_USER)
    END
GO

-- [726] master.tr_entity_images_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_entity_images_audit] ON [master].[entity_images]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('entity_images', 'master', @operation, CURRENT_USER)
    END
GO

-- [727] master.tr_locations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_locations_audit] ON [master].[locations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('locations', 'master', @operation, CURRENT_USER)
    END
GO

-- [728] master.tr_machine_category_fields_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_machine_category_fields_audit] ON [master].[machine_category_fields]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machine_category_fields', 'master', @operation, CURRENT_USER)
    END
GO

-- [729] master.tr_machine_cost_breakdown_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_machine_cost_breakdown_audit] ON [master].[machine_cost_breakdown]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machine_cost_breakdown', 'master', @operation, CURRENT_USER)
    END
GO

-- [730] master.tr_machine_field_values_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_machine_field_values_audit] ON [master].[machine_field_values]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machine_field_values', 'master', @operation, CURRENT_USER)
    END
GO

-- [731] master.tr_machine_phase_assignments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_machine_phase_assignments_audit] ON [master].[machine_phase_assignments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machine_phase_assignments', 'master', @operation, CURRENT_USER)
    END
GO

-- [732] master.tr_machines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_machines_audit] ON [master].[machines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('machines', 'master', @operation, CURRENT_USER)
    END
GO

-- [733] master.tr_manufacturing_phase_types_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_manufacturing_phase_types_audit] ON [master].[manufacturing_phase_types]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('manufacturing_phase_types', 'master', @operation, CURRENT_USER)
    END
GO

-- [734] master.tr_materials_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_materials_audit] ON [master].[materials]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('materials', 'master', @operation, CURRENT_USER)
    END
GO

-- [735] master.tr_mtm_standard_times_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_mtm_standard_times_audit] ON [master].[mtm_standard_times]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('mtm_standard_times', 'master', @operation, CURRENT_USER)
    END
GO

-- [736] master.tr_normalized_components_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_normalized_components_audit] ON [master].[normalized_components]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('normalized_components', 'master', @operation, CURRENT_USER)
    END
GO

-- [737] master.tr_pgo_expert_obsessions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_pgo_expert_obsessions_audit] ON [master].[pgo_expert_obsessions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('pgo_expert_obsessions', 'master', @operation, CURRENT_USER)
    END
GO

-- [738] master.tr_pgo_pillars_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_pgo_pillars_audit] ON [master].[pgo_pillars]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('pgo_pillars', 'master', @operation, CURRENT_USER)
    END
GO

-- [739] master.tr_press_adjustments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_press_adjustments_audit] ON [master].[press_adjustments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('press_adjustments', 'master', @operation, CURRENT_USER)
    END
GO

-- [740] master.tr_press_setup_profiles_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_press_setup_profiles_audit] ON [master].[press_setup_profiles]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('press_setup_profiles', 'master', @operation, CURRENT_USER)
    END
GO

-- [741] master.tr_supplier_services_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_supplier_services_audit] ON [master].[supplier_services]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_services', 'master', @operation, CURRENT_USER)
    END
GO

-- [742] master.tr_suppliers_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_suppliers_audit] ON [master].[suppliers]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('suppliers', 'master', @operation, CURRENT_USER)
    END
GO

-- [743] master.tr_units_of_measure_audit (TRIGGER)
CREATE OR ALTER TRIGGER [master].[tr_units_of_measure_audit] ON [master].[units_of_measure]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('units_of_measure', 'master', @operation, CURRENT_USER)
    END
GO

-- [744] master.trg_audit_master_asset_lifecycle (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_asset_lifecycle] ON [master].[asset_lifecycle]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.asset_lifecycle',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [745] master.trg_audit_master_coatings (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_coatings] ON [master].[coatings]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.coatings',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [746] master.trg_audit_master_component_suppliers (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_component_suppliers] ON [master].[component_suppliers]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.component_suppliers',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [747] master.trg_audit_master_currencies (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_currencies] ON [master].[currencies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.currencies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [748] master.trg_audit_master_entity_images (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_entity_images] ON [master].[entity_images]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.entity_images',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [749] master.trg_audit_master_locations (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_locations] ON [master].[locations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.locations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [750] master.trg_audit_master_machine_category_fields (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_machine_category_fields] ON [master].[machine_category_fields]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.machine_category_fields',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [751] master.trg_audit_master_machine_cost_breakdown (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_machine_cost_breakdown] ON [master].[machine_cost_breakdown]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.machine_cost_breakdown',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [752] master.trg_audit_master_machine_field_values (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_machine_field_values] ON [master].[machine_field_values]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.machine_field_values',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [753] master.trg_audit_master_machine_phase_assignments (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_machine_phase_assignments] ON [master].[machine_phase_assignments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.machine_phase_assignments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [754] master.trg_audit_master_machines (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_machines] ON [master].[machines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.machines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [755] master.trg_audit_master_manufacturing_phase_types (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_manufacturing_phase_types] ON [master].[manufacturing_phase_types]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.manufacturing_phase_types',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [756] master.trg_audit_master_materials (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_materials] ON [master].[materials]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.materials',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [757] master.trg_audit_master_mtm_standard_times (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_mtm_standard_times] ON [master].[mtm_standard_times]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.mtm_standard_times',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [758] master.trg_audit_master_normalized_components (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_normalized_components] ON [master].[normalized_components]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.normalized_components',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [759] master.trg_audit_master_pgo_expert_obsessions (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_pgo_expert_obsessions] ON [master].[pgo_expert_obsessions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.pgo_expert_obsessions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [760] master.trg_audit_master_pgo_pillars (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_pgo_pillars] ON [master].[pgo_pillars]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.pgo_pillars',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [761] master.trg_audit_master_press_adjustments (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_press_adjustments] ON [master].[press_adjustments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.press_adjustments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [762] master.trg_audit_master_press_setup_profiles (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_press_setup_profiles] ON [master].[press_setup_profiles]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.press_setup_profiles',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [763] master.trg_audit_master_supplier_services (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_supplier_services] ON [master].[supplier_services]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.supplier_services',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [764] master.trg_audit_master_suppliers (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_suppliers] ON [master].[suppliers]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.suppliers',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [765] master.trg_audit_master_units_of_measure (TRIGGER)

            CREATE OR ALTER TRIGGER [master].[trg_audit_master_units_of_measure] ON [master].[units_of_measure]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'master.units_of_measure',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [766] migration.tr_audit_migration_renumbering_audit (TRIGGER)
CREATE OR ALTER TRIGGER [migration].[tr_audit_migration_renumbering_audit] ON [migration].[audit_migration_renumbering]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('audit_migration_renumbering', 'migration', @operation, CURRENT_USER)
    END
GO

-- [767] migration.tr_flyway_migration_mapping_audit (TRIGGER)
CREATE OR ALTER TRIGGER [migration].[tr_flyway_migration_mapping_audit] ON [migration].[flyway_migration_mapping]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('flyway_migration_mapping', 'migration', @operation, CURRENT_USER)
    END
GO

-- [768] migration.tr_rollback_commands_audit (TRIGGER)
CREATE OR ALTER TRIGGER [migration].[tr_rollback_commands_audit] ON [migration].[rollback_commands]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('rollback_commands', 'migration', @operation, CURRENT_USER)
    END
GO

-- [769] migration.trg_audit_migration_audit_migration_renumbering (TRIGGER)

            CREATE OR ALTER TRIGGER [migration].[trg_audit_migration_audit_migration_renumbering] ON [migration].[audit_migration_renumbering]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'migration.audit_migration_renumbering',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [770] migration.trg_audit_migration_flyway_migration_mapping (TRIGGER)

            CREATE OR ALTER TRIGGER [migration].[trg_audit_migration_flyway_migration_mapping] ON [migration].[flyway_migration_mapping]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'migration.flyway_migration_mapping',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [771] migration.trg_audit_migration_rollback_commands (TRIGGER)

            CREATE OR ALTER TRIGGER [migration].[trg_audit_migration_rollback_commands] ON [migration].[rollback_commands]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'migration.rollback_commands',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [772] nexus.tr_ai_training_datasets_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_ai_training_datasets_audit] ON [nexus].[ai_training_datasets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('ai_training_datasets', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [773] nexus.tr_archive_policies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_archive_policies_audit] ON [nexus].[archive_policies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('archive_policies', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [774] nexus.tr_box_data_channels_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_box_data_channels_audit] ON [nexus].[box_data_channels]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('box_data_channels', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [775] nexus.tr_boxes_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_boxes_audit] ON [nexus].[boxes]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('boxes', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [776] nexus.tr_change_log_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_change_log_audit] ON [nexus].[change_log]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('change_log', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [777] nexus.tr_cost_imputations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_cost_imputations_audit] ON [nexus].[cost_imputations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('cost_imputations', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [778] nexus.tr_dead_letter_queue_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_dead_letter_queue_audit] ON [nexus].[dead_letter_queue]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('dead_letter_queue', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [779] nexus.tr_department_relations_history_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_department_relations_history_audit] ON [nexus].[department_relations_history]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('department_relations_history', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [780] nexus.tr_digital_asset_lifecycle_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_digital_asset_lifecycle_audit] ON [nexus].[digital_asset_lifecycle]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('digital_asset_lifecycle', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [781] nexus.tr_digital_thread_links_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_digital_thread_links_audit] ON [nexus].[digital_thread_links]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('digital_thread_links', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [782] nexus.tr_escalation_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_escalation_rules_audit] ON [nexus].[escalation_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('escalation_rules', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [783] nexus.tr_event_bus_archive_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_event_bus_archive_audit] ON [nexus].[event_bus_archive]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('event_bus_archive', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [784] nexus.tr_event_bus_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_event_bus_audit] ON [nexus].[event_bus]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('event_bus', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [785] nexus.tr_inbox_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_inbox_audit] ON [nexus].[inbox]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('inbox', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [786] nexus.tr_internal_service_orders_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_internal_service_orders_audit] ON [nexus].[internal_service_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('internal_service_orders', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [787] nexus.tr_object_index_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_object_index_audit] ON [nexus].[object_index]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('object_index', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [788] nexus.tr_sidebar_items_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_sidebar_items_audit] ON [nexus].[sidebar_items]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sidebar_items', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [789] nexus.tr_workflow_approvals_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_workflow_approvals_audit] ON [nexus].[workflow_approvals]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('workflow_approvals', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [790] nexus.tr_workflow_instances_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_workflow_instances_audit] ON [nexus].[workflow_instances]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('workflow_instances', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [791] nexus.tr_workflow_steps_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_workflow_steps_audit] ON [nexus].[workflow_steps]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('workflow_steps', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [792] nexus.tr_workflow_templates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [nexus].[tr_workflow_templates_audit] ON [nexus].[workflow_templates]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('workflow_templates', 'nexus', @operation, CURRENT_USER)
    END
GO

-- [793] nexus.trg_audit_nexus_ai_training_datasets (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_ai_training_datasets] ON [nexus].[ai_training_datasets]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.ai_training_datasets',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [794] nexus.trg_audit_nexus_archive_policies (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_archive_policies] ON [nexus].[archive_policies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.archive_policies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [795] nexus.trg_audit_nexus_box_data_channels (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_box_data_channels] ON [nexus].[box_data_channels]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.box_data_channels',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [796] nexus.trg_audit_nexus_boxes (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_boxes] ON [nexus].[boxes]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.boxes',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [797] nexus.trg_audit_nexus_change_log (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_change_log] ON [nexus].[change_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.change_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [798] nexus.trg_audit_nexus_cost_imputations (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_cost_imputations] ON [nexus].[cost_imputations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.cost_imputations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [799] nexus.trg_audit_nexus_dead_letter_queue (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_dead_letter_queue] ON [nexus].[dead_letter_queue]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.dead_letter_queue',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [800] nexus.trg_audit_nexus_digital_asset_lifecycle (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_digital_asset_lifecycle] ON [nexus].[digital_asset_lifecycle]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.digital_asset_lifecycle',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [801] nexus.trg_audit_nexus_digital_thread_links (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_digital_thread_links] ON [nexus].[digital_thread_links]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.digital_thread_links',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [802] nexus.trg_audit_nexus_escalation_rules (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_escalation_rules] ON [nexus].[escalation_rules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.escalation_rules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [803] nexus.trg_audit_nexus_event_bus (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_event_bus] ON [nexus].[event_bus]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.event_bus',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [804] nexus.trg_audit_nexus_event_bus_archive (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_event_bus_archive] ON [nexus].[event_bus_archive]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.event_bus_archive',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [805] nexus.trg_audit_nexus_i18n_overrides (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_i18n_overrides] ON [nexus].[i18n_overrides]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.i18n_overrides',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [806] nexus.trg_audit_nexus_inbox (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_inbox] ON [nexus].[inbox]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.inbox',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [807] nexus.trg_audit_nexus_internal_service_orders (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_internal_service_orders] ON [nexus].[internal_service_orders]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.internal_service_orders',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [808] nexus.trg_audit_nexus_object_index (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_object_index] ON [nexus].[object_index]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.object_index',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [809] nexus.trg_audit_nexus_sidebar_items (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_sidebar_items] ON [nexus].[sidebar_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.sidebar_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [810] nexus.trg_audit_nexus_workflow_approvals (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_workflow_approvals] ON [nexus].[workflow_approvals]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.workflow_approvals',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [811] nexus.trg_audit_nexus_workflow_instances (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_workflow_instances] ON [nexus].[workflow_instances]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.workflow_instances',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [812] nexus.trg_audit_nexus_workflow_steps (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_workflow_steps] ON [nexus].[workflow_steps]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.workflow_steps',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [813] nexus.trg_audit_nexus_workflow_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [nexus].[trg_audit_nexus_workflow_templates] ON [nexus].[workflow_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'nexus.workflow_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [814] procurement.tr_contract_price_list_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_contract_price_list_audit] ON [procurement].[contract_price_list]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('contract_price_list', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [815] procurement.tr_framework_contracts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_framework_contracts_audit] ON [procurement].[framework_contracts]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('framework_contracts', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [816] procurement.tr_goods_receipt_lines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_goods_receipt_lines_audit] ON [procurement].[goods_receipt_lines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('goods_receipt_lines', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [817] procurement.tr_goods_receipts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_goods_receipts_audit] ON [procurement].[goods_receipts]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('goods_receipts', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [818] procurement.tr_material_substitutions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_material_substitutions_audit] ON [procurement].[material_substitutions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('material_substitutions', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [819] procurement.tr_price_revision_formulas_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_price_revision_formulas_audit] ON [procurement].[price_revision_formulas]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('price_revision_formulas', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [820] procurement.tr_purchase_order_lines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_purchase_order_lines_audit] ON [procurement].[purchase_order_lines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('purchase_order_lines', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [821] procurement.tr_purchase_orders_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_purchase_orders_audit] ON [procurement].[purchase_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('purchase_orders', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [822] procurement.tr_purchase_requisitions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_purchase_requisitions_audit] ON [procurement].[purchase_requisitions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('purchase_requisitions', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [823] procurement.tr_requisition_lines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_requisition_lines_audit] ON [procurement].[requisition_lines]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('requisition_lines', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [824] procurement.tr_subcontract_certificates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_subcontract_certificates_audit] ON [procurement].[subcontract_certificates]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('subcontract_certificates', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [825] procurement.tr_subcontract_orders_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_subcontract_orders_audit] ON [procurement].[subcontract_orders]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('subcontract_orders', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [826] procurement.tr_subcontract_shipments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_subcontract_shipments_audit] ON [procurement].[subcontract_shipments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('subcontract_shipments', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [827] procurement.tr_supplier_incidents_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_supplier_incidents_audit] ON [procurement].[supplier_incidents]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_incidents', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [828] procurement.tr_supplier_ratings_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_supplier_ratings_audit] ON [procurement].[supplier_ratings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_ratings', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [829] procurement.tr_vendor_references_audit (TRIGGER)
CREATE OR ALTER TRIGGER [procurement].[tr_vendor_references_audit] ON [procurement].[vendor_references]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('vendor_references', 'procurement', @operation, CURRENT_USER)
    END
GO

-- [830] procurement.trg_audit_procurement_contract_price_list (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_contract_price_list] ON [procurement].[contract_price_list]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.contract_price_list',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [831] procurement.trg_audit_procurement_framework_contracts (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_framework_contracts] ON [procurement].[framework_contracts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.framework_contracts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [832] procurement.trg_audit_procurement_goods_receipt_lines (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_goods_receipt_lines] ON [procurement].[goods_receipt_lines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.goods_receipt_lines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [833] procurement.trg_audit_procurement_goods_receipts (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_goods_receipts] ON [procurement].[goods_receipts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.goods_receipts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [834] procurement.trg_audit_procurement_material_substitutions (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_material_substitutions] ON [procurement].[material_substitutions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.material_substitutions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [835] procurement.trg_audit_procurement_price_revision_formulas (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_price_revision_formulas] ON [procurement].[price_revision_formulas]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.price_revision_formulas',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [836] procurement.trg_audit_procurement_purchase_order_lines (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_purchase_order_lines] ON [procurement].[purchase_order_lines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.purchase_order_lines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [837] procurement.trg_audit_procurement_purchase_orders (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_purchase_orders] ON [procurement].[purchase_orders]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.purchase_orders',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [838] procurement.trg_audit_procurement_purchase_requisitions (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_purchase_requisitions] ON [procurement].[purchase_requisitions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.purchase_requisitions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [839] procurement.trg_audit_procurement_requisition_lines (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_requisition_lines] ON [procurement].[requisition_lines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.requisition_lines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [840] procurement.trg_audit_procurement_subcontract_certificates (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_subcontract_certificates] ON [procurement].[subcontract_certificates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.subcontract_certificates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [841] procurement.trg_audit_procurement_subcontract_orders (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_subcontract_orders] ON [procurement].[subcontract_orders]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.subcontract_orders',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [842] procurement.trg_audit_procurement_subcontract_shipments (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_subcontract_shipments] ON [procurement].[subcontract_shipments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.subcontract_shipments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [843] procurement.trg_audit_procurement_supplier_incidents (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_supplier_incidents] ON [procurement].[supplier_incidents]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.supplier_incidents',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [844] procurement.trg_audit_procurement_supplier_ratings (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_supplier_ratings] ON [procurement].[supplier_ratings]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.supplier_ratings',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [845] procurement.trg_audit_procurement_vendor_references (TRIGGER)

            CREATE OR ALTER TRIGGER [procurement].[trg_audit_procurement_vendor_references] ON [procurement].[vendor_references]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'procurement.vendor_references',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [846] production.tr_auto_header_config_audit (TRIGGER)
CREATE OR ALTER TRIGGER [production].[tr_auto_header_config_audit] ON [production].[auto_header_config]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'auto_header_config', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [847] production.tr_downtime_events_audit (TRIGGER)
CREATE OR ALTER TRIGGER [production].[tr_downtime_events_audit] ON [production].[downtime_events]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'downtime_events', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [848] production.tr_incident_quick_report_audit (TRIGGER)
CREATE OR ALTER TRIGGER [production].[tr_incident_quick_report_audit] ON [production].[incident_quick_report]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'incident_quick_report', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [849] production.tr_operator_capacity_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [production].[tr_operator_capacity_rules_audit] ON [production].[operator_capacity_rules]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'operator_capacity_rules', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [850] production.tr_operator_machine_sessions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [production].[tr_operator_machine_sessions_audit] ON [production].[operator_machine_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'operator_machine_sessions', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [851] production.tr_three_button_sessions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [production].[tr_three_button_sessions_audit] ON [production].[three_button_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'three_button_sessions', @id, @op, SYSTEM_USER, N'production')
        END
GO

-- [852] production.trg_audit_production_auto_header_config (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_auto_header_config] ON [production].[auto_header_config]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.auto_header_config',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [853] production.trg_audit_production_demand_forecasts (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_demand_forecasts] ON [production].[demand_forecasts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.demand_forecasts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [854] production.trg_audit_production_downtime_events (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_downtime_events] ON [production].[downtime_events]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.downtime_events',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [855] production.trg_audit_production_incident_quick_report (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_incident_quick_report] ON [production].[incident_quick_report]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.incident_quick_report',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [856] production.trg_audit_production_material_scan_validations (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_material_scan_validations] ON [production].[material_scan_validations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.material_scan_validations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [857] production.trg_audit_production_micro_stops (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_micro_stops] ON [production].[micro_stops]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.micro_stops',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [858] production.trg_audit_production_operator_capacity_rules (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_operator_capacity_rules] ON [production].[operator_capacity_rules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.operator_capacity_rules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [859] production.trg_audit_production_operator_instructions (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_operator_instructions] ON [production].[operator_instructions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.operator_instructions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [860] production.trg_audit_production_operator_machine_sessions (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_operator_machine_sessions] ON [production].[operator_machine_sessions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.operator_machine_sessions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [861] production.trg_audit_production_operator_movement_log (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_operator_movement_log] ON [production].[operator_movement_log]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.operator_movement_log',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [862] production.trg_audit_production_production_orders (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_production_orders] ON [production].[production_orders]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.production_orders',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [863] production.trg_audit_production_production_runs (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_production_runs] ON [production].[production_runs]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.production_runs',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [864] production.trg_audit_production_shift_handover_notes (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_shift_handover_notes] ON [production].[shift_handover_notes]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.shift_handover_notes',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [865] production.trg_audit_production_shifts (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_shifts] ON [production].[shifts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.shifts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [866] production.trg_audit_production_smed_changeovers (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_smed_changeovers] ON [production].[smed_changeovers]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.smed_changeovers',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [867] production.trg_audit_production_smed_tasks (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_smed_tasks] ON [production].[smed_tasks]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.smed_tasks',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [868] production.trg_audit_production_smed_template_steps (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_smed_template_steps] ON [production].[smed_template_steps]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.smed_template_steps',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [869] production.trg_audit_production_smed_templates (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_smed_templates] ON [production].[smed_templates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.smed_templates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [870] production.trg_audit_production_three_button_sessions (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_three_button_sessions] ON [production].[three_button_sessions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.three_button_sessions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [871] production.trg_audit_production_time_entries (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_time_entries] ON [production].[time_entries]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.time_entries',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [872] production.trg_audit_production_workcenters (TRIGGER)

            CREATE OR ALTER TRIGGER [production].[trg_audit_production_workcenters] ON [production].[workcenters]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'production.workcenters',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [873] quality.tr_amfe_documents_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_amfe_documents_audit] ON [quality].[amfe_documents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'amfe_documents', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [874] quality.tr_amfe_lines_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_amfe_lines_audit] ON [quality].[amfe_lines]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'amfe_lines', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [875] quality.tr_aql_inspections_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_aql_inspections_audit] ON [quality].[aql_inspections]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'aql_inspections', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [876] quality.tr_certificates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_certificates_audit] ON [quality].[certificates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'certificates', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [877] quality.tr_cmm_feature_mapping_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_cmm_feature_mapping_audit] ON [quality].[cmm_feature_mapping]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'cmm_feature_mapping', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [878] quality.tr_containment_actions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_containment_actions_audit] ON [quality].[containment_actions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'containment_actions', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [879] quality.tr_control_plan_characteristics_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_control_plan_characteristics_audit] ON [quality].[control_plan_characteristics]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'control_plan_characteristics', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [880] quality.tr_control_plans_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_control_plans_audit] ON [quality].[control_plans]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'control_plans', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [881] quality.tr_corrective_actions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_corrective_actions_audit] ON [quality].[corrective_actions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 capa_id FROM inserted UNION ALL SELECT TOP 1 capa_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'corrective_actions', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [882] quality.tr_critical_characteristics_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_critical_characteristics_audit] ON [quality].[critical_characteristics]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'critical_characteristics', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [883] quality.tr_customer_claims_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_customer_claims_audit] ON [quality].[customer_claims]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'customer_claims', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [884] quality.tr_customer_satisfaction_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_customer_satisfaction_audit] ON [quality].[customer_satisfaction]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'customer_satisfaction', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [885] quality.tr_dimensional_measurements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_dimensional_measurements_audit] ON [quality].[dimensional_measurements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'dimensional_measurements', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [886] quality.tr_document_chain_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_document_chain_audit] ON [quality].[document_chain]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'document_chain', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [887] quality.tr_eight_d_workflow_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_eight_d_workflow_audit] ON [quality].[eight_d_workflow]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'eight_d_workflow', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [888] quality.tr_gate_definitions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_gate_definitions_audit] ON [quality].[gate_definitions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'gate_definitions', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [889] quality.tr_homologation_checklists_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_homologation_checklists_audit] ON [quality].[homologation_checklists]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'homologation_checklists', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [890] quality.tr_homologation_items_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_homologation_items_audit] ON [quality].[homologation_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'homologation_items', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [891] quality.tr_homologation_template_items_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_homologation_template_items_audit] ON [quality].[homologation_template_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'homologation_template_items', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [892] quality.tr_incoming_parameters_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_incoming_parameters_audit] ON [quality].[incoming_parameters]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'incoming_parameters', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [893] quality.tr_lab_accreditations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_lab_accreditations_audit] ON [quality].[lab_accreditations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'lab_accreditations', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [894] quality.tr_lab_test_methods_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_lab_test_methods_audit] ON [quality].[lab_test_methods]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'lab_test_methods', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [895] quality.tr_msa_studies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_msa_studies_audit] ON [quality].[msa_studies]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'msa_studies', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [896] quality.tr_non_conformances_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_non_conformances_audit] ON [quality].[non_conformances]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'non_conformances', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [897] quality.tr_non_conformities_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_non_conformities_audit] ON [quality].[non_conformities]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'non_conformities', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [898] quality.tr_ppap_elements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_ppap_elements_audit] ON [quality].[ppap_elements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'ppap_elements', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [899] quality.tr_ppap_spc_evidence_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_ppap_spc_evidence_audit] ON [quality].[ppap_spc_evidence]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'ppap_spc_evidence', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [900] quality.tr_ppap_submissions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_ppap_submissions_audit] ON [quality].[ppap_submissions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'ppap_submissions', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [901] quality.tr_problem_reports_8d_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_problem_reports_8d_audit] ON [quality].[problem_reports_8d]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 report_id FROM inserted UNION ALL SELECT TOP 1 report_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'problem_reports_8d', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [902] quality.tr_quality_gates_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_quality_gates_audit] ON [quality].[quality_gates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'quality_gates', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [903] quality.tr_spc_capability_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_spc_capability_audit] ON [quality].[spc_capability]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 capability_id FROM inserted UNION ALL SELECT TOP 1 capability_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spc_capability', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [904] quality.tr_spc_charts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_spc_charts_audit] ON [quality].[spc_charts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 chart_id FROM inserted UNION ALL SELECT TOP 1 chart_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spc_charts', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [905] quality.tr_spc_measurements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_spc_measurements_audit] ON [quality].[spc_measurements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spc_measurements', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [906] quality.tr_spc_readings_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_spc_readings_audit] ON [quality].[spc_readings]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 reading_id FROM inserted UNION ALL SELECT TOP 1 reading_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'spc_readings', ISNULL(@id, 0), @op, SYSTEM_USER, N'quality')
        END
GO

-- [907] quality.tr_vda65_audit_items_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_vda65_audit_items_audit] ON [quality].[vda65_audit_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'vda65_audit_items', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [908] quality.tr_vision_inspections_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_vision_inspections_audit] ON [quality].[vision_inspections]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'vision_inspections', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [909] quality.tr_vision_measurement_points_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_vision_measurement_points_audit] ON [quality].[vision_measurement_points]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'vision_measurement_points', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [910] quality.tr_vision_stations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [quality].[tr_vision_stations_audit] ON [quality].[vision_stations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'vision_stations', @id, @op, SYSTEM_USER, N'quality')
        END
GO

-- [911] quality.trg_audit_quality_amfe_documents (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_amfe_documents] ON [quality].[amfe_documents]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.amfe_documents',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [912] quality.trg_audit_quality_amfe_lines (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_amfe_lines] ON [quality].[amfe_lines]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.amfe_lines',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [913] quality.trg_audit_quality_aql_inspections (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_aql_inspections] ON [quality].[aql_inspections]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.aql_inspections',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [914] quality.trg_audit_quality_capability_studies (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_capability_studies] ON [quality].[capability_studies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.capability_studies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [915] quality.trg_audit_quality_certificates (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_certificates] ON [quality].[certificates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.certificates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [916] quality.trg_audit_quality_cmm_feature_mapping (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_cmm_feature_mapping] ON [quality].[cmm_feature_mapping]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.cmm_feature_mapping',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [917] quality.trg_audit_quality_containment_actions (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_containment_actions] ON [quality].[containment_actions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.containment_actions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [918] quality.trg_audit_quality_control_measurements (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_control_measurements] ON [quality].[control_measurements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.control_measurements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [919] quality.trg_audit_quality_control_plan_characteristics (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_control_plan_characteristics] ON [quality].[control_plan_characteristics]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.control_plan_characteristics',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [920] quality.trg_audit_quality_control_plan_headers (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_control_plan_headers] ON [quality].[control_plan_headers]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.control_plan_headers',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [921] quality.trg_audit_quality_control_plan_items (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_control_plan_items] ON [quality].[control_plan_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.control_plan_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [922] quality.trg_audit_quality_control_plans (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_control_plans] ON [quality].[control_plans]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.control_plans',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [923] quality.trg_audit_quality_corrective_actions (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_corrective_actions] ON [quality].[corrective_actions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.corrective_actions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [924] quality.trg_audit_quality_critical_characteristics (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_critical_characteristics] ON [quality].[critical_characteristics]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.critical_characteristics',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [925] quality.trg_audit_quality_customer_claims (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_customer_claims] ON [quality].[customer_claims]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.customer_claims',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [926] quality.trg_audit_quality_customer_satisfaction (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_customer_satisfaction] ON [quality].[customer_satisfaction]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.customer_satisfaction',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [927] quality.trg_audit_quality_customer_specific_requirements (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_customer_specific_requirements] ON [quality].[customer_specific_requirements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.customer_specific_requirements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [928] quality.trg_audit_quality_die_quality_incidents (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_die_quality_incidents] ON [quality].[die_quality_incidents]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.die_quality_incidents',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [929] quality.trg_audit_quality_dimensional_measurements (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_dimensional_measurements] ON [quality].[dimensional_measurements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.dimensional_measurements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [930] quality.trg_audit_quality_dimensional_reports (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_dimensional_reports] ON [quality].[dimensional_reports]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.dimensional_reports',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [931] quality.trg_audit_quality_document_chain (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_document_chain] ON [quality].[document_chain]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.document_chain',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [932] quality.trg_audit_quality_document_type_definitions (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_document_type_definitions] ON [quality].[document_type_definitions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.document_type_definitions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [933] quality.trg_audit_quality_eight_d_workflow (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_eight_d_workflow] ON [quality].[eight_d_workflow]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.eight_d_workflow',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [934] quality.trg_audit_quality_fmea_headers (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_fmea_headers] ON [quality].[fmea_headers]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.fmea_headers',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [935] quality.trg_audit_quality_fmea_items (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_fmea_items] ON [quality].[fmea_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.fmea_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [936] quality.trg_audit_quality_gate_definitions (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_gate_definitions] ON [quality].[gate_definitions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.gate_definitions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [937] quality.trg_audit_quality_homologation_checklists (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_homologation_checklists] ON [quality].[homologation_checklists]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.homologation_checklists',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [938] quality.trg_audit_quality_homologation_items (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_homologation_items] ON [quality].[homologation_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.homologation_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [939] quality.trg_audit_quality_homologation_template_items (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_homologation_template_items] ON [quality].[homologation_template_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.homologation_template_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [940] quality.trg_audit_quality_incoming_inspections (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_incoming_inspections] ON [quality].[incoming_inspections]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.incoming_inspections',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [941] quality.trg_audit_quality_incoming_parameters (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_incoming_parameters] ON [quality].[incoming_parameters]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.incoming_parameters',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [942] quality.trg_audit_quality_lab_accreditations (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_lab_accreditations] ON [quality].[lab_accreditations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.lab_accreditations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [943] quality.trg_audit_quality_lab_test_methods (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_lab_test_methods] ON [quality].[lab_test_methods]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.lab_test_methods',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [944] quality.trg_audit_quality_lot_certificates (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_lot_certificates] ON [quality].[lot_certificates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.lot_certificates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [945] quality.trg_audit_quality_msa_studies (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_msa_studies] ON [quality].[msa_studies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.msa_studies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [946] quality.trg_audit_quality_non_conformances (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_non_conformances] ON [quality].[non_conformances]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.non_conformances',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [947] quality.trg_audit_quality_non_conformities (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_non_conformities] ON [quality].[non_conformities]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.non_conformities',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [948] quality.trg_audit_quality_ppap_elements (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_ppap_elements] ON [quality].[ppap_elements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.ppap_elements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [949] quality.trg_audit_quality_ppap_spc_evidence (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_ppap_spc_evidence] ON [quality].[ppap_spc_evidence]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.ppap_spc_evidence',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [950] quality.trg_audit_quality_ppap_submissions (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_ppap_submissions] ON [quality].[ppap_submissions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.ppap_submissions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [951] quality.trg_audit_quality_problem_reports_8d (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_problem_reports_8d] ON [quality].[problem_reports_8d]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.problem_reports_8d',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [952] quality.trg_audit_quality_production_registers (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_production_registers] ON [quality].[production_registers]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.production_registers',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [953] quality.trg_audit_quality_quality_gates (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_quality_gates] ON [quality].[quality_gates]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.quality_gates',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [954] quality.trg_audit_quality_spc_capability (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_spc_capability] ON [quality].[spc_capability]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.spc_capability',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [955] quality.trg_audit_quality_spc_charts (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_spc_charts] ON [quality].[spc_charts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.spc_charts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [956] quality.trg_audit_quality_spc_measurements (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_spc_measurements] ON [quality].[spc_measurements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.spc_measurements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [957] quality.trg_audit_quality_spc_readings (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_spc_readings] ON [quality].[spc_readings]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.spc_readings',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [958] quality.trg_audit_quality_vda_process_elements (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_vda_process_elements] ON [quality].[vda_process_elements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.vda_process_elements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [959] quality.trg_audit_quality_vda65_audit_items (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_vda65_audit_items] ON [quality].[vda65_audit_items]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.vda65_audit_items',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [960] quality.trg_audit_quality_vda65_product_audits (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_vda65_product_audits] ON [quality].[vda65_product_audits]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.vda65_product_audits',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [961] quality.trg_audit_quality_vision_inspections (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_vision_inspections] ON [quality].[vision_inspections]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.vision_inspections',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [962] quality.trg_audit_quality_vision_measurement_points (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_vision_measurement_points] ON [quality].[vision_measurement_points]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.vision_measurement_points',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [963] quality.trg_audit_quality_vision_stations (TRIGGER)

            CREATE OR ALTER TRIGGER [quality].[trg_audit_quality_vision_stations] ON [quality].[vision_stations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'quality.vision_stations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [964] rdi.tr_collaborations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_collaborations_audit] ON [rdi].[collaborations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('collaborations', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [965] rdi.tr_experiments_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_experiments_audit] ON [rdi].[experiments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('experiments', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [966] rdi.tr_innovation_initiatives_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_innovation_initiatives_audit] ON [rdi].[innovation_initiatives]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('innovation_initiatives', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [967] rdi.tr_intellectual_property_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_intellectual_property_audit] ON [rdi].[intellectual_property]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('intellectual_property', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [968] rdi.tr_knowledge_assets_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_knowledge_assets_audit] ON [rdi].[knowledge_assets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('knowledge_assets', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [969] rdi.tr_lessons_learned_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_lessons_learned_audit] ON [rdi].[lessons_learned]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('lessons_learned', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [970] rdi.tr_material_trials_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_material_trials_audit] ON [rdi].[material_trials]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('material_trials', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [971] rdi.tr_project_budget_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_project_budget_audit] ON [rdi].[project_budget]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('project_budget', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [972] rdi.tr_project_team_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_project_team_audit] ON [rdi].[project_team]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('project_team', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [973] rdi.tr_research_projects_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_research_projects_audit] ON [rdi].[research_projects]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('research_projects', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [974] rdi.tr_stamping_trials_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_stamping_trials_audit] ON [rdi].[stamping_trials]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('stamping_trials', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [975] rdi.tr_technology_watch_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rdi].[tr_technology_watch_audit] ON [rdi].[technology_watch]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('technology_watch', 'rdi', @operation, CURRENT_USER)
    END
GO

-- [976] rdi.trg_audit_rdi_collaborations (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_collaborations] ON [rdi].[collaborations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.collaborations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [977] rdi.trg_audit_rdi_experiments (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_experiments] ON [rdi].[experiments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.experiments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [978] rdi.trg_audit_rdi_innovation_initiatives (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_innovation_initiatives] ON [rdi].[innovation_initiatives]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.innovation_initiatives',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [979] rdi.trg_audit_rdi_intellectual_property (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_intellectual_property] ON [rdi].[intellectual_property]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.intellectual_property',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [980] rdi.trg_audit_rdi_knowledge_assets (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_knowledge_assets] ON [rdi].[knowledge_assets]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.knowledge_assets',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [981] rdi.trg_audit_rdi_lessons_learned (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_lessons_learned] ON [rdi].[lessons_learned]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.lessons_learned',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [982] rdi.trg_audit_rdi_material_trials (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_material_trials] ON [rdi].[material_trials]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.material_trials',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [983] rdi.trg_audit_rdi_project_budget (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_project_budget] ON [rdi].[project_budget]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.project_budget',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [984] rdi.trg_audit_rdi_project_team (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_project_team] ON [rdi].[project_team]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.project_team',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [985] rdi.trg_audit_rdi_research_projects (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_research_projects] ON [rdi].[research_projects]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.research_projects',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [986] rdi.trg_audit_rdi_stamping_trials (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_stamping_trials] ON [rdi].[stamping_trials]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.stamping_trials',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [987] rdi.trg_audit_rdi_technology_watch (TRIGGER)

            CREATE OR ALTER TRIGGER [rdi].[trg_audit_rdi_technology_watch] ON [rdi].[technology_watch]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rdi.technology_watch',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [988] rrhh.tr_calendar_days_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_calendar_days_audit] ON [rrhh].[calendar_days]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'calendar_days', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [989] rrhh.tr_chr_events_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_chr_events_audit] ON [rrhh].[chr_events]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'chr_events', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [990] rrhh.tr_chr_snapshots_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_chr_snapshots_audit] ON [rrhh].[chr_snapshots]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'chr_snapshots', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [991] rrhh.tr_empleados_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_empleados_audit] ON [rrhh].[empleados]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'empleados', ISNULL(@id, 0), @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [992] rrhh.tr_employee_absences_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_employee_absences_audit] ON [rrhh].[employee_absences]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'employee_absences', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [993] rrhh.tr_gct_costes_directos_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_gct_costes_directos_audit] ON [rrhh].[gct_costes_directos]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'gct_costes_directos', ISNULL(@id, 0), @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [994] rrhh.tr_gct_gastos_indirectos_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_gct_gastos_indirectos_audit] ON [rrhh].[gct_gastos_indirectos]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'gct_gastos_indirectos', ISNULL(@id, 0), @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [995] rrhh.tr_gct_parametros_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_gct_parametros_audit] ON [rrhh].[gct_parametros]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'gct_parametros', ISNULL(@id, 0), @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [996] rrhh.tr_gct_personal_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_gct_personal_audit] ON [rrhh].[gct_personal]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'gct_personal', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [997] rrhh.tr_iluo_matrix_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_iluo_matrix_audit] ON [rrhh].[iluo_matrix]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'iluo_matrix', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [998] rrhh.tr_iluo_qualifications_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_iluo_qualifications_audit] ON [rrhh].[iluo_qualifications]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'iluo_qualifications', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [999] rrhh.tr_knowledge_transfer_requirements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_knowledge_transfer_requirements_audit] ON [rrhh].[knowledge_transfer_requirements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'knowledge_transfer_requirements', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1000] rrhh.tr_knowledge_transfer_sessions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_knowledge_transfer_sessions_audit] ON [rrhh].[knowledge_transfer_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'knowledge_transfer_sessions', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1001] rrhh.tr_onboarding_kits_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_onboarding_kits_audit] ON [rrhh].[onboarding_kits]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'onboarding_kits', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1002] rrhh.tr_pgo_achievements_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_pgo_achievements_audit] ON [rrhh].[pgo_achievements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'pgo_achievements', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1003] rrhh.tr_pgo_improvement_proposals_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_pgo_improvement_proposals_audit] ON [rrhh].[pgo_improvement_proposals]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'pgo_improvement_proposals', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1004] rrhh.tr_pgo_knowledge_shares_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_pgo_knowledge_shares_audit] ON [rrhh].[pgo_knowledge_shares]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'pgo_knowledge_shares', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1005] rrhh.tr_pgo_recognitions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_pgo_recognitions_audit] ON [rrhh].[pgo_recognitions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'pgo_recognitions', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1006] rrhh.tr_proposal_collaborators_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_proposal_collaborators_audit] ON [rrhh].[proposal_collaborators]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'proposal_collaborators', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1007] rrhh.tr_reputation_badges_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_reputation_badges_audit] ON [rrhh].[reputation_badges]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'reputation_badges', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1008] rrhh.tr_safety_training_attendees_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_safety_training_attendees_audit] ON [rrhh].[safety_training_attendees]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'safety_training_attendees', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1009] rrhh.tr_salary_groups_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_salary_groups_audit] ON [rrhh].[salary_groups]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'salary_groups', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1010] rrhh.tr_skill_categories_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_skill_categories_audit] ON [rrhh].[skill_categories]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'skill_categories', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1011] rrhh.tr_staff_badges_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_staff_badges_audit] ON [rrhh].[staff_badges]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'staff_badges', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1012] rrhh.tr_work_calendars_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_work_calendars_audit] ON [rrhh].[work_calendars]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'work_calendars', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1013] rrhh.tr_workplace_incidents_audit (TRIGGER)
CREATE OR ALTER TRIGGER [rrhh].[tr_workplace_incidents_audit] ON [rrhh].[workplace_incidents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N'workplace_incidents', @id, @op, SYSTEM_USER, N'rrhh')
        END
GO

-- [1014] rrhh.trg_audit_rrhh_calendar_days (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_calendar_days] ON [rrhh].[calendar_days]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.calendar_days',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1015] rrhh.trg_audit_rrhh_chr_events (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_chr_events] ON [rrhh].[chr_events]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.chr_events',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1016] rrhh.trg_audit_rrhh_chr_snapshots (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_chr_snapshots] ON [rrhh].[chr_snapshots]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.chr_snapshots',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1017] rrhh.trg_audit_rrhh_empleados (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_empleados] ON [rrhh].[empleados]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.empleados',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1018] rrhh.trg_audit_rrhh_employee_absences (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_employee_absences] ON [rrhh].[employee_absences]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.employee_absences',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1019] rrhh.trg_audit_rrhh_epi_assignments (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_epi_assignments] ON [rrhh].[epi_assignments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.epi_assignments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1020] rrhh.trg_audit_rrhh_epi_types (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_epi_types] ON [rrhh].[epi_types]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.epi_types',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1021] rrhh.trg_audit_rrhh_fatigue_records (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_fatigue_records] ON [rrhh].[fatigue_records]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.fatigue_records',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1022] rrhh.trg_audit_rrhh_gct_costes_directos (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_gct_costes_directos] ON [rrhh].[gct_costes_directos]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.gct_costes_directos',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1023] rrhh.trg_audit_rrhh_gct_gastos_indirectos (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_gct_gastos_indirectos] ON [rrhh].[gct_gastos_indirectos]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.gct_gastos_indirectos',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1024] rrhh.trg_audit_rrhh_gct_parametros (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_gct_parametros] ON [rrhh].[gct_parametros]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.gct_parametros',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1025] rrhh.trg_audit_rrhh_gct_personal (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_gct_personal] ON [rrhh].[gct_personal]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.gct_personal',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1026] rrhh.trg_audit_rrhh_iluo_matrix (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_iluo_matrix] ON [rrhh].[iluo_matrix]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.iluo_matrix',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1027] rrhh.trg_audit_rrhh_iluo_qualifications (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_iluo_qualifications] ON [rrhh].[iluo_qualifications]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.iluo_qualifications',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1028] rrhh.trg_audit_rrhh_knowledge_transfer_requirements (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_knowledge_transfer_requirements] ON [rrhh].[knowledge_transfer_requirements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.knowledge_transfer_requirements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1029] rrhh.trg_audit_rrhh_knowledge_transfer_sessions (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_knowledge_transfer_sessions] ON [rrhh].[knowledge_transfer_sessions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.knowledge_transfer_sessions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1030] rrhh.trg_audit_rrhh_machine_iluo_requirements (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_machine_iluo_requirements] ON [rrhh].[machine_iluo_requirements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.machine_iluo_requirements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1031] rrhh.trg_audit_rrhh_onboarding_kits (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_onboarding_kits] ON [rrhh].[onboarding_kits]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.onboarding_kits',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1032] rrhh.trg_audit_rrhh_onboarding_tasks (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_onboarding_tasks] ON [rrhh].[onboarding_tasks]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.onboarding_tasks',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1033] rrhh.trg_audit_rrhh_pgo_achievements (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_pgo_achievements] ON [rrhh].[pgo_achievements]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.pgo_achievements',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1034] rrhh.trg_audit_rrhh_pgo_evaluations (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_pgo_evaluations] ON [rrhh].[pgo_evaluations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.pgo_evaluations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1035] rrhh.trg_audit_rrhh_pgo_improvement_proposals (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_pgo_improvement_proposals] ON [rrhh].[pgo_improvement_proposals]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.pgo_improvement_proposals',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1036] rrhh.trg_audit_rrhh_pgo_knowledge_shares (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_pgo_knowledge_shares] ON [rrhh].[pgo_knowledge_shares]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.pgo_knowledge_shares',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1037] rrhh.trg_audit_rrhh_pgo_recognitions (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_pgo_recognitions] ON [rrhh].[pgo_recognitions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.pgo_recognitions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1038] rrhh.trg_audit_rrhh_proposal_collaborators (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_proposal_collaborators] ON [rrhh].[proposal_collaborators]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.proposal_collaborators',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1039] rrhh.trg_audit_rrhh_proposal_impact_assessments (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_proposal_impact_assessments] ON [rrhh].[proposal_impact_assessments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.proposal_impact_assessments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1040] rrhh.trg_audit_rrhh_puestos (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_puestos] ON [rrhh].[puestos]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.puestos',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1041] rrhh.trg_audit_rrhh_reputation_badges (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_reputation_badges] ON [rrhh].[reputation_badges]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.reputation_badges',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1042] rrhh.trg_audit_rrhh_risk_assessments (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_risk_assessments] ON [rrhh].[risk_assessments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.risk_assessments',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1043] rrhh.trg_audit_rrhh_safety_training_attendees (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_safety_training_attendees] ON [rrhh].[safety_training_attendees]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.safety_training_attendees',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1044] rrhh.trg_audit_rrhh_safety_trainings (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_safety_trainings] ON [rrhh].[safety_trainings]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.safety_trainings',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1045] rrhh.trg_audit_rrhh_salary_groups (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_salary_groups] ON [rrhh].[salary_groups]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.salary_groups',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1046] rrhh.trg_audit_rrhh_skill_categories (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_skill_categories] ON [rrhh].[skill_categories]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.skill_categories',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1047] rrhh.trg_audit_rrhh_staff_badges (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_staff_badges] ON [rrhh].[staff_badges]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.staff_badges',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1048] rrhh.trg_audit_rrhh_work_calendars (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_work_calendars] ON [rrhh].[work_calendars]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.work_calendars',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1049] rrhh.trg_audit_rrhh_workplace_incidents (TRIGGER)

            CREATE OR ALTER TRIGGER [rrhh].[trg_audit_rrhh_workplace_incidents] ON [rrhh].[workplace_incidents]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'rrhh.workplace_incidents',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1050] safety.tr_epi_catalog_audit (TRIGGER)
CREATE OR ALTER TRIGGER [safety].[tr_epi_catalog_audit] ON [safety].[epi_catalog]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('epi_catalog', 'safety', @operation, CURRENT_USER)
    END
GO

-- [1051] safety.tr_epi_deliveries_audit (TRIGGER)
CREATE OR ALTER TRIGGER [safety].[tr_epi_deliveries_audit] ON [safety].[epi_deliveries]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('epi_deliveries', 'safety', @operation, CURRENT_USER)
    END
GO

-- [1052] safety.trg_audit_safety_epi_catalog (TRIGGER)

            CREATE OR ALTER TRIGGER [safety].[trg_audit_safety_epi_catalog] ON [safety].[epi_catalog]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'safety.epi_catalog',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1053] safety.trg_audit_safety_epi_deliveries (TRIGGER)

            CREATE OR ALTER TRIGGER [safety].[trg_audit_safety_epi_deliveries] ON [safety].[epi_deliveries]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'safety.epi_deliveries',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1054] security.tr_audit_trail_audit (TRIGGER)
CREATE OR ALTER TRIGGER [security].[tr_audit_trail_audit] ON [security].[audit_trail]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('audit_trail', 'security', @operation, CURRENT_USER)
    END
GO

-- [1055] security.tr_user_companies_audit (TRIGGER)
CREATE OR ALTER TRIGGER [security].[tr_user_companies_audit] ON [security].[user_companies]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('user_companies', 'security', @operation, CURRENT_USER)
    END
GO

-- [1056] security.trg_audit_security_audit_trail (TRIGGER)

            CREATE OR ALTER TRIGGER [security].[trg_audit_security_audit_trail] ON [security].[audit_trail]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'security.audit_trail',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1057] security.trg_audit_security_user_companies (TRIGGER)

            CREATE OR ALTER TRIGGER [security].[trg_audit_security_user_companies] ON [security].[user_companies]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'security.user_companies',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1058] supply.tr_coil_fractions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [supply].[tr_coil_fractions_audit] ON [supply].[coil_fractions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('coil_fractions', 'supply', @operation, CURRENT_USER)
    END
GO

-- [1059] supply.tr_material_criticality_audit (TRIGGER)
CREATE OR ALTER TRIGGER [supply].[tr_material_criticality_audit] ON [supply].[material_criticality]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('material_criticality', 'supply', @operation, CURRENT_USER)
    END
GO

-- [1060] supply.tr_supplier_materials_audit (TRIGGER)
CREATE OR ALTER TRIGGER [supply].[tr_supplier_materials_audit] ON [supply].[supplier_materials]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_materials', 'supply', @operation, CURRENT_USER)
    END
GO

-- [1061] supply.tr_supplier_performance_audit (TRIGGER)
CREATE OR ALTER TRIGGER [supply].[tr_supplier_performance_audit] ON [supply].[supplier_performance]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_performance', 'supply', @operation, CURRENT_USER)
    END
GO

-- [1062] supply.tr_supply_risk_events_audit (TRIGGER)
CREATE OR ALTER TRIGGER [supply].[tr_supply_risk_events_audit] ON [supply].[supply_risk_events]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supply_risk_events', 'supply', @operation, CURRENT_USER)
    END
GO

-- [1063] supply.trg_audit_supply_coil_fractions (TRIGGER)

            CREATE OR ALTER TRIGGER [supply].[trg_audit_supply_coil_fractions] ON [supply].[coil_fractions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'supply.coil_fractions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1064] supply.trg_audit_supply_material_criticality (TRIGGER)

            CREATE OR ALTER TRIGGER [supply].[trg_audit_supply_material_criticality] ON [supply].[material_criticality]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'supply.material_criticality',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1065] supply.trg_audit_supply_supplier_materials (TRIGGER)

            CREATE OR ALTER TRIGGER [supply].[trg_audit_supply_supplier_materials] ON [supply].[supplier_materials]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'supply.supplier_materials',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1066] supply.trg_audit_supply_supplier_performance (TRIGGER)

            CREATE OR ALTER TRIGGER [supply].[trg_audit_supply_supplier_performance] ON [supply].[supplier_performance]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'supply.supplier_performance',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1067] supply.trg_audit_supply_supply_risk_events (TRIGGER)

            CREATE OR ALTER TRIGGER [supply].[trg_audit_supply_supply_risk_events] ON [supply].[supply_risk_events]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'supply.supply_risk_events',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1068] sustainability.tr_carbon_targets_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_carbon_targets_audit] ON [sustainability].[carbon_targets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('carbon_targets', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1069] sustainability.tr_consumption_records_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_consumption_records_audit] ON [sustainability].[consumption_records]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('consumption_records', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1070] sustainability.tr_emission_factors_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_emission_factors_audit] ON [sustainability].[emission_factors]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('emission_factors', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1071] sustainability.tr_energy_readings_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_energy_readings_audit] ON [sustainability].[energy_readings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('energy_readings', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1072] sustainability.tr_gri_disclosures_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_gri_disclosures_audit] ON [sustainability].[gri_disclosures]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('gri_disclosures', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1073] sustainability.tr_gri_reports_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_gri_reports_audit] ON [sustainability].[gri_reports]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('gri_reports', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1074] sustainability.tr_product_carbon_footprint_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_product_carbon_footprint_audit] ON [sustainability].[product_carbon_footprint]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('product_carbon_footprint', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1075] sustainability.tr_supplier_esg_scores_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_supplier_esg_scores_audit] ON [sustainability].[supplier_esg_scores]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('supplier_esg_scores', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1076] sustainability.tr_sustainability_targets_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_sustainability_targets_audit] ON [sustainability].[sustainability_targets]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('sustainability_targets', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1077] sustainability.tr_waste_records_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_waste_records_audit] ON [sustainability].[waste_records]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('waste_records', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1078] sustainability.tr_water_consumption_audit (TRIGGER)
CREATE OR ALTER TRIGGER [sustainability].[tr_water_consumption_audit] ON [sustainability].[water_consumption]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('water_consumption', 'sustainability', @operation, CURRENT_USER)
    END
GO

-- [1079] sustainability.trg_audit_sustainability_carbon_targets (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_carbon_targets] ON [sustainability].[carbon_targets]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.carbon_targets',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1080] sustainability.trg_audit_sustainability_consumption_records (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_consumption_records] ON [sustainability].[consumption_records]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.consumption_records',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1081] sustainability.trg_audit_sustainability_emission_factors (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_emission_factors] ON [sustainability].[emission_factors]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.emission_factors',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1082] sustainability.trg_audit_sustainability_energy_readings (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_energy_readings] ON [sustainability].[energy_readings]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.energy_readings',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1083] sustainability.trg_audit_sustainability_gri_disclosures (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_gri_disclosures] ON [sustainability].[gri_disclosures]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.gri_disclosures',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1084] sustainability.trg_audit_sustainability_gri_reports (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_gri_reports] ON [sustainability].[gri_reports]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.gri_reports',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1085] sustainability.trg_audit_sustainability_product_carbon_footprint (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_product_carbon_footprint] ON [sustainability].[product_carbon_footprint]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.product_carbon_footprint',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1086] sustainability.trg_audit_sustainability_supplier_esg_scores (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_supplier_esg_scores] ON [sustainability].[supplier_esg_scores]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.supplier_esg_scores',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1087] sustainability.trg_audit_sustainability_sustainability_targets (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_sustainability_targets] ON [sustainability].[sustainability_targets]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.sustainability_targets',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1088] sustainability.trg_audit_sustainability_waste_records (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_waste_records] ON [sustainability].[waste_records]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.waste_records',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1089] sustainability.trg_audit_sustainability_water_consumption (TRIGGER)

            CREATE OR ALTER TRIGGER [sustainability].[trg_audit_sustainability_water_consumption] ON [sustainability].[water_consumption]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'sustainability.water_consumption',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1090] telemetry.tr_aggregator_tokens_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_aggregator_tokens_audit] ON [telemetry].[aggregator_tokens]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('aggregator_tokens', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1091] telemetry.tr_anomaly_rules_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_anomaly_rules_audit] ON [telemetry].[anomaly_rules]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('anomaly_rules', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1092] telemetry.tr_csv_schema_definitions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_csv_schema_definitions_audit] ON [telemetry].[csv_schema_definitions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('csv_schema_definitions', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1093] telemetry.tr_daily_summaries_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_daily_summaries_audit] ON [telemetry].[daily_summaries]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('daily_summaries', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1094] telemetry.tr_data_points_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_data_points_audit] ON [telemetry].[data_points]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('data_points', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1095] telemetry.tr_device_registry_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_device_registry_audit] ON [telemetry].[device_registry]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('device_registry', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1096] telemetry.tr_energy_per_cycle_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_energy_per_cycle_audit] ON [telemetry].[energy_per_cycle]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('energy_per_cycle', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1097] telemetry.tr_metric_definitions_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_metric_definitions_audit] ON [telemetry].[metric_definitions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('metric_definitions', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1098] telemetry.tr_oee_shifts_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_oee_shifts_audit] ON [telemetry].[oee_shifts]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('oee_shifts', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1099] telemetry.tr_press_configurations_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_press_configurations_audit] ON [telemetry].[press_configurations]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('press_configurations', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1100] telemetry.tr_press_curve_profiles_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_press_curve_profiles_audit] ON [telemetry].[press_curve_profiles]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('press_curve_profiles', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1101] telemetry.tr_raw_file_registry_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_raw_file_registry_audit] ON [telemetry].[raw_file_registry]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('raw_file_registry', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1102] telemetry.tr_vibration_readings_audit (TRIGGER)
CREATE OR ALTER TRIGGER [telemetry].[tr_vibration_readings_audit] ON [telemetry].[vibration_readings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = 'UPDATE'
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = 'INSERT'
        ELSE
            SET @operation = 'DELETE'

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES ('vibration_readings', 'telemetry', @operation, CURRENT_USER)
    END
GO

-- [1103] telemetry.trg_audit_telemetry_aggregator_tokens (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_aggregator_tokens] ON [telemetry].[aggregator_tokens]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.aggregator_tokens',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1104] telemetry.trg_audit_telemetry_anomaly_rules (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_anomaly_rules] ON [telemetry].[anomaly_rules]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.anomaly_rules',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1105] telemetry.trg_audit_telemetry_csv_schema_definitions (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_csv_schema_definitions] ON [telemetry].[csv_schema_definitions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.csv_schema_definitions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1106] telemetry.trg_audit_telemetry_daily_summaries (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_daily_summaries] ON [telemetry].[daily_summaries]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.daily_summaries',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1107] telemetry.trg_audit_telemetry_data_points (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_data_points] ON [telemetry].[data_points]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.data_points',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1108] telemetry.trg_audit_telemetry_device_registry (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_device_registry] ON [telemetry].[device_registry]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.device_registry',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1109] telemetry.trg_audit_telemetry_energy_per_cycle (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_energy_per_cycle] ON [telemetry].[energy_per_cycle]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.energy_per_cycle',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1110] telemetry.trg_audit_telemetry_metric_definitions (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_metric_definitions] ON [telemetry].[metric_definitions]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.metric_definitions',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1111] telemetry.trg_audit_telemetry_oee_shifts (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_oee_shifts] ON [telemetry].[oee_shifts]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.oee_shifts',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1112] telemetry.trg_audit_telemetry_press_configurations (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_press_configurations] ON [telemetry].[press_configurations]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.press_configurations',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1113] telemetry.trg_audit_telemetry_press_curve_profiles (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_press_curve_profiles] ON [telemetry].[press_curve_profiles]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.press_curve_profiles',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1114] telemetry.trg_audit_telemetry_raw_file_registry (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_raw_file_registry] ON [telemetry].[raw_file_registry]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.raw_file_registry',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

-- [1115] telemetry.trg_audit_telemetry_vibration_readings (TRIGGER)

            CREATE OR ALTER TRIGGER [telemetry].[trg_audit_telemetry_vibration_readings] ON [telemetry].[vibration_readings]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = 'UPDATE';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = 'INSERT';
                ELSE
                    SET @Operation = 'DELETE';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    'telemetry.vibration_readings',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
GO

PRINT '==> V383b fin';
GO

-- Resumen post
DECLARE @qi0_final INT = (SELECT COUNT(*) FROM sys.sql_modules WHERE uses_quoted_identifier = 0 AND OBJECT_SCHEMA_NAME(object_id) NOT IN ('sys','dome_sentry'));
PRINT CONCAT('Objetos restantes con QI=0: ', @qi0_final);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V383b%')
    INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success, checksum)
    VALUES ('383b', 'V383b_recompile_quoted_identifier_fix.sql', SYSTEM_USER, SYSDATETIME(), 1, '');
GO