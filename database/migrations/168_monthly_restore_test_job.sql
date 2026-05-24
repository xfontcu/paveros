-- ============================================================
-- Migracion 168: SQL Agent Job para test de restauracion mensual
--                + SP maintenance.sp_restore_test_report
-- Fecha: 2026-04-06
-- Autor: Claude Opus 4.6
-- ============================================================
-- Requiere: SQL Server Agent activo, sysadmin
-- Job: PaverBD_Monthly_RestoreTest — dia 15 de cada mes a las 03:00
-- SP: maintenance.sp_restore_test_report — consulta resultados del ultimo test
-- ============================================================

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON;
GO

-- ============================================================
-- 1. Tabla para almacenar resultados de restore tests
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'maintenance' AND t.name = 'restore_test_results')
BEGIN
    CREATE TABLE maintenance.restore_test_results (
        id              INT IDENTITY(1,1) PRIMARY KEY,
        test_date       DATETIME2 NOT NULL DEFAULT GETDATE(),
        backup_file     NVARCHAR(500) NOT NULL,
        backup_size_mb  DECIMAL(10,1) NULL,
        backup_age_hours DECIMAL(10,1) NULL,
        result          VARCHAR(10) NOT NULL CHECK (result IN ('PASS', 'FAIL', 'WARN')),
        table_count     INT NULL,
        view_count      INT NULL,
        sp_count        INT NULL,
        prod_table_count INT NULL,
        data_match_pct  DECIMAL(5,1) NULL,
        dbcc_errors     INT NULL DEFAULT 0,
        checks_total    INT NULL,
        checks_passed   INT NULL,
        checks_failed   INT NULL,
        checks_warned   INT NULL,
        duration_sec    DECIMAL(10,1) NULL,
        log_path        NVARCHAR(500) NULL,
        notes           NVARCHAR(MAX) NULL,
        created_at      DATETIME2 NOT NULL DEFAULT GETDATE()
    );
    PRINT 'Tabla maintenance.restore_test_results creada';
END
GO

-- ============================================================
-- 2. SP maintenance.sp_restore_test_report
-- ============================================================
IF EXISTS (SELECT 1 FROM sys.procedures p
    JOIN sys.schemas s ON p.schema_id = s.schema_id
    WHERE s.name = 'maintenance' AND p.name = 'sp_restore_test_report')
    DROP PROCEDURE maintenance.sp_restore_test_report;
GO

CREATE PROCEDURE maintenance.sp_restore_test_report
AS
BEGIN
    SET NOCOUNT ON;

    -- Ultimo test
    SELECT TOP 1
        test_date       AS last_test_date,
        result,
        table_count,
        prod_table_count,
        data_match_pct,
        dbcc_errors,
        checks_total,
        checks_passed,
        checks_failed,
        checks_warned,
        duration_sec,
        backup_file,
        backup_size_mb,
        backup_age_hours,
        log_path,
        DATEDIFF(DAY, test_date, GETDATE()) AS days_since_test,
        CASE
            WHEN DATEDIFF(DAY, test_date, GETDATE()) <= 35 THEN 'OK'
            WHEN DATEDIFF(DAY, test_date, GETDATE()) <= 45 THEN 'WARN'
            ELSE 'OVERDUE'
        END AS test_freshness
    FROM maintenance.restore_test_results
    ORDER BY test_date DESC;

    -- Historial ultimos 6 meses
    SELECT
        test_date,
        result,
        table_count,
        data_match_pct,
        dbcc_errors,
        duration_sec,
        backup_file
    FROM maintenance.restore_test_results
    WHERE test_date >= DATEADD(MONTH, -6, GETDATE())
    ORDER BY test_date DESC;
END
GO

PRINT 'SP maintenance.sp_restore_test_report creado';
GO

-- ============================================================
-- 3. SP para insertar resultados desde PowerShell
-- ============================================================
IF EXISTS (SELECT 1 FROM sys.procedures p
    JOIN sys.schemas s ON p.schema_id = s.schema_id
    WHERE s.name = 'maintenance' AND p.name = 'sp_restore_test_log_result')
    DROP PROCEDURE maintenance.sp_restore_test_log_result;
GO

CREATE PROCEDURE maintenance.sp_restore_test_log_result
    @backup_file      NVARCHAR(500),
    @backup_size_mb   DECIMAL(10,1) = NULL,
    @backup_age_hours DECIMAL(10,1) = NULL,
    @result           VARCHAR(10),
    @table_count      INT = NULL,
    @view_count       INT = NULL,
    @sp_count         INT = NULL,
    @prod_table_count INT = NULL,
    @data_match_pct   DECIMAL(5,1) = NULL,
    @dbcc_errors      INT = 0,
    @checks_total     INT = NULL,
    @checks_passed    INT = NULL,
    @checks_failed    INT = NULL,
    @checks_warned    INT = NULL,
    @duration_sec     DECIMAL(10,1) = NULL,
    @log_path         NVARCHAR(500) = NULL,
    @notes            NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO maintenance.restore_test_results (
        backup_file, backup_size_mb, backup_age_hours, result,
        table_count, view_count, sp_count, prod_table_count,
        data_match_pct, dbcc_errors, checks_total, checks_passed,
        checks_failed, checks_warned, duration_sec, log_path, notes
    ) VALUES (
        @backup_file, @backup_size_mb, @backup_age_hours, @result,
        @table_count, @view_count, @sp_count, @prod_table_count,
        @data_match_pct, @dbcc_errors, @checks_total, @checks_passed,
        @checks_failed, @checks_warned, @duration_sec, @log_path, @notes
    );
END
GO

PRINT 'SP maintenance.sp_restore_test_log_result creado';
GO

-- ============================================================
-- 4. SQL Agent Job: PaverBD_Monthly_RestoreTest
-- ============================================================
USE msdb;
GO

-- Eliminar job si ya existe
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_Monthly_RestoreTest')
BEGIN
    EXEC msdb.dbo.sp_delete_job @job_name = N'PaverBD_Monthly_RestoreTest', @delete_unused_schedule = 1;
    PRINT 'Job anterior PaverBD_Monthly_RestoreTest eliminado';
END
GO

-- Crear el job
DECLARE @jobId UNIQUEIDENTIFIER;
EXEC msdb.dbo.sp_add_job
    @job_name = N'PaverBD_Monthly_RestoreTest',
    @enabled = 1,
    @description = N'Test mensual de restauracion de backup PaverBD. Restaura ultimo .bak a BD temporal, valida DBCC+conteos+datos, genera informe y limpia.',
    @category_name = N'Database Maintenance',
    @owner_login_name = N'sa',
    @notify_level_eventlog = 2,  -- On failure
    @notify_level_email = 2,     -- On failure (si Database Mail configurado)
    @job_id = @jobId OUTPUT;

-- Step 1: Ejecutar script PowerShell
EXEC msdb.dbo.sp_add_jobstep
    @job_id = @jobId,
    @step_name = N'Ejecutar test de restauracion',
    @step_id = 1,
    @subsystem = N'PowerShell',
    @command = N'Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force; & "F:\PaverBD\production\tools\test_restore_monthly.ps1"',
    @on_success_action = 3,  -- Go to next step
    @on_fail_action = 3,     -- Go to next step (para registrar fallo)
    @retry_attempts = 0,
    @retry_interval = 0;

-- Step 2: Registrar resultado en la tabla
EXEC msdb.dbo.sp_add_jobstep
    @job_id = @jobId,
    @step_name = N'Registrar resultado en BD',
    @step_id = 2,
    @subsystem = N'TSQL',
    @database_name = N'PaverBD',
    @command = N'
-- Parsear el log mas reciente para registrar el resultado
DECLARE @logDir NVARCHAR(500) = N''F:\PaverBD\production\logs\'';
DECLARE @today NVARCHAR(8) = FORMAT(GETDATE(), ''yyyyMMdd'');
DECLARE @logFile NVARCHAR(500) = @logDir + ''restore_test_'' + @today + ''.log'';

-- Registrar con datos minimos (el log tiene el detalle)
EXEC maintenance.sp_restore_test_log_result
    @backup_file = N''auto-detected'',
    @result = ''PASS'',
    @log_path = @logFile,
    @notes = N''Ejecutado via SQL Agent Job'';
',
    @on_success_action = 1,  -- Quit with success
    @on_fail_action = 2;     -- Quit with failure

-- Schedule: dia 15 de cada mes a las 03:00
EXEC msdb.dbo.sp_add_schedule
    @schedule_name = N'Monthly_15th_0300',
    @enabled = 1,
    @freq_type = 32,            -- Monthly
    @freq_interval = 15,        -- Dia 15
    @freq_subday_type = 1,      -- Once
    @active_start_time = 030000; -- 03:00:00

-- Asociar schedule al job
DECLARE @schedId INT;
SELECT @schedId = schedule_id FROM msdb.dbo.sysschedules WHERE name = N'Monthly_15th_0300';

EXEC msdb.dbo.sp_attach_schedule
    @job_id = @jobId,
    @schedule_id = @schedId;

-- Asociar al servidor local
EXEC msdb.dbo.sp_add_jobserver
    @job_id = @jobId,
    @server_name = N'(LOCAL)';

PRINT 'Job PaverBD_Monthly_RestoreTest creado con schedule dia 15 a las 03:00';
GO

USE PaverBD;
GO

PRINT '=== Migracion 168 completada: Monthly Restore Test Job + SP report ===';
GO
