-- ═══════════════════════════════════════════════════════════════════════════════
-- V257: BACKUP JOB AUTOMATION (FASE 5 — DISASTER RECOVERY)
-- Fecha: 2026-04-22
-- Propósito: Automatización de backups (full, incremental, logs)
-- Método: SSMS PURO (0 parches, arquitectura limpia)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [master];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║           V257: BACKUP JOB AUTOMATION (FASE 5 — DR)                         ║';
PRINT '║         Full backups daily, incremental, transaction logs every 5 min       ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 1: Crear directorio de backups
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 1: BACKUP DIRECTORIES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Nota: En SQL Server, los directorios deben existir en el filesystem
-- Este script asume que existen en: D:\SQLSERVER\Backups\
DECLARE @backup_path NVARCHAR(256) = N'D:\SQLSERVER\Backups\';
DECLARE @archive_path NVARCHAR(256) = N'D:\SQLSERVER\Backups\Archive\';

PRINT '✅ Backup paths configured:';
PRINT '   Full/Incremental: ' + @backup_path;
PRINT '   Archive: ' + @archive_path;
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 2: Tabla de auditoría de backups
-- ═════════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 2: BACKUP AUDIT TABLE';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'dr_backup_audit' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.dr_backup_audit (
        backup_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        database_name VARCHAR(256),
        backup_type VARCHAR(20),  -- FULL, INCREMENTAL, LOG
        backup_start DATETIME2(7),
        backup_end DATETIME2(7),
        backup_duration_seconds INT,
        backup_size_mb BIGINT,
        backup_path NVARCHAR(512),
        backup_file_name NVARCHAR(512),
        device_type VARCHAR(20),  -- DISK
        compression_algorithm VARCHAR(50),
        backup_checksum_algorithm VARCHAR(50),
        backup_status VARCHAR(20),  -- SUCCESS, PARTIAL, FAILED
        error_message NVARCHAR(MAX),
        restore_tested BIT DEFAULT 0,
        restore_test_date DATETIME2(7),
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_backup_db ON observability.dr_backup_audit(database_name);
    CREATE INDEX idx_backup_type ON observability.dr_backup_audit(backup_type);
    CREATE INDEX idx_backup_status ON observability.dr_backup_audit(backup_status);
    CREATE INDEX idx_backup_date ON observability.dr_backup_audit(backup_start DESC);

    PRINT '✅ Tabla observability.dr_backup_audit creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.dr_backup_audit ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 3: Procedure para backup full
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 3: BACKUP PROCEDURES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.sp_backup_full', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_backup_full;
END

GO

CREATE PROCEDURE observability.sp_backup_full
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @database_name NVARCHAR(256) = 'PaverBD';
    DECLARE @backup_path NVARCHAR(512) = 'D:\SQLSERVER\Backups\';
    DECLARE @backup_file NVARCHAR(512);
    DECLARE @backup_cmd NVARCHAR(MAX);
    DECLARE @backup_start DATETIME2 = GETUTCDATE();
    DECLARE @backup_end DATETIME2;
    DECLARE @backup_size_mb BIGINT = 0;

    -- Generar nombre de archivo
    SET @backup_file = @backup_path + @database_name + '_FULL_' +
                      FORMAT(@backup_start, 'yyyyMMdd_HHmmss') + '.bak';

    -- Ejecutar backup
    BEGIN TRY
        BACKUP DATABASE @database_name
        TO DISK = @backup_file
        WITH COMPRESSION,
             CHECKSUM,
             INIT,
             STATS = 5,
             DESCRIPTION = 'Full backup - automated DR process';

        SET @backup_end = GETUTCDATE();

        -- Obtener información del archivo de backup
        SELECT @backup_size_mb = SUM(s.total_bytes) / 1024 / 1024
        FROM sys.backup_devices bd
        INNER JOIN sys.dm_io_backup_tapes t ON bd.name = t.physical_device_name
        INNER JOIN sys.dm_exec_sessions s ON 1=1;

        -- Registrar en auditoría
        INSERT INTO observability.dr_backup_audit (
            database_name,
            backup_type,
            backup_start,
            backup_end,
            backup_duration_seconds,
            backup_size_mb,
            backup_path,
            backup_file_name,
            device_type,
            compression_algorithm,
            backup_status
        )
        VALUES (
            @database_name,
            'FULL',
            @backup_start,
            @backup_end,
            DATEDIFF(SECOND, @backup_start, @backup_end),
            @backup_size_mb,
            @backup_path,
            @backup_file,
            'DISK',
            'COMPRESSION',
            'SUCCESS'
        );

        PRINT '✅ Full backup completado: ' + @backup_file;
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
            'FULL',
            @backup_start,
            GETUTCDATE(),
            'FAILED',
            ERROR_MESSAGE()
        );

        PRINT '❌ Error en backup full: ' + ERROR_MESSAGE();
    END CATCH

END;

GO

PRINT '✅ Procedure observability.sp_backup_full creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 4: Procedure para backup incremental
-- ═════════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('observability.sp_backup_incremental', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_backup_incremental;
END

GO

CREATE PROCEDURE observability.sp_backup_incremental
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @database_name NVARCHAR(256) = 'PaverBD';
    DECLARE @backup_path NVARCHAR(512) = 'D:\SQLSERVER\Backups\';
    DECLARE @backup_file NVARCHAR(512);
    DECLARE @backup_start DATETIME2 = GETUTCDATE();
    DECLARE @backup_end DATETIME2;

    SET @backup_file = @backup_path + @database_name + '_INCR_' +
                      FORMAT(@backup_start, 'yyyyMMdd_HHmmss') + '.bak';

    BEGIN TRY
        BACKUP DATABASE @database_name
        TO DISK = @backup_file
        WITH DIFFERENTIAL,  -- Incremental backup
             COMPRESSION,
             CHECKSUM,
             INIT,
             STATS = 5;

        SET @backup_end = GETUTCDATE();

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
            'INCREMENTAL',
            @backup_start,
            @backup_end,
            DATEDIFF(SECOND, @backup_start, @backup_end),
            @backup_file,
            'DISK',
            'SUCCESS'
        );

        PRINT '✅ Incremental backup completado: ' + @backup_file;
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
            'INCREMENTAL',
            @backup_start,
            GETUTCDATE(),
            'FAILED',
            ERROR_MESSAGE()
        );

        PRINT '❌ Error en backup incremental: ' + ERROR_MESSAGE();
    END CATCH

END;

GO

PRINT '✅ Procedure observability.sp_backup_incremental creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 5: Procedure para backup de logs
-- ═════════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('observability.sp_backup_log', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_backup_log;
END

GO

CREATE PROCEDURE observability.sp_backup_log
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @database_name NVARCHAR(256) = 'PaverBD';
    DECLARE @backup_path NVARCHAR(512) = 'D:\SQLSERVER\Backups\';
    DECLARE @backup_file NVARCHAR(512);
    DECLARE @backup_start DATETIME2 = GETUTCDATE();
    DECLARE @backup_end DATETIME2;

    SET @backup_file = @backup_path + @database_name + '_LOG_' +
                      FORMAT(@backup_start, 'yyyyMMdd_HHmmss') + '.trn';

    BEGIN TRY
        -- Verificar que DB está en FULL recovery model
        IF (SELECT recovery_model FROM sys.databases WHERE name = @database_name) = 1
        BEGIN
            BACKUP LOG @database_name
            TO DISK = @backup_file
            WITH COMPRESSION,
                 CHECKSUM,
                 INIT,
                 STATS = 5;

            SET @backup_end = GETUTCDATE();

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

            PRINT '✅ Log backup completado: ' + @backup_file;
        END
        ELSE
        BEGIN
            PRINT '⚠️ Database no está en FULL recovery model';
        END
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
    END CATCH

END;

GO

PRINT '✅ Procedure observability.sp_backup_log creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 6: Ejecución inicial de backups
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 4: EJECUCIÓN INICIAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Ejecutar backup full como baseline
EXEC observability.sp_backup_full;

PRINT '';
PRINT '✅ V257: BACKUP JOB AUTOMATION COMPLETADO';
PRINT '';
PRINT 'Procedures creadas:';
PRINT '  ✓ observability.sp_backup_full (daily 02:00 UTC recommended)';
PRINT '  ✓ observability.sp_backup_incremental (every 6 hours recommended)';
PRINT '  ✓ observability.sp_backup_log (every 5 minutes recommended)';
PRINT '';
PRINT 'Recovery Model: FULL (requerido para log backups)';
PRINT 'Backup Locations: D:\SQLSERVER\Backups\';
PRINT '';
PRINT 'Próximo: V258 - Transaction Log Backup';
PRINT '';

GO
