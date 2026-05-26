-- =============================================================================
-- V490 — Fix INV-TRG-XACT (3 triggers die_components sin XACT_ABORT ON)
-- =============================================================================
-- Director 2026-05-26: cerrar 3 fails residuales categoría operations.
-- Triggers afectados: TR_die_components_mdct_classify, TR_die_components_spare_part_classify,
-- TR_die_components_smart_code. Inyectar SET XACT_ABORT ON tras BEGIN.

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V490 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

DECLARE @trigger_id INT, @name NVARCHAR(128), @def NVARCHAR(MAX), @i INT;
DECLARE @fixed_count INT = 0;

DECLARE trg_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT tr.object_id, tr.name
    FROM sys.triggers tr
    JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
    JOIN sys.tables t ON t.object_id = tr.parent_id
    WHERE tr.is_disabled = 0
      AND tr.parent_class = 1
      AND sm.uses_quoted_identifier = 1
      AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%'
      AND SCHEMA_NAME(t.schema_id) = 'engineering'
      AND OBJECT_NAME(tr.parent_id) = 'die_components';

OPEN trg_cursor;
FETCH NEXT FROM trg_cursor INTO @trigger_id, @name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @def = OBJECT_DEFINITION(@trigger_id);
    SET @i = CHARINDEX('CREATE TRIGGER', @def);
    IF @i = 0 SET @i = CHARINDEX('CREATE   TRIGGER', @def);
    IF @i > 0 SET @def = STUFF(@def, @i, 6, 'ALTER');

    DECLARE @as_pos INT = CHARINDEX(CHAR(10)+'AS', @def);
    IF @as_pos = 0 SET @as_pos = CHARINDEX(CHAR(13)+CHAR(10)+'AS', @def);
    IF @as_pos > 0
    BEGIN
        DECLARE @begin_pos INT = CHARINDEX('BEGIN', @def, @as_pos);
        IF @begin_pos > 0
            SET @def = STUFF(@def, @begin_pos + 5, 0, CHAR(13)+CHAR(10)+'    SET XACT_ABORT ON;');
        ELSE
            SET @def = STUFF(@def, @as_pos + 3, 0, CHAR(13)+CHAR(10)+'SET XACT_ABORT ON;');
    END

    BEGIN TRY
        EXEC sp_executesql @def;
        SET @fixed_count = @fixed_count + 1;
        PRINT '  [V490] Trigger fixed: ' + @name;
    END TRY
    BEGIN CATCH
        PRINT '  [V490] ERROR fixing ' + @name + ': ' + ERROR_MESSAGE();
    END CATCH

    FETCH NEXT FROM trg_cursor INTO @trigger_id, @name;
END
CLOSE trg_cursor;
DEALLOCATE trg_cursor;

PRINT '  [V490] Triggers fixed total: ' + CAST(@fixed_count AS varchar);

DECLARE @remaining INT;
SELECT @remaining = COUNT(*)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
WHERE tr.is_disabled = 0 AND tr.parent_class = 1
  AND sm.uses_quoted_identifier = 1
  AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';
PRINT '  [V490] INV-TRG-XACT remaining violations: ' + CAST(@remaining AS varchar);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('490', 'V490_xact_abort_3_triggers.sql', '9673FAFE9391F505D97B4455847B1B594EE478892B8B83B0EA8C30037B90785C', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V490 COMMIT ════';
GO
