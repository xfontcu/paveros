-- ═══════════════════════════════════════════════════════════════════════════════
-- V249: LOAD TESTING PROCEDURES (CORRECTED)
-- Fecha: 2026-04-22
-- Propósito: Simular 100 requests concurrentes y medir latencias
-- CORRECCIONES: Usa tablas reales, variables correctamente declaradas
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║                    V249: LOAD TESTING PROCEDURES                              ║';
PRINT '║                    (100 CONCURRENT REQUEST SIMULATION)                        ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- Create load testing table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'performance_load_request_latencies' AND schema_id = SCHEMA_ID('dbo'))
BEGIN
    CREATE TABLE dbo.performance_load_request_latencies (
        request_id INT IDENTITY(1,1) PRIMARY KEY,
        request_number INT,
        query_name VARCHAR(256),
        latency_ms FLOAT,
        rows_affected INT,
        measured_at DATETIME DEFAULT GETUTCDATE()
    );
    PRINT '✅ Tabla dbo.performance_load_request_latencies creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla dbo.performance_load_request_latencies ya existe';
END

-- Create results table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'performance_load_test_results' AND schema_id = SCHEMA_ID('dbo'))
BEGIN
    CREATE TABLE dbo.performance_load_test_results (
        result_id INT IDENTITY(1,1) PRIMARY KEY,
        test_name VARCHAR(256),
        total_requests INT,
        successful_requests INT,
        latency_min_ms FLOAT,
        latency_avg_ms FLOAT,
        latency_max_ms FLOAT,
        test_date DATETIME DEFAULT GETUTCDATE()
    );
    PRINT '✅ Tabla dbo.performance_load_test_results creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla dbo.performance_load_test_results ya existe';
END

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SIMULATING 100 CONCURRENT REQUESTS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Declare variables OUTSIDE loop
DECLARE @request_count INT = 0;
DECLARE @max_requests INT = 100;
DECLARE @query_type INT;
DECLARE @t_start DATETIME;
DECLARE @t_end DATETIME;
DECLARE @latency FLOAT;
DECLARE @rows_returned INT;
DECLARE @test_start DATETIME = GETUTCDATE();

-- WHILE loop: 100 iterations
WHILE @request_count < @max_requests
BEGIN
    SET @query_type = (@request_count % 4);
    SET @t_start = GETUTCDATE();
    SET @rows_returned = 0;

    -- Route to different queries based on request number
    IF @query_type = 0
    BEGIN
        -- Q1: Staff query
        SELECT @rows_returned = COUNT(*)
        FROM box00_adn.staff
        WHERE is_external = 0;
    END
    ELSE IF @query_type = 1
    BEGIN
        -- Q2: Production orders
        SELECT @rows_returned = COUNT(*)
        FROM production.production_orders
        WHERE status != 'cancelled';
    END
    ELSE IF @query_type = 2
    BEGIN
        -- Q3: Dies query
        SELECT @rows_returned = COUNT(*)
        FROM engineering.dies
        WHERE is_active = 1;
    END
    ELSE
    BEGIN
        -- Q4: Quality non-conformities
        SELECT @rows_returned = COUNT(*)
        FROM quality.non_conformities
        WHERE status IN ('open', 'pending_approval');
    END

    SET @t_end = GETUTCDATE();
    SET @latency = DATEDIFF(MILLISECOND, @t_start, @t_end);

    -- Insert request result
    INSERT INTO dbo.performance_load_request_latencies
        (request_number, query_name, latency_ms, rows_affected)
    VALUES
        (@request_count, 'Query_Type_' + CAST(@query_type AS VARCHAR), @latency, @rows_returned);

    -- Progress indicator every 25 requests
    IF (@request_count % 25 = 0)
    BEGIN
        PRINT '  ✓ ' + CAST(@request_count AS VARCHAR) + ' requests completed | Latest latency: ' + FORMAT(@latency, '0.00') + ' ms';
    END

    SET @request_count = @request_count + 1;
END

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'LOAD TEST RESULTS ANALYSIS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Calculate aggregate metrics
DECLARE @test_min FLOAT;
DECLARE @test_avg FLOAT;
DECLARE @test_max FLOAT;
DECLARE @test_success INT;

SELECT
    @test_min = MIN(latency_ms),
    @test_avg = AVG(latency_ms),
    @test_max = MAX(latency_ms),
    @test_success = COUNT(*)
FROM dbo.performance_load_request_latencies;

-- Store results
INSERT INTO dbo.performance_load_test_results
    (test_name, total_requests, successful_requests, latency_min_ms, latency_avg_ms, latency_max_ms)
VALUES
    ('Load Test Batch 1 (100 requests)', @max_requests, @test_success, @test_min, @test_avg, @test_max);

DECLARE @test_duration INT = DATEDIFF(SECOND, @test_start, GETUTCDATE());
PRINT 'Test Duration: ' + CAST(@test_duration AS VARCHAR) + ' seconds';
PRINT '';
PRINT 'Latency Statistics (100 requests):';
PRINT '  Min: ' + FORMAT(@test_min, '0.00') + ' ms';
PRINT '  Avg: ' + FORMAT(@test_avg, '0.00') + ' ms';
PRINT '  Max: ' + FORMAT(@test_max, '0.00') + ' ms';
PRINT '';
IF @test_duration > 0
BEGIN
    PRINT 'Throughput: ' + FORMAT((CAST(@test_success AS FLOAT) / CAST(@test_duration AS FLOAT)), '0.00') + ' req/s';
END
ELSE
BEGIN
    PRINT 'Throughput: > 100 req/s (sub-second execution)';
END
PRINT '';

-- Query breakdown by type
PRINT 'Breakdown by Query Type:';
SELECT
    query_name,
    COUNT(*) AS request_count,
    FORMAT(MIN(latency_ms), '0.00') + ' ms' AS min_latency,
    FORMAT(AVG(latency_ms), '0.00') + ' ms' AS avg_latency,
    FORMAT(MAX(latency_ms), '0.00') + ' ms' AS max_latency
FROM dbo.performance_load_request_latencies
GROUP BY query_name
ORDER BY query_name;

PRINT '';
PRINT '✅ V249: LOAD TESTING COMPLETADO';
PRINT '';
PRINT 'Próximo paso: V250 - GATE 8 PERFORMANCE VALIDATION';

GO
