-- ============================================================
-- V457 — Fix embedding worker bugs (2026-05-24)
-- Causa raíz: embedding_worker.py usaba execute_query para SPs sin SELECT,
-- y queue_id se trataba como int cuando es UNIQUEIDENTIFIER.
-- Fix Python: ver app/workers/embedding_worker.py V457.
-- Fix SP: corregir cálculo de embedding_dimensions (bytes/4 para float32,
--         no bytes/8 que era para float64).
-- Fix cola: resetear items bloqueados en 'processing' sin processed_at
--           (dejados por ciclos fallidos anteriores).
-- ============================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

PRINT 'V457 — Inicio';

-- ── 1. Corregir sp_mark_embedding_done: dims = bytes/4 (float32), no bytes/8 ──
-- El vector se serializa como struct.pack('<Nf') = float32 little-endian (4 bytes/dim).
-- El SP original calculaba DATALENGTH/8 → producía dims = N/2 (incorrecto para float32).
-- Corrección: DATALENGTH/4.
-- NOTA: si en el futuro se cambia a float64, actualizar aquí también.
ALTER PROCEDURE ai.sp_mark_embedding_done
    @queue_id         UNIQUEIDENTIFIER,
    @embedding_vector VARBINARY(MAX),
    @model_name       VARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;

    IF @queue_id IS NULL
    BEGIN
        RAISERROR(N'sp_mark_embedding_done: @queue_id es NULL', 16, 1);
        RETURN;
    END;

    DECLARE @source_table  NVARCHAR(128);
    DECLARE @source_id     VARCHAR(100);
    DECLARE @source_field  VARCHAR(100);
    DECLARE @text_content  NVARCHAR(MAX);
    DECLARE @company_id    UNIQUEIDENTIFIER;

    -- Leer datos de la cola (debe estar en status 'processing')
    SELECT
        @source_table  = q.source_table,
        @source_id     = q.source_id,
        @source_field  = q.source_field,
        @text_content  = q.text_content,
        @company_id    = q.company_id
    FROM ai.embedding_queue q
    WHERE q.id = @queue_id
      AND q.status = N'processing';

    IF @source_table IS NULL
    BEGIN
        -- Puede ya estar 'done' por retry idempotente → no error fatal
        RAISERROR(N'sp_mark_embedding_done: queue_id no encontrado o no en processing', 10, 1) WITH NOWAIT;
        RETURN;
    END;

    BEGIN TRANSACTION;

        -- FIX V457: float32 = 4 bytes/dim (no 8 bytes que era float64)
        -- struct.pack('<Nf', ...) = N floats × 4 bytes = 4N bytes total
        DECLARE @dims INT = DATALENGTH(@embedding_vector) / 4;

        -- MERGE en ai.embeddings (idempotente: source_table+source_id+source_field)
        MERGE ai.embeddings AS tgt
        USING (
            SELECT
                @source_table     AS source_table,
                @source_id        AS source_id,
                @source_field     AS source_field,
                @text_content     AS text_content,
                @model_name       AS embedding_model,
                @embedding_vector AS embedding_vector,
                @dims             AS embedding_dimensions
        ) AS src
        ON  tgt.source_table = src.source_table
        AND tgt.source_id    = src.source_id
        AND tgt.source_field = src.source_field
        WHEN MATCHED THEN UPDATE SET
            tgt.text_content         = src.text_content,
            tgt.embedding_model      = src.embedding_model,
            tgt.embedding_vector     = src.embedding_vector,
            tgt.embedding_dimensions = src.embedding_dimensions,
            tgt.created_at           = SYSUTCDATETIME()
        WHEN NOT MATCHED BY TARGET THEN INSERT
            (id, source_table, source_id, source_field,
             text_content, embedding_model, embedding_vector,
             embedding_dimensions, created_at)
        VALUES
            (NEWID(),
             src.source_table, src.source_id, src.source_field,
             src.text_content, src.embedding_model, src.embedding_vector,
             src.embedding_dimensions, SYSUTCDATETIME());

        -- Marcar queue como done
        UPDATE ai.embedding_queue
        SET    status        = N'done',
               processed_at  = SYSUTCDATETIME(),
               error_message = NULL
        WHERE  id = @queue_id;

    COMMIT TRANSACTION;
END;
GO

PRINT 'V457 — sp_mark_embedding_done corregido (dims=bytes/4 float32)';

-- ── 2. Reset cola: items 'processing' sin processed_at → 'pending' ────────────
-- Estos son items dejados bloqueados por ciclos del worker que fallaron antes
-- de poder marcarlos done/failed (bug execute_query + %d en format string).
-- Condición segura: status='processing' Y processed_at IS NULL.
-- Items con processed_at ya son históricos de ciclos correctos (si los hubiera).
DECLARE @reset_count INT;

UPDATE ai.embedding_queue
SET
    status        = N'pending',
    retry_count   = 0,
    error_message = NULL,
    processed_at  = NULL
WHERE status       = N'processing'
  AND processed_at IS NULL;

SET @reset_count = @@ROWCOUNT;
PRINT CONCAT('V457 — Cola resetada: ', @reset_count, ' items processing → pending (retry_count=0)');

-- También resetear items 'failed' con retry_count > 0 que no llegaron a marcarse
-- (por el mismo bug — el execute_query rollback dejó el UPDATE sin efecto,
--  pero el worker incrementaba retry_count con cada ciclo fallido).
DECLARE @failed_reset INT;

UPDATE ai.embedding_queue
SET
    status        = N'pending',
    retry_count   = 0,
    error_message = NULL
WHERE status      = N'failed'
  AND retry_count > 0;

SET @failed_reset = @@ROWCOUNT;
PRINT CONCAT('V457 — failed con retry>0 → pending: ', @failed_reset, ' items');

-- ── 3. Verificación final ──────────────────────────────────────────────────────
SELECT
    status,
    COUNT(*)                       AS total,
    MIN(retry_count)               AS min_retry,
    MAX(retry_count)               AS max_retry,
    SUM(CASE WHEN text_content IS NULL OR LEN(TRIM(text_content))=0 THEN 1 ELSE 0 END) AS sin_texto
FROM ai.embedding_queue
GROUP BY status
ORDER BY status;

SELECT COUNT(*) AS embeddings_generados FROM ai.embeddings;

PRINT 'V457 — OK';
GO
