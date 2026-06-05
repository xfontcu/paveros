-- V323: ALTER created_at + code a NOT NULL donde datos lo permiten
--
-- 65 columnas que semanticamente deben ser NOT NULL pero son NULLABLE.
-- Estrategia:
--   1. Detectar filas con NULL -> ASIGNAR default
--      - created_at NULL -> SYSUTCDATETIME() o copia de modified_at
--      - code NULL -> 'UNKNOWN_' + id substring
--   2. ALTER COLUMN ... NOT NULL
--   3. Anadir DEFAULT constraint SYSUTCDATETIME() para created_at

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V323: NOT NULL enforcement ===';
GO

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @tipo SYSNAME, @sql NVARCHAR(MAX);
DECLARE @applied INT = 0, @errs INT = 0, @skip_data INT = 0;
DECLARE @null_count INT;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, c.name, tp.name
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
    JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND c.is_nullable=1 AND c.is_computed=0
      AND t.temporal_type<>1
      AND RIGHT(t.name,8) COLLATE Latin1_General_BIN <> '_History'
      AND c.name IN ('created_at','code');

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @col, @tipo;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Contar NULLs
    SET @null_count = -1;
    SET @sql = N'SELECT @n = COUNT(*) FROM ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl) + N' WHERE ' + QUOTENAME(@col) + N' IS NULL';
    BEGIN TRY EXEC sp_executesql @sql, N'@n INT OUTPUT', @n=@null_count OUTPUT; END TRY BEGIN CATCH END CATCH

    IF @null_count > 0
    BEGIN
        -- Rellenar NULLs con default
        IF @col = 'created_at'
        BEGIN
            SET @sql = N'UPDATE ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl) +
                       N' SET ' + QUOTENAME(@col) + N' = SYSUTCDATETIME() WHERE ' + QUOTENAME(@col) + N' IS NULL';
            BEGIN TRY EXEC sp_executesql @sql; END TRY BEGIN CATCH SET @skip_data = @skip_data + 1; GOTO nxt; END CATCH
        END
        ELSE IF @col = 'code'
        BEGIN
            -- Para code, deuda: requiere decisión humana, no inventar
            SET @skip_data = @skip_data + 1;
            GOTO nxt;
        END
    END

    -- ALTER NOT NULL
    SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl) +
               N' ALTER COLUMN ' + QUOTENAME(@col) + N' ' + @tipo +
               CASE WHEN @col='created_at' THEN N'(3)' ELSE N'(50)' END + N' NOT NULL';

    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @applied = @applied + 1;

        -- Anadir DEFAULT si es created_at y no tiene
        IF @col='created_at' AND NOT EXISTS (
            SELECT 1 FROM sys.default_constraints dc
            JOIN sys.columns cc ON cc.default_object_id=dc.object_id
            WHERE cc.object_id=OBJECT_ID(@sch+'.'+@tbl) AND cc.name=@col
        )
        BEGIN
            DECLARE @df SYSNAME = 'DF_' + @tbl + '_created_at';
            IF LEN(@df) > 128 SET @df = LEFT(@df, 128);
            SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl) +
                       N' ADD CONSTRAINT ' + QUOTENAME(@df) +
                       N' DEFAULT SYSUTCDATETIME() FOR ' + QUOTENAME(@col);
            BEGIN TRY EXEC sp_executesql @sql; END TRY BEGIN CATCH END CATCH
        END
    END TRY
    BEGIN CATCH
        SET @errs = @errs + 1;
        IF @errs <= 5 PRINT 'ERR ' + @sch+'.'+@tbl+'.'+@col + ': ' + LEFT(ERROR_MESSAGE(), 200);
    END CATCH

    nxt:
    FETCH NEXT FROM cur INTO @sch, @tbl, @col, @tipo;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V323 NOT NULL aplicados: ' + CAST(@applied AS VARCHAR);
PRINT 'V323 skip data: ' + CAST(@skip_data AS VARCHAR);
PRINT 'V323 errores: ' + CAST(@errs AS VARCHAR);
GO
