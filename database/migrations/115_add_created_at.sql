/*
  Migration 115: Add created_at to Tables Missing It (I-02)

  110 tables missing created_at (excluding History tables).
  Adding DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME() to all of them.
*/

SET NOCOUNT ON;

PRINT '=== Migration 115: Add created_at to Missing Tables ===';
PRINT 'Started at: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);

DECLARE @sql NVARCHAR(MAX) = '';
DECLARE @tabla NVARCHAR(256);
DECLARE @count INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
SELECT TABLE_SCHEMA + '.' + TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES t
WHERE TABLE_TYPE = 'BASE TABLE'
  AND TABLE_NAME NOT LIKE '%History%'
  AND NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS c
    WHERE c.TABLE_SCHEMA = t.TABLE_SCHEMA AND c.TABLE_NAME = t.TABLE_NAME
    AND c.COLUMN_NAME = 'created_at'
  )
ORDER BY TABLE_SCHEMA, TABLE_NAME;

OPEN cur;
FETCH NEXT FROM cur INTO @tabla;

WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        SET @sql = 'ALTER TABLE ' + @tabla + ' ADD created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()';
        EXEC sp_executesql @sql;
        SET @count = @count + 1;
        PRINT '  + ' + @tabla + '.created_at -> OK';
    END TRY
    BEGIN CATCH
        PRINT '  ! ' + @tabla + ' SKIP: ' + ERROR_MESSAGE();
    END CATCH;

    FETCH NEXT FROM cur INTO @tabla;
END;

CLOSE cur;
DEALLOCATE cur;

PRINT '';
PRINT 'Tables updated: ' + CAST(@count AS VARCHAR);
PRINT '=== Migration 115 COMPLETE ===';
PRINT 'Finished at: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);
GO
