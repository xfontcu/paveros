-- V297: Auto-discover CHECK constraints en columnas status/type/severity
--
-- 88 columnas tipo varchar/nvarchar (status, type, severity, priority) sin CHECK
-- constraint. Estrategia: auto-discover valores validos a partir de datos
-- existentes + aplicar CHECK constraint.
--
-- Reglas (NO PARCHE):
--   - Solo aplicar si <=10 valores distintos no-NULL (sino es free-text legit)
--   - Skip si la tabla esta vacia (no podemos inferir)
--   - CHECK with constraint name CK_<table>_<column>_valid_values

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V297: Auto-discover CHECK constraints ===';
GO

-- Tabla temporal con candidatos
IF OBJECT_ID('tempdb..#chk_candidates') IS NOT NULL DROP TABLE #chk_candidates;
CREATE TABLE #chk_candidates (sch SYSNAME, tbl SYSNAME, col SYSNAME, n_distinct INT, vals NVARCHAR(MAX));

DECLARE @s SYSNAME, @t SYSNAME, @c SYSNAME, @sql NVARCHAR(MAX), @vals NVARCHAR(MAX), @n INT;
DECLARE @applied INT = 0, @skip_freetext INT = 0, @skip_empty INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, c.name
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND tp.name IN ('varchar','nvarchar')
      AND (c.name LIKE '%status' OR c.name LIKE '%[_]type' OR c.name='severity' OR c.name='priority')
      AND t.name NOT LIKE '%[_]History' AND t.temporal_type<>1
      AND NOT EXISTS (SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id AND cc.definition LIKE '%['+c.name+']%');

OPEN cur; FETCH NEXT FROM cur INTO @s, @t, @c;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @n = NULL; SET @vals = NULL;

    -- Contar distintos
    SET @sql = N'SELECT @cnt = COUNT(DISTINCT ' + QUOTENAME(@c) + N') FROM ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) + N' WHERE ' + QUOTENAME(@c) + N' IS NOT NULL';
    BEGIN TRY EXEC sp_executesql @sql, N'@cnt INT OUTPUT', @cnt=@n OUTPUT; END TRY BEGIN CATCH SET @n=-1; END CATCH

    IF @n IS NULL OR @n = 0
    BEGIN
        SET @skip_empty = @skip_empty + 1;
        GOTO nxt;
    END

    IF @n > 10
    BEGIN
        -- Mucha variedad - probablemente free-text legit
        SET @skip_freetext = @skip_freetext + 1;
        GOTO nxt;
    END

    -- Construir lista de valores
    DECLARE @t_vals TABLE (v NVARCHAR(255));
    DELETE FROM @t_vals;
    SET @sql = N'SELECT DISTINCT ' + QUOTENAME(@c) + N' FROM ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) + N' WHERE ' + QUOTENAME(@c) + N' IS NOT NULL';
    INSERT INTO @t_vals (v) EXEC sp_executesql @sql;

    SET @vals = N'';
    SELECT @vals = @vals + N'''' + REPLACE(v, '''','''''') + N''',' FROM @t_vals;
    IF LEN(@vals) > 0 SET @vals = LEFT(@vals, LEN(@vals)-1);

    -- Aplicar CHECK
    DECLARE @ck SYSNAME = 'CK_' + @t + '_' + @c + '_valid';
    IF LEN(@ck) > 128 SET @ck = LEFT(@ck, 128);

    SET @sql = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) +
               N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(@ck) +
               N' CHECK (' + QUOTENAME(@c) + N' IS NULL OR ' + QUOTENAME(@c) + N' IN (' + @vals + N'))';

    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @applied = @applied + 1;
    END TRY
    BEGIN CATCH
        PRINT 'ERR ' + @s+'.'+@t+'.'+@c + ': ' + ERROR_MESSAGE();
    END CATCH

    nxt:
    FETCH NEXT FROM cur INTO @s, @t, @c;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'CHECK aplicados: ' + CAST(@applied AS VARCHAR);
PRINT 'Skip free-text (>10 vals): ' + CAST(@skip_freetext AS VARCHAR);
PRINT 'Skip vacios (0 vals): ' + CAST(@skip_empty AS VARCHAR);

DECLARE @total INT; SELECT @total = COUNT(*) FROM sys.check_constraints;
PRINT 'Total CHECK constraints en BD: ' + CAST(@total AS VARCHAR);
GO
