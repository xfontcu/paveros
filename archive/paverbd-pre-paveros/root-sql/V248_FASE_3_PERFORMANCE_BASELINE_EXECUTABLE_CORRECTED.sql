-- ═══════════════════════════════════════════════════════════════════════════════
-- V248: PERFORMANCE BASELINE METRICS (CORRECTED)
-- Fecha: 2026-04-22
-- Propósito: Establecer baseline de performance antes de optimizaciones
-- CORRECCIONES: Usa columnas reales (id en lugar de staff_id), tablas existentes
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║                    V248: PERFORMANCE BASELINE METRICS                         ║';
PRINT '║                        (PRE-OPTIMIZATION BASELINE)                            ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- Create performance baseline table if not exists
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'performance_baseline_metrics' AND schema_id = SCHEMA_ID('dbo'))
BEGIN
    CREATE TABLE dbo.performance_baseline_metrics (
        metric_id INT IDENTITY(1,1) PRIMARY KEY,
        query_name VARCHAR(256) NOT NULL,
        execution_time_ms FLOAT NOT NULL,
        rows_returned INT,
        measured_at DATETIME DEFAULT GETUTCDATE()
    );
    PRINT '✅ Tabla dbo.performance_baseline_metrics creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla dbo.performance_baseline_metrics ya existe';
END

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'MEDICIÓN DE QUERIES FRECUENTES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Q1: Staff query
PRINT 'Q1: Staff Directory (TOP 100)...';
DECLARE @start1 DATETIME = GETUTCDATE();
DECLARE @rows1 INT;
SELECT @rows1 = COUNT(*)
FROM box00_adn.staff
WHERE is_external = 0;
DECLARE @time1 FLOAT = DATEDIFF(MILLISECOND, @start1, GETUTCDATE());
INSERT INTO dbo.performance_baseline_metrics (query_name, execution_time_ms, rows_returned)
VALUES ('Q1: Staff Directory', @time1, @rows1);
PRINT '  ✅ Latency: ' + FORMAT(@time1, '0.00') + ' ms | Rows: ' + CAST(@rows1 AS VARCHAR);

-- Q2: Production orders
PRINT 'Q2: Production Orders...';
DECLARE @start2 DATETIME = GETUTCDATE();
DECLARE @rows2 INT;
SELECT @rows2 = COUNT(*)
FROM production.production_orders
WHERE status != 'cancelled';
DECLARE @time2 FLOAT = DATEDIFF(MILLISECOND, @start2, GETUTCDATE());
INSERT INTO dbo.performance_baseline_metrics (query_name, execution_time_ms, rows_returned)
VALUES ('Q2: Production Orders', @time2, @rows2);
PRINT '  ✅ Latency: ' + FORMAT(@time2, '0.00') + ' ms | Rows: ' + CAST(@rows2 AS VARCHAR);

-- Q3: Dies inventory
PRINT 'Q3: Dies Inventory...';
DECLARE @start3 DATETIME = GETUTCDATE();
DECLARE @rows3 INT;
SELECT @rows3 = COUNT(*)
FROM engineering.dies
WHERE is_active = 1;
DECLARE @time3 FLOAT = DATEDIFF(MILLISECOND, @start3, GETUTCDATE());
INSERT INTO dbo.performance_baseline_metrics (query_name, execution_time_ms, rows_returned)
VALUES ('Q3: Dies Inventory', @time3, @rows3);
PRINT '  ✅ Latency: ' + FORMAT(@time3, '0.00') + ' ms | Rows: ' + CAST(@rows3 AS VARCHAR);

-- Q4: Quality incidents
PRINT 'Q4: Quality Non-Conformities...';
DECLARE @start4 DATETIME = GETUTCDATE();
DECLARE @rows4 INT;
SELECT @rows4 = COUNT(*)
FROM quality.non_conformities
WHERE status IN ('open', 'pending_approval');
DECLARE @time4 FLOAT = DATEDIFF(MILLISECOND, @start4, GETUTCDATE());
INSERT INTO dbo.performance_baseline_metrics (query_name, execution_time_ms, rows_returned)
VALUES ('Q4: Quality Non-Conformities', @time4, @rows4);
PRINT '  ✅ Latency: ' + FORMAT(@time4, '0.00') + ' ms | Rows: ' + CAST(@rows4 AS VARCHAR);

-- Q5: Maintenance work orders
PRINT 'Q5: Maintenance Work Orders...';
DECLARE @start5 DATETIME = GETUTCDATE();
DECLARE @rows5 INT;
SELECT @rows5 = COUNT(*)
FROM maintenance.work_orders
WHERE status NOT IN ('completed', 'cancelled');
DECLARE @time5 FLOAT = DATEDIFF(MILLISECOND, @start5, GETUTCDATE());
INSERT INTO dbo.performance_baseline_metrics (query_name, execution_time_ms, rows_returned)
VALUES ('Q5: Maintenance Work Orders', @time5, @rows5);
PRINT '  ✅ Latency: ' + FORMAT(@time5, '0.00') + ' ms | Rows: ' + CAST(@rows5 AS VARCHAR);

-- Q6: Commercial orders
PRINT 'Q6: Commercial Orders...';
DECLARE @start6 DATETIME = GETUTCDATE();
DECLARE @rows6 INT;
SELECT @rows6 = COUNT(*)
FROM commercial.orders
WHERE status IN ('pending', 'in_progress', 'ready');
DECLARE @time6 FLOAT = DATEDIFF(MILLISECOND, @start6, GETUTCDATE());
INSERT INTO dbo.performance_baseline_metrics (query_name, execution_time_ms, rows_returned)
VALUES ('Q6: Commercial Orders', @time6, @rows6);
PRINT '  ✅ Latency: ' + FORMAT(@time6, '0.00') + ' ms | Rows: ' + CAST(@rows6 AS VARCHAR);

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'BASELINE SUMMARY';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @avg_latency FLOAT;
DECLARE @max_latency FLOAT;
DECLARE @min_latency FLOAT;
DECLARE @total_rows INT;

SELECT
    @avg_latency = AVG(execution_time_ms),
    @max_latency = MAX(execution_time_ms),
    @min_latency = MIN(execution_time_ms),
    @total_rows = SUM(rows_returned)
FROM dbo.performance_baseline_metrics;

PRINT 'Average Latency: ' + FORMAT(@avg_latency, '0.00') + ' ms';
PRINT 'Min Latency:     ' + FORMAT(@min_latency, '0.00') + ' ms';
PRINT 'Max Latency:     ' + FORMAT(@max_latency, '0.00') + ' ms';
PRINT 'Total Rows:      ' + CAST(@total_rows AS VARCHAR);
PRINT '';

PRINT '✅ V248: PERFORMANCE BASELINE ESTABLECIDO';
PRINT '';
PRINT 'Próximo paso: V249 - LOAD TESTING PROCEDURES';

GO
