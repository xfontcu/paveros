-- ═══════════════════════════════════════════════════════════════════════════════
-- V259: POINT-IN-TIME RECOVERY PROCEDURES (FASE 5 — DISASTER RECOVERY)
-- Fecha: 2026-04-22
-- Propósito: Procedimientos para recuperación a punto específico en el tiempo
-- Método: SSMS PURO (0 parches, arquitectura limpia)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║       V259: POINT-IN-TIME RECOVERY PROCEDURES (FASE 5 — DR)                 ║';
PRINT '║          Restore database to specific moment in time with validation         ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 1: Tabla de historial de backups disponibles
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 1: BACKUP CHAIN INVENTORY';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'dr_backup_chain' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.dr_backup_chain (
        chain_id INT IDENTITY(1,1) PRIMARY KEY,
        base_backup_id BIGINT NOT NULL,  -- FK to FULL backup
        backup_sequence INT,  -- 0=FULL, 1+=INCREMENTAL
        backup_id BIGINT,
        backup_file_name NVARCHAR(512),
        backup_type VARCHAR(20),
        chain_start_time DATETIME2(7),
        chain_end_time DATETIME2(7),
        required_for_restore BIT DEFAULT 1,
        tested_for_restore BIT DEFAULT 0,
        restore_test_date DATETIME2(7),
        FOREIGN KEY (base_backup_id) REFERENCES observability.dr_backup_audit(backup_id)
    );

    CREATE INDEX idx_chain_base ON observability.dr_backup_chain(base_backup_id);
    CREATE INDEX idx_chain_sequence ON observability.dr_backup_chain(base_backup_id, backup_sequence);

    PRINT '✅ Tabla observability.dr_backup_chain creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.dr_backup_chain ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 2: Vista para encontrar backups para PITR
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 2: PITR LOOKUP VIEWS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.v_available_restore_points', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_available_restore_points;
END

GO

CREATE VIEW observability.v_available_restore_points AS
SELECT DISTINCT
    CONVERT(DATE, backup_start) AS restore_date,
    MIN(backup_start) AS earliest_time,
    MAX(backup_start) AS latest_time,
    COUNT(CASE WHEN backup_type = 'LOG' THEN 1 END) AS log_backups_available,
    'PITR available for this date' AS restore_capability
FROM observability.dr_backup_audit
WHERE backup_type IN ('FULL', 'INCREMENTAL', 'LOG')
  AND backup_status = 'SUCCESS'
GROUP BY CONVERT(DATE, backup_start)
ORDER BY CONVERT(DATE, backup_start) DESC;

GO

PRINT '✅ Vista observability.v_available_restore_points creada';

IF OBJECT_ID('observability.v_recovery_window_analysis', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_recovery_window_analysis;
END

GO

CREATE VIEW observability.v_recovery_window_analysis AS
SELECT
    MAX(b.backup_start) AS most_recent_backup,
    DATEDIFF(MINUTE, MAX(b.backup_start), GETUTCDATE()) AS minutes_since_backup,
    COUNT(CASE WHEN b.backup_type = 'FULL' THEN 1 END) AS full_backups,
    COUNT(CASE WHEN b.backup_type = 'INCREMENTAL' THEN 1 END) AS incremental_backups,
    COUNT(CASE WHEN b.backup_type = 'LOG' THEN 1 END) AS log_backups,
    CASE
        WHEN DATEDIFF(MINUTE, MAX(b.backup_start), GETUTCDATE()) <= 5 THEN 'EXCELLENT ✅'
        WHEN DATEDIFF(MINUTE, MAX(b.backup_start), GETUTCDATE()) <= 15 THEN 'GOOD ✅'
        WHEN DATEDIFF(MINUTE, MAX(b.backup_start), GETUTCDATE()) <= 60 THEN 'ACCEPTABLE ⚠️'
        ELSE 'CRITICAL ❌'
    END AS recovery_readiness
FROM observability.dr_backup_audit b
WHERE backup_status = 'SUCCESS';

GO

PRINT '✅ Vista observability.v_recovery_window_analysis creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 3: Procedure para validar backup chain para PITR
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 3: PITR VALIDATION PROCEDURES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.sp_validate_pitr_backup_chain', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_validate_pitr_backup_chain;
END

GO

CREATE PROCEDURE observability.sp_validate_pitr_backup_chain
    @target_datetime DATETIME2
AS
BEGIN
    SET NOCOUNT ON;

    PRINT '';
    PRINT '═════════════════════════════════════════════════════════════════════════════════';
    PRINT 'Analyzing backup chain for PITR to: ' + FORMAT(@target_datetime, 'yyyy-MM-dd HH:mm:ss');
    PRINT '═════════════════════════════════════════════════════════════════════════════════';
    PRINT '';

    DECLARE @base_full_backup_id BIGINT;
    DECLARE @full_backup_file NVARCHAR(512);
    DECLARE @full_backup_date DATETIME2;
    DECLARE @has_required_logs BIT = 0;
    DECLARE @log_count INT = 0;

    -- Encontrar el FULL backup más reciente antes del target time
    SELECT TOP 1
        @base_full_backup_id = backup_id,
        @full_backup_file = backup_file_name,
        @full_backup_date = backup_start
    FROM observability.dr_backup_audit
    WHERE backup_type = 'FULL'
      AND backup_status = 'SUCCESS'
      AND backup_start < @target_datetime
    ORDER BY backup_start DESC;

    IF @base_full_backup_id IS NULL
    BEGIN
        PRINT '❌ No FULL backup found before target datetime';
        RETURN;
    END

    PRINT '✅ Base FULL backup found:';
    PRINT '   File: ' + @full_backup_file;
    PRINT '   Date: ' + FORMAT(@full_backup_date, 'yyyy-MM-dd HH:mm:ss');
    PRINT '';

    -- Contar LOG backups entre FULL y target
    SELECT @log_count = COUNT(*)
    FROM observability.dr_backup_audit
    WHERE backup_type = 'LOG'
      AND backup_status = 'SUCCESS'
      AND backup_start BETWEEN @full_backup_date AND @target_datetime;

    IF @log_count > 0
    BEGIN
        SET @has_required_logs = 1;
        PRINT '✅ Log backups available: ' + CAST(@log_count AS VARCHAR);
        PRINT '   Range: ' + FORMAT(@full_backup_date, 'yyyy-MM-dd HH:mm:ss') +
              ' → ' + FORMAT(@target_datetime, 'yyyy-MM-dd HH:mm:ss');
        PRINT '';
        PRINT '✅ PITR IS POSSIBLE to: ' + FORMAT(@target_datetime, 'yyyy-MM-dd HH:mm:ss');
    END
    ELSE
    BEGIN
        PRINT '❌ No log backups available for PITR';
        PRINT '   Can restore to: ' + FORMAT(@full_backup_date, 'yyyy-MM-dd HH:mm:ss') + ' (FULL backup time only)';
    END

    PRINT '';

END;

GO

PRINT '✅ Procedure observability.sp_validate_pitr_backup_chain creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 4: Procedure para listar backups necesarios para PITR
-- ═════════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('observability.sp_list_pitr_restore_sequence', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_list_pitr_restore_sequence;
END

GO

CREATE PROCEDURE observability.sp_list_pitr_restore_sequence
    @target_datetime DATETIME2
AS
BEGIN
    SET NOCOUNT ON;

    PRINT '';
    PRINT 'PITR Restore Sequence for: ' + FORMAT(@target_datetime, 'yyyy-MM-dd HH:mm:ss');
    PRINT '─────────────────────────────────────────────────────────────────────────────';
    PRINT '';

    -- FULL backup
    SELECT TOP 1
        1 AS restore_sequence,
        'FULL' AS backup_type,
        backup_file_name,
        backup_start AS backup_time,
        backup_duration_seconds AS duration_sec,
        'RESTORE DATABASE [PaverBD] FROM DISK = ''' + backup_file_name + ''' WITH NORECOVERY' AS restore_command
    FROM observability.dr_backup_audit
    WHERE backup_type = 'FULL'
      AND backup_status = 'SUCCESS'
      AND backup_start < @target_datetime
    ORDER BY backup_start DESC;

    PRINT '';

    -- INCREMENTAL backups (if any)
    SELECT
        ROW_NUMBER() OVER (ORDER BY backup_start) + 1 AS restore_sequence,
        'INCREMENTAL' AS backup_type,
        backup_file_name,
        backup_start AS backup_time,
        backup_duration_seconds AS duration_sec,
        'RESTORE DATABASE [PaverBD] FROM DISK = ''' + backup_file_name + ''' WITH NORECOVERY' AS restore_command
    FROM observability.dr_backup_audit
    WHERE backup_type = 'INCREMENTAL'
      AND backup_status = 'SUCCESS'
      AND backup_start BETWEEN (
            SELECT MAX(backup_start)
            FROM observability.dr_backup_audit
            WHERE backup_type = 'FULL'
              AND backup_start < @target_datetime
        ) AND @target_datetime
    ORDER BY backup_start ASC;

    PRINT '';

    -- LOG backups
    SELECT
        ROW_NUMBER() OVER (ORDER BY backup_start) + 100 AS restore_sequence,
        'LOG' AS backup_type,
        backup_file_name,
        backup_start AS backup_time,
        backup_duration_seconds AS duration_sec,
        'RESTORE LOG [PaverBD] FROM DISK = ''' + backup_file_name + ''' WITH NORECOVERY' AS restore_command
    FROM observability.dr_backup_audit
    WHERE backup_type = 'LOG'
      AND backup_status = 'SUCCESS'
      AND backup_start BETWEEN (
            SELECT MAX(backup_start)
            FROM observability.dr_backup_audit
            WHERE backup_type = 'FULL'
              AND backup_start < @target_datetime
        ) AND @target_datetime
    ORDER BY backup_start ASC;

    PRINT '';
    PRINT 'Final step: RESTORE LOG [PaverBD] WITH RECOVERY STOPAT = ''' +
          FORMAT(@target_datetime, 'yyyy-MM-dd HH:mm:ss') + '''';
    PRINT '';

END;

GO

PRINT '✅ Procedure observability.sp_list_pitr_restore_sequence creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 5: Ejecución de validaciones iniciales
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 4: VALIDACIÓN INICIAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Analizar situación actual
SELECT * FROM observability.v_recovery_window_analysis;

PRINT '';

PRINT '✅ V259: POINT-IN-TIME RECOVERY PROCEDURES COMPLETADO';
PRINT '';
PRINT 'Procedures creadas:';
PRINT '  ✓ observability.sp_validate_pitr_backup_chain';
PRINT '  ✓ observability.sp_list_pitr_restore_sequence';
PRINT '';
PRINT 'Usage:';
PRINT '  EXEC sp_validate_pitr_backup_chain @target_datetime = ''2026-04-22 14:30:00''';
PRINT '  EXEC sp_list_pitr_restore_sequence @target_datetime = ''2026-04-22 14:30:00''';
PRINT '';
PRINT 'Próximo: V260 - Failover Automation';
PRINT '';

GO
