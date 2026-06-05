-- V279: Crear FKs faltantes (integridad referencial silenciosa)
-- Análisis Agente A: 757 cols `*_id` sin FK declarada.
-- Estrategia: añadir FK SOLO donde:
--   1. Existe tabla destino única y obvia (mismo nombre del prefijo)
--   2. Tipos coinciden (UNIQUEIDENTIFIER ↔ UNIQUEIDENTIFIER, INT ↔ INT)
--   3. 0 huérfanos en datos actuales (no romper integridad existente)
-- Cualquier columna con huérfanos se REPORTA pero NO se fuerza con WITH NOCHECK.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V279: Crear FKs faltantes (seguro, sin parches) ===';
GO

-- Mapping canónico: columna → tabla destino (sin schema, se infiere)
DECLARE @candidates TABLE (col_name SYSNAME, target_schema SYSNAME, target_table SYSNAME, target_pk SYSNAME);
INSERT INTO @candidates VALUES
    ('die_id',                  'engineering',  'dies',                  'id'),
    ('machine_id',              'master',       'machines',              'id'),
    ('supplier_id',             'master',       'suppliers',             'id'),
    ('customer_id',             'commercial',   'customers',             'id'),
    ('material_id',             'master',       'materials',             'id'),
    ('coating_id',              'master',       'coatings',              'id'),
    ('location_id',             'master',       'locations',             'id'),
    ('work_order_id',           'maintenance',  'work_orders',           'id'),
    ('manufacturing_order_id',  'maintenance',  'manufacturing_orders',  'id'),
    ('of_id',                   'maintenance',  'manufacturing_orders',  'id'),
    ('phase_type_id',           'master',       'manufacturing_phase_types', 'id'),
    ('die_components_id',       'engineering',  'die_components',        'id'),
    ('component_def_id',        'engineering',  'die_components',        'id'),
    ('component_instance_id',   'engineering',  'component_instances',   'id'),
    ('press_line_id',           'engineering',  'press_lines',           'id'),
    ('material_lot_id',         'materials',    'material_lots',         'id'),
    ('role_id',                 'dome_iam',     'roles',                 'id'),
    ('permission_id',           'dome_iam',     'permissions',           'id');

DECLARE @col SYSNAME, @ts SYSNAME, @tt SYSNAME, @tpk SYSNAME;
DECLARE @ok INT = 0, @skip INT = 0, @orphan INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT col_name, target_schema, target_table, target_pk FROM @candidates;
OPEN cur;
FETCH NEXT FROM cur INTO @col, @ts, @tt, @tpk;

WHILE @@FETCH_STATUS = 0
BEGIN
    -- Verificar que la tabla destino existe
    IF OBJECT_ID(@ts + '.' + @tt) IS NULL
    BEGIN
        PRINT 'SKIP ' + @col + ': tabla destino ' + @ts + '.' + @tt + ' no existe';
        SET @skip = @skip + 1;
    END
    ELSE
    BEGIN
        -- Para cada columna con ese nombre que NO tenga FK
        DECLARE @parent_sch SYSNAME, @parent_tbl SYSNAME, @parent_oid INT, @col_id INT;
        DECLARE sub CURSOR LOCAL FAST_FORWARD FOR
            SELECT OBJECT_SCHEMA_NAME(c.object_id), OBJECT_NAME(c.object_id), c.object_id, c.column_id
            FROM sys.columns c
            JOIN sys.tables t ON t.object_id = c.object_id
            WHERE c.name = @col
              AND t.is_ms_shipped = 0
              AND t.name NOT LIKE '%_History'
              AND t.name NOT LIKE '%_backup'
              AND t.name NOT LIKE '%_archive'
              AND NOT (OBJECT_SCHEMA_NAME(c.object_id) = @ts AND OBJECT_NAME(c.object_id) = @tt)  -- skip self-reference
              AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys fk JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id=fk.object_id WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id);

        OPEN sub;
        FETCH NEXT FROM sub INTO @parent_sch, @parent_tbl, @parent_oid, @col_id;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            -- Verificar huérfanos
            DECLARE @check_sql NVARCHAR(MAX) =
                N'SELECT @orphans = COUNT(*) FROM ' + QUOTENAME(@parent_sch) + N'.' + QUOTENAME(@parent_tbl) + N' p ' +
                N'WHERE p.' + QUOTENAME(@col) + N' IS NOT NULL ' +
                N'  AND NOT EXISTS (SELECT 1 FROM ' + QUOTENAME(@ts) + N'.' + QUOTENAME(@tt) + N' x WHERE x.' + QUOTENAME(@tpk) + N' = p.' + QUOTENAME(@col) + N')';
            DECLARE @orphans_n INT = 0;
            BEGIN TRY
                EXEC sp_executesql @check_sql, N'@orphans INT OUTPUT', @orphans = @orphans_n OUTPUT;
            END TRY BEGIN CATCH
                SET @orphans_n = -1;  -- error en check (tipo incompatible, etc.)
            END CATCH

            IF @orphans_n = 0
            BEGIN
                -- Crear FK
                DECLARE @fk_name SYSNAME = N'FK_' + @parent_tbl + N'_' + @col + N'_to_' + @tt;
                DECLARE @fk_sql NVARCHAR(MAX) =
                    N'ALTER TABLE ' + QUOTENAME(@parent_sch) + N'.' + QUOTENAME(@parent_tbl) +
                    N' ADD CONSTRAINT ' + QUOTENAME(@fk_name) +
                    N' FOREIGN KEY (' + QUOTENAME(@col) + N') REFERENCES ' + QUOTENAME(@ts) + N'.' + QUOTENAME(@tt) + N'(' + QUOTENAME(@tpk) + N')';
                BEGIN TRY
                    EXEC sp_executesql @fk_sql;
                    SET @ok = @ok + 1;
                    PRINT 'OK ' + @parent_sch + '.' + @parent_tbl + '.' + @col + ' → ' + @ts + '.' + @tt;
                END TRY BEGIN CATCH
                    SET @skip = @skip + 1;
                    PRINT 'SKIP ' + @parent_sch + '.' + @parent_tbl + '.' + @col + ': ' + LEFT(ERROR_MESSAGE(),100);
                END CATCH
            END
            ELSE IF @orphans_n > 0
            BEGIN
                SET @orphan = @orphan + 1;
                PRINT 'ORPHAN ' + @parent_sch + '.' + @parent_tbl + '.' + @col + ': ' + CAST(@orphans_n AS VARCHAR) + ' huerfanos → no se crea FK';
            END
            ELSE
            BEGIN
                SET @skip = @skip + 1;
                PRINT 'SKIP ' + @parent_sch + '.' + @parent_tbl + '.' + @col + ': tipo incompatible';
            END

            FETCH NEXT FROM sub INTO @parent_sch, @parent_tbl, @parent_oid, @col_id;
        END
        CLOSE sub; DEALLOCATE sub;
    END

    FETCH NEXT FROM cur INTO @col, @ts, @tt, @tpk;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT '=== V279 Resumen ===';
PRINT 'FKs creadas OK: ' + CAST(@ok AS VARCHAR);
PRINT 'Saltadas (tipo incompatible/error): ' + CAST(@skip AS VARCHAR);
PRINT 'Con huerfanos (NO se crea FK, investigar): ' + CAST(@orphan AS VARCHAR);
GO

-- Cobertura final
SELECT
  (SELECT COUNT(*) FROM sys.foreign_keys) AS total_fks,
  (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=0) AS trusted;
GO
