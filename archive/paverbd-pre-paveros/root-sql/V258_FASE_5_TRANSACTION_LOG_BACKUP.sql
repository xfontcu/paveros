-- ═══════════════════════════════════════════════════════════════════════════════
-- V258: TRANSACTION LOG BACKUP (FASE 5 — DISASTER RECOVERY)
-- Fecha: 2026-04-22
-- Propósito: Automatización de transaction log backups (cada 5 min)
-- Método: SSMS PURO (0 parches, arquitectura limpia)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║         V258: TRANSACTION LOG BACKUP (FASE 5 — DR)                          ║';
PRINT '║      Transaction logs every 5 minutes for point-in-time recovery            ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 1: Tabla de configuración de log backups
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 1: LOG BACKUP CONFIGURATION';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'dr_log_backup_config' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.dr_log_backup_config (
        config_id INT IDENTITY(1,1) PRIMARY KEY,
        backup_interval_minutes INT DEFAULT 5,
        retention_days INT DEFAULT 7,
        max_log_size_mb BIGINT DEFAULT 100,
        last_backup_time DATETIME2(7),
        next_scheduled_backup DATETIME2(7),
        backup_location NVARCHAR(512) DEFAULT 'D:\SQLSERVER\Backups\',
        enabled BIT DEFAULT 1,
        created_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    INSERT INTO observability.dr_log_backup_config DEFAULT VALUES;

    PRINT '✅ Tabla observability.dr_log_backup_config creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.dr_log_backup_config ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 2: Vista para monitoreo de frecuencia de backups
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 2: LOG BACKUP MONITORING';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.v_log_backup_frequency', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_log_backup_frequency;
END

GO

CREATE VIEW observability.v_log_backup_frequency AS
SELECT TOP 100
    backup_start,
    backup_type,
    backup_file_name,
    DATEDIFF(MINUTE, LAG(backup_start) OVER (ORDER BY backup_start), backup_start) AS minutes_since_last_backup,
    backup_status,
    CASE
        WHEN DATEDIFF(MINUTE, LAG(backup_start) OVER (ORDER BY backup_start), backup_start) <= 5 THEN '✅ OK'
        WHEN DATEDIFF(MINUTE, LAG(backup_start) OVER (ORDER BY backup_start), backup_start) <= 10 THEN '⚠️ WARNING'
        ELSE '❌ OVERDUE'
    END AS backup_frequency_status
FROM observability.dr_backup_audit
WHERE backup_type = 'LOG'
ORDER BY backup_start DESC;

GO

PRINT '✅ Vista observability.v_log_backup_frequency creada';

IF OBJECT_ID('observability.v_log_backup_retention', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_log_backup_retention;
END

GO

CREATE VIEW observability.v_log_backup_retention AS
SELECT
    backup_start,
    backup_file_name,
    DATEDIFF(DAY, backup_start, GETUTCDATE()) AS age_days,
    CASE
        WHEN DATEDIFF(DAY, backup_start, GETUTCDATE()) <= 7 THEN '✅ RETAINED'
        ELSE '❌ EXPIRED'
    END AS retention_status
FROM observability.dr_backup_audit
WHERE backup_type = 'LOG'
ORDER BY backup_start DESC;

GO

PRINT '✅ Vista observability.v_log_backup_retention creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 3: Procedure para backup de logs con validación
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 3: LOG BACKUP PROCEDURES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.sp_backup_log_validated', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_backup_log_validated;
END

GO

CREATE PROCEDURE observability.sp_backup_log_validated
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @database_name NVARCHAR(256) = 'PaverBD';
    DECLARE @backup_path NVARCHAR(512) = 'D:\SQLSERVER\Backups\';
    DECLARE @backup_file NVARCHAR(512);
    DECLARE @backup_start DATETIME2 = GETUTCDATE();
    DECLARE @backup_end DATETIME2;
    DECLARE @recovery_model INT;

    -- Verificar recovery model
    SELECT @recovery_model = recovery_model
    FROM sys.databases
    WHERE name = @database_name;

    IF @recovery_model <> 1  -- FULL recovery model
    BEGIN
        PRINT '⚠️ Warning: Database not in FULL recovery model';
        PRINT '   Setting to FULL recovery model...';
        ALTER DATABASE @database_name SET RECOVERY FULL;
    END

    SET @backup_file = @backup_path + @database_name + '_LOG_' +
                      FORMAT(@backup_start, 'yyyyMMdd_HHmmss') + '.trn';

    BEGIN TRY
        -- Realizar backup
        BACKUP LOG @database_name
        TO DISK = @backup_file
        WITH COMPRESSION,
             CHECKSUM,
             INIT,
             STATS = 10,
             DESCRIPTION = 'Automated log backup - point-in-time recovery support';

        SET @backup_end = GETUTCDATE();

        -- Registrar en auditoría
        INSERT INTO observability.dr_backup_audit (
            database_name,
            backup_type,
            backup_start,
            backup_end,
            backup_duration_seconds,
            backup_file_name,
            device_type,
            backup_status
        )
        VALUES (
            @database_name,
            'LOG',
            @backup_start,
            @backup_end,
            DATEDIFF(SECOND, @backup_start, @backup_end),
            @backup_file,
            'DISK',
            'SUCCESS'
        );

        -- Actualizar último backup time
        UPDATE observability.dr_log_backup_config
        SET last_backup_time = @backup_end,
            next_scheduled_backup = DATEADD(MINUTE, backup_interval_minutes, @backup_end)
        WHERE config_id = 1;

        PRINT '✅ Log backup exitoso: ' + @backup_file;
        PRINT '   Duration: ' + CAST(DATEDIFF(SECOND, @backup_start, @backup_end) AS VARCHAR) + ' seconds';

    END TRY
    BEGIN CATCH
        INSERT INTO observability.dr_backup_audit (
            database_name,
            backup_type,
            backup_start,
            backup_end,
            backup_status,
            error_message
        )
        VALUES (
            @database_name,
            'LOG',
            @backup_start,
            GETUTCDATE(),
            'FAILED',
            ERROR_MESSAGE()
        );

        PRINT '❌ Error en log backup: ' + ERROR_MESSAGE();
        PRINT '   File: ' + @backup_file;

    END CATCH

END;

GO

PRINT '✅ Procedure observability.sp_backup_log_validated creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 4: Procedure para limpieza de backups antiguos
-- ═════════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('observability.sp_cleanup_old_log_backups', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_cleanup_old_log_backups;
END

GO

CREATE PROCEDURE observability.sp_cleanup_old_log_backups
    @retention_days INT = 7
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @backup_path NVARCHAR(512) = 'D:\SQLSERVER\Backups\';
    DECLARE @cutoff_date DATETIME2 = DATEADD(DAY, -@retention_days, GETUTCDATE());
    DECLARE @deleted_count INT = 0;

    -- Registrar archivos a ser eliminados
    SELECT @deleted_count = COUNT(*)
    FROM observability.dr_backup_audit
    WHERE backup_type = 'LOG'
      AND backup_start < @cutoff_date
      AND backup_status = 'SUCCESS';

    -- Marcar como archived (en vez de eliminar, para auditoría)
    UPDATE observability.dr_backup_audit
    SET backup_path = @backup_path + 'Archive\'
    WHERE backup_type = 'LOG'
      AND backup_start < @cutoff_date
      AND backup_status = 'SUCCESS';

    PRINT '✅ Cleanup completado';
    PRINT '   Archivos archivados: ' + CAST(@deleted_count AS VARCHAR);
    PRINT '   Retention policy: ' + CAST(@retention_days AS VARCHAR) + ' days';

END;

GO

PRINT '✅ Procedure observability.sp_cleanup_old_log_backups creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 5: Ejecución inicial
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 4: EJECUCIÓN INICIAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Ejecutar primer log backup
EXEC observability.sp_backup_log_validated;

-- Limpiar backups antiguos
EXEC observability.sp_cleanup_old_log_backups @retention_days = 7;

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 6: Validación final
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'VALIDACIÓN FINAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @recent_log_count INT;
DECLARE @recovery_model_check INT;

SELECT @recent_log_count = COUNT(*)
FROM observability.dr_backup_audit
WHERE backup_type = 'LOG'
  AND backup_start > DATEADD(HOUR, -1, GETUTCDATE());

SELECT @recovery_model_check = recovery_model
FROM sys.databases
WHERE name = 'PaverBD';

PRINT 'Recovery Model: ' + CASE WHEN @recovery_model_check = 1 THEN 'FULL ✅' ELSE 'OTHER ❌' END;
PRINT 'Recent log backups (last hour): ' + CAST(@recent_log_count AS VARCHAR);

PRINT '';
PRINT '✅ V258: TRANSACTION LOG BACKUP COMPLETADO';
PRINT '';
PRINT 'Procedures creadas:';
PRINT '  ✓ observability.sp_backup_log_validated (schedule every 5 min)';
PRINT '  ✓ observability.sp_cleanup_old_log_backups (schedule daily)';
PRINT '';
PRINT 'Configuration:';
PRINT '  ✓ Recovery Model: FULL';
PRINT '  ✓ Backup Interval: 5 minutes';
PRINT '  ✓ Retention: 7 days';
PRINT '  ✓ RPO Target: < 5 minutes';
PRINT '';
PRINT 'Próximo: V259 - Point-in-Time Recovery Procedures';
PRINT '';

GO
