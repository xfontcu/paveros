-- V263c: DROP+ADD column strategy para company_id INT→UUID
-- Estrategia: dropear la columna entera y recrearla como UUID NULL
-- Los datos INT se pierden (no son mapeables a UUID anyway)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V263c: DROP+ADD company_id ===';
PRINT 'BD: ' + DB_NAME();
GO

DECLARE @schema NVARCHAR(128), @table NVARCHAR(128);
DECLARE @sql NVARCHAR(MAX);
DECLARE @count INT = 0, @ok INT = 0, @err INT = 0;
DECLARE @full_name NVARCHAR(257);

DECLARE cur_tables CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    JOIN sys.types tp ON c.user_type_id = tp.user_type_id
    WHERE c.name = 'company_id'
      AND tp.name IN ('int','tinyint','smallint','bigint')
      AND s.name NOT IN ('sys','INFORMATION_SCHEMA');

OPEN cur_tables;
FETCH NEXT FROM cur_tables INTO @schema, @table;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @count = @count + 1;
    SET @full_name = QUOTENAME(@schema) + N'.' + QUOTENAME(@table);

    BEGIN TRY
        -- 1. Drop ALL constraints (FKs, defaults, checks) sobre company_id
        DECLARE @drop_all NVARCHAR(MAX) = N'';

        -- FKs
        SELECT @drop_all += N'ALTER TABLE ' + @full_name + N' DROP CONSTRAINT ' + QUOTENAME(fk.name) + N';' + CHAR(10)
        FROM sys.foreign_keys fk
        JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
        JOIN sys.columns c ON c.object_id = fkc.parent_object_id AND c.column_id = fkc.parent_column_id
        WHERE fkc.parent_object_id = OBJECT_ID(@schema + '.' + @table)
          AND c.name = 'company_id';

        -- Defaults
        SELECT @drop_all += N'ALTER TABLE ' + @full_name + N' DROP CONSTRAINT ' + QUOTENAME(d.name) + N';' + CHAR(10)
        FROM sys.default_constraints d
        JOIN sys.columns c ON c.default_object_id = d.object_id
        WHERE c.object_id = OBJECT_ID(@schema + '.' + @table)
          AND c.name = 'company_id';

        -- CHECK constraints que referencian company_id
        SELECT @drop_all += N'ALTER TABLE ' + @full_name + N' DROP CONSTRAINT ' + QUOTENAME(cc.name) + N';' + CHAR(10)
        FROM sys.check_constraints cc
        WHERE cc.parent_object_id = OBJECT_ID(@schema + '.' + @table)
          AND (cc.definition LIKE N'%[[]company_id[]]%' OR cc.definition LIKE N'%company_id%');

        -- Indices que incluyen company_id
        SELECT @drop_all += N'DROP INDEX ' + QUOTENAME(i.name) + N' ON ' + @full_name + N';' + CHAR(10)
        FROM sys.indexes i
        JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
        JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
        WHERE i.object_id = OBJECT_ID(@schema + '.' + @table)
          AND c.name = 'company_id'
          AND i.is_primary_key = 0
          AND i.is_unique_constraint = 0;

        IF LEN(@drop_all) > 0 EXEC sp_executesql @drop_all;

        -- 2. DROP COLUMN
        SET @sql = N'ALTER TABLE ' + @full_name + N' DROP COLUMN company_id';
        EXEC sp_executesql @sql;

        -- 3. ADD COLUMN como UNIQUEIDENTIFIER NULL
        SET @sql = N'ALTER TABLE ' + @full_name + N' ADD company_id UNIQUEIDENTIFIER NULL';
        EXEC sp_executesql @sql;

        SET @ok = @ok + 1;
        IF @count % 25 = 0 PRINT '  Progreso: ' + CAST(@ok AS VARCHAR) + '/' + CAST(@count AS VARCHAR);
    END TRY
    BEGIN CATCH
        SET @err = @err + 1;
        PRINT '[ERR] ' + @full_name + ': ' + LEFT(ERROR_MESSAGE(), 150);
    END CATCH;

    FETCH NEXT FROM cur_tables INTO @schema, @table;
END
CLOSE cur_tables;
DEALLOCATE cur_tables;

PRINT '';
PRINT 'TOTAL: ' + CAST(@count AS VARCHAR) + ' | OK: ' + CAST(@ok AS VARCHAR) + ' | ERR: ' + CAST(@err AS VARCHAR);
GO

SELECT 'company_id_int_remaining' AS metric, COUNT(*) AS valor
FROM sys.columns c
JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.name = 'company_id' AND t.name IN ('int','tinyint','smallint','bigint');
GO
