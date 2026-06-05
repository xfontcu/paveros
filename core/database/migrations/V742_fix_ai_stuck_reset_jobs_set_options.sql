-- =============================================================================
-- V742_fix_ai_stuck_reset_jobs_set_options.sql
-- Anade SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; al inicio del step1
-- de los 4 jobs SQL Agent que fallan por filtered indexes (leccion V358 Exp.46):
--
--   PaverBD_AI_Embedding_Stuck_Reset  (56 FAIL/24h)
--     -> UPDATE ai.embedding_queue ... WHERE status='processing'
--     -> IX_emb_q_pending_dispatch_v675 es filtered index -> requiere QI=ON
--
--   PaverBD_AI_Predictions_Stuck_Reset (56 FAIL/24h)
--     -> UPDATE ai.prediction_queue ... WHERE status='processing'
--     -> IX_pred_q_processing_recent_v675 es filtered index -> requiere QI=ON
--
--   PaverBD_Hourly_LogBackup (20 FAIL/24h)
--     -> BACKUP LOG con ENCRYPTION (SERVER CERTIFICATE) requiere QI=ON + AN=ON
--
--   PaverBD_AI_Index_Drop_Scanner (2 FAIL)
--     -> EXEC ai.sp_scan_unused_indexes; el SP puede tocar tablas con
--     filtered indexes -> misma causa raiz, mismo fix preventivo.
--
-- HALLAZGO: los 4 jobs tienen el mismo bug de SET options faltantes.
-- Se corrigen los 4 en esta migracion para evitar reincidencia.
--
-- Metodo: sp_update_jobstep prepend 'SET QUOTED_IDENTIFIER ON;\nSET ANSI_NULLS ON;\n'
-- al command existente. No se modifica ninguna otra propiedad del step.
--
-- IATF 16949: §9.2 (audit interna), §8.1 (planificacion operacional)
-- Norma: Solo Aditivo. SET QUOTED_IDENTIFIER ON obligatorio (leccion V358).
-- Sesion: 2026-06-05 Oleada 2
-- =============================================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

BEGIN TRANSACTION;
BEGIN TRY

    -- -------------------------------------------------------------------------
    -- Job 1: PaverBD_AI_Embedding_Stuck_Reset  step 1
    -- -------------------------------------------------------------------------
    DECLARE @job_id_emb UNIQUEIDENTIFIER;
    SELECT @job_id_emb = job_id FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Embedding_Stuck_Reset';

    IF @job_id_emb IS NULL
        RAISERROR(N'V742: Job PaverBD_AI_Embedding_Stuck_Reset no encontrado.', 16, 1);

    DECLARE @cmd_emb NVARCHAR(MAX);
    SELECT @cmd_emb = command FROM msdb.dbo.sysjobsteps WHERE job_id = @job_id_emb AND step_id = 1;

    IF @cmd_emb NOT LIKE N'SET QUOTED_IDENTIFIER ON%'
    BEGIN
        DECLARE @new_cmd_emb NVARCHAR(MAX) = N'SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
' + @cmd_emb;
        EXEC msdb.dbo.sp_update_jobstep @job_id = @job_id_emb, @step_id = 1, @command = @new_cmd_emb;
        PRINT 'V742: PaverBD_AI_Embedding_Stuck_Reset step1 actualizado.';
    END
    ELSE
        PRINT 'V742: PaverBD_AI_Embedding_Stuck_Reset step1 ya tenia SET QUOTED_IDENTIFIER ON.';

    -- -------------------------------------------------------------------------
    -- Job 2: PaverBD_AI_Predictions_Stuck_Reset  step 1
    -- -------------------------------------------------------------------------
    DECLARE @job_id_pred UNIQUEIDENTIFIER;
    SELECT @job_id_pred = job_id FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Predictions_Stuck_Reset';

    IF @job_id_pred IS NULL
        RAISERROR(N'V742: Job PaverBD_AI_Predictions_Stuck_Reset no encontrado.', 16, 1);

    DECLARE @cmd_pred NVARCHAR(MAX);
    SELECT @cmd_pred = command FROM msdb.dbo.sysjobsteps WHERE job_id = @job_id_pred AND step_id = 1;

    IF @cmd_pred NOT LIKE N'SET QUOTED_IDENTIFIER ON%'
    BEGIN
        DECLARE @new_cmd_pred NVARCHAR(MAX) = N'SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
' + @cmd_pred;
        EXEC msdb.dbo.sp_update_jobstep @job_id = @job_id_pred, @step_id = 1, @command = @new_cmd_pred;
        PRINT 'V742: PaverBD_AI_Predictions_Stuck_Reset step1 actualizado.';
    END
    ELSE
        PRINT 'V742: PaverBD_AI_Predictions_Stuck_Reset step1 ya tenia SET QUOTED_IDENTIFIER ON.';

    -- -------------------------------------------------------------------------
    -- Job 3: PaverBD_Hourly_LogBackup  step 1
    -- BACKUP LOG con ENCRYPTION requiere QI=ON y AN=ON.
    -- 20 FAIL/24h confirmados en forense.
    -- -------------------------------------------------------------------------
    DECLARE @job_id_bkp UNIQUEIDENTIFIER;
    SELECT @job_id_bkp = job_id FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_Hourly_LogBackup';

    IF @job_id_bkp IS NULL
        RAISERROR(N'V742: Job PaverBD_Hourly_LogBackup no encontrado.', 16, 1);

    DECLARE @cmd_bkp NVARCHAR(MAX);
    SELECT @cmd_bkp = command FROM msdb.dbo.sysjobsteps WHERE job_id = @job_id_bkp AND step_id = 1;

    IF @cmd_bkp NOT LIKE N'SET QUOTED_IDENTIFIER ON%'
    BEGIN
        DECLARE @new_cmd_bkp NVARCHAR(MAX) = N'SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
' + @cmd_bkp;
        EXEC msdb.dbo.sp_update_jobstep @job_id = @job_id_bkp, @step_id = 1, @command = @new_cmd_bkp;
        PRINT 'V742: PaverBD_Hourly_LogBackup step1 actualizado.';
    END
    ELSE
        PRINT 'V742: PaverBD_Hourly_LogBackup step1 ya tenia SET QUOTED_IDENTIFIER ON.';

    -- -------------------------------------------------------------------------
    -- Job 4: PaverBD_AI_Index_Drop_Scanner  step 1
    -- EXEC ai.sp_scan_unused_indexes puede acceder tablas con filtered indexes.
    -- 2 FAIL confirmados. Fix preventivo mismo patron.
    -- -------------------------------------------------------------------------
    DECLARE @job_id_idx UNIQUEIDENTIFIER;
    SELECT @job_id_idx = job_id FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Index_Drop_Scanner';

    IF @job_id_idx IS NULL
    BEGIN
        PRINT 'V742: Job PaverBD_AI_Index_Drop_Scanner no encontrado - se omite (no critico).';
    END
    ELSE
    BEGIN
        DECLARE @cmd_idx NVARCHAR(MAX);
        SELECT @cmd_idx = command FROM msdb.dbo.sysjobsteps WHERE job_id = @job_id_idx AND step_id = 1;

        IF @cmd_idx NOT LIKE N'SET QUOTED_IDENTIFIER ON%'
        BEGIN
            DECLARE @new_cmd_idx NVARCHAR(MAX) = N'SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
' + @cmd_idx;
            EXEC msdb.dbo.sp_update_jobstep @job_id = @job_id_idx, @step_id = 1, @command = @new_cmd_idx;
            PRINT 'V742: PaverBD_AI_Index_Drop_Scanner step1 actualizado.';
        END
        ELSE
            PRINT 'V742: PaverBD_AI_Index_Drop_Scanner step1 ya tenia SET QUOTED_IDENTIFIER ON.';
    END

    -- -------------------------------------------------------------------------
    -- Registro en migration_history
    -- -------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '742')
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
        VALUES (
            '742',
            'V742_fix_ai_stuck_reset_jobs_set_options.sql',
            'V742-FIX-4JOBS-SET-QUOTED-IDENTIFIER-OLEADA2',
            SUSER_SNAME(),
            SYSUTCDATETIME(),
            1
        );

    COMMIT TRANSACTION;
    PRINT 'V742 aplicada OK: 4 jobs corregidos con SET QUOTED_IDENTIFIER ON.';

END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    DECLARE @err742 NVARCHAR(2000) = ERROR_MESSAGE();
    RAISERROR(N'V742 FAIL: %s', 16, 1, @err742);
END CATCH;
