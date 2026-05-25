-- V264: Re-trust 7 CHECK constraints not-trusted en PaverBD productiva
-- Razón: garantizar que el optimizador puede usar los CHECKs para query plan optimization
-- y que se aplican consistentemente a inserts/updates futuros.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V264: Re-trust CHECK constraints ===';
PRINT 'BD: ' + DB_NAME();
GO

DECLARE @cnt_before INT = (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted = 1);
PRINT 'CHECKs not-trusted antes: ' + CAST(@cnt_before AS VARCHAR);

DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'BEGIN TRY ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(parent_object_id)) + N'.'
            + QUOTENAME(OBJECT_NAME(parent_object_id))
            + N' WITH CHECK CHECK CONSTRAINT ' + QUOTENAME(name) + N';'
            + N' PRINT ''OK ' + name + N''';'
            + N' END TRY BEGIN CATCH PRINT ''ERR ' + name + N': '' + ERROR_MESSAGE(); END CATCH;' + CHAR(10)
FROM sys.check_constraints WHERE is_not_trusted = 1;

EXEC sp_executesql @sql;

DECLARE @cnt_after INT = (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted = 1);
PRINT 'CHECKs not-trusted despues: ' + CAST(@cnt_after AS VARCHAR);
GO

PRINT '=== V264 COMPLETADA ===';
GO
