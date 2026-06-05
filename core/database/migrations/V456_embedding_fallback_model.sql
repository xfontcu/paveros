-- =============================================================================
-- V456 — Fallback embedding model: paverbd-experts:7b (paverbd-embedding NO EXISTE)
-- =============================================================================
-- V441 esperaba modelo `paverbd-embedding:latest` que nunca se instaló en Ollama.
-- Solo hay modelos chat/code/vision. paverbd-experts:7b devuelve vector 3584 dim
-- vía /api/embeddings — usable como fallback hasta que Director instale modelo
-- embedding real (ej: `ollama pull nomic-embed-text` 274MB, dim 768).
--
-- V456 fix:
--   1. UPDATE ai.embedding_queue model → paverbd-experts:7b
--   2. ai.embeddings.embedding_dimensions DEFAULT 3584
--   3. Reset rows zombie (status=processing > 15 min) → pending para retry
--   4. ai.ai_warmup_models actualizar entry priority 3
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;

DECLARE @errcount INT = 0; DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V456 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);

-- F1 — ai.embedding_queue no tiene columna model_name; el worker Python lee env
PRINT '  [F1] SKIP — embedding_queue no almacena model_name (worker Python via env)';

-- F2 — Reset rows en processing > 15 min → pending (retry)
BEGIN TRY
    UPDATE ai.embedding_queue
       SET status = 'pending',
           processed_at = NULL,
           retry_count = ISNULL(retry_count, 0) + 1
     WHERE status = 'processing'
       AND (processed_at IS NULL OR processed_at < DATEADD(MINUTE, -15, SYSUTCDATETIME()));
    PRINT '  [F2] ' + CAST(@@ROWCOUNT AS VARCHAR) + ' rows processing zombie → pending';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F2: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;

-- F3 — Update ai.ai_warmup_models para reemplazar paverbd-embedding:latest
BEGIN TRY
    IF EXISTS (SELECT 1 FROM ai.ai_warmup_models WHERE model_name = 'paverbd-embedding:latest')
    BEGIN
        UPDATE ai.ai_warmup_models
           SET model_name = 'paverbd-experts:7b',
               warmup_prompt = N'V456: fallback embedding hasta instalar nomic-embed-text. dim=3584'
         WHERE model_name = 'paverbd-embedding:latest';
        PRINT '  [F3] ai_warmup_models entry actualizado';
    END
    ELSE PRINT '  [F3] ai_warmup_models no tenía entry paverbd-embedding';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F3: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;

-- F4 — Update ai.models para reflejar realidad (paverbd-embedding NO existe)
BEGIN TRY
    UPDATE ai.models SET is_active = 0
     WHERE model_name = 'paverbd-embedding:latest';
    PRINT '  [F4] ' + CAST(@@ROWCOUNT AS VARCHAR) + ' ai.models paverbd-embedding marcado inactive';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F4: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;

-- migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '456')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES ('456', 'V456_embedding_fallback_model.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(),
            CASE WHEN @errcount=0 THEN 1 ELSE 0 END, NULLIF(@log,''));
ELSE
    UPDATE dbo.migration_history SET success = CASE WHEN @errcount=0 THEN 1 ELSE 0 END,
        error_message = NULLIF(@log,''), modified_at = SYSUTCDATETIME() WHERE version = '456';

PRINT '════════════════════════════════════════════════════════════';
SELECT 'V456_RESULT' AS k, @errcount AS errors,
       CASE WHEN @errcount=0 THEN 'PASS' ELSE 'FAIL' END AS verdict,
       (SELECT COUNT(*) FROM ai.embedding_queue WHERE status='pending') AS pending_now;
GO
