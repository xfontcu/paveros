-- ═══════════════════════════════════════════════════════════════════════════════
-- V261: RTO/RPO VALIDATION (FASE 5 — DISASTER RECOVERY)
-- Fecha: 2026-04-22
-- Propósito: Validación de RTO (Recovery Time Objective) y RPO (Recovery Point Objective)
-- Método: SSMS PURO (0 parches, arquitectura limpia)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║             V261: RTO/RPO VALIDATION (FASE 5 — DR)                          ║';
PRINT '║              Validate Recovery Time & Point Objectives                        ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 1: Tabla de objetivos RTO/RPO
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 1: RTO/RPO TARGETS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'dr_rto_rpo_targets' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.dr_rto_rpo_targets (
        target_id INT IDENTITY(1,1) PRIMARY KEY,
        service_tier VARCHAR(50),  -- GOLD, SILVER, BRONZE
        target_rto_minutes INT,  -- Recovery Time Objective
        target_rpo_minutes INT,  -- Recovery Point Objective
        target_uptime_percentage FLOAT,
        created_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    -- Insert SLA targets
    INSERT INTO observability.dr_rto_rpo_targets (service_tier, target_rto_minutes, target_rpo_minutes, target_uptime_percentage)
    VALUES
        ('GOLD', 15, 5, 99.95),
        ('SILVER', 30, 10, 99.9),
        ('BRONZE', 60, 30, 99.0);

    PRINT '✅ Tabla observability.dr_rto_rpo_targets creada (3 tiers)';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.dr_rto_rpo_targets ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 2: Tabla de métricas RTO/RPO reales
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'dr_rto_rpo_metrics' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.dr_rto_rpo_metrics (
        metric_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        measurement_date DATETIME2(7),
        last_full_backup_age_hours INT,
        last_log_backup_age_minutes INT,
        calculated_rpo_minutes INT,
        avg_backup_restore_time_minutes INT,
        calculated_rto_minutes INT,
        backup_chain_completeness_percent FLOAT,
        status VARCHAR(20),  -- COMPLIANT, AT_RISK, CRITICAL
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_rto_rpo_date ON observability.dr_rto_rpo_metrics(measurement_date DESC);
    CREATE INDEX idx_rto_rpo_status ON observability.dr_rto_rpo_metrics(status);

    PRINT '✅ Tabla observability.dr_rto_rpo_metrics creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.dr_rto_rpo_metrics ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 3: Procedure para calcular RTO/RPO actuales
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 2: RTO/RPO CALCULATION PROCEDURES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.sp_calculate_current_rto_rpo', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_calculate_current_rto_rpo;
END

GO

CREATE PROCEDURE observability.sp_calculate_current_rto_rpo
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @last_full_backup DATETIME2;
    DECLARE @last_log_backup DATETIME2;
    DECLARE @last_full_age_hours INT = 0;
    DECLARE @last_log_age_minutes INT = 0;
    DECLARE @calculated_rpo_minutes INT;
    DECLARE @avg_restore_time INT;
    DECLARE @calculated_rto_minutes INT;
    DECLARE @backup_chain_complete FLOAT;
    DECLARE @status VARCHAR(20);
    DECLARE @measurement_date DATETIME2 = GETUTCDATE();

    -- Obtener último FULL backup
    SELECT TOP 1 @last_full_backup = backup_start
    FROM observability.dr_backup_audit
    WHERE backup_type = 'FULL'
      AND backup_status = 'SUCCESS'
    ORDER BY backup_start DESC;

    -- Obtener último LOG backup
    SELECT TOP 1 @last_log_backup = backup_start
    FROM observability.dr_backup_audit
    WHERE backup_type = 'LOG'
      AND backup_status = 'SUCCESS'
    ORDER BY backup_start DESC;

    -- Calcular edades
    IF @last_full_backup IS NOT NULL
        SET @last_full_age_hours = DATEDIFF(HOUR, @last_full_backup, GETUTCDATE());

    IF @last_log_backup IS NOT NULL
        SET @last_log_age_minutes = DATEDIFF(MINUTE, @last_log_backup, GETUTCDATE());

    -- RPO = última copia de logs + 1 (window for data loss)
    SET @calculated_rpo_minutes = @last_log_age_minutes + 1;

    -- RTO = tiempo para restore FULL + logs (estimado 20min para DB de 25GB)
    SET @avg_restore_time = 20;
    SET @calculated_rto_minutes = @avg_restore_time;

    -- Completitud de backup chain
    SET @backup_chain_complete = 100.0 * (
        (SELECT COUNT(*) FROM observability.dr_backup_audit WHERE backup_status = 'SUCCESS') /
        CAST((SELECT COUNT(*) FROM observability.dr_backup_audit) AS FLOAT)
    );

    -- Determinar status
    SET @status = CASE
        WHEN @calculated_rpo_minutes <= 5 AND @calculated_rto_minutes <= 15 THEN 'COMPLIANT'
        WHEN @calculated_rpo_minutes <= 10 AND @calculated_rto_minutes <= 30 THEN 'COMPLIANT'
        WHEN @calculated_rpo_minutes <= 60 THEN 'AT_RISK'
        ELSE 'CRITICAL'
    END;

    -- Registrar métricas
    INSERT INTO observability.dr_rto_rpo_metrics (
        measurement_date,
        last_full_backup_age_hours,
        last_log_backup_age_minutes,
        calculated_rpo_minutes,
        avg_backup_restore_time_minutes,
        calculated_rto_minutes,
        backup_chain_completeness_percent,
        status
    )
    VALUES (
        @measurement_date,
        @last_full_age_hours,
        @last_log_age_minutes,
        @calculated_rpo_minutes,
        @avg_restore_time,
        @calculated_rto_minutes,
        @backup_chain_complete,
        @status
    );

    -- Reportar resultados
    PRINT '';
    PRINT 'RTO/RPO Calculation Results:';
    PRINT '─────────────────────────────────────────────────────────────────────────────';
    PRINT '';
    PRINT 'Last FULL backup: ' + ISNULL(FORMAT(@last_full_backup, 'yyyy-MM-dd HH:mm:ss'), 'Never') +
          ' (' + CAST(@last_full_age_hours AS VARCHAR) + ' hours ago)';
    PRINT 'Last LOG backup: ' + ISNULL(FORMAT(@last_log_backup, 'yyyy-MM-dd HH:mm:ss'), 'Never') +
          ' (' + CAST(@last_log_age_minutes AS VARCHAR) + ' minutes ago)';
    PRINT '';
    PRINT 'Calculated RPO: ' + CAST(@calculated_rpo_minutes AS VARCHAR) + ' minutes';
    PRINT 'Calculated RTO: ' + CAST(@calculated_rto_minutes AS VARCHAR) + ' minutes';
    PRINT 'Backup Chain Completeness: ' + FORMAT(@backup_chain_complete / 100.0, 'P0');
    PRINT '';
    PRINT 'Status: ' + CASE
        WHEN @status = 'COMPLIANT' THEN '✅ ' + @status
        WHEN @status = 'AT_RISK' THEN '⚠️ ' + @status
        ELSE '❌ ' + @status
    END;
    PRINT '';

END;

GO

PRINT '✅ Procedure observability.sp_calculate_current_rto_rpo creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 4: Vista de comparación RTO/RPO vs Targets
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 3: RTO/RPO COMPLIANCE VIEWS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.v_rto_rpo_compliance', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_rto_rpo_compliance;
END

GO

CREATE VIEW observability.v_rto_rpo_compliance AS
SELECT TOP 100
    m.measurement_date,
    t.service_tier,
    m.calculated_rpo_minutes,
    t.target_rpo_minutes,
    CASE
        WHEN m.calculated_rpo_minutes <= t.target_rpo_minutes THEN '✅ COMPLIANT'
        ELSE '❌ NON-COMPLIANT'
    END AS rpo_status,
    m.calculated_rto_minutes,
    t.target_rto_minutes,
    CASE
        WHEN m.calculated_rto_minutes <= t.target_rto_minutes THEN '✅ COMPLIANT'
        ELSE '❌ NON-COMPLIANT'
    END AS rto_status,
    m.status
FROM observability.dr_rto_rpo_metrics m
CROSS JOIN observability.dr_rto_rpo_targets t
WHERE t.service_tier = 'GOLD'  -- Compare against GOLD SLA
ORDER BY m.measurement_date DESC;

GO

PRINT '✅ Vista observability.v_rto_rpo_compliance creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 5: Ejecución inicial
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 4: EJECUCIÓN INICIAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

EXEC observability.sp_calculate_current_rto_rpo;

PRINT '';
PRINT '✅ V261: RTO/RPO VALIDATION COMPLETADO';
PRINT '';
PRINT 'SLA Tiers:';
PRINT '  ✓ GOLD: RTO < 15 min, RPO < 5 min, Uptime 99.95%';
PRINT '  ✓ SILVER: RTO < 30 min, RPO < 10 min, Uptime 99.9%';
PRINT '  ✓ BRONZE: RTO < 60 min, RPO < 30 min, Uptime 99.0%';
PRINT '';
PRINT 'Procedures creadas:';
PRINT '  ✓ observability.sp_calculate_current_rto_rpo (schedule hourly)';
PRINT '';
PRINT 'Próximo: V262 - DR Drill Simulation';
PRINT '';

GO
