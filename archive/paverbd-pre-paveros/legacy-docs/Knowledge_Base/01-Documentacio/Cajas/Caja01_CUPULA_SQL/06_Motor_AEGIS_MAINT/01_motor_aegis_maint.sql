-- ═══════════════════════════════════════════════════════════════════════════════
-- MOTOR AEGIS-MAINT - Mantenimiento Nocturno Automatizado
-- Limpieza, optimización y protección de la Cúpula Cuántica
-- Versión: 1.0 | Fecha: 2026-02-09
-- ═══════════════════════════════════════════════════════════════════════════════

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 1: TABLA DE LOG DE MANTENIMIENTO
-- ═══════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'aegis_maint_log' AND schema_id = SCHEMA_ID('dome_master'))
BEGIN
    CREATE TABLE dome_master.aegis_maint_log (
        log_id              INT IDENTITY(1,1) PRIMARY KEY,
        task_name           NVARCHAR(100) NOT NULL,
        started_at          DATETIME2(3) NOT NULL,
        completed_at        DATETIME2(3) NULL,
        status              NVARCHAR(20) NOT NULL,  -- 'SUCCESS', 'FAILED', 'SKIPPED'
        rows_affected       BIGINT NULL,
        error_message       NVARCHAR(MAX) NULL,
        execution_time_ms   INT NULL
    );
    PRINT '✅ Tabla aegis_maint_log creada';
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 2: PROCEDIMIENTO MAESTRO DE MANTENIMIENTO
-- ═══════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_aegis_nightly_maintenance' AND schema_id = SCHEMA_ID('dome_master'))
    DROP PROCEDURE dome_master.sp_aegis_nightly_maintenance;
GO

CREATE PROCEDURE dome_master.sp_aegis_nightly_maintenance
AS
BEGIN
    SET NOCOUNT ON;
    
    DECLARE @task_name NVARCHAR(100);
    DECLARE @start_time DATETIME2(3);
    DECLARE @rows_affected BIGINT;
    DECLARE @error_msg NVARCHAR(MAX);
    
    PRINT '🌙 AEGIS-MAINT: Iniciando mantenimiento nocturno...';
    
    -- ═══════════════════════════════════════════════════════════════════════════════
    -- TAREA 1: Purga RGPD de telemetría antigua (>90 días)
    -- ═══════════════════════════════════════════════════════════════════════════════
    
    SET @task_name = 'RGPD_Purge_Telemetry';
    SET @start_time = SYSDATETIME();
    
    BEGIN TRY
        DELETE FROM dome_master.user_telemetry
        WHERE event_timestamp < DATEADD(DAY, -90, SYSDATETIME());
        
        SET @rows_affected = @@ROWCOUNT;
        
        INSERT INTO dome_master.aegis_maint_log (task_name, started_at, completed_at, status, rows_affected, execution_time_ms)
        VALUES (@task_name, @start_time, SYSDATETIME(), 'SUCCESS', @rows_affected, DATEDIFF(MILLISECOND, @start_time, SYSDATETIME()));
        
        PRINT '✅ Telemetría antigua purgada: ' + CAST(@rows_affected AS NVARCHAR(20)) + ' registros';
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        INSERT INTO dome_master.aegis_maint_log (task_name, started_at, completed_at, status, error_message)
        VALUES (@task_name, @start_time, SYSDATETIME(), 'FAILED', @error_msg);
        PRINT '❌ Error en purga: ' + @error_msg;
    END CATCH;
    
    -- ═══════════════════════════════════════════════════════════════════════════════
    -- TAREA 2: Limpieza de sesiones finalizadas antiguas (>30 días)
    -- ═══════════════════════════════════════════════════════════════════════════════
    
    SET @task_name = 'Cleanup_Old_Sessions';
    SET @start_time = SYSDATETIME();
    
    BEGIN TRY
        DELETE FROM dome_master.user_sessions
        WHERE session_end IS NOT NULL 
          AND session_end < DATEADD(DAY, -30, SYSDATETIME());
        
        SET @rows_affected = @@ROWCOUNT;
        
        INSERT INTO dome_master.aegis_maint_log (task_name, started_at, completed_at, status, rows_affected, execution_time_ms)
        VALUES (@task_name, @start_time, SYSDATETIME(), 'SUCCESS', @rows_affected, DATEDIFF(MILLISECOND, @start_time, SYSDATETIME()));
        
        PRINT '✅ Sesiones antiguas eliminadas: ' + CAST(@rows_affected AS NVARCHAR(20)) + ' registros';
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        INSERT INTO dome_master.aegis_maint_log (task_name, started_at, completed_at, status, error_message)
        VALUES (@task_name, @start_time, SYSDATETIME(), 'FAILED', @error_msg);
        PRINT '❌ Error en limpieza: ' + @error_msg;
    END CATCH;
    
    -- ═══════════════════════════════════════════════════════════════════════════════
    -- TAREA 3: Rebuild de índices fragmentados (>30%)
    -- ═══════════════════════════════════════════════════════════════════════════════
    
    SET @task_name = 'Rebuild_Fragmented_Indexes';
    SET @start_time = SYSDATETIME();
    
    BEGIN TRY
        DECLARE @table_name NVARCHAR(200);
        DECLARE @index_name NVARCHAR(200);
        DECLARE @sql NVARCHAR(1000);
        
        DECLARE idx_cursor CURSOR FOR
        SELECT 
            OBJECT_SCHEMA_NAME(ips.object_id) + '.' + OBJECT_NAME(ips.object_id) AS table_name,
            i.name AS index_name
        FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
        INNER JOIN sys.indexes i ON ips.object_id = i.object_id AND ips.index_id = i.index_id
        WHERE ips.avg_fragmentation_in_percent > 30
          AND ips.page_count > 100
          AND OBJECT_SCHEMA_NAME(ips.object_id) LIKE 'dome%';
        
        OPEN idx_cursor;
        FETCH NEXT FROM idx_cursor INTO @table_name, @index_name;
        
        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @sql = 'ALTER INDEX ' + QUOTENAME(@index_name) + ' ON ' + @table_name + ' REBUILD';
            EXEC sp_executesql @sql;
            PRINT '🔧 Índice reconstruido: ' + @index_name + ' en ' + @table_name;
            
            FETCH NEXT FROM idx_cursor INTO @table_name, @index_name;
        END;
        
        CLOSE idx_cursor;
        DEALLOCATE idx_cursor;
        
        INSERT INTO dome_master.aegis_maint_log (task_name, started_at, completed_at, status, execution_time_ms)
        VALUES (@task_name, @start_time, SYSDATETIME(), 'SUCCESS', DATEDIFF(MILLISECOND, @start_time, SYSDATETIME()));
        
        PRINT '✅ Índices optimizados';
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        INSERT INTO dome_master.aegis_maint_log (task_name, started_at, completed_at, status, error_message)
        VALUES (@task_name, @start_time, SYSDATETIME(), 'FAILED', @error_msg);
        PRINT '❌ Error en rebuild índices: ' + @error_msg;
    END CATCH;
    
    -- ═══════════════════════════════════════════════════════════════════════════════
    -- TAREA 4: Actualización de estadísticas
    -- ═══════════════════════════════════════════════════════════════════════════════
    
    SET @task_name = 'Update_Statistics';
    SET @start_time = SYSDATETIME();
    
    BEGIN TRY
        EXEC sp_updatestats;
        
        INSERT INTO dome_master.aegis_maint_log (task_name, started_at, completed_at, status, execution_time_ms)
        VALUES (@task_name, @start_time, SYSDATETIME(), 'SUCCESS', DATEDIFF(MILLISECOND, @start_time, SYSDATETIME()));
        
        PRINT '✅ Estadísticas actualizadas';
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        INSERT INTO dome_master.aegis_maint_log (task_name, started_at, completed_at, status, error_message)
        VALUES (@task_name, @start_time, SYSDATETIME(), 'FAILED', @error_msg);
        PRINT '❌ Error en estadísticas: ' + @error_msg;
    END CATCH;
    
    -- ═══════════════════════════════════════════════════════════════════════════════
    -- TAREA 5: Verificación de integridad (CHECKDB simplificado)
    -- ═══════════════════════════════════════════════════════════════════════════════
    
    SET @task_name = 'Integrity_Check';
    SET @start_time = SYSDATETIME();
    
    BEGIN TRY
        DBCC CHECKDB(PaverBD) WITH NO_INFOMSGS, PHYSICAL_ONLY;
        
        INSERT INTO dome_master.aegis_maint_log (task_name, started_at, completed_at, status, execution_time_ms)
        VALUES (@task_name, @start_time, SYSDATETIME(), 'SUCCESS', DATEDIFF(MILLISECOND, @start_time, SYSDATETIME()));
        
        PRINT '✅ Integridad verificada';
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        INSERT INTO dome_master.aegis_maint_log (task_name, started_at, completed_at, status, error_message)
        VALUES (@task_name, @start_time, SYSDATETIME(), 'FAILED', @error_msg);
        PRINT '❌ Error en CHECKDB: ' + @error_msg;
    END CATCH;
    
    PRINT '🌙 AEGIS-MAINT: Mantenimiento completado';
END;
GO

PRINT '✅ Procedimiento sp_aegis_nightly_maintenance creado';
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 3: SQL AGENT JOB (Script manual - ejecutar en SSMS)
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
PRINT '  MOTOR AEGIS-MAINT IMPLEMENTADO';
PRINT '  ';
PRINT '  TAREAS AUTOMÁTICAS:';
PRINT '    1. Purga RGPD (telemetría >90 días)';
PRINT '    2. Limpieza sesiones (>30 días)';
PRINT '    3. Rebuild índices (fragmentación >30%)';
PRINT '    4. Actualización estadísticas';
PRINT '    5. Verificación integridad (CHECKDB)';
PRINT '  ';
PRINT '  PROGRAMACIÓN SUGERIDA:';
PRINT '    - Ejecutar diariamente a las 02:00 AM';
PRINT '    - Usar SQL Server Agent Job';
PRINT '  ';
PRINT '  COMANDO MANUAL DE PRUEBA:';
PRINT '    EXEC dome_master.sp_aegis_nightly_maintenance;';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
GO

/*
-- ═══════════════════════════════════════════════════════════════════════════════
-- CREACIÓN DE SQL AGENT JOB (Descomentar y ejecutar en SSMS si SQL Agent está activo)
-- ═══════════════════════════════════════════════════════════════════════════════

USE msdb;
GO

EXEC dbo.sp_add_job
    @job_name = N'AEGIS_Nightly_Maintenance';

EXEC dbo.sp_add_jobstep
    @job_name = N'AEGIS_Nightly_Maintenance',
    @step_name = N'Run_Maintenance',
    @subsystem = N'TSQL',
    @database_name = N'PaverBD',
    @command = N'EXEC dome_master.sp_aegis_nightly_maintenance;';

EXEC dbo.sp_add_schedule
    @schedule_name = N'Daily_at_2AM',
    @freq_type = 4,  -- Daily
    @freq_interval = 1,
    @active_start_time = 020000;  -- 02:00 AM

EXEC dbo.sp_attach_schedule
    @job_name = N'AEGIS_Nightly_Maintenance',
    @schedule_name = N'Daily_at_2AM';

EXEC dbo.sp_add_jobserver
    @job_name = N'AEGIS_Nightly_Maintenance';
*/
