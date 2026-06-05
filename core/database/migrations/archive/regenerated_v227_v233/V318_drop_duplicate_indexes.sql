-- V318: Eliminar indices duplicados (mismas key columns)
--
-- 20 sets de indices duplicados detectados. Estrategia:
--   - Conservar el indice con nombre mas "canonico" (UQ_*, IX_*, idx_*, etc.)
--   - Si hay UNIQUE constraint, conservar el UNIQUE
--   - DROP el resto
--
-- Sin parche: log de DROPs en dropped_indexes_log para auditoria/rollback.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V318: Drop duplicate indexes ===';
GO

IF OBJECT_ID('dbo.dropped_indexes_log','U') IS NULL
BEGIN
    CREATE TABLE dbo.dropped_indexes_log (
        log_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        schema_name NVARCHAR(128),
        table_name NVARCHAR(128),
        index_name NVARCHAR(128),
        key_columns NVARCHAR(MAX),
        kept_index NVARCHAR(128),
        was_unique BIT,
        dropped_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        migration_version NVARCHAR(20)
    );

    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Log de indices dropeados (duplicados, no usados). Para auditoria.',
        @level0type=N'SCHEMA', @level0name=N'dbo',
        @level1type=N'TABLE', @level1name=N'dropped_indexes_log';

    EXEC dbo.sp_document_column 'dbo','dropped_indexes_log','log_id', N'PK identity';
    EXEC dbo.sp_document_column 'dbo','dropped_indexes_log','schema_name', N'Schema';
    EXEC dbo.sp_document_column 'dbo','dropped_indexes_log','table_name', N'Tabla';
    EXEC dbo.sp_document_column 'dbo','dropped_indexes_log','index_name', N'Nombre del indice dropeado';
    EXEC dbo.sp_document_column 'dbo','dropped_indexes_log','key_columns', N'Columnas clave';
    EXEC dbo.sp_document_column 'dbo','dropped_indexes_log','kept_index', N'Indice equivalente conservado';
    EXEC dbo.sp_document_column 'dbo','dropped_indexes_log','was_unique', N'1 si el indice dropeado era UNIQUE';
    EXEC dbo.sp_document_column 'dbo','dropped_indexes_log','dropped_at', N'Timestamp drop';
    EXEC dbo.sp_document_column 'dbo','dropped_indexes_log','migration_version', N'Migracion que ejecuto el drop';
END
GO

-- Detectar duplicados + decidir cual mantener
IF OBJECT_ID('tempdb..#dup_idx') IS NOT NULL DROP TABLE #dup_idx;
WITH idx_cols AS (
    SELECT i.object_id, i.index_id, i.name AS idx_name, i.is_unique, i.is_unique_constraint, i.is_primary_key,
        STUFF((SELECT ',' + c.name FROM sys.index_columns ic2 JOIN sys.columns c ON c.object_id=ic2.object_id AND c.column_id=ic2.column_id
                WHERE ic2.object_id=i.object_id AND ic2.index_id=i.index_id AND ic2.is_included_column=0 ORDER BY ic2.key_ordinal FOR XML PATH('')), 1, 1, '') AS key_cols
    FROM sys.indexes i WHERE i.index_id > 1 AND i.is_disabled=0 AND i.is_hypothetical=0 AND i.is_primary_key=0
)
SELECT ic.object_id, ic.idx_name, ic.is_unique, ic.is_unique_constraint, ic.key_cols
INTO #dup_idx
FROM idx_cols ic
WHERE EXISTS (
    SELECT 1 FROM idx_cols x
    WHERE x.object_id=ic.object_id AND x.key_cols=ic.key_cols AND x.idx_name<>ic.idx_name
);

-- Para cada grupo, marcar el "keeper" (prioridad: UQ > PK > orden alfabetico)
IF OBJECT_ID('tempdb..#to_drop') IS NOT NULL DROP TABLE #to_drop;
WITH ranked AS (
    SELECT object_id, idx_name, is_unique, key_cols,
        ROW_NUMBER() OVER (PARTITION BY object_id, key_cols ORDER BY
            CASE WHEN is_unique_constraint=1 THEN 0 WHEN is_unique=1 THEN 1 ELSE 2 END,
            CASE WHEN idx_name LIKE 'UQ[_]%' THEN 0 WHEN idx_name LIKE 'UK[_]%' THEN 1 WHEN idx_name LIKE 'IX[_]%' THEN 2 ELSE 3 END,
            idx_name
        ) AS rn
    FROM #dup_idx
)
SELECT
    OBJECT_SCHEMA_NAME(r.object_id) AS sch,
    OBJECT_NAME(r.object_id) AS tbl,
    r.idx_name AS to_drop,
    r.is_unique,
    r.key_cols,
    (SELECT TOP 1 r2.idx_name FROM ranked r2 WHERE r2.object_id=r.object_id AND r2.key_cols=r.key_cols AND r2.rn=1) AS keep
INTO #to_drop
FROM ranked r WHERE r.rn > 1;

DECLARE @ntodrop INT; SELECT @ntodrop = COUNT(*) FROM #to_drop;
PRINT 'Indices a dropear: ' + CAST(@ntodrop AS VARCHAR);

-- DROP iterativo
DECLARE @sch SYSNAME, @tbl SYSNAME, @idx SYSNAME, @keep SYSNAME, @uq BIT, @keys NVARCHAR(MAX), @sql NVARCHAR(MAX);
DECLARE @dropped INT = 0, @errs INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, to_drop, keep, is_unique, key_cols FROM #to_drop;
OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @idx, @keep, @uq, @keys;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Si el indice dropeado es UNIQUE y el keeper NO lo es, NO dropear
    DECLARE @keep_uq BIT;
    SELECT @keep_uq = is_unique FROM sys.indexes WHERE object_id=OBJECT_ID(@sch+'.'+@tbl) AND name=@keep;

    IF @uq = 1 AND @keep_uq = 0
    BEGIN
        PRINT 'SKIP ' + @sch+'.'+@tbl+'.'+@idx + ' (UNIQUE, keeper no es UNIQUE)';
        FETCH NEXT FROM cur INTO @sch, @tbl, @idx, @keep, @uq, @keys;
        CONTINUE;
    END

    -- Detectar si es UNIQUE constraint (en vez de UNIQUE index)
    DECLARE @is_constraint BIT = 0;
    SELECT @is_constraint = is_unique_constraint FROM sys.indexes WHERE object_id=OBJECT_ID(@sch+'.'+@tbl) AND name=@idx;

    INSERT INTO dbo.dropped_indexes_log (schema_name, table_name, index_name, key_columns, kept_index, was_unique, migration_version)
    VALUES (@sch, @tbl, @idx, @keys, @keep, @uq, 'V318');

    IF @is_constraint = 1
        SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) + N' DROP CONSTRAINT ' + QUOTENAME(@idx);
    ELSE
        SET @sql = N'DROP INDEX ' + QUOTENAME(@idx) + N' ON ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl);

    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @dropped = @dropped + 1;
    END TRY
    BEGIN CATCH
        PRINT 'ERR ' + @idx + ': ' + ERROR_MESSAGE();
        SET @errs = @errs + 1;
        DELETE FROM dbo.dropped_indexes_log WHERE schema_name=@sch AND table_name=@tbl AND index_name=@idx AND migration_version='V318';
    END CATCH

    FETCH NEXT FROM cur INTO @sch, @tbl, @idx, @keep, @uq, @keys;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'V318 indices dropeados: ' + CAST(@dropped AS VARCHAR);
PRINT 'V318 errores: ' + CAST(@errs AS VARCHAR);
GO
