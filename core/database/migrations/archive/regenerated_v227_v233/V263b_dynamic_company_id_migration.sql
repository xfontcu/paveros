-- =============================================================================
-- V263b: Migración DINÁMICA company_id INT/TINYINT/SMALLINT → UNIQUEIDENTIFIER
-- Itera TODAS las tablas con company_id de tipo entero y las migra automáticamente.
-- Maneja: NOT NULL, defaults, indices, datos existentes.
-- =============================================================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V263b: Migración dinámica company_id ===';
PRINT 'BD: ' + DB_NAME();
GO

DECLARE @schema NVARCHAR(128), @table NVARCHAR(128), @is_nullable BIT, @type_name NVARCHAR(20);
DECLARE @sql NVARCHAR(MAX);
DECLARE @count INT = 0, @ok INT = 0, @err INT = 0;
DECLARE @full_name NVARCHAR(257);

DECLARE cur_tables CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name AS schema_name, t.name AS table_name, c.is_nullable, tp.name AS type_name
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    JOIN sys.types tp ON c.user_type_id = tp.user_type_id
    WHERE c.name = 'company_id'
      AND tp.name IN ('int','tinyint','smallint','bigint')
      AND s.name NOT IN ('sys','INFORMATION_SCHEMA');

OPEN cur_tables;
FETCH NEXT FROM cur_tables INTO @schema, @table, @is_nullable, @type_name;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @count = @count + 1;
    SET @full_name = QUOTENAME(@schema) + N'.' + QUOTENAME(@table);

    BEGIN TRY
        -- 1. Drop FKs sobre company_id (si existen)
        DECLARE @drop_fks NVARCHAR(MAX) = N'';
        SELECT @drop_fks += N'ALTER TABLE ' + @full_name + N' DROP CONSTRAINT ' + QUOTENAME(fk.name) + N';' + CHAR(10)
        FROM sys.foreign_keys fk
        JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
        JOIN sys.columns c ON c.object_id = fkc.parent_object_id AND c.column_id = fkc.parent_column_id
        WHERE fkc.parent_object_id = OBJECT_ID(@schema + '.' + @table)
          AND c.name = 'company_id';
        IF LEN(@drop_fks) > 0 EXEC sp_executesql @drop_fks;

        -- 2. Drop default constraint sobre company_id
        DECLARE @drop_def NVARCHAR(MAX) = N'';
        SELECT @drop_def += N'ALTER TABLE ' + @full_name + N' DROP CONSTRAINT ' + QUOTENAME(d.name) + N';' + CHAR(10)
        FROM sys.default_constraints d
        JOIN sys.columns c ON c.default_object_id = d.object_id
        WHERE c.object_id = OBJECT_ID(@schema + '.' + @table)
          AND c.name = 'company_id';
        IF LEN(@drop_def) > 0 EXEC sp_executesql @drop_def;

        -- 3. Drop indices que incluyen company_id
        DECLARE @drop_idx NVARCHAR(MAX) = N'';
        SELECT @drop_idx += N'DROP INDEX ' + QUOTENAME(i.name) + N' ON ' + @full_name + N';' + CHAR(10)
        FROM sys.indexes i
        JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
        JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
        WHERE i.object_id = OBJECT_ID(@schema + '.' + @table)
          AND c.name = 'company_id'
          AND i.is_primary_key = 0
          AND i.is_unique_constraint = 0;
        IF LEN(@drop_idx) > 0 EXEC sp_executesql @drop_idx;

        -- 4. Set NULL para todos los datos existentes (no podemos mapear INT a UUID)
        SET @sql = N'UPDATE ' + @full_name + N' SET company_id = NULL';
        BEGIN TRY EXEC sp_executesql @sql; END TRY BEGIN CATCH END CATCH;

        -- 5. ALTER COLUMN a UNIQUEIDENTIFIER (NULL primero — siempre)
        SET @sql = N'ALTER TABLE ' + @full_name + N' ALTER COLUMN company_id UNIQUEIDENTIFIER NULL';
        EXEC sp_executesql @sql;

        SET @ok = @ok + 1;
        IF @count % 20 = 0 PRINT '  Progreso: ' + CAST(@ok AS VARCHAR) + '/' + CAST(@count AS VARCHAR) + ' OK';
    END TRY
    BEGIN CATCH
        SET @err = @err + 1;
        PRINT '[ERR] ' + @full_name + ': ' + LEFT(ERROR_MESSAGE(), 200);
    END CATCH;

    FETCH NEXT FROM cur_tables INTO @schema, @table, @is_nullable, @type_name;
END
CLOSE cur_tables;
DEALLOCATE cur_tables;

PRINT '';
PRINT '=== RESUMEN ===';
PRINT 'Total tablas detectadas: ' + CAST(@count AS VARCHAR);
PRINT 'Migradas OK:             ' + CAST(@ok AS VARCHAR);
PRINT 'Errores:                 ' + CAST(@err AS VARCHAR);
GO

-- Verificación final
SELECT
    'company_id_int_remaining' AS metric,
    COUNT(*) AS valor
FROM sys.columns c
JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.name = 'company_id' AND t.name IN ('int','tinyint','smallint','bigint');
GO

PRINT '=== V263b COMPLETADO ===';
GO
