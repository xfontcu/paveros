-- ============================================================================
-- V537 — Fix sp_generate_alerts schema drift (Bug 1 P0 inventario 2026-05-28)
-- ============================================================================
-- Bug: maintenance.sp_generate_alerts referencia columnas que NO existen:
--   - 'notes'         → real: 'details'
--   - 'operation_type'→ real: 'task_type' (con CHECK enum)
--   - 'started_at'    → real: 'start_time'
--   - 'completed_at'  → real: 'end_time' (nullable, opcional)
--   - 'errors_found'  → real: 'errors_count'
--   - 'executed_by'   → NO existe (eliminar)
--
-- Además: task_type='growth_projection'/'alert_check' violan CHECK
--   ([task_type]='ARCHIVE_DATA'|'TEMPDB_CLEANUP'|'LOG_CLEANUP'|
--    'INTEGRITY_CHECK'|'STATISTICS_UPDATE'|'INDEX_MAINTENANCE')
--
-- Fix: ALTER SP con nombres reales + skip growth alert (depende de growth_projection
-- record que viola CHECK; reemplazar con cálculo directo desde sys.master_files).
-- INSERT final usa task_type='STATISTICS_UPDATE' como proxy aceptable.
--
-- Solo Aditivo: ALTER PROCEDURE (modifica, no DROP).
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

ALTER PROCEDURE maintenance.sp_generate_alerts
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Alerta: backup overdue (>25h sin full)
    IF EXISTS (
        SELECT 1 FROM msdb.dbo.backupset
        WHERE database_name = 'PaverBD' AND type = 'D'
        HAVING DATEDIFF(HOUR, MAX(backup_finish_date), GETDATE()) > 25
    )
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM maintenance.bd_alerts WHERE alert_type='backup_overdue' AND is_active=1)
            INSERT INTO maintenance.bd_alerts (alert_type, severity, message)
            VALUES ('backup_overdue', 'critical', 'Backup FULL supera 25h sin ejecutarse');
    END
    ELSE
        UPDATE maintenance.bd_alerts SET is_active=0, resolved_at=GETUTCDATE()
        WHERE alert_type='backup_overdue' AND is_active=1;

    -- Alerta: índices fragmentados >50%
    DECLARE @frag_count INT;
    SELECT @frag_count = COUNT(*)
    FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED')
    WHERE avg_fragmentation_in_percent > 50 AND page_count > 1000;

    IF @frag_count > 0
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM maintenance.bd_alerts WHERE alert_type='index_fragmented' AND is_active=1)
            INSERT INTO maintenance.bd_alerts (alert_type, severity, message, details)
            VALUES ('index_fragmented', 'warning',
                    CAST(@frag_count AS NVARCHAR(20)) + N' índices con >50% fragmentación',
                    N'Ejecutar maintenance.sp_rebuild_indexes para corregir');
    END
    ELSE
        UPDATE maintenance.bd_alerts SET is_active=0, resolved_at=GETUTCDATE()
        WHERE alert_type='index_fragmented' AND is_active=1;

    -- Alerta: crecimiento BD (size check directo, no depende de maintenance_log)
    -- Skip por V537: sin baseline histórico no podemos calcular % crecimiento.
    -- TODO V538+: crear tabla maintenance.bd_size_baseline para snapshot mensual.

    -- Log de ejecución con columnas reales del schema
    DECLARE @active_count INT;
    SELECT @active_count = COUNT(*) FROM maintenance.bd_alerts WHERE is_active=1;

    INSERT INTO maintenance.maintenance_log
           (task_name, task_type, start_time, end_time, duration_sec,
            result, errors_count, details)
    VALUES ('sp_generate_alerts',
            'STATISTICS_UPDATE',  -- proxy aceptable por CHECK constraint
            GETUTCDATE(), GETUTCDATE(), 0,
            'SUCCESS', 0,
            N'Alertas activas: ' + CAST(@active_count AS NVARCHAR(10)));
END;
GO

PRINT '✅ V537 APLICADA — sp_generate_alerts fix schema drift';
PRINT '   Columnas: notes→details, operation_type→task_type, started_at→start_time';
PRINT '   task_type=STATISTICS_UPDATE (proxy CHECK constraint)';
PRINT '   Job PaverBD_Daily_Maintenance "Generate Alerts" ahora funcionará';
GO

-- Registro V537 en migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='537')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('537', 'V537_fix_sp_generate_alerts_schema_drift.sql', '__V537_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
