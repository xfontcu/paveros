-- V321: Auto-update modified_at via triggers en 579 tablas
--
-- 611 tablas tienen columna modified_at pero solo 32 tienen trigger que la
-- actualice. Resto: frontend tiene que setear explicitamente (frágil).
--
-- Solucion: trigger AFTER UPDATE genérico TR_<table>_modified_at en cada tabla.
-- Usa UPDATE() para evitar bucle infinito si solo cambia modified_at.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V321: Auto modified_at triggers ===';
GO

DECLARE @sch SYSNAME, @tbl SYSNAME, @sql NVARCHAR(MAX), @tname SYSNAME;
DECLARE @applied INT = 0, @errs INT = 0, @skip INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name
    FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id
    WHERE t.is_ms_shipped=0
      AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name='modified_at')
      AND t.temporal_type = 0
      AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History'
      AND NOT EXISTS (
          SELECT 1 FROM sys.triggers tr JOIN sys.sql_modules sm ON sm.object_id=tr.object_id
          WHERE tr.parent_id=t.object_id AND sm.definition LIKE '%modified_at%' AND sm.definition LIKE '%SYSDATETIME%'
      );

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @tname = 'TR_' + @tbl + '_modified_at';
    IF LEN(@tname) > 128 SET @tname = LEFT(@tname, 128);

    -- Skip si trigger ya existe (race protection)
    IF EXISTS (SELECT 1 FROM sys.objects WHERE name=@tname AND schema_id=SCHEMA_ID(@sch))
    BEGIN
        SET @skip = @skip + 1;
        FETCH NEXT FROM cur INTO @sch, @tbl;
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
        INNER JOIN inserted i ON i.id = t.id;
    END
END';

    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @applied = @applied + 1;

        -- Documentar
        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description',
            @value=N'V321: actualiza modified_at automaticamente en UPDATE (excepto cuando UPDATE incluye modified_at).',
            @level0type=N'SCHEMA', @level0name=@sch,
            @level1type=N'TABLE', @level1name=@tbl,
            @level2type=N'TRIGGER', @level2name=@tname;
    END TRY
    BEGIN CATCH
        SET @errs = @errs + 1;
        IF @errs <= 5
            PRINT 'ERR ' + @sch+'.'+@tbl + ': ' + LEFT(ERROR_MESSAGE(), 200);
    END CATCH

    FETCH NEXT FROM cur INTO @sch, @tbl;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'V321 triggers aplicados: ' + CAST(@applied AS VARCHAR);
PRINT 'V321 skipped (existian): ' + CAST(@skip AS VARCHAR);
PRINT 'V321 errores: ' + CAST(@errs AS VARCHAR);
GO
