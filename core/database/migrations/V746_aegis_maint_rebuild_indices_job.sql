-- V746_aegis_maint_rebuild_indices_job.sql
-- SQL Agent Job: PaverBD_AEGIS_MAINT_Rebuild_Indices (AEGIS §6.7)
-- Rebuild ONLINE de índices fragmentados > 30% && page_count > 100
-- Batch máx 5 índices por noche. Schedule 02:30 AM (después de FULL backup 22:00)
-- Log en ops.maintenance_history. Sonnet-C / Oleada 3 / 2026-06-05

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;

PRINT 'V746: Inicio job AEGIS_MAINT_Rebuild_Indices';

-- ============================================================
-- 1. Verificar que ops.maintenance_history existe (crear si no)
-- ============================================================
IF OBJECT_ID('ops.maintenance_history') IS NULL
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'ops')
        EXEC sp_executesql N'CREATE SCHEMA ops';

    CREATE TABLE ops.maintenance_history (
        maint_id      BIGINT          NOT NULL IDENTITY(1,1),
        frequency     NVARCHAR(20)    NOT NULL,
        task_code     NVARCHAR(20)    NOT NULL,
        started_at    DATETIMEOFFSET(3) NULL,
        finished_at   DATETIMEOFFSET(3) NULL,
        duration_ms   INT             NULL,
        success       BIT             NOT NULL DEFAULT 0,
        rows_affected BIGINT          NULL,
        output_summary NVARCHAR(500)  NULL,
        error_message NVARCHAR(2000)  NULL,
        executed_by   NVARCHAR(120)   NOT NULL DEFAULT SYSTEM_USER,
        is_demo_data  BIT             NOT NULL DEFAULT 1,
        created_at    DATETIMEOFFSET(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by    NVARCHAR(120)   NOT NULL DEFAULT SYSTEM_USER,
        modified_at   DATETIMEOFFSET(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by   NVARCHAR(120)   NULL,
        sys_start_time DATETIME2 GENERATED ALWAYS AS ROW START,
        sys_end_time   DATETIME2 GENERATED ALWAYS AS ROW END,
        PERIOD FOR SYSTEM_TIME (sys_start_time, sys_end_time),
        CONSTRAINT PK_maintenance_history PRIMARY KEY (maint_id)
    ) WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = ops.maintenance_history_history));
    PRINT 'V746: ops.maintenance_history creada (no existia).';
END
ELSE
    PRINT 'V746: ops.maintenance_history ya existe.';

-- ============================================================
-- 2. SP interno: ejecuta el rebuild batch
-- ============================================================
IF OBJECT_ID('ops.sp_aegis_rebuild_fragmented_indexes', 'P') IS NOT NULL
    DROP PROCEDURE ops.sp_aegis_rebuild_fragmented_indexes;

EXEC sp_executesql N'
CREATE PROCEDURE ops.sp_aegis_rebuild_fragmented_indexes
    @max_batch      INT  = 5,
    @frag_threshold INT  = 30,
    @min_pages      INT  = 100,
    @dry_run        BIT  = 0
AS
BEGIN
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;
    SET NOCOUNT ON;

    DECLARE @started_at DATETIMEOFFSET(3) = SYSUTCDATETIME();
    DECLARE @rebuilt    INT = 0;
    DECLARE @errors     INT = 0;
    DECLARE @summary    NVARCHAR(500);
    DECLARE @err_msg    NVARCHAR(2000) = N'''';

    -- Admin session context para evitar RLS block (ADR-005 V703)
    EXEC sp_set_session_context @key=N''user_security_level'', @value=7, @read_only=0;

    -- Candidatos: índices fragmentados por encima del umbral, excl. XML/spatial
    CREATE TABLE #candidates (
        schema_name  NVARCHAR(128),
        table_name   NVARCHAR(128),
        index_name   NVARCHAR(128),
        frag_pct     FLOAT,
        page_count   BIGINT,
        allow_online BIT
    );

    INSERT INTO #candidates (schema_name, table_name, index_name, frag_pct, page_count, allow_online)
    SELECT TOP (@max_batch)
        s.name,
        t.name,
        i.name,
        ips.avg_fragmentation_in_percent,
        ips.page_count,
        CASE WHEN i.type IN (1, 2) THEN 1 ELSE 0 END   -- clustered/nonclustered admiten ONLINE
    FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, N''LIMITED'') ips
    JOIN sys.indexes i  ON i.object_id = ips.object_id AND i.index_id = ips.index_id
    JOIN sys.tables  t  ON t.object_id = i.object_id
    JOIN sys.schemas s  ON s.schema_id = t.schema_id
    WHERE ips.avg_fragmentation_in_percent >= @frag_threshold
      AND ips.page_count                   >= @min_pages
      AND i.name IS NOT NULL
      AND i.type IN (1, 2)
    ORDER BY ips.avg_fragmentation_in_percent DESC, ips.page_count DESC;

    IF @dry_run = 1
    BEGIN
        SELECT schema_name, table_name, index_name,
               ROUND(frag_pct, 1) AS frag_pct,
               page_count,
               allow_online,
               CASE WHEN allow_online = 1 THEN ''REBUILD ONLINE'' ELSE ''REORGANIZE'' END AS action
        FROM #candidates;
        DROP TABLE #candidates;
        RETURN;
    END

    DECLARE @schema  NVARCHAR(128);
    DECLARE @table   NVARCHAR(128);
    DECLARE @idx     NVARCHAR(128);
    DECLARE @online  BIT;
    DECLARE @sql     NVARCHAR(1000);

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT schema_name, table_name, index_name, allow_online FROM #candidates;

    OPEN cur;
    FETCH NEXT FROM cur INTO @schema, @table, @idx, @online;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            IF @online = 1
                SET @sql = N''ALTER INDEX ['' + @idx + N''] ON ['' + @schema + N''].['' + @table + N''] REBUILD WITH (ONLINE = ON, SORT_IN_TEMPDB = ON)'';
            ELSE
                SET @sql = N''ALTER INDEX ['' + @idx + N''] ON ['' + @schema + N''].['' + @table + N''] REORGANIZE'';
            EXEC sp_executesql @sql;
            SET @rebuilt += 1;
        END TRY
        BEGIN CATCH
            SET @errors += 1;
            SET @err_msg += LEFT(SCHEMA_NAME() + N''.'' + ERROR_MESSAGE() + N'' | '', 400);
        END CATCH
        FETCH NEXT FROM cur INTO @schema, @table, @idx, @online;
    END
    CLOSE cur;
    DEALLOCATE cur;
    DROP TABLE #candidates;

    SET @summary = CONCAT(N''AEGIS rebuilt='', @rebuilt, N'' errors='', @errors,
                          N'' batch='', @max_batch, N'' frag>='', @frag_threshold, N''%'');

    INSERT INTO ops.maintenance_history
        (frequency, task_code, started_at, finished_at, duration_ms,
         success, rows_affected, output_summary, error_message, is_demo_data)
    VALUES
        (N''daily'', N''AEGIS-REBUILD'',
         @started_at, SYSUTCDATETIME(),
         DATEDIFF(MILLISECOND, @started_at, SYSUTCDATETIME()),
         CASE WHEN @errors = 0 THEN 1 ELSE 0 END,
         @rebuilt, @summary,
         NULLIF(@err_msg, N''''), 1);
END';

PRINT 'V746: SP ops.sp_aegis_rebuild_fragmented_indexes creado.';

-- ============================================================
-- 3. Crear o actualizar SQL Agent Job
-- ============================================================
-- Eliminar job si existe (para recrear schedule limpio)
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AEGIS_MAINT_Rebuild_Indices')
BEGIN
    EXEC msdb.dbo.sp_delete_job @job_name = N'PaverBD_AEGIS_MAINT_Rebuild_Indices', @delete_unused_schedule = 1;
    PRINT 'V746: Job previo eliminado para recrear con schedule correcto.';
END

EXEC msdb.dbo.sp_add_job
    @job_name        = N'PaverBD_AEGIS_MAINT_Rebuild_Indices',
    @enabled         = 1,
    @description     = N'AEGIS §6.7 — Rebuild online índices fragmentados >30% page_count>100. Batch 5/noche. 02:30 AM.',
    @category_name   = N'Database Maintenance',
    @owner_login_name = N'sa';

-- Step 1: headers obligatorios + lógica (lección V358)
EXEC msdb.dbo.sp_add_jobstep
    @job_name    = N'PaverBD_AEGIS_MAINT_Rebuild_Indices',
    @step_name   = N'AEGIS Rebuild Fragmented Indexes',
    @step_id     = 1,
    @subsystem   = N'TSQL',
    @database_name = N'PaverBD',
    @command     = N'SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
-- AEGIS §6.7 nightly index rebuild (Oleada 3 V746)
EXEC sp_set_session_context @key=N''user_security_level'', @value=7, @read_only=0;
EXEC ops.sp_aegis_rebuild_fragmented_indexes @max_batch=5, @frag_threshold=30, @min_pages=100, @dry_run=0;',
    @on_success_action = 1,
    @on_fail_action    = 2;

-- Schedule: diario 02:30 AM (FULL backup en 22:00, DIFF en madrugada no definida, log cada hora)
-- 02:30 AM elegido para no solapar con FULL (22:00) y dejar margen a integridad (03:00 si existe)
EXEC msdb.dbo.sp_add_schedule
    @schedule_name    = N'AEGIS_Daily_0230',
    @freq_type        = 4,
    @freq_interval    = 1,
    @active_start_time = 023000;

EXEC msdb.dbo.sp_attach_schedule
    @job_name      = N'PaverBD_AEGIS_MAINT_Rebuild_Indices',
    @schedule_name = N'AEGIS_Daily_0230';

EXEC msdb.dbo.sp_add_jobserver
    @job_name   = N'PaverBD_AEGIS_MAINT_Rebuild_Indices',
    @server_name = N'(local)';

PRINT 'V746: Job PaverBD_AEGIS_MAINT_Rebuild_Indices creado. Schedule 02:30 AM diario.';

-- ============================================================
-- 4. Registrar migración
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '746')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('746', 'V746_aegis_maint_rebuild_indices_job.sql', 'V746-AEGIS-MAINT-REBUILD-INDICES-JOB-OLEADA3', SUSER_SNAME(), SYSUTCDATETIME(), 1);

PRINT 'V746: Completado. Job AEGIS activo + SP rebuild + log ops.maintenance_history.';
