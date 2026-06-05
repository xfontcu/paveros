-- V273: Particionar tablas de alto crecimiento detectadas
-- dbo.audit_ledger 5.5M filas + dbo.biometric_audit_log 5.5M filas + 12 más
-- Cierra obsesiones:
--   #10 Backend Rendimiento — 50 años de historia sin slowdown
--   #4  DevOps — backup más rápido, particionamiento facilita restore selectivo

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V273: Particionamiento tablas alto crecimiento ===';
GO

-- Crear PF_monthly_dt0 para datetime2(0) si no existe (maintenance.phase_time_logs)
IF NOT EXISTS (SELECT 1 FROM sys.partition_functions WHERE name='PF_monthly_dt0')
BEGIN
    DECLARE @sql NVARCHAR(MAX) = N'CREATE PARTITION FUNCTION PF_monthly_dt0 (DATETIME2(0)) AS RANGE RIGHT FOR VALUES (';
    DECLARE @d DATE = '2025-01-01';
    DECLARE @sep NVARCHAR(5) = N'';
    WHILE @d < '2028-01-01'
    BEGIN
        SET @sql += @sep + N'CAST(''' + CONVERT(VARCHAR(10), @d, 23) + N''' AS DATETIME2(0))';
        SET @sep = N',';
        SET @d = DATEADD(MONTH, 1, @d);
    END
    SET @sql += N')';
    EXEC sp_executesql @sql;
    PRINT 'OK: PF_monthly_dt0';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name='PS_monthly_dt0_primary')
BEGIN
    CREATE PARTITION SCHEME PS_monthly_dt0_primary AS PARTITION PF_monthly_dt0 ALL TO ([PRIMARY]);
    PRINT 'OK: PS_monthly_dt0_primary';
END
GO

-- Tablas a particionar (incluye dt2/dt3/dt0 con su PS correspondiente)
DECLARE @targets TABLE (full_name SYSNAME, date_col SYSNAME, ps_name SYSNAME);
INSERT INTO @targets VALUES
    -- Mega tablas (>1M filas)
    ('dbo.audit_ledger',                    'created_at', 'PS_monthly_primary'),       -- 5.5M
    ('dbo.biometric_audit_log',             'timestamp',  'PS_monthly_primary'),       -- 5.5M
    -- Medianas (>1K filas)
    ('telemetry.oee_shifts',                'recorded_at','PS_monthly_primary'),       -- 12K
    ('quality.document_chain',              'created_at', 'PS_monthly_primary'),       -- 12K
    ('maintenance.documents',               'created_at', 'PS_monthly_dt23_primary'),  -- 8K  dt2(3)
    ('maintenance.of_component_phases',     'started_at', 'PS_monthly_dt23_primary'),  -- 7K  dt2(3)
    ('telemetry.daily_summaries',           'created_at', 'PS_monthly_primary'),       -- 7K
    ('quality.quality_gates',               'created_at', 'PS_monthly_primary'),       -- 6K
    ('maintenance.phase_time_logs',         'started_at', 'PS_monthly_dt0_primary'),   -- 5K  dt2(0)
    ('maintenance.machine_oee_snapshots',   'created_at', 'PS_monthly_dt23_primary'),  -- 4K  dt2(3)
    ('production.production_runs',          'created_at', 'PS_monthly_dt23_primary'),  -- 3K  dt2(3)
    ('dome_sentry.object_registry',         'created_at', 'PS_monthly_primary'),       -- 2K
    ('maintenance.work_order_operations',   'started_at', 'PS_monthly_dt23_primary'),  -- 2K  dt2(3)
    ('nexus.object_index',                  'created_at', 'PS_monthly_primary'),       -- 2K
    ('production.smed_tasks',               'created_at', 'PS_monthly_dt23_primary'),  -- 2K  dt2(3)
    ('engineering.die_components_History',  'created_at', 'PS_monthly_dt23_primary'),  -- 2K  dt2(3)
    ('engineering.dies_History',            'created_at', 'PS_monthly_dt23_primary'),  -- 1.8K
    ('engineering.component_instances',     'created_at', 'PS_monthly_dt23_primary'),  -- 1.6K
    ('engineering.die_components',          'created_at', 'PS_monthly_dt23_primary'),  -- 1.2K
    ('maintenance.of_components',           'created_at', 'PS_monthly_dt23_primary'),  -- 1.2K
    ('engineering.die_bom',                 'created_at', 'PS_monthly_dt23_primary');  -- 1.1K

DECLARE @full SYSNAME, @col SYSNAME, @ps SYSNAME;
DECLARE @ok INT = 0, @err INT = 0, @skip INT = 0;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT full_name, date_col, ps_name FROM @targets;
OPEN cur;
FETCH NEXT FROM cur INTO @full, @col, @ps;

WHILE @@FETCH_STATUS = 0
BEGIN
    IF OBJECT_ID(@full) IS NULL
    BEGIN
        SET @skip = @skip + 1;
        PRINT 'SKIP ' + @full + ': tabla no existe';
    END
    ELSE IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(@full) AND name=@col)
    BEGIN
        SET @skip = @skip + 1;
        PRINT 'SKIP ' + @full + ': columna ' + @col + ' no existe';
    END
    ELSE
    BEGIN
        DECLARE @idx SYSNAME = N'IX_' + REPLACE(@full, '.', '_') + N'_' + @col + N'_part';
        IF EXISTS (SELECT 1 FROM sys.indexes WHERE name=@idx AND object_id=OBJECT_ID(@full))
        BEGIN
            SET @skip = @skip + 1;
            PRINT 'SKIP ' + @full + ': indice ya existe';
        END
        ELSE
        BEGIN
            BEGIN TRY
                DECLARE @sql_create NVARCHAR(MAX) =
                    N'CREATE NONCLUSTERED INDEX ' + QUOTENAME(@idx) +
                    N' ON ' + @full + N' (' + QUOTENAME(@col) + N') ON ' + @ps + N'(' + QUOTENAME(@col) + N')';
                EXEC sp_executesql @sql_create;
                SET @ok = @ok + 1;
                PRINT 'OK ' + @full;
            END TRY BEGIN CATCH
                SET @err = @err + 1;
                PRINT 'ERR ' + @full + ': ' + ERROR_MESSAGE();
            END CATCH
        END
    END
    FETCH NEXT FROM cur INTO @full, @col, @ps;
END
CLOSE cur;
DEALLOCATE cur;

PRINT '';
PRINT 'OK: ' + CAST(@ok AS VARCHAR) + ' | SKIP: ' + CAST(@skip AS VARCHAR) + ' | ERR: ' + CAST(@err AS VARCHAR);
GO

SELECT 'TOTAL_INDICES_PARTICIONADOS' AS metric, COUNT(*) AS valor
FROM sys.indexes i
JOIN sys.partition_schemes ps ON i.data_space_id = ps.data_space_id
WHERE ps.name LIKE 'PS_monthly%';

PRINT '=== V273 COMPLETADA ===';
GO
