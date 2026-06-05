-- V322: Crear indices de soporte para 641 FKs sin indice
--
-- FK sin indice de soporte causa table scan en:
--   - CASCADE DELETE / UPDATE
--   - Queries JOIN sobre la FK
--   - Validacion de integridad en DML
--
-- Estrategia (NO PARCHE):
--   - IDX_<table>_<col>_fk nombre estandar
--   - Solo columnas FK simples (no compuestas - mas complejo)
--   - Skip si ya existe indice cubriendo la columna en posicion 1
--   - Skip tablas con > 5M filas (rebuild caro - planificar manualmente)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V322: FK supporting indexes ===';
GO

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @fk_name SYSNAME, @sql NVARCHAR(MAX), @idx_name SYSNAME;
DECLARE @applied INT = 0, @skip_big INT = 0, @errs INT = 0;
DECLARE @rows BIGINT;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT DISTINCT
        OBJECT_SCHEMA_NAME(fk.parent_object_id),
        OBJECT_NAME(fk.parent_object_id),
        c.name,
        fk.name
    FROM sys.foreign_keys fk
    JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id=fk.object_id
    JOIN sys.columns c ON c.object_id=fk.parent_object_id AND c.column_id=fkc.parent_column_id
    JOIN sys.tables t ON t.object_id=fk.parent_object_id
    WHERE t.is_ms_shipped=0
      AND NOT EXISTS (
          SELECT 1 FROM sys.index_columns ic
          JOIN sys.indexes i ON i.object_id=ic.object_id AND i.index_id=ic.index_id
          WHERE ic.object_id=fk.parent_object_id AND ic.column_id=fkc.parent_column_id
            AND ic.key_ordinal=1 AND i.is_disabled=0
      )
      -- Solo FK de columna simple (no compuestas)
      AND (SELECT COUNT(*) FROM sys.foreign_key_columns fkc2 WHERE fkc2.constraint_object_id=fk.object_id) = 1;

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @col, @fk_name;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Verificar tamaño tabla
    SELECT @rows = SUM(p.rows) FROM sys.partitions p WHERE p.object_id=OBJECT_ID(@sch+'.'+@tbl) AND p.index_id IN (0,1);

    IF @rows IS NULL SET @rows = 0;
    IF @rows > 5000000
    BEGIN
        SET @skip_big = @skip_big + 1;
        FETCH NEXT FROM cur INTO @sch, @tbl, @col, @fk_name;
        CONTINUE;
    END

    SET @idx_name = 'IX_' + @tbl + '_' + @col + '_fk';
    IF LEN(@idx_name) > 128 SET @idx_name = LEFT(@idx_name, 128);

    -- Skip si ya existe un indice con ese nombre
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE name=@idx_name AND object_id=OBJECT_ID(@sch+'.'+@tbl))
    BEGIN
        FETCH NEXT FROM cur INTO @sch, @tbl, @col, @fk_name;
        CONTINUE;
    END

    SET @sql = N'CREATE NONCLUSTERED INDEX ' + QUOTENAME(@idx_name) +
               N' ON ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) +
               N' (' + QUOTENAME(@col) + N')';

    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @applied = @applied + 1;
    END TRY
    BEGIN CATCH
        SET @errs = @errs + 1;
        IF @errs <= 5 PRINT 'ERR ' + @sch+'.'+@tbl+'.'+@col + ': ' + LEFT(ERROR_MESSAGE(), 200);
    END CATCH

    FETCH NEXT FROM cur INTO @sch, @tbl, @col, @fk_name;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'V322 indices creados: ' + CAST(@applied AS VARCHAR);
PRINT 'V322 skip tablas grandes (>5M): ' + CAST(@skip_big AS VARCHAR);
PRINT 'V322 errores: ' + CAST(@errs AS VARCHAR);
GO

-- Verificar reduccion
WITH fk_cols AS (
    SELECT fk.parent_object_id AS pid, fkc.parent_column_id AS cid
    FROM sys.foreign_keys fk
    JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id=fk.object_id
)
SELECT 'FKs_sin_idx_residual' AS m, COUNT(*) AS v FROM fk_cols fc
WHERE NOT EXISTS (
    SELECT 1 FROM sys.index_columns ic JOIN sys.indexes i ON i.object_id=ic.object_id AND i.index_id=ic.index_id
    WHERE ic.object_id=fc.pid AND ic.column_id=fc.cid AND ic.key_ordinal=1 AND i.is_disabled=0
);
GO
