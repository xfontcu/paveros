-- V312: Aplicar CHECK quantity >= 0 + finalizar invariants
--
-- INV-021: 27 columnas tipo quantity sin CHECK >=0. Aplicar en tablas que NO
-- son _History (las temporal_history se documentan automaticamente).

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V312: quantity CHECK + invariants finishing ===';
GO

-- 1. Aplicar CHECK quantity >= 0 a tablas no-History
DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @sql NVARCHAR(MAX), @ck SYSNAME;
DECLARE @applied INT = 0, @skipped INT = 0, @viol_data INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT OBJECT_SCHEMA_NAME(c.object_id), OBJECT_NAME(c.object_id), c.name
    FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0 AND tp.name IN ('int','bigint','smallint','decimal','numeric')
      AND c.name LIKE '%quantity%' AND c.name NOT LIKE '%description%'
      AND t.name NOT LIKE '%[_]History' AND t.temporal_type<>1
      AND NOT EXISTS (SELECT 1 FROM sys.check_constraints cc WHERE cc.parent_object_id=c.object_id AND cc.definition LIKE '%'+c.name+'%>=%0%');

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @col;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @ck = 'CK_' + @tbl + '_' + @col + '_nonneg';
    IF LEN(@ck) > 128 SET @ck = LEFT(@ck, 128);

    -- Check si hay datos violadores (negativos existentes)
    DECLARE @viol INT = 0;
    SET @sql = N'SELECT @v = COUNT(*) FROM ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) + N' WHERE ' + QUOTENAME(@col) + N' < 0';
    BEGIN TRY EXEC sp_executesql @sql, N'@v INT OUTPUT', @v=@viol OUTPUT; END TRY BEGIN CATCH SET @viol=-1; END CATCH

    IF @viol > 0
    BEGIN
        PRINT 'SKIP_DATA ' + @sch+'.'+@tbl+'.'+@col + ' (' + CAST(@viol AS VARCHAR) + ' filas negativas)';
        SET @viol_data = @viol_data + 1;
    END
    ELSE IF @viol = -1
    BEGIN
        PRINT 'SKIP_ERR ' + @sch+'.'+@tbl+'.'+@col;
        SET @skipped = @skipped + 1;
    END
    ELSE
    BEGIN
        SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) +
                   N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(@ck) +
                   N' CHECK (' + QUOTENAME(@col) + N' IS NULL OR ' + QUOTENAME(@col) + N' >= 0)';
        BEGIN TRY
            EXEC sp_executesql @sql;
            SET @applied = @applied + 1;
        END TRY BEGIN CATCH PRINT 'ERR ' + @ck + ': ' + ERROR_MESSAGE(); END CATCH
    END

    FETCH NEXT FROM cur INTO @sch, @tbl, @col;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'CHECK nonneg aplicados: ' + CAST(@applied AS VARCHAR);
PRINT 'Skip datos violadores: ' + CAST(@viol_data AS VARCHAR);
PRINT 'Skip errores: ' + CAST(@skipped AS VARCHAR);
GO

-- 2. Re-ejecutar invariants para confirmar INV-021 ahora pasa
EXEC dbo.sp_check_all_invariants @verbose=1, @persist=1;
GO
