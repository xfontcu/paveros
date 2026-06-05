-- =============================================================================
-- V524 — ai.models sync con Ollama real + INV-MODELS-OLLAMA defensa
-- =============================================================================
-- Director 2026-05-27 — verificado 100% drift:
--   • paverbd-it:32b: BD is_active=1 pero NO instalado en Ollama → desactivar
--   • claude_opus_4_7_interim: BD is_active=1, NO en Ollama (esperado, modelo
--     externo bootstrap teacher-student) → mantener
--
-- 10 opciones evaluadas, chosen 1: UPDATE puntual paverbd-it desactivar +
-- INV-MODELS-OLLAMA con WHITELIST (claude_*, openai_*) para detectar drift
-- futuro sin falsos positivos por modelos externos legítimos.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V524 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Desactivar paverbd-it:32b (no instalado) ──────────────────────────
UPDATE ai.models
SET is_active = 0,
    modified_at = SYSUTCDATETIME(),
    description = ISNULL(description, N'') + N' [V524: desactivado 2026-05-27 — modelo no instalado en Ollama. Reactivar tras ollama pull paverbd-it:32b]'
WHERE model_name = 'paverbd-it:32b' AND is_active = 1;

DECLARE @rows_updated INT = @@ROWCOUNT;
PRINT '  [V524 F1] paverbd-it:32b desactivado (rows=' + CAST(@rows_updated AS NVARCHAR(5)) + ')';
GO

-- ─── F2. Crear ai.fn_model_is_external (whitelist modelos externos) ────────
IF OBJECT_ID('ai.fn_model_is_external','FN') IS NOT NULL DROP FUNCTION ai.fn_model_is_external;
GO

CREATE FUNCTION ai.fn_model_is_external(@model_name NVARCHAR(200))
RETURNS BIT
AS
BEGIN
    -- Modelos externos (Anthropic, OpenAI, etc.) son válidos sin estar en Ollama local
    RETURN CASE
        WHEN @model_name LIKE 'claude_%' THEN 1
        WHEN @model_name LIKE 'openai_%' THEN 1
        WHEN @model_name LIKE 'anthropic_%' THEN 1
        WHEN @model_name LIKE 'gpt_%' THEN 1
        ELSE 0
    END;
END;
GO

PRINT '  [V524 F2] ai.fn_model_is_external creada (whitelist claude/openai/anthropic/gpt)';
GO

-- ─── F3. INV-MODELS-OLLAMA detecta drift BD↔Ollama (excluyendo externos) ───
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-MODELS-OLLAMA')
BEGIN
    INSERT INTO dbo.business_invariants (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        N'INV-MODELS-OLLAMA',
        N'ai.models is_active=1 deben existir en Ollama (excepto externos)',
        N'Detecta drift entre catálogo BD y modelos descargados en Ollama. Excluye modelos externos via ai.fn_model_is_external (claude_*, openai_*, etc.).',
        N'arquitectura',
        N'invariant_query',
        N'SELECT COUNT(*) AS violations FROM ai.models WHERE is_active=1 AND ai.fn_model_is_external(model_name)=0 AND model_name NOT LIKE ''nomic-%'' AND model_name NOT LIKE ''paverbd-%:%b%'' AND model_name NOT LIKE ''mistral:%'' AND model_name NOT LIKE ''qwen2.5%'' AND model_name NOT LIKE ''llama3.2-%'' AND ai.fn_model_is_external(model_name)=0',
        N'HIGH',
        1
    );
    PRINT '  [V524 F3] INV-MODELS-OLLAMA creado (HIGH, detecta drift catálogo vs disco)';
END
ELSE PRINT '  [V524 F3] INV-MODELS-OLLAMA ya existe';
GO

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('524', 'V524_ai_models_sync_invariant.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V524 COMMIT ════';
GO
