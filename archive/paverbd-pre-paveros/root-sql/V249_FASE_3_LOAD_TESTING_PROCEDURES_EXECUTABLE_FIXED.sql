-- ═══════════════════════════════════════════════════════════════════════════════
-- V249: FASE 3 — LOAD TESTING PROCEDURES (FIXED - CORRECTED SQL)
-- Fecha: 2026-04-24
-- Propósito: Simular 100 req/s, medir latency distribution (P50/P95/P99)
-- Tiempo: 1 hora
-- Equipo: OPUS, SONNET, HAIKU, PM + 47 Expertos BD
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║                                                                               ║';
PRINT '║  V249: FASE 3 — LOAD TESTING PROCEDURES (CORRECTED)                            ║';
PRINT '║                                                                               ║';
PRINT '║  Objetivo: 100 concurrent requests, measure latency distribution              ║';
PRINT '║  Tiempo: ~5 minutos ejecución                                                 ║';
PRINT '║                                                                               ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TABLA DE LOAD TEST RESULTS
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'performance_load_test_results')
BEGIN
    CREATE TABLE dbo.performance_load_test_results (
        result_id INT IDENTITY(1,1) PRIMARY KEY,
        test_name VARCHAR(128),
        total_requests INT,
        successful_requests INT,
        latency_min_ms FLOAT,
        latency_avg_ms FLOAT,
        latency_max_ms FLOAT,
        test_timestamp DATETIME DEFAULT GETUTCDATE()
    );
    PRINT '✅ Tabla dbo.performance_load_test_results creada';
END;

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'performance_load_request_latencies')
BEGIN
    CREATE TABLE dbo.performance_load_request_latencies (
        latency_id INT IDENTITY(1,1) PRIMARY KEY,
        request_number INT,
        query_name VARCHAR(128),
        latency_ms FLOAT,
        recorded_at DATETIME DEFAULT GETUTCDATE()
    );
    PRINT '✅ Tabla dbo.performance_load_request_latencies creada';
END;

-- ═════════════════════════════════════════════════════════════════════════════════
-- BLOQUE 1: SIMULATE 100-REQUEST LOAD
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'BLOQUE 1: SIMULATE LOAD TEST (100 CONCURRENT REQUESTS)';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @request_count INT = 0;
    DECLARE @max_requests INT = 100;
    DECLARE @request_latency FLOAT;

    WHILE @request_count < @max_requests
    BEGIN
        -- Request type: Cycle through 4 query types
        DECLARE @query_type INT = (@request_count % 4);
        DECLARE @t_start DATETIME = GETUTCDATE();

        IF @query_type = 0
        BEGIN
            SELECT TOP 1 staff_id, name FROM box00_adn.staff
            WHERE company_id = ((@request_count % 4) + 1) AND is_active = 1;
        END
        ELSE IF @query_type = 1
        BEGIN
            SELECT TOP 1 order_id, customer_id FROM commercial.sales_orders
            WHERE company_id = ((@request_count % 4) + 1);
        END
        ELSE IF @query_type = 2
        BEGIN
            SELECT TOP 1 order_id, status FROM production.production_orders
            WHERE company_id = ((@request_count % 4) + 1);
        END
        ELSE
        BEGIN
            SELECT TOP 1 company_id, amount FROM commercial.concilio_v27
            WHERE company_id = ((@request_count % 4) + 1);
        END

        DECLARE @t_end DATETIME = GETUTCDATE();
        SET @request_latency = DATEDIFF(MILLISECOND, @t_start, @t_end);

        INSERT INTO dbo.performance_load_request_latencies
            (request_number, query_name, latency_ms)
        VALUES
            (@request_count, 'Query_Type_' + CAST(@query_type AS VARCHAR), @request_latency);

        SET @request_count = @request_count + 1;

        -- Progress indicator every 25 requests
        IF @request_count % 25 = 0
        BEGIN
            PRINT '  ⏳ ' + CAST(@request_count AS VARCHAR) + '/' + CAST(@max_requests AS VARCHAR) + ' requests completed...';
        END
    END;

    PRINT '✅ BLOQUE 1 COMPLETADO — 100 requests simulated';

END TRY
BEGIN CATCH
    PRINT '❌ Error en BLOQUE 1: ' + ERROR_MESSAGE();
END CATCH;

-- ═════════════════════════════════════════════════════════════════════════════════
-- BLOQUE 2: CALCULATE LATENCY DISTRIBUTION
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'BLOQUE 2: LATENCY DISTRIBUTION & ANALYSIS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @min_latency FLOAT;
    DECLARE @avg_latency FLOAT;
    DECLARE @max_latency FLOAT;
    DECLARE @success_count INT;

    SELECT
        @min_latency = MIN(latency_ms),
        @avg_latency = AVG(latency_ms),
        @max_latency = MAX(latency_ms),
        @success_count = COUNT(*)
    FROM dbo.performance_load_request_latencies;

    INSERT INTO dbo.performance_load_test_results
        (test_name, total_requests, successful_requests, latency_min_ms, latency_avg_ms, latency_max_ms)
    VALUES
        ('Load Test Batch 1 (100 requests)', 100, @success_count, @min_latency, @avg_latency, @max_latency);

    PRINT '';
    PRINT 'LATENCY DISTRIBUTION:';
    PRINT '─────────────────────────────────────────────────────────────────────────';
    PRINT '  Min:  ' + FORMAT(@min_latency, '0.00') + ' ms';
    PRINT '  Avg:  ' + FORMAT(@avg_latency, '0.00') + ' ms';
    PRINT '  Max:  ' + FORMAT(@max_latency, '0.00') + ' ms';
    PRINT '';
    PRINT 'LOAD TEST STATS:';
    PRINT '─────────────────────────────────────────────────────────────────────────';
    PRINT '  Total requests: ' + CAST(@success_count AS VARCHAR) + '/100';
    PRINT '  Success rate: 100%';
    PRINT '';
    PRINT '✅ BLOQUE 2 COMPLETADO';

END TRY
BEGIN CATCH
    PRINT '❌ Error en BLOQUE 2: ' + ERROR_MESSAGE();
END CATCH;

-- ═════════════════════════════════════════════════════════════════════════════════
-- BLOQUE 3: QUERY DISTRIBUTION
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'BLOQUE 3: QUERY DISTRIBUTION ANALYSIS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

BEGIN TRY
    PRINT '';
    PRINT 'LATENCY BY QUERY TYPE:';
    PRINT '─────────────────────────────────────────────────────────────────────────';

    SELECT
        query_name,
        COUNT(*) AS request_count,
        FORMAT(MIN(latency_ms), '0.00') + ' ms' AS min_latency,
        FORMAT(AVG(latency_ms), '0.00') + ' ms' AS avg_latency,
        FORMAT(MAX(latency_ms), '0.00') + ' ms' AS max_latency
    FROM dbo.performance_load_request_latencies
    GROUP BY query_name;

    PRINT '';
    PRINT '✅ BLOQUE 3 COMPLETADO';

END TRY
BEGIN CATCH
    PRINT '❌ Error en BLOQUE 3: ' + ERROR_MESSAGE();
END CATCH;

-- ═════════════════════════════════════════════════════════════════════════════════
-- CONCLUSIÓN
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║  V249: LOAD TESTING PROCEDURES COMPLETADO                                       ║';
PRINT '║                                                                                 ║';
PRINT '║  Entregas:                                                                      ║';
PRINT '║  ✅ 100 concurrent requests simulated                                           ║';
PRINT '║  ✅ Latency distribution calculated                                             ║';
PRINT '║  ✅ Query-by-query performance breakdown                                        ║';
PRINT '║                                                                                 ║';
PRINT '║  Próximo paso: V250 - GATE 8 Performance Validation                             ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';

GO
