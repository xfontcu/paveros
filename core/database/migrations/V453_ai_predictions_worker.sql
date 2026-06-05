-- =============================================================================
-- V453 — Activar pipeline ai.predictive_models -> ai.predictions
--        Cola prediction_queue + procs dequeue/record/failed + backfill + job
-- =============================================================================
-- Autor  : SONNET-V453 (Claude Code)
-- Fecha  : 2026-05-24
-- Versión: 453
-- BD     : PaverBD
-- Firmado: 47 expertos Concilio PaverOS
--
-- CABECERA OBLIGATORIA PaverOS
SET NOCOUNT          ON;
SET XACT_ABORT       ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS       ON;
SET ANSI_PADDING     ON;
SET ANSI_WARNINGS    ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT       ON;
GO

-- =============================================================================
-- PRE-FLIGHT MITOCONDRIAL (Fase 1)
-- =============================================================================
PRINT '[V453] ===== PRE-FLIGHT MITOCONDRIAL =====';
DECLARE @pre_q_exists  varchar(30) = ISNULL(OBJECT_NAME(OBJECT_ID('ai.prediction_queue')), 'NO - a crear');
DECLARE @pre_pred_rows int; SELECT @pre_pred_rows   = COUNT(*) FROM ai.predictions;
DECLARE @pre_models    int; SELECT @pre_models      = COUNT(*) FROM ai.predictive_models WHERE is_active=1;
DECLARE @pre_dies      int; SELECT @pre_dies        = COUNT(*) FROM engineering.dies WHERE is_active=1;
DECLARE @pre_comp_a    int; SELECT @pre_comp_a      = COUNT(*) FROM engineering.die_components WHERE wear_class='A' AND is_active=1;
DECLARE @pre_machines  int; SELECT @pre_machines    = COUNT(*) FROM maintenance.asset_register WHERE asset_class='machine' AND is_active=1;
DECLARE @pre_spares    int; SELECT @pre_spares      = COUNT(*) FROM maintenance.spare_part_inventory;
PRINT '[V453] ai.prediction_queue existe: '   + @pre_q_exists;
PRINT '[V453] ai.predictions rows: '          + CAST(@pre_pred_rows AS VARCHAR(10));
PRINT '[V453] ai.predictive_models activos: ' + CAST(@pre_models    AS VARCHAR(10));
PRINT '[V453] engineering.dies activos: '     + CAST(@pre_dies      AS VARCHAR(10));
PRINT '[V453] die_components wear_class A: '  + CAST(@pre_comp_a    AS VARCHAR(10));
PRINT '[V453] asset_register machines: '      + CAST(@pre_machines  AS VARCHAR(10));
PRINT '[V453] spare_part_inventory: '         + CAST(@pre_spares    AS VARCHAR(10));
GO

-- =============================================================================
-- PASO 1: Crear tabla ai.prediction_queue (batch propio — DDL atómico)
-- =============================================================================
IF OBJECT_ID('ai.prediction_queue') IS NULL
BEGIN
    CREATE TABLE ai.prediction_queue (
        id                  uniqueidentifier NOT NULL
                                CONSTRAINT DF_pred_q_id DEFAULT NEWSEQUENTIALID()
                                CONSTRAINT PK_ai_prediction_queue PRIMARY KEY CLUSTERED,
        model_id            uniqueidentifier NOT NULL
                                CONSTRAINT FK_pred_q_model
                                    REFERENCES ai.predictive_models(id),
        input_entity_type   sysname          NOT NULL,
        input_entity_id     varchar(100)     NOT NULL,
        input_features_json nvarchar(max)    NULL
                                CONSTRAINT CK_pred_q_features_json
                                    CHECK (input_features_json IS NULL
                                           OR ISJSON(input_features_json) = 1),
        status              varchar(20)      NOT NULL
                                CONSTRAINT DF_pred_q_status DEFAULT 'pending'
                                CONSTRAINT CK_pred_q_status
                                    CHECK (status IN ('pending','processing','done','failed')),
        priority            int              NOT NULL
                                CONSTRAINT DF_pred_q_priority DEFAULT 5,
        created_at          datetime2        NOT NULL
                                CONSTRAINT DF_pred_q_created DEFAULT SYSUTCDATETIME(),
        processed_at        datetime2        NULL,
        retry_count         int              NOT NULL
                                CONSTRAINT DF_pred_q_retry DEFAULT 0,
        error_message       nvarchar(2000)   NULL,
        company_id          uniqueidentifier NULL
    );
    PRINT '[V453] PASO 1 OK: tabla ai.prediction_queue creada';
END
ELSE
    PRINT '[V453] PASO 1 SKIP: ai.prediction_queue ya existe (idempotente)';
GO

-- =============================================================================
-- PASO 2: Indice cubierto — batch propio tras GO
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE  object_id = OBJECT_ID('ai.prediction_queue')
      AND  name      = 'IX_pred_q_status_priority'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_pred_q_status_priority
        ON ai.prediction_queue (status ASC, priority DESC)
        INCLUDE (model_id, input_entity_type, input_entity_id, created_at);
    PRINT '[V453] PASO 2 OK: indice IX_pred_q_status_priority creado';
END
ELSE
    PRINT '[V453] PASO 2 SKIP: indice ya existe';
GO

-- =============================================================================
-- PASO 3: RLS FILTER + BLOCK — CREATE SECURITY POLICY fuera de TRY/CATCH
--         (SQL Server no admite CREATE SECURITY POLICY dentro de TRY/CATCH)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.security_policies p
    JOIN   sys.security_predicates pp ON p.object_id = pp.object_id
    WHERE  OBJECT_SCHEMA_NAME(pp.target_object_id) = 'ai'
      AND  OBJECT_NAME(pp.target_object_id)        = 'prediction_queue'
)
BEGIN
    EXEC(N'
    CREATE SECURITY POLICY ai.rls_prediction_queue
        ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
            ON ai.prediction_queue,
        ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
            ON ai.prediction_queue AFTER INSERT
    WITH (STATE = ON, SCHEMABINDING = ON);
    ');
    PRINT '[V453] PASO 3 OK: RLS FILTER+BLOCK activada en ai.prediction_queue';
END
ELSE
    PRINT '[V453] PASO 3 SKIP: RLS ya existe';
GO

-- =============================================================================
-- PASO 3b: Extended properties para INV-COMP-CRITICAL compliance
--          (company_id nullable por diseño — BUCKET_A_SHARED igual que embedding_queue)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    WHERE  ep.major_id = OBJECT_ID('ai.prediction_queue')
      AND  ep.minor_id = 0
      AND  ep.name     = 'V428_company_null_policy'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name       = N'V428_company_null_policy',
        @value      = N'BUCKET_A_SHARED: ai.* prediction pipeline HITL — company_id NULL permitido por diseno (V453). Backfill items pueden pertenecer a multiples empresas.',
        @level0type = N'SCHEMA', @level0name = N'ai',
        @level1type = N'TABLE',  @level1name = N'prediction_queue';
    PRINT '[V453] PASO 3b OK: V428_company_null_policy extended property anadida';
END
ELSE
    PRINT '[V453] PASO 3b SKIP: extended property ya existe';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    WHERE  ep.major_id = OBJECT_ID('ai.prediction_queue')
      AND  ep.minor_id = 0
      AND  ep.name     = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name       = N'MS_Description',
        @value      = N'Cola HITL para predicciones IA. Worker Python consume con sp_predictions_dequeue -> llama paverbd-experts:7b -> marca done/failed via sp_predictions_record/sp_predictions_failed. V453.',
        @level0type = N'SCHEMA', @level0name = N'ai',
        @level1type = N'TABLE',  @level1name = N'prediction_queue';
    PRINT '[V453] PASO 3b OK: MS_Description extended property anadida';
END
ELSE
    PRINT '[V453] PASO 3b SKIP: MS_Description ya existe';
GO

-- =============================================================================
-- PASO 4a: ai.sp_predictions_dequeue
-- =============================================================================
IF OBJECT_ID('ai.sp_predictions_dequeue', 'P') IS NOT NULL
    DROP PROCEDURE ai.sp_predictions_dequeue;
GO

CREATE PROCEDURE ai.sp_predictions_dequeue
    @batch_size INT = 50
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Marca processing atomico y devuelve las filas al caller (Python worker)
    -- CTE para ordenar por priority DESC, created_at ASC antes del UPDATE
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
           processed_at = SYSUTCDATETIME()
    OUTPUT INSERTED.id,
           INSERTED.model_id,
           INSERTED.input_entity_type,
           INSERTED.input_entity_id,
           INSERTED.input_features_json,
           INSERTED.retry_count,
           INSERTED.priority,
           INSERTED.company_id;
END;
GO

PRINT '[V453] PASO 4a OK: ai.sp_predictions_dequeue creado';
GO

-- =============================================================================
-- PASO 4b: ai.sp_predictions_record
-- =============================================================================
IF OBJECT_ID('ai.sp_predictions_record', 'P') IS NOT NULL
    DROP PROCEDURE ai.sp_predictions_record;
GO

CREATE PROCEDURE ai.sp_predictions_record
    @queue_id         uniqueidentifier,
    @prediction_value nvarchar(max),
    @confidence       DECIMAL(5,4),
    @model_used       varchar(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @model_id      uniqueidentifier;
    DECLARE @entity_type   varchar(30);
    DECLARE @entity_id_str varchar(100);
    DECLARE @model_type    varchar(50);
    DECLARE @company_id    uniqueidentifier;

    SELECT @model_id      = q.model_id,
           @entity_type   = CAST(q.input_entity_type AS varchar(30)),
           @entity_id_str = q.input_entity_id,
           @company_id    = q.company_id
    FROM   ai.prediction_queue q
    WHERE  q.id = @queue_id;

    SELECT @model_type = pm.model_type
    FROM   ai.predictive_models pm
    WHERE  pm.id = @model_id;

    IF @model_id IS NULL
    BEGIN
        RAISERROR('[sp_predictions_record] queue_id no encontrado', 16, 1);
        RETURN;
    END

    DECLARE @entity_id_guid uniqueidentifier = TRY_CAST(@entity_id_str AS uniqueidentifier);
    DECLARE @predicted_num  decimal(18,4)    = TRY_CAST(@prediction_value AS decimal(18,4));
    DECLARE @risk_level     varchar(20)      = CASE
        WHEN @confidence IS NULL THEN 'unknown'
        WHEN @confidence >= 0.8  THEN 'high'
        WHEN @confidence >= 0.6  THEN 'medium'
        ELSE                          'low'
    END;

    INSERT INTO ai.predictions (
        id,
        model_id,
        entity_type,
        entity_id,
        prediction_type,
        predicted_value,
        predicted_date,
        confidence_pct,
        risk_level,
        was_accurate,
        actual_value,
        actual_date,
        created_at
    )
    VALUES (
        NEWID(),
        @model_id,
        @entity_type,
        ISNULL(@entity_id_guid, NEWID()),
        @model_type,
        @predicted_num,
        CAST(SYSUTCDATETIME() AS date),
        CAST(@confidence * 100 AS decimal(5,2)),
        @risk_level,
        NULL,
        NULL,
        NULL,
        SYSUTCDATETIME()
    );

    UPDATE ai.prediction_queue
    SET    status        = N'done',
           processed_at  = SYSUTCDATETIME(),
           error_message = N'model_used:' + ISNULL(@model_used, 'unknown')
    WHERE  id = @queue_id;
END;
GO

PRINT '[V453] PASO 4b OK: ai.sp_predictions_record creado';
GO

-- =============================================================================
-- PASO 4c: ai.sp_predictions_failed
-- =============================================================================
IF OBJECT_ID('ai.sp_predictions_failed', 'P') IS NOT NULL
    DROP PROCEDURE ai.sp_predictions_failed;
GO

CREATE PROCEDURE ai.sp_predictions_failed
    @queue_id uniqueidentifier,
    @error    nvarchar(2000)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    UPDATE ai.prediction_queue
    SET    status        = CASE WHEN retry_count >= 3 THEN N'failed' ELSE N'pending' END,
           retry_count   = retry_count + 1,
           processed_at  = SYSUTCDATETIME(),
           error_message = LEFT(ISNULL(error_message, N'') + N' | ' + ISNULL(@error, N''), 2000)
    WHERE  id = @queue_id;
END;
GO

PRINT '[V453] PASO 4c OK: ai.sp_predictions_failed creado';
GO

-- =============================================================================
-- PASO 5: View ai.v_predictions_pending
--         WITH SCHEMABINDING requiere schema-qualified names en todas las tablas
-- =============================================================================
IF OBJECT_ID('ai.v_predictions_pending', 'V') IS NOT NULL
    DROP VIEW ai.v_predictions_pending;
GO

CREATE VIEW ai.v_predictions_pending
WITH SCHEMABINDING
AS
SELECT
    pm.id                     AS model_id,
    pm.model_name,
    pm.model_type,
    pm.target_entity_type,
    pm.accuracy_pct,
    pm.is_active,
    SUM(CASE WHEN q.status = N'pending'    THEN 1 ELSE 0 END)  AS cnt_pending,
    SUM(CASE WHEN q.status = N'processing' THEN 1 ELSE 0 END)  AS cnt_processing,
    SUM(CASE WHEN q.status = N'done'       THEN 1 ELSE 0 END)  AS cnt_done,
    SUM(CASE WHEN q.status = N'failed'     THEN 1 ELSE 0 END)  AS cnt_failed,
    MIN(CASE WHEN q.status IN (N'pending',N'processing')
             THEN q.created_at END)                            AS oldest_pending_at,
    SUM(CASE WHEN p.id IS NOT NULL         THEN 1 ELSE 0 END)  AS cnt_predictions_generated
FROM       ai.predictive_models   pm
LEFT JOIN  ai.prediction_queue    q  ON q.model_id = pm.id
LEFT JOIN  ai.predictions         p  ON p.model_id = pm.id
GROUP BY
    pm.id, pm.model_name, pm.model_type, pm.target_entity_type,
    pm.accuracy_pct, pm.is_active;
GO

PRINT '[V453] PASO 5 OK: ai.v_predictions_pending creada WITH SCHEMABINDING';
GO

-- =============================================================================
-- PASO 6: Backfill inicial — encolar top 100 entidades elegibles por modelo
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION V453_backfill;
    PRINT '[V453] ===== BACKFILL INICIAL =====';

    DECLARE @paver_cid  uniqueidentifier = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB'; -- Paver
    DECLARE @n_enqueued int = 0;
    DECLARE @n_batch    int;

    -- Modelo IDs (confirmados de la BD)
    DECLARE @m_die_wear    uniqueidentifier = 'C89E1285-EF4E-4F91-A210-A663EAA52CA9'; -- die_wear_predictor_v2
    DECLARE @m_comp_fail   uniqueidentifier = '9059DE1F-BB32-41E7-8722-5F8B48FA162C'; -- component_failure_classifier
    DECLARE @m_oee         uniqueidentifier = '16A7B142-7D8D-4FEF-A3D2-5A263F970329'; -- oee_anomaly_detector
    DECLARE @m_maint_time  uniqueidentifier = 'A8AC6EFF-5D10-4A87-9C04-57DB8492009D'; -- maintenance_time_estimator
    DECLARE @m_quality     uniqueidentifier = 'F0F6A04E-CCFE-4AE7-8BA2-C89F5B635082'; -- quality_defect_predictor

    -- ------------------------------------------------------------------
    -- M1: die_wear_predictor_v2 -> engineering.dies activos
    -- ------------------------------------------------------------------
    INSERT INTO ai.prediction_queue
        (model_id, input_entity_type, input_entity_id, input_features_json, status, priority, company_id)
    SELECT TOP 100
        @m_die_wear,
        'die',
        CAST(d.id AS varchar(100)),
        (SELECT d.die_number AS die_number,
                CAST(d.shut_height_mm AS varchar(20)) AS shut_height_mm,
                CAST(d.strip_width_mm AS varchar(20)) AS strip_width_mm
         FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        'pending', 7, d.company_id
    FROM engineering.dies d
    WHERE d.is_active = 1
      AND NOT EXISTS (
            SELECT 1 FROM ai.prediction_queue q
            WHERE  q.model_id = @m_die_wear
              AND  q.input_entity_id = CAST(d.id AS varchar(100))
              AND  q.status NOT IN ('failed')
          )
    ORDER BY d.created_at DESC;

    SET @n_batch = @@ROWCOUNT; SET @n_enqueued = @n_enqueued + @n_batch;
    PRINT '[V453] M1 die_wear: ' + CAST(@n_batch AS varchar(10)) + ' dies encolados';

    -- ------------------------------------------------------------------
    -- M2: component_failure_classifier -> die_components wear_class A
    -- ------------------------------------------------------------------
    INSERT INTO ai.prediction_queue
        (model_id, input_entity_type, input_entity_id, input_features_json, status, priority, company_id)
    SELECT TOP 100
        @m_comp_fail,
        'component',
        CAST(dc.id AS varchar(100)),
        (SELECT dc.position_code      AS position_code,
                dc.component_category AS component_category,
                dc.wear_class         AS wear_class,
                CAST(dc.nominal_length_mm AS varchar(20)) AS nominal_length_mm
         FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        'pending', 6, dc.company_id
    FROM engineering.die_components dc
    WHERE dc.is_active  = 1
      AND dc.wear_class = 'A'
      AND NOT EXISTS (
            SELECT 1 FROM ai.prediction_queue q
            WHERE  q.model_id = @m_comp_fail
              AND  q.input_entity_id = CAST(dc.id AS varchar(100))
              AND  q.status NOT IN ('failed')
          )
    ORDER BY dc.created_at DESC;

    SET @n_batch = @@ROWCOUNT; SET @n_enqueued = @n_enqueued + @n_batch;
    PRINT '[V453] M2 component_failure: ' + CAST(@n_batch AS varchar(10)) + ' componentes A encolados';

    -- ------------------------------------------------------------------
    -- M3: oee_anomaly_detector -> asset_register machines activas
    -- ------------------------------------------------------------------
    INSERT INTO ai.prediction_queue
        (model_id, input_entity_type, input_entity_id, input_features_json, status, priority, company_id)
    SELECT TOP 100
        @m_oee,
        'machine',
        CAST(ar.asset_id AS varchar(100)),
        (SELECT ar.asset_code  AS asset_code,
                ar.asset_name  AS asset_name,
                ar.asset_class AS asset_class
         FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        'pending', 6, @paver_cid
    FROM maintenance.asset_register ar
    WHERE ar.asset_class = 'machine'
      AND ar.is_active   = 1
      AND NOT EXISTS (
            SELECT 1 FROM ai.prediction_queue q
            WHERE  q.model_id = @m_oee
              AND  q.input_entity_id = CAST(ar.asset_id AS varchar(100))
              AND  q.status NOT IN ('failed')
          )
    ORDER BY ar.id ASC;

    SET @n_batch = @@ROWCOUNT; SET @n_enqueued = @n_enqueued + @n_batch;
    PRINT '[V453] M3 oee_anomaly: ' + CAST(@n_batch AS varchar(10)) + ' maquinas encoladas';

    -- ------------------------------------------------------------------
    -- M4: maintenance_time_estimator -> work_orders abiertas
    -- ------------------------------------------------------------------
    INSERT INTO ai.prediction_queue
        (model_id, input_entity_type, input_entity_id, input_features_json, status, priority, company_id)
    SELECT TOP 100
        @m_maint_time,
        'work_order',
        CAST(wo.id AS varchar(100)),
        (SELECT wo.wo_number        AS wo_number,
                wo.maintenance_type AS maintenance_type,
                wo.status           AS status,
                CAST(wo.priority AS varchar(10)) AS priority
         FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        'pending', 5, @paver_cid
    FROM maintenance.work_orders wo
    WHERE wo.status NOT IN ('completed','cancelled')
      AND NOT EXISTS (
            SELECT 1 FROM ai.prediction_queue q
            WHERE  q.model_id = @m_maint_time
              AND  q.input_entity_id = CAST(wo.id AS varchar(100))
              AND  q.status NOT IN ('failed')
          )
    ORDER BY wo.scheduled_date ASC;

    SET @n_batch = @@ROWCOUNT; SET @n_enqueued = @n_enqueued + @n_batch;
    PRINT '[V453] M4 maintenance_time: ' + CAST(@n_batch AS varchar(10)) + ' work_orders encoladas';

    -- ------------------------------------------------------------------
    -- M5: quality_defect_predictor -> production_orders activas (o recientes)
    -- ------------------------------------------------------------------
    INSERT INTO ai.prediction_queue
        (model_id, input_entity_type, input_entity_id, input_features_json, status, priority, company_id)
    SELECT TOP 100
        @m_quality,
        'production_order',
        CAST(po.id AS varchar(100)),
        (SELECT po.po_number        AS po_number,
                po.status           AS status,
                CAST(po.quantity_ordered AS varchar(20)) AS quantity_ordered,
                CAST(po.quantity_scrap   AS varchar(20)) AS quantity_scrap,
                CAST(po.oee_quality_pct  AS varchar(20)) AS oee_quality_pct
         FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        'pending', 5, po.company_id
    FROM production.production_orders po
    WHERE po.is_active = 1
      AND NOT EXISTS (
            SELECT 1 FROM ai.prediction_queue q
            WHERE  q.model_id = @m_quality
              AND  q.input_entity_id = CAST(po.id AS varchar(100))
              AND  q.status NOT IN ('failed')
          )
    ORDER BY po.planned_start DESC;

    SET @n_batch = @@ROWCOUNT; SET @n_enqueued = @n_enqueued + @n_batch;
    PRINT '[V453] M5 quality_defect: ' + CAST(@n_batch AS varchar(10)) + ' production_orders encoladas';

    PRINT '[V453] TOTAL BACKFILL: ' + CAST(@n_enqueued AS varchar(10)) + ' entidades encoladas';

    COMMIT TRANSACTION V453_backfill;
    PRINT '[V453] COMMIT PASO 6 (backfill) OK';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION V453_backfill;
    DECLARE @err6 NVARCHAR(4000) = ERROR_MESSAGE();
    RAISERROR('[V453] ROLLBACK PASO 6 (backfill): %s', 16, 1, @err6);
END CATCH;
GO

-- =============================================================================
-- PASO 7: Invariante INV-PRED-QUEUE-OK
-- =============================================================================
IF OBJECT_ID('dbo.invariants') IS NOT NULL
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.invariants WHERE code = 'INV-PRED-QUEUE-OK')
    BEGIN
        INSERT INTO dbo.invariants (code, description, query_sql, expected_result, severity, is_active, created_at)
        VALUES (
            'INV-PRED-QUEUE-OK',
            'No debe haber items en ai.prediction_queue en pending/processing mas de 7 dias (anomalia worker)',
            N'SELECT COUNT(*) FROM ai.prediction_queue WHERE status IN (''pending'',''processing'') AND created_at < DATEADD(DAY,-7,SYSUTCDATETIME())',
            '0',
            'HIGH',
            1,
            SYSUTCDATETIME()
        );
        PRINT '[V453] PASO 7 OK: invariante INV-PRED-QUEUE-OK insertada';
    END
    ELSE
        PRINT '[V453] PASO 7 SKIP: INV-PRED-QUEUE-OK ya existe';
END
ELSE
    PRINT '[V453] PASO 7 INFO: tabla dbo.invariants no existe - invariante queda registrada en migration_history';
GO

-- =============================================================================
-- PASO 8: SQL Agent Job — PaverBD_AI_Predictions_Stuck_Reset (cada 30 min)
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION V453_job;

    IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Predictions_Stuck_Reset')
    BEGIN
        EXEC msdb.dbo.sp_delete_job
            @job_name                = N'PaverBD_AI_Predictions_Stuck_Reset',
            @delete_unused_schedule  = 1;
        PRINT '[V453] Job anterior eliminado (idempotente)';
    END

    EXEC msdb.dbo.sp_add_job
        @job_name         = N'PaverBD_AI_Predictions_Stuck_Reset',
        @enabled          = 1,
        @description      = N'V453: Reset items stuck en processing >15 min en ai.prediction_queue. Cada 30 min.',
        @category_name    = N'[Uncategorized (Local)]',
        @owner_login_name = N'sa';

    EXEC msdb.dbo.sp_add_jobserver
        @job_name    = N'PaverBD_AI_Predictions_Stuck_Reset',
        @server_name = N'(LOCAL)';

    EXEC msdb.dbo.sp_add_jobstep
        @job_name        = N'PaverBD_AI_Predictions_Stuck_Reset',
        @step_name       = N'Reset stuck predictions rows',
        @subsystem       = N'TSQL',
        @database_name   = N'PaverBD',
        @command         = N'
-- SESSION_CONTEXT: Admin bypass para SQL Agent Job (sistema)
EXEC sp_set_session_context @key=N''user_company_id_guid'', @value=NULL, @read_only=0;

-- Reset items que llevan >15 min en processing (worker Python posiblemente muerto)
UPDATE ai.prediction_queue
SET    status        = N''pending'',
       retry_count   = retry_count + 1,
       error_message = LEFT(ISNULL(error_message,N'''') + N'' | [AUTO-RESET] stuck reset at '' + CONVERT(VARCHAR(30),SYSUTCDATETIME(),121), 2000)
WHERE  status = N''processing''
  AND  DATEDIFF(MINUTE, processed_at, SYSUTCDATETIME()) > 15;

DECLARE @reset_count INT = @@ROWCOUNT;
IF @reset_count > 0
    RAISERROR(N''[PaverBD_AI_Predictions_Stuck_Reset] Items reseteados: %d'',0,1,@reset_count) WITH NOWAIT;

-- Marcar failed definitivo tras 5 reintentos
UPDATE ai.prediction_queue
SET    status        = N''failed'',
       error_message = LEFT(ISNULL(error_message,N'''') + N'' | [FINAL-FAIL] max retries reached'', 2000)
WHERE  status      = N''pending''
  AND  retry_count >= 5;
',
        @on_success_action = 1,
        @on_fail_action    = 2,
        @retry_attempts    = 1,
        @retry_interval    = 2;

    EXEC msdb.dbo.sp_add_schedule
        @schedule_name        = N'Every_30min_V453',
        @freq_type            = 4,
        @freq_interval        = 1,
        @freq_subday_type     = 4,
        @freq_subday_interval = 30,
        @active_start_date    = 20260101,
        @active_end_date      = 99991231,
        @active_start_time    = 0,
        @active_end_time      = 235959;

    EXEC msdb.dbo.sp_attach_schedule
        @job_name      = N'PaverBD_AI_Predictions_Stuck_Reset',
        @schedule_name = N'Every_30min_V453';

    PRINT '[V453] PASO 8 OK: Job PaverBD_AI_Predictions_Stuck_Reset creado (cada 30 min)';

    COMMIT TRANSACTION V453_job;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION V453_job;
    DECLARE @err8 NVARCHAR(4000) = ERROR_MESSAGE();
    RAISERROR('[V453] ROLLBACK PASO 8 (job): %s', 16, 1, @err8);
END CATCH;
GO

-- =============================================================================
-- PASO 9: migration_history v='453'
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION V453_history;

    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '453')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('453',
             'V453_ai_predictions_worker.sql',
             CONVERT(varchar(64), HASHBYTES('SHA2_256', N'V453_ai_predictions_worker'), 2),
             SUSER_SNAME(),
             SYSUTCDATETIME(),
             1,
             NULL);
        PRINT '[V453] PASO 9 OK: migration_history v=453 registrada';
    END
    ELSE
    BEGIN
        UPDATE dbo.migration_history
        SET    applied_at    = SYSUTCDATETIME(),
               applied_by    = SUSER_SNAME(),
               success       = 1,
               error_message = NULL
        WHERE  version = '453';
        PRINT '[V453] PASO 9 OK: migration_history v=453 actualizada (re-run)';
    END

    COMMIT TRANSACTION V453_history;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION V453_history;
    DECLARE @err9 NVARCHAR(4000) = ERROR_MESSAGE();
    RAISERROR('[V453] ROLLBACK PASO 9 (history): %s', 16, 1, @err9);
END CATCH;
GO

-- =============================================================================
-- POST-FLIGHT MITOCONDRIAL — 8 CAPAS
-- =============================================================================
PRINT '[V453] ===== POST-FLIGHT MITOCONDRIAL 8 CAPAS =====';
GO

SET NOCOUNT ON;

-- CAPA 1: Datos
PRINT '--- CAPA 1: DATOS ---';
SELECT 'ai.prediction_queue' AS objeto,
    COUNT(*) AS total_rows,
    SUM(CASE WHEN status='pending'    THEN 1 ELSE 0 END) AS pending,
    SUM(CASE WHEN status='processing' THEN 1 ELSE 0 END) AS processing,
    SUM(CASE WHEN status='done'       THEN 1 ELSE 0 END) AS done,
    SUM(CASE WHEN status='failed'     THEN 1 ELSE 0 END) AS failed
FROM ai.prediction_queue;
GO

SELECT 'ai.predictions' AS objeto, COUNT(*) AS total_rows FROM ai.predictions;
SELECT 'ai.predictive_models' AS objeto, COUNT(*) AS total_rows FROM ai.predictive_models;
GO

-- CAPA 2: Dependencias (objetos creados)
PRINT '--- CAPA 2: DEPENDENCIAS ---';
SELECT o.name, o.type_desc
FROM sys.objects o
JOIN sys.schemas s ON o.schema_id = s.schema_id
WHERE s.name = 'ai'
  AND o.name IN (
      'prediction_queue',
      'sp_predictions_dequeue',
      'sp_predictions_record',
      'sp_predictions_failed',
      'v_predictions_pending'
  )
ORDER BY o.type_desc, o.name;
GO

-- CAPA 2b: Proc smoke (batch=0 valida el proc sin dequeue real)
PRINT '--- CAPA 2b: PROC SMOKE TEST ---';
EXEC sp_set_session_context @key=N'user_company_id_guid', @value=NULL, @read_only=0;
EXEC ai.sp_predictions_dequeue @batch_size = 0;
PRINT '[V453] sp_predictions_dequeue smoke OK';
GO

-- CAPA 2c: View smoke
PRINT '--- CAPA 2c: VIEW SMOKE ---';
SELECT model_name, model_type, cnt_pending, cnt_done, cnt_predictions_generated
FROM ai.v_predictions_pending
ORDER BY cnt_pending DESC;
GO

-- CAPA 3: RLS
PRINT '--- CAPA 3: RLS ---';
SELECT p.name AS policy_name, p.is_enabled,
       pp.predicate_type_desc, pp.operation_desc,
       OBJECT_NAME(pp.target_object_id) AS target_table
FROM sys.security_policies p
JOIN sys.security_predicates pp ON p.object_id = pp.object_id
WHERE OBJECT_NAME(pp.target_object_id) = 'prediction_queue';
GO

-- CAPA 4: Indices
PRINT '--- CAPA 4: INDICES ---';
SELECT i.name, i.type_desc, i.is_disabled
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID('ai.prediction_queue')
ORDER BY i.index_id;
GO

-- CAPA 5: SQL Agent Job
PRINT '--- CAPA 5: SQL AGENT JOB ---';
SELECT j.name, j.enabled, s.freq_subday_interval AS freq_min
FROM msdb.dbo.sysjobs j
JOIN msdb.dbo.sysjobschedules jsch ON j.job_id = jsch.job_id
JOIN msdb.dbo.sysschedules s       ON jsch.schedule_id = s.schedule_id
WHERE j.name = N'PaverBD_AI_Predictions_Stuck_Reset';
GO

-- CAPA 6: FK integridad
PRINT '--- CAPA 6: FK INTEGRIDAD ---';
SELECT fk.name AS fk_name, fk.is_disabled
FROM sys.foreign_keys fk
WHERE fk.parent_object_id = OBJECT_ID('ai.prediction_queue');
GO

-- CAPA 7: Concurrencia
PRINT '--- CAPA 7: LOCKS ---';
SELECT COUNT(*) AS blocking_chains
FROM sys.dm_exec_requests r
WHERE r.blocking_session_id <> 0;
GO

-- CAPA 8: migration_history + backfill por modelo
PRINT '--- CAPA 8: MIGRATION HISTORY ---';
SELECT version, script_name, applied_by, applied_at, success
FROM dbo.migration_history
WHERE version = '453';
GO

PRINT '--- CAPA 8b: BACKFILL POR MODELO ---';
SELECT
    pm.model_name,
    pm.model_type,
    pm.target_entity_type,
    COUNT(q.id) AS enqueued
FROM ai.predictive_models pm
LEFT JOIN ai.prediction_queue q ON q.model_id = pm.id
GROUP BY pm.model_name, pm.model_type, pm.target_entity_type
ORDER BY enqueued DESC;
GO

PRINT '[V453] ===== FIN POST-FLIGHT ===== VERIFICAR VERDICT CONSOLIDADO =====';
PRINT '[V453] NEXT: ejecutar sp_check_all_invariants y comparar con 133 pre-vuelo';
GO
