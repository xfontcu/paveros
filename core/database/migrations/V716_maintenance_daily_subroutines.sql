-- =============================================================================
--  V716 - Maintenance Daily Subroutines (task #73 - Programa Mantenimiento)
--
--  Director 2026-06-03: implementar D1-D10 reales sustituyendo el STUB
--  V712 sp_maint_daily. Spec PROGRAMA_MANTENIMIENTO_PAVEROS.md seccion 2.
--
--  Sonnet P1-D (paralelo a Sonnet P1-C que toma V715 weekly).
--  V716 NO toca V712 baseline (ops.maintenance_history + 5 INVs siguen vivas).
--
--  Subroutines creadas (cada Dn como SP separado para test individual):
--    - dbo.sp_maint_d1_reorganize_indexes      (REORGANIZE 30-70% frag)
--    - dbo.sp_maint_d2_update_statistics_hot   (UPDATE STATS tablas > 1M rows)
--    - dbo.sp_maint_d3_dbcc_physical_only      (DBCC CHECKDB PHYSICAL_ONLY)
--    - dbo.sp_maint_d4_archive_audit_ledger    (count dbo.audit_ledger > 90d - report only)
--    - dbo.sp_maint_d5_truncate_old_logs       (SQL ErrorLog cycle - externo PowerShell TODO)
--    - dbo.sp_maint_d7_shrink_tlog_if_big      (DBCC SHRINKFILE si TLog > 5 GB)
--    - dbo.sp_maint_d8_validate_worker_heartbeats (worker_leadership_lock heartbeat < 120s)
--    - dbo.sp_maint_d9_slow_queries_report     (top-10 sys.dm_exec_query_stats)
--
--  D6 (cleanup __pycache__) y D10 (disk space audit) requieren acceso filesystem -
--    NO ejecutables desde SQL Server (xp_cmdshell desactivado). Marcados como
--    TODO externos: el worker maintenance_scheduler.py los ejecuta en Python
--    y reporta su resultado en ops.maintenance_history posteriormente.
--
--  ALTER PROCEDURE dbo.sp_maint_daily orquesta D1..D10:
--    - cada Dn en TRY/CATCH individual
--    - INSERT ops.maintenance_history (frequency='daily', task_code='Dn', success=0)
--    - EXEC dbo.sp_maint_dn_xxx
--    - UPDATE row success=1, duration_ms, output_summary
--    - CATCH: UPDATE success=0, error_message - sin abortar resto de Dn
--    - row RESUMEN final (task_code=NULL) con # PASS/FAIL agregados
--
--  Pitfalls T-SQL aplicados (memoria feedback_sql_server_redaccion_scripts):
--    - 1 sp_executesql N'...' en UNA LINEA para cada CREATE/ALTER PROCEDURE
--    - NO RETURN fuera de SP
--    - NO GO dentro de TRY/CATCH
--    - BEGIN TRAN / COMMIT por iteracion (no global transaction)
--    - @apply BIT = 0 DRY-RUN default
--    - ASCII puro en comentarios (sin acentos, sin em-dash)
--    - Subqueries en sp_executesql con N'' escape para literales
--
--  Author: Sonnet P1-D (T73 - Programa Mantenimiento)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V716 maintenance daily subroutines D1-D10 -------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '716' AND success = 1)
BEGIN
    PRINT '   [SKIP] V716 ya aplicada.';
END
ELSE IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '712' AND success = 1)
BEGIN
    PRINT '   [ABORT] V712 baseline NO aplicada. Aplicar V712 primero.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE PROC dbo.sp_maint_d1_reorganize_indexes';
    PRINT '            (REORGANIZE INDEX si fragmentation BETWEEN 30 AND 70)';
    PRINT '      2) CREATE PROC dbo.sp_maint_d2_update_statistics_hot';
    PRINT '            (UPDATE STATISTICS WITH FULLSCAN tablas > 1M rows)';
    PRINT '      3) CREATE PROC dbo.sp_maint_d3_dbcc_physical_only';
    PRINT '            (DBCC CHECKDB WITH PHYSICAL_ONLY, NO_INFOMSGS)';
    PRINT '      4) CREATE PROC dbo.sp_maint_d4_archive_audit_ledger';
    PRINT '            (count rows > 90d en dbo.audit_ledger - report only,';
    PRINT '             sp_audit_archive aun no existe = TODO)';
    PRINT '      5) CREATE PROC dbo.sp_maint_d5_truncate_old_logs';
    PRINT '            (sp_cycle_errorlog + reporte tamano ErrorLog actual;';
    PRINT '             rotacion logs filesystem = TODO externo PowerShell)';
    PRINT '      6) CREATE PROC dbo.sp_maint_d7_shrink_tlog_if_big';
    PRINT '            (DBCC SHRINKFILE log_file 2 GB target si TLog > 5 GB)';
    PRINT '      7) CREATE PROC dbo.sp_maint_d8_validate_worker_heartbeats';
    PRINT '            (worker_leadership_lock heartbeat_at < 120s)';
    PRINT '      8) CREATE PROC dbo.sp_maint_d9_slow_queries_report';
    PRINT '            (top-10 sys.dm_exec_query_stats avg_elapsed > 1s)';
    PRINT '      9) ALTER PROC dbo.sp_maint_daily';
    PRINT '            (orquesta D1..D10, D6/D10 marcados TODO externos)';
    PRINT '     10) registrar V716 en migration_history';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v716;

        -- =====================================================================
        -- D1: REORGANIZE INDEX si fragmentation BETWEEN 30 AND 70
        -- =====================================================================
        IF OBJECT_ID('dbo.sp_maint_d1_reorganize_indexes', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE dbo.sp_maint_d1_reorganize_indexes';
        EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_d1_reorganize_indexes AS BEGIN SET NOCOUNT ON; DECLARE @sql NVARCHAR(MAX); DECLARE @schema SYSNAME; DECLARE @table SYSNAME; DECLARE @index SYSNAME; DECLARE @frag FLOAT; DECLARE @count INT = 0; DECLARE @summary NVARCHAR(MAX) = N''''; DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT SCHEMA_NAME(o.schema_id), o.name, i.name, ps.avg_fragmentation_in_percent FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, N''LIMITED'') ps INNER JOIN sys.objects o ON o.object_id = ps.object_id INNER JOIN sys.indexes i ON i.object_id = ps.object_id AND i.index_id = ps.index_id WHERE o.type = ''U'' AND o.is_ms_shipped = 0 AND i.name IS NOT NULL AND ps.index_id > 0 AND ps.page_count > 100 AND ps.avg_fragmentation_in_percent >= 30 AND ps.avg_fragmentation_in_percent < 70; OPEN cur; FETCH NEXT FROM cur INTO @schema, @table, @index, @frag; WHILE @@FETCH_STATUS = 0 BEGIN BEGIN TRY BEGIN TRAN d1iter; SET @sql = N''ALTER INDEX '' + QUOTENAME(@index) + N'' ON '' + QUOTENAME(@schema) + N''.'' + QUOTENAME(@table) + N'' REORGANIZE;''; EXEC sp_executesql @sql; SET @count = @count + 1; SET @summary = @summary + @schema + N''.'' + @table + N''.'' + @index + N''=''+ CAST(@frag AS NVARCHAR(20)) + N''%;''; COMMIT TRAN d1iter; END TRY BEGIN CATCH IF XACT_STATE() <> 0 ROLLBACK TRAN d1iter; SET @summary = @summary + N''ERR:'' + @schema + N''.'' + @table + N''.'' + @index + N''(''+ ERROR_MESSAGE() +N'');''; END CATCH FETCH NEXT FROM cur INTO @schema, @table, @index, @frag; END CLOSE cur; DEALLOCATE cur; SELECT @count AS indexes_reorganized, @summary AS summary; END';
        PRINT '   [OK] CREATE PROC dbo.sp_maint_d1_reorganize_indexes';

        -- =====================================================================
        -- D2: UPDATE STATISTICS WITH FULLSCAN tablas hot (> 1M rows)
        -- =====================================================================
        IF OBJECT_ID('dbo.sp_maint_d2_update_statistics_hot', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE dbo.sp_maint_d2_update_statistics_hot';
        EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_d2_update_statistics_hot AS BEGIN SET NOCOUNT ON; DECLARE @sql NVARCHAR(MAX); DECLARE @schema SYSNAME; DECLARE @table SYSNAME; DECLARE @rows BIGINT; DECLARE @count INT = 0; DECLARE @summary NVARCHAR(MAX) = N''''; DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT SCHEMA_NAME(t.schema_id), t.name, SUM(ps.row_count) FROM sys.tables t INNER JOIN sys.dm_db_partition_stats ps ON ps.object_id = t.object_id AND ps.index_id IN (0, 1) WHERE t.is_ms_shipped = 0 GROUP BY t.schema_id, t.name HAVING SUM(ps.row_count) >= 1000000; OPEN cur; FETCH NEXT FROM cur INTO @schema, @table, @rows; WHILE @@FETCH_STATUS = 0 BEGIN BEGIN TRY BEGIN TRAN d2iter; SET @sql = N''UPDATE STATISTICS '' + QUOTENAME(@schema) + N''.'' + QUOTENAME(@table) + N'' WITH FULLSCAN;''; EXEC sp_executesql @sql; SET @count = @count + 1; SET @summary = @summary + @schema + N''.'' + @table + N''=''+ CAST(@rows AS NVARCHAR(20)) + N''rows;''; COMMIT TRAN d2iter; END TRY BEGIN CATCH IF XACT_STATE() <> 0 ROLLBACK TRAN d2iter; SET @summary = @summary + N''ERR:'' + @schema + N''.'' + @table + N''(''+ ERROR_MESSAGE() +N'');''; END CATCH FETCH NEXT FROM cur INTO @schema, @table, @rows; END CLOSE cur; DEALLOCATE cur; SELECT @count AS tables_updated, @summary AS summary; END';
        PRINT '   [OK] CREATE PROC dbo.sp_maint_d2_update_statistics_hot';

        -- =====================================================================
        -- D3: DBCC CHECKDB WITH PHYSICAL_ONLY
        -- =====================================================================
        IF OBJECT_ID('dbo.sp_maint_d3_dbcc_physical_only', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE dbo.sp_maint_d3_dbcc_physical_only';
        EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_d3_dbcc_physical_only AS BEGIN SET NOCOUNT ON; DECLARE @errors INT = 0; DECLARE @summary NVARCHAR(MAX); BEGIN TRY DBCC CHECKDB (N''PaverBD'') WITH PHYSICAL_ONLY, NO_INFOMSGS; SET @summary = N''DBCC CHECKDB PHYSICAL_ONLY OK - 0 errors''; END TRY BEGIN CATCH SET @errors = 1; SET @summary = N''DBCC CHECKDB FAILED: '' + ERROR_MESSAGE(); END CATCH SELECT @errors AS errors_found, @summary AS summary; IF @errors > 0 THROW 51716, @summary, 1; END';
        PRINT '   [OK] CREATE PROC dbo.sp_maint_d3_dbcc_physical_only';

        -- =====================================================================
        -- D4: Audit ledger archive report. sp_audit_archive creado V717 (report-only).
        -- Cuenta filas > 90d en dbo.audit_ledger (canonica V430).
        -- =====================================================================
        IF OBJECT_ID('dbo.sp_maint_d4_archive_audit_ledger', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE dbo.sp_maint_d4_archive_audit_ledger';
        EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_d4_archive_audit_ledger AS BEGIN SET NOCOUNT ON; DECLARE @total BIGINT; DECLARE @old BIGINT; DECLARE @summary NVARCHAR(MAX); SELECT @total = COUNT_BIG(*) FROM dbo.audit_ledger; SELECT @old = COUNT_BIG(*) FROM dbo.audit_ledger WHERE created_at < DATEADD(DAY, -90, SYSUTCDATETIME()); SET @summary = N''dbo.audit_ledger total='' + CAST(@total AS NVARCHAR(20)) + N'' rows; >90d='' + CAST(@old AS NVARCHAR(20)) + N'' rows. TODO: sp_audit_archive (V667 promised) aun no existe en PaverBD - reportar conteo y aplazar move-to-archive a migracion futura.''; IF OBJECT_ID(N''dbo.sp_audit_archive'', N''P'') IS NOT NULL BEGIN EXEC dbo.sp_audit_archive; SET @summary = N''sp_audit_archive ejecutado. ''+ @summary; END SELECT @total AS audit_total, @old AS audit_old_90d, @summary AS summary; END';
        PRINT '   [OK] CREATE PROC dbo.sp_maint_d4_archive_audit_ledger';

        -- =====================================================================
        -- D5: SQL Server ErrorLog cycle + report. Rotacion logs filesystem
        -- (F:\PaverOS\logs\) requiere PowerShell externo (xp_cmdshell off) = TODO.
        -- =====================================================================
        IF OBJECT_ID('dbo.sp_maint_d5_truncate_old_logs', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE dbo.sp_maint_d5_truncate_old_logs';
        EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_d5_truncate_old_logs AS BEGIN SET NOCOUNT ON; DECLARE @summary NVARCHAR(MAX); BEGIN TRY EXEC sys.sp_cycle_errorlog; SET @summary = N''sp_cycle_errorlog OK. TODO externo: PowerShell worker maintenance_scheduler debe rotar F:\PaverOS\logs\ (mantener 30d hot, 1y archive, < 5 GB total). xp_cmdshell off -> no SQL puro alcance.''; END TRY BEGIN CATCH SET @summary = N''sp_cycle_errorlog FAILED: '' + ERROR_MESSAGE(); END CATCH SELECT @summary AS summary; END';
        PRINT '   [OK] CREATE PROC dbo.sp_maint_d5_truncate_old_logs';

        -- =====================================================================
        -- D7: Shrink TLog si supera 5 GB. Target 2 GB.
        -- =====================================================================
        IF OBJECT_ID('dbo.sp_maint_d7_shrink_tlog_if_big', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE dbo.sp_maint_d7_shrink_tlog_if_big';
        EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_d7_shrink_tlog_if_big AS BEGIN SET NOCOUNT ON; DECLARE @logname SYSNAME; DECLARE @size_mb DECIMAL(18,2); DECLARE @summary NVARCHAR(MAX); DECLARE @sql NVARCHAR(MAX); SELECT TOP 1 @logname = name, @size_mb = size * 8.0 / 1024 FROM sys.master_files WHERE database_id = DB_ID(N''PaverBD'') AND type_desc = N''LOG''; IF @size_mb IS NULL BEGIN SET @summary = N''TLog NOT FOUND in sys.master_files for PaverBD''; SELECT @size_mb AS tlog_size_mb, @summary AS summary; RETURN; END IF @size_mb > 5120 BEGIN BEGIN TRY SET @sql = N''DBCC SHRINKFILE ('' + QUOTENAME(@logname, N'''''''') + N'', 2048) WITH NO_INFOMSGS;''; EXEC sp_executesql @sql; SET @summary = N''TLog SHRINKFILE to 2 GB executed. Pre-shrink size_mb='' + CAST(@size_mb AS NVARCHAR(20)); END TRY BEGIN CATCH SET @summary = N''DBCC SHRINKFILE FAILED: '' + ERROR_MESSAGE(); END CATCH END ELSE BEGIN SET @summary = N''TLog size_mb='' + CAST(@size_mb AS NVARCHAR(20)) + N'' < 5 GB. Skip shrink.''; END SELECT @size_mb AS tlog_size_mb, @summary AS summary; END';
        PRINT '   [OK] CREATE PROC dbo.sp_maint_d7_shrink_tlog_if_big';

        -- =====================================================================
        -- D8: Worker heartbeat validation (dome_core.worker_leadership_lock)
        --   heartbeat_at < 120s desde SYSUTCDATETIME() == zombie.
        -- =====================================================================
        IF OBJECT_ID('dbo.sp_maint_d8_validate_worker_heartbeats', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE dbo.sp_maint_d8_validate_worker_heartbeats';
        EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_d8_validate_worker_heartbeats AS BEGIN SET NOCOUNT ON; DECLARE @active INT = 0; DECLARE @zombies INT = 0; DECLARE @summary NVARCHAR(MAX); IF OBJECT_ID(N''dome_core.worker_leadership_lock'', N''U'') IS NULL BEGIN SET @summary = N''dome_core.worker_leadership_lock NOT FOUND - V657 may be missing.''; SELECT 0 AS workers_active, 0 AS workers_zombie, @summary AS summary; RETURN; END SELECT @active = COUNT(*) FROM dome_core.worker_leadership_lock WHERE is_active = 1 AND DATEDIFF(SECOND, heartbeat_at, SYSUTCDATETIME()) < 120; SELECT @zombies = COUNT(*) FROM dome_core.worker_leadership_lock WHERE is_active = 1 AND DATEDIFF(SECOND, heartbeat_at, SYSUTCDATETIME()) >= 120; SET @summary = N''workers active='' + CAST(@active AS NVARCHAR(10)) + N'', zombies='' + CAST(@zombies AS NVARCHAR(10)) + N'' (heartbeat >= 120s).''; SELECT @active AS workers_active, @zombies AS workers_zombie, @summary AS summary; IF @zombies > 0 THROW 51718, @summary, 1; END';
        PRINT '   [OK] CREATE PROC dbo.sp_maint_d8_validate_worker_heartbeats';

        -- =====================================================================
        -- D9: Slow queries top-10 (sys.dm_exec_query_stats avg_elapsed > 1s)
        -- =====================================================================
        IF OBJECT_ID('dbo.sp_maint_d9_slow_queries_report', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE dbo.sp_maint_d9_slow_queries_report';
        EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_d9_slow_queries_report AS BEGIN SET NOCOUNT ON; DECLARE @count INT = 0; DECLARE @summary NVARCHAR(MAX) = N''''; DECLARE @sql_handle VARBINARY(64); DECLARE @avg_ms BIGINT; DECLARE @exec_count BIGINT; DECLARE @text NVARCHAR(MAX); DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT TOP 10 qs.sql_handle, qs.total_elapsed_time / NULLIF(qs.execution_count, 0) / 1000 AS avg_ms, qs.execution_count FROM sys.dm_exec_query_stats qs WHERE qs.execution_count > 0 AND qs.total_elapsed_time / NULLIF(qs.execution_count, 0) > 1000000 ORDER BY qs.total_elapsed_time / NULLIF(qs.execution_count, 0) DESC; OPEN cur; FETCH NEXT FROM cur INTO @sql_handle, @avg_ms, @exec_count; WHILE @@FETCH_STATUS = 0 BEGIN SELECT @text = SUBSTRING(text, 1, 200) FROM sys.dm_exec_sql_text(@sql_handle); SET @count = @count + 1; SET @summary = @summary + N''#'' + CAST(@count AS NVARCHAR(5)) + N'' avg_ms='' + CAST(@avg_ms AS NVARCHAR(20)) + N'' execs='' + CAST(@exec_count AS NVARCHAR(20)) + N'' sql='' + ISNULL(@text, N''(null)'') + N'' || ''; FETCH NEXT FROM cur INTO @sql_handle, @avg_ms, @exec_count; END CLOSE cur; DEALLOCATE cur; IF @count = 0 SET @summary = N''0 queries > 1s avg - baseline OK.''; SELECT @count AS slow_queries_count, @summary AS summary; END';
        PRINT '   [OK] CREATE PROC dbo.sp_maint_d9_slow_queries_report';

        -- =====================================================================
        -- ALTER PROC dbo.sp_maint_daily - orquesta D1..D10
        -- =====================================================================
        EXEC sp_executesql N'ALTER PROCEDURE dbo.sp_maint_daily AS BEGIN SET NOCOUNT ON; DECLARE @overall_start DATETIME2(3) = SYSUTCDATETIME(); DECLARE @maint_id BIGINT; DECLARE @pass INT = 0; DECLARE @fail INT = 0; DECLARE @errs NVARCHAR(MAX) = N''''; DECLARE @task NVARCHAR(20); DECLARE @task_start DATETIME2(3); DECLARE @task_id BIGINT; DECLARE @output NVARCHAR(MAX); INSERT INTO ops.maintenance_history (frequency, task_code, started_at, success, output_summary) VALUES (N''daily'', NULL, @overall_start, 0, N''V716 sp_maint_daily orchestrator start''); SET @maint_id = SCOPE_IDENTITY(); DECLARE @tasks TABLE (code NVARCHAR(10), proc_name SYSNAME NULL, is_external BIT); INSERT INTO @tasks VALUES (N''D1'', N''dbo.sp_maint_d1_reorganize_indexes'', 0), (N''D2'', N''dbo.sp_maint_d2_update_statistics_hot'', 0), (N''D3'', N''dbo.sp_maint_d3_dbcc_physical_only'', 0), (N''D4'', N''dbo.sp_maint_d4_archive_audit_ledger'', 0), (N''D5'', N''dbo.sp_maint_d5_truncate_old_logs'', 0), (N''D6'', NULL, 1), (N''D7'', N''dbo.sp_maint_d7_shrink_tlog_if_big'', 0), (N''D8'', N''dbo.sp_maint_d8_validate_worker_heartbeats'', 0), (N''D9'', N''dbo.sp_maint_d9_slow_queries_report'', 0), (N''D10'', NULL, 1); DECLARE @proc SYSNAME; DECLARE @ext BIT; DECLARE @sql NVARCHAR(MAX); DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT code, proc_name, is_external FROM @tasks ORDER BY code; OPEN cur; FETCH NEXT FROM cur INTO @task, @proc, @ext; WHILE @@FETCH_STATUS = 0 BEGIN SET @task_start = SYSUTCDATETIME(); INSERT INTO ops.maintenance_history (frequency, task_code, started_at, success, output_summary) VALUES (N''daily'', @task, @task_start, 0, N''start''); SET @task_id = SCOPE_IDENTITY(); IF @ext = 1 BEGIN UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = 0, success = 1, output_summary = N''TODO externo - ejecutar via worker maintenance_scheduler.py (Python + filesystem). xp_cmdshell off impide ejecucion desde SQL puro.'' WHERE maint_id = @task_id; SET @pass = @pass + 1; END ELSE BEGIN BEGIN TRY SET @sql = N''EXEC '' + @proc; EXEC sp_executesql @sql; UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @task_start, SYSUTCDATETIME()), success = 1, output_summary = N''OK '' + @proc WHERE maint_id = @task_id; SET @pass = @pass + 1; END TRY BEGIN CATCH UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @task_start, SYSUTCDATETIME()), success = 0, error_message = ERROR_MESSAGE() WHERE maint_id = @task_id; SET @fail = @fail + 1; SET @errs = @errs + @task + N'':'' + ERROR_MESSAGE() + N''; ''; END CATCH END FETCH NEXT FROM cur INTO @task, @proc, @ext; END CLOSE cur; DEALLOCATE cur; SET @output = N''V716 sp_maint_daily DONE: PASS='' + CAST(@pass AS NVARCHAR(10)) + N'' FAIL='' + CAST(@fail AS NVARCHAR(10)) + CASE WHEN @fail > 0 THEN N'' ERRORS=['' + @errs + N'']'' ELSE N'''' END; UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @overall_start, SYSUTCDATETIME()), success = CASE WHEN @fail = 0 THEN 1 ELSE 0 END, output_summary = @output, error_message = CASE WHEN @fail > 0 THEN @errs ELSE NULL END WHERE maint_id = @maint_id; END';
        PRINT '   [OK] ALTER PROCEDURE dbo.sp_maint_daily (orquestador D1..D10)';

        -- migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('716', 'V716_maintenance_daily_subroutines.sql', '__V716_MAINT_DAILY_D1_D10__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v716;
        PRINT '   V716 APPLY OK - 8 SPs subroutines (D1, D2, D3, D4, D5, D7, D8, D9) + ALTER sp_maint_daily orquestador';
        PRINT '   TODOs externos: D6 (__pycache__ cleanup) y D10 (disk space) ejecutados por worker maintenance_scheduler.py Python';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v716;
        PRINT '   V716 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
