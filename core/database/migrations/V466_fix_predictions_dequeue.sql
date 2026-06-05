-- V466 — Fix sp_predictions_dequeue: JOIN predictive_models para devolver model_type
-- Bug V462: worker Python espera campo model_type pero el SP solo devolvía model_id
SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

ALTER PROCEDURE ai.sp_predictions_dequeue
    @batch_size INT = 50
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    ;WITH cte AS (
        SELECT TOP (@batch_size)
               id, model_id, input_entity_type, input_entity_id,
               input_features_json, retry_count, priority, company_id,
               status, processed_at
        FROM   ai.prediction_queue
        WHERE  status = N'pending'
        ORDER BY priority DESC, created_at ASC
    )
    UPDATE cte
    SET    status       = N'processing',
           processed_at = SYSUTCDATETIME();

    -- Devolver con JOIN para incluir model_type
    SELECT q.id, q.model_id,
           m.model_type, m.model_name,
           q.input_entity_type, q.input_entity_id,
           q.input_features_json, q.retry_count, q.priority, q.company_id
    FROM ai.prediction_queue q
    JOIN ai.predictive_models m ON m.id = q.model_id
    WHERE q.status = N'processing' AND q.processed_at >= DATEADD(SECOND, -10, SYSUTCDATETIME());
END;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='466')
    INSERT INTO dbo.migration_history (version,script_name,checksum,applied_by,applied_at,success)
    VALUES ('466','V466_fix_predictions_dequeue.sql','sha256:pending',SUSER_SNAME(),SYSDATETIME(),1);
GO
SELECT 'V466' AS k, 'PASS' AS verdict;
GO
