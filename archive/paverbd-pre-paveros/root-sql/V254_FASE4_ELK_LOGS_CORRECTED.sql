-- V254: FASE 4 — ELK LOGS TABLE (SONNET)
USE [PaverBD];
GO
SET NOCOUNT ON;
PRINT '║ V254: ELK LOGS TABLE';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE schema_id = SCHEMA_ID('observability') AND name = 'elk_logs')
BEGIN
    CREATE TABLE observability.elk_logs (
        log_id BIGINT IDENTITY(1,1) PRIMARY KEY CLUSTERED,
        timestamp DATETIME2 NOT NULL,
        level VARCHAR(20) NOT NULL,
        logger_name VARCHAR(256) NOT NULL,
        message NVARCHAR(2000) NOT NULL,
        exception NVARCHAR(MAX),
        context NVARCHAR(MAX),
        tags NVARCHAR(MAX),
        source_file VARCHAR(256),
        source_line INT,
        created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        INDEX idx_elk_logs_timestamp (timestamp DESC),
        INDEX idx_elk_logs_level (level),
        INDEX idx_elk_logs_logger_name (logger_name)
    ) WITH (DATA_COMPRESSION = PAGE);
    PRINT '✅ Tabla observability.elk_logs creada';
END;

IF EXISTS (SELECT * FROM sys.procedures WHERE schema_id = SCHEMA_ID('observability') AND name = 'sp_elk_insert_log')
    DROP PROCEDURE observability.sp_elk_insert_log;

CREATE PROCEDURE observability.sp_elk_insert_log
    @timestamp DATETIME2, @level VARCHAR(20), @logger_name VARCHAR(256),
    @message NVARCHAR(2000), @exception NVARCHAR(MAX) = NULL,
    @context NVARCHAR(MAX) = NULL, @tags NVARCHAR(MAX) = NULL,
    @source_file VARCHAR(256) = NULL, @source_line INT = NULL
AS
BEGIN
    INSERT INTO observability.elk_logs (timestamp, level, logger_name, message, exception, context, tags, source_file, source_line)
    VALUES (@timestamp, @level, @logger_name, @message, @exception, @context, @tags, @source_file, @source_line);
END;
GO

IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_elk_error_rate')
    DROP VIEW observability.v_elk_error_rate;

CREATE VIEW observability.v_elk_error_rate AS
SELECT
    CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2) as hour_bucket,
    logger_name,
    COUNT(*) as total_logs,
    SUM(CASE WHEN level IN ('ERROR', 'FATAL') THEN 1 ELSE 0 END) as error_count,
    CAST(SUM(CASE WHEN level IN ('ERROR', 'FATAL') THEN 1 ELSE 0 END) AS FLOAT) / COUNT(*) * 100 as error_rate_pct
FROM observability.elk_logs
WHERE timestamp >= DATEADD(DAY, -7, GETUTCDATE())
GROUP BY CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2), logger_name;
GO

PRINT '✅ V254 completado';
