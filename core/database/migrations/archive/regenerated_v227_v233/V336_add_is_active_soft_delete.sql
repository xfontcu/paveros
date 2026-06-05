-- V336: Anadir is_active (soft-delete) a 23 tablas faltantes
--
-- Tablas master/engineering sin is_active no permiten soft-delete.
-- Riesgo: deletes hard pierden trazabilidad. Compliance/auditoria requiere
-- soft-delete + audit history.
--
-- Default: 1 (active). Backfill automatico con DEFAULT.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V336: add is_active soft-delete ===';
GO

DECLARE @tables TABLE (sch SYSNAME, tbl SYSNAME);
INSERT INTO @tables VALUES
 ('engineering','adjustment_diaries'),
 ('engineering','cam_executions'),
 ('engineering','cluster_membership'),
 ('engineering','design_review_items'),
 ('engineering','design_reviews'),
 ('engineering','design_time_entries'),
 ('engineering','die_improvement_actions'),
 ('engineering','die_modification_tasks'),
 ('engineering','die_station_operations'),
 ('engineering','die_wear_counters'),
 ('engineering','drawing_ocr_results'),
 ('engineering','process_parameters'),
 ('engineering','rejected_dies'),
 ('engineering','similarity_search_cache'),
 ('engineering','simulation_results'),
 ('engineering','tolerance_feedback'),
 ('engineering','toollife_stats'),
 ('engineering','tryout_adjustments'),
 ('engineering','tryout_measurements'),
 ('engineering','tryout_sessions'),
 ('engineering','visi_sync_log'),
 ('engineering','wire_edm_machine_speeds'),
 ('master','press_adjustments');

DECLARE @sch SYSNAME, @tbl SYSNAME, @sql NVARCHAR(MAX), @df SYSNAME;
DECLARE @applied INT = 0, @errs INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl FROM @tables;
OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Skip si is_active ya existe (race protection)
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(@sch+'.'+@tbl) AND name='is_active')
    BEGIN
        SET @df = 'DF_' + @tbl + '_is_active';
        IF LEN(@df) > 128 SET @df = LEFT(@df, 128);

        SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl) +
                   N' ADD is_active BIT NOT NULL CONSTRAINT ' + QUOTENAME(@df) + N' DEFAULT 1';

        BEGIN TRY
            EXEC sp_executesql @sql;
            EXEC dbo.sp_document_column @sch, @tbl, 'is_active', N'Flag soft-delete. 1=activo, 0=eliminado logico. Default 1.';
            SET @applied = @applied + 1;
        END TRY
        BEGIN CATCH
            SET @errs = @errs + 1;
            PRINT 'ERR ' + @sch+'.'+@tbl + ': ' + LEFT(ERROR_MESSAGE(), 200);
        END CATCH
    END
    FETCH NEXT FROM cur INTO @sch, @tbl;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V336 is_active aplicados: ' + CAST(@applied AS VARCHAR);
PRINT 'V336 errores: ' + CAST(@errs AS VARCHAR);
GO
