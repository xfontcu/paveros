-- V307: Maintenance - rebuild indices fragmentados + actualizar stats
--
-- 2 indices con fragmentacion >80%: rebuild
-- Update stats con FULLSCAN en tablas alta cardinalidad

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V307: Index maintenance + stats ===';
GO

-- 1. Rebuild indices fragmentados
DECLARE @sch SYSNAME, @tbl SYSNAME, @idx SYSNAME, @sql NVARCHAR(MAX);
DECLARE @rebuilt INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT
        OBJECT_SCHEMA_NAME(ips.object_id),
        OBJECT_NAME(ips.object_id),
        i.name
    FROM sys.dm_db_index_physical_stats(DB_ID('PaverBD'), NULL, NULL, NULL, 'SAMPLED') ips
    JOIN sys.indexes i ON i.object_id=ips.object_id AND i.index_id=ips.index_id
    WHERE ips.avg_fragmentation_in_percent > 30 AND ips.page_count > 100 AND i.name IS NOT NULL;

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @idx;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @sql = N'ALTER INDEX ' + QUOTENAME(@idx) + N' ON ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) + N' REBUILD WITH (ONLINE = OFF)';
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @rebuilt = @rebuilt + 1;
        PRINT 'REBUILT ' + @sch+'.'+@tbl+'.'+@idx;
    END TRY
    BEGIN CATCH PRINT 'ERR ' + @idx + ': ' + ERROR_MESSAGE(); END CATCH
    FETCH NEXT FROM cur INTO @sch, @tbl, @idx;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Indices rebuilt: ' + CAST(@rebuilt AS VARCHAR);
GO

-- 2. Update statistics en tablas core (alta cardinalidad)
DECLARE @core_tables TABLE (sch SYSNAME, tbl SYSNAME);
INSERT INTO @core_tables VALUES
 ('dbo','audit_ledger'),
 ('dbo','biometric_audit_log'),
 ('engineering','dies'),
 ('engineering','products'),
 ('box00_adn','staff'),
 ('box00_adn','companies'),
 ('maintenance','work_orders'),
 ('maintenance','manufacturing_orders'),
 ('production','production_orders'),
 ('commercial','invoices'),
 ('quality','non_conformances'),
 ('rrhh','empleados');

DECLARE @sch SYSNAME, @tbl SYSNAME, @sql NVARCHAR(MAX);
DECLARE @updated INT = 0;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl FROM @core_tables;
OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @sql = N'UPDATE STATISTICS ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) + N' WITH FULLSCAN';
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @updated = @updated + 1;
    END TRY
    BEGIN CATCH PRINT 'ERR stats ' + @tbl + ': ' + ERROR_MESSAGE(); END CATCH
    FETCH NEXT FROM cur INTO @sch, @tbl;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Stats updated: ' + CAST(@updated AS VARCHAR);
GO

-- 3. Configurar trace flag para optimal performance (TF 2371 - smaller stats update threshold)
-- Solo si SQL Server >= 2014, ya viene por defecto en 2022. Verificar.
PRINT '--- DB options post-maintenance ---';
SELECT
    is_auto_create_stats_on,
    is_auto_update_stats_on,
    is_auto_update_stats_async_on,
    is_query_store_on
FROM sys.databases WHERE name='PaverBD';

PRINT '=== V307 maintenance OK ===';
GO
