-- V266: Particionamiento mensual por created_at para tablas de alto crecimiento
-- Estrategia: partition function PF_monthly + partition scheme PS_monthly_primary
-- Aplica a tablas con crecimiento previsible >100K filas/año:
--   - production.operator_machine_sessions (sesiones operador-maquina)
--   - production.session_heartbeats (latidos)
--   - production.phase_time_logs (timings fase)
--   - dome_legal.audit_trail / maintenance.audit_ledger / dome_legal.ddl_audit_log
--   - production.iot_filtered_events / production.parada_events / production.downtime_events
--   - it.it_health_log

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V266: Particionamiento mensual ===';
PRINT 'BD: ' + DB_NAME();
GO

-- 1. Partition function: cada mes desde 2025-01 hasta 2027-12
IF NOT EXISTS (SELECT 1 FROM sys.partition_functions WHERE name='PF_monthly_created_at')
BEGIN
    DECLARE @boundary_sql NVARCHAR(MAX) = N'CREATE PARTITION FUNCTION PF_monthly_created_at (DATETIME2) AS RANGE RIGHT FOR VALUES (';
    DECLARE @d DATE = '2025-01-01';
    DECLARE @sep NVARCHAR(5) = N'';
    WHILE @d < '2028-01-01'
    BEGIN
        SET @boundary_sql += @sep + N'CAST(''' + CONVERT(VARCHAR(10), @d, 23) + N''' AS DATETIME2)';
        SET @sep = N',';
        SET @d = DATEADD(MONTH, 1, @d);
    END
    SET @boundary_sql += N')';
    EXEC sp_executesql @boundary_sql;
    PRINT 'OK: PF_monthly_created_at creada (36 meses)';
END
ELSE PRINT 'SKIP: PF_monthly_created_at ya existe';
GO

-- 2. Partition scheme on PRIMARY (mismo filegroup, simple)
IF NOT EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name='PS_monthly_primary')
BEGIN
    CREATE PARTITION SCHEME PS_monthly_primary AS PARTITION PF_monthly_created_at ALL TO ([PRIMARY]);
    PRINT 'OK: PS_monthly_primary creada';
END
ELSE PRINT 'SKIP: PS_monthly_primary ya existe';
GO

-- 3. Tablas-objetivo: lista de candidatas + columna fecha para particionar
DECLARE @targets TABLE (full_name SYSNAME, date_col SYSNAME);
INSERT INTO @targets VALUES
    ('production.operator_machine_sessions', 'checkin_at'),
    ('production.session_heartbeats', 'heartbeat_at'),
    ('production.phase_time_logs', 'started_at'),
    ('dome_legal.audit_trail', 'created_at'),
    ('maintenance.audit_ledger', 'created_at'),
    ('dome_legal.ddl_audit_log', 'event_time'),
    ('it.it_health_log', 'created_at'),
    ('production.iot_filtered_events', 'event_time'),
    ('production.parada_events', 'started_at'),
    ('production.downtime_events', 'started_at');

DECLARE @full_name SYSNAME, @date_col SYSNAME;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT full_name, date_col FROM @targets;
OPEN cur;
FETCH NEXT FROM cur INTO @full_name, @date_col;

WHILE @@FETCH_STATUS = 0
BEGIN
    -- Verificar que existe la tabla y la columna
    IF OBJECT_ID(@full_name) IS NULL
    BEGIN
        PRINT 'SKIP ' + @full_name + ': tabla no existe';
        FETCH NEXT FROM cur INTO @full_name, @date_col;
        CONTINUE;
    END

    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(@full_name) AND name=@date_col)
    BEGIN
        PRINT 'SKIP ' + @full_name + ': columna ' + @date_col + ' no existe';
        FETCH NEXT FROM cur INTO @full_name, @date_col;
        CONTINUE;
    END

    -- Crear índice no-clustered particionado sobre la columna fecha
    -- (no migramos clustered index para evitar rebuild masivo en este sprint)
    DECLARE @idx_name SYSNAME = N'IX_' + REPLACE(REPLACE(@full_name, '.', '_'), '[', '') + N'_' + @date_col + N'_part';
    SET @idx_name = REPLACE(@idx_name, ']', '');

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=@idx_name AND object_id=OBJECT_ID(@full_name))
    BEGIN
        DECLARE @sql_idx NVARCHAR(MAX) =
            N'CREATE NONCLUSTERED INDEX ' + QUOTENAME(@idx_name) +
            N' ON ' + @full_name + N' (' + QUOTENAME(@date_col) + N')' +
            N' ON PS_monthly_primary(' + QUOTENAME(@date_col) + N')';
        BEGIN TRY
            EXEC sp_executesql @sql_idx;
            PRINT 'OK: ' + @full_name + ' particionado via ' + @idx_name;
        END TRY BEGIN CATCH
            PRINT 'ERR ' + @full_name + ': ' + ERROR_MESSAGE();
        END CATCH
    END
    ELSE PRINT 'SKIP: indice ya existe ' + @idx_name;

    FETCH NEXT FROM cur INTO @full_name, @date_col;
END
CLOSE cur;
DEALLOCATE cur;
GO

-- 4. Verificación: contar tablas con índices particionados
SELECT 'tablas_con_indice_particionado' AS metric, COUNT(DISTINCT i.object_id) AS valor
FROM sys.indexes i
JOIN sys.partition_schemes ps ON i.data_space_id = ps.data_space_id
WHERE ps.name = 'PS_monthly_primary';

PRINT '=== V266 COMPLETADA ===';
GO
