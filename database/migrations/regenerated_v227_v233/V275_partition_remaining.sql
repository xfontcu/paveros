-- V275: Particionar tablas medianas faltantes (>500 filas con created_at)
-- Tras V266/V273 quedan 12 tablas medianas no particionadas detectadas via sys.partitions.
-- Cierra obsesiones:
--   #10 Backend Rendimiento — pruning por mes en agregaciones temporales
--   #4  DevOps — restore selectivo por particion mensual

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V275: Particionamiento tablas medianas (>500 filas) ===';
GO

-- Targets detectados via sys.partitions (p.rows > 500), no particionados, con datetime2 col estandar
DECLARE @targets TABLE (full_name SYSNAME, date_col SYSNAME, ps_name SYSNAME, est_rows INT);
INSERT INTO @targets VALUES
    ('rrhh.calendar_days',                 'created_at', 'PS_monthly_primary',      1096),  -- dt2(7)
    ('maintenance.manufacturing_orders',   'created_at', 'PS_monthly_dt23_primary', 1090),  -- dt2(3)
    ('production.production_orders',       'created_at', 'PS_monthly_dt23_primary', 1078),  -- dt2(3)
    ('dome_core.automation_rule_log',      'created_at', 'PS_monthly_primary',      1060),  -- dt2(7)
    ('quality.lot_certificates',           'created_at', 'PS_monthly_dt23_primary', 1056),  -- dt2(3)
    ('ai.few_shot_examples',               'created_at', 'PS_monthly_primary',      1003),  -- dt2(7)
    ('maintenance.die_checklist_items',    'created_at', 'PS_monthly_dt23_primary',  956),  -- dt2(3)
    ('master.component_price_history',     'created_at', 'PS_monthly_dt23_primary',  861),  -- dt2(3)
    ('maintenance.work_order_components',  'created_at', 'PS_monthly_dt23_primary',  817),  -- dt2(3)
    ('dome_core.table_registry',           'created_at', 'PS_monthly_primary',       634),  -- dt2(7)
    ('dbo.data_dictionary',                'created_at', 'PS_monthly_primary',       529),  -- dt2(7)
    ('maintenance.material_traceability',  'created_at', 'PS_monthly_dt23_primary',  501);  -- dt2(3)

DECLARE @full SYSNAME, @col SYSNAME, @ps SYSNAME, @rows INT;
DECLARE @ok INT = 0, @err INT = 0, @skip INT = 0;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT full_name, date_col, ps_name, est_rows FROM @targets;
OPEN cur;
FETCH NEXT FROM cur INTO @full, @col, @ps, @rows;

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
        -- Validar coherencia escala datetime2 <-> partition scheme
        DECLARE @scale INT;
        SELECT @scale = c.scale
        FROM sys.columns c
        WHERE c.object_id = OBJECT_ID(@full) AND c.name = @col;

        DECLARE @expected_ps SYSNAME =
            CASE @scale
                WHEN 7 THEN 'PS_monthly_primary'
                WHEN 3 THEN 'PS_monthly_dt23_primary'
                WHEN 0 THEN 'PS_monthly_dt0_primary'
                ELSE NULL
            END;

        IF @expected_ps IS NULL OR @expected_ps <> @ps
        BEGIN
            SET @skip = @skip + 1;
            PRINT 'SKIP ' + @full + ': scale=' + ISNULL(CAST(@scale AS VARCHAR),'?') + ' no coincide con ' + @ps;
        END
        ELSE
        BEGIN
            DECLARE @idx SYSNAME = N'IX_' + REPLACE(@full, '.', '_') + N'_' + @col + N'_part';
            IF EXISTS (SELECT 1 FROM sys.indexes WHERE name=@idx AND object_id=OBJECT_ID(@full))
            BEGIN
                SET @skip = @skip + 1;
                PRINT 'SKIP ' + @full + ': indice ' + @idx + ' ya existe';
            END
            ELSE
            BEGIN
                BEGIN TRY
                    DECLARE @sql_create NVARCHAR(MAX) =
                        N'CREATE NONCLUSTERED INDEX ' + QUOTENAME(@idx) +
                        N' ON ' + @full + N' (' + QUOTENAME(@col) + N') ON ' + @ps + N'(' + QUOTENAME(@col) + N')';
                    EXEC sp_executesql @sql_create;
                    SET @ok = @ok + 1;
                    PRINT 'OK ' + @full + ' (' + CAST(@rows AS VARCHAR) + ' filas)';
                END TRY BEGIN CATCH
                    SET @err = @err + 1;
                    PRINT 'ERR ' + @full + ': ' + ERROR_MESSAGE();
                END CATCH
            END
        END
    END
    FETCH NEXT FROM cur INTO @full, @col, @ps, @rows;
END
CLOSE cur;
DEALLOCATE cur;

PRINT '';
PRINT 'V275 RESUMEN -> OK: ' + CAST(@ok AS VARCHAR) + ' | SKIP: ' + CAST(@skip AS VARCHAR) + ' | ERR: ' + CAST(@err AS VARCHAR);
GO

SELECT 'TOTAL_INDICES_PARTICIONADOS_POST_V275' AS metric, COUNT(*) AS valor
FROM sys.indexes i
JOIN sys.partition_schemes ps ON i.data_space_id = ps.data_space_id
WHERE ps.name LIKE 'PS_monthly%';

PRINT '=== V275 COMPLETADA ===';
GO
