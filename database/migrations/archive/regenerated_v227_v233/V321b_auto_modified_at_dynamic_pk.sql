-- V321b: Auto modified_at en tablas con PK dinamica (no 'id')
--
-- V321 fallo en 51 tablas que usan otra columna PK distinta de 'id'.
-- Aqui usamos la PK real detectada por sys.indexes.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V321b: Auto modified_at PK dinamica ===';
GO

DECLARE @sch SYSNAME, @tbl SYSNAME, @pk SYSNAME, @sql NVARCHAR(MAX), @tname SYSNAME;
DECLARE @applied INT = 0, @errs INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name,
           (SELECT TOP 1 c.name FROM sys.index_columns ic
            JOIN sys.indexes i ON i.object_id=ic.object_id AND i.index_id=ic.index_id
            JOIN sys.columns c ON c.object_id=ic.object_id AND c.column_id=ic.column_id
            WHERE i.object_id=t.object_id AND i.is_primary_key=1 AND ic.key_ordinal=1) AS pk_col
    FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id
    WHERE t.is_ms_shipped=0
      AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name='modified_at')
      AND NOT EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name='id')
      AND t.temporal_type = 0
      AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History'
      AND NOT EXISTS (
          SELECT 1 FROM sys.triggers tr JOIN sys.sql_modules sm ON sm.object_id=tr.object_id
          WHERE tr.parent_id=t.object_id AND sm.definition LIKE '%modified_at%' AND sm.definition LIKE '%SYSDATETIME%'
      );

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @pk;
WHILE @@FETCH_STATUS=0
BEGIN
    IF @pk IS NULL
    BEGIN
        -- Tabla sin PK - saltar
        FETCH NEXT FROM cur INTO @sch, @tbl, @pk;
        CONTINUE;
    END

    SET @tname = 'TR_' + @tbl + '_modified_at';
    IF LEN(@tname) > 128 SET @tname = LEFT(@tname, 128);

    IF EXISTS (SELECT 1 FROM sys.objects WHERE name=@tname AND schema_id=SCHEMA_ID(@sch))
    BEGIN
        FETCH NEXT FROM cur INTO @sch, @tbl, @pk;
        CONTINUE;
    END

    SET @sql = N'CREATE TRIGGER ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@tname) +
               N' ON ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl) +
               N' AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl) + N' t
        INNER JOIN inserted i ON i.' + QUOTENAME(@pk) + N' = t.' + QUOTENAME(@pk) + N';
    END
END';

    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @applied = @applied + 1;

        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description',
            @value=N'V321b: actualiza modified_at automaticamente en UPDATE.',
            @level0type=N'SCHEMA', @level0name=@sch,
            @level1type=N'TABLE', @level1name=@tbl,
            @level2type=N'TRIGGER', @level2name=@tname;
    END TRY
    BEGIN CATCH
        SET @errs = @errs + 1;
        IF @errs <= 3 PRINT 'ERR ' + @sch+'.'+@tbl + ' pk=' + @pk + ': ' + LEFT(ERROR_MESSAGE(), 150);
    END CATCH

    FETCH NEXT FROM cur INTO @sch, @tbl, @pk;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V321b triggers aplicados: ' + CAST(@applied AS VARCHAR);
PRINT 'V321b errores: ' + CAST(@errs AS VARCHAR);
GO
