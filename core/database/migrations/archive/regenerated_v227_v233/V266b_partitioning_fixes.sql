-- V266b: Fixes y ampliación particionamiento V266
-- Corrige nombres reales de schemas/columnas y maneja datetime2(3)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V266b: Particionamiento ampliado ===';
PRINT 'BD: ' + DB_NAME();
GO

-- Partition function adicional para datetime2(3)
IF NOT EXISTS (SELECT 1 FROM sys.partition_functions WHERE name='PF_monthly_dt23')
BEGIN
    DECLARE @sql NVARCHAR(MAX) = N'CREATE PARTITION FUNCTION PF_monthly_dt23 (DATETIME2(3)) AS RANGE RIGHT FOR VALUES (';
    DECLARE @d DATE = '2025-01-01';
    DECLARE @sep NVARCHAR(5) = N'';
    WHILE @d < '2028-01-01'
    BEGIN
        SET @sql += @sep + N'CAST(''' + CONVERT(VARCHAR(10), @d, 23) + N''' AS DATETIME2(3))';
        SET @sep = N',';
        SET @d = DATEADD(MONTH, 1, @d);
    END
    SET @sql += N')';
    EXEC sp_executesql @sql;
    PRINT 'OK: PF_monthly_dt23 creada';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name='PS_monthly_dt23_primary')
BEGIN
    CREATE PARTITION SCHEME PS_monthly_dt23_primary AS PARTITION PF_monthly_dt23 ALL TO ([PRIMARY]);
    PRINT 'OK: PS_monthly_dt23_primary creada';
END
GO

-- Tablas con schemas/cols REALES (verificados):
-- - production.operator_machine_sessions / started_at  datetime2(7)
-- - compliance.it_health_log / created_at  datetime2(7)
-- - dome_sec.ddl_audit_log / created_at  datetime2(7)
-- - maintenance.phase_time_logs / started_at  datetime2(6) -> usa PF_monthly_created_at
-- - production.downtime_events / start_at  datetime2(3) -> usa PF_monthly_dt23
-- - edge_ai.parada_events / triggered_at  datetime2(7)
-- - telemetry.iot_filtered_events / received_at  datetime2(7)

DECLARE @targets TABLE (full_name SYSNAME, date_col SYSNAME, ps_name SYSNAME);
INSERT INTO @targets VALUES
    ('production.operator_machine_sessions', 'started_at', 'PS_monthly_primary'),
    ('compliance.it_health_log',             'created_at', 'PS_monthly_primary'),
    ('dome_sec.ddl_audit_log',               'created_at', 'PS_monthly_primary'),
    ('production.downtime_events',           'start_at',   'PS_monthly_dt23_primary'),
    ('edge_ai.parada_events',                'triggered_at','PS_monthly_primary'),
    ('telemetry.iot_filtered_events',        'received_at','PS_monthly_primary');

DECLARE @full SYSNAME, @col SYSNAME, @ps SYSNAME;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT full_name, date_col, ps_name FROM @targets;
OPEN cur;
FETCH NEXT FROM cur INTO @full, @col, @ps;

WHILE @@FETCH_STATUS = 0
BEGIN
    IF OBJECT_ID(@full) IS NOT NULL
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(@full) AND name=@col)
    BEGIN
        DECLARE @idx SYSNAME = N'IX_' + REPLACE(@full, '.', '_') + N'_' + @col + N'_part';
        IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=@idx AND object_id=OBJECT_ID(@full))
        BEGIN
            DECLARE @sql_create NVARCHAR(MAX) =
                N'CREATE NONCLUSTERED INDEX ' + QUOTENAME(@idx) +
                N' ON ' + @full + N' (' + QUOTENAME(@col) + N') ON ' + @ps + N'(' + QUOTENAME(@col) + N')';
            BEGIN TRY EXEC sp_executesql @sql_create; PRINT 'OK ' + @full; END TRY
            BEGIN CATCH PRINT 'ERR ' + @full + ': ' + ERROR_MESSAGE(); END CATCH
        END
        ELSE PRINT 'SKIP ' + @full + ': indice ya existe';
    END
    ELSE PRINT 'SKIP ' + @full + ': tabla o col no existe';

    FETCH NEXT FROM cur INTO @full, @col, @ps;
END
CLOSE cur;
DEALLOCATE cur;
GO

SELECT 'indices_particionados_total' AS metric, COUNT(*) AS valor
FROM sys.indexes i
JOIN sys.partition_schemes ps ON i.data_space_id = ps.data_space_id
WHERE ps.name LIKE 'PS_monthly%';

PRINT '=== V266b COMPLETADA ===';
GO
