-- V324: Drop objetos huerfanos con dependencias rotas
--
-- 21 SPs/Triggers/Views refieren tablas que NO existen.
-- Mayormente schemas legacy: supply_chain (no existe), refs a tablas viejas.
--
-- Decision por experto: drop si no tienen callers, registrar en log.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V324: Drop orphan objects ===';
GO

IF OBJECT_ID('dbo.dropped_objects_log','U') IS NULL
BEGIN
    CREATE TABLE dbo.dropped_objects_log (
        log_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        schema_name NVARCHAR(128),
        object_name NVARCHAR(128),
        object_type NVARCHAR(50),
        missing_dependency NVARCHAR(256),
        had_callers BIT,
        dropped_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        migration_version NVARCHAR(20)
    );

    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Log de objetos huerfanos dropeados por dependencias rotas. Auditoria.',
        @level0type=N'SCHEMA', @level0name=N'dbo',
        @level1type=N'TABLE', @level1name=N'dropped_objects_log';

    EXEC dbo.sp_document_column 'dbo','dropped_objects_log','log_id', N'PK identity';
    EXEC dbo.sp_document_column 'dbo','dropped_objects_log','schema_name', N'Schema del objeto';
    EXEC dbo.sp_document_column 'dbo','dropped_objects_log','object_name', N'Nombre del objeto';
    EXEC dbo.sp_document_column 'dbo','dropped_objects_log','object_type', N'Tipo (PROCEDURE/VIEW/TRIGGER)';
    EXEC dbo.sp_document_column 'dbo','dropped_objects_log','missing_dependency', N'Dependencia faltante que rompia el objeto';
    EXEC dbo.sp_document_column 'dbo','dropped_objects_log','had_callers', N'1 si tenia callers (preservar) 0 si huerfano';
    EXEC dbo.sp_document_column 'dbo','dropped_objects_log','dropped_at', N'Timestamp drop';
    EXEC dbo.sp_document_column 'dbo','dropped_objects_log','migration_version', N'Migracion que ejecuto el drop';
END
GO

-- Para cada broken: verificar callers + dropear si no
DECLARE @oid INT, @sch SYSNAME, @oname SYSNAME, @otype NVARCHAR(50), @missing NVARCHAR(256);
DECLARE @sql NVARCHAR(MAX), @callers INT;
DECLARE @dropped INT = 0, @kept INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT DISTINCT sed.referencing_id,
        OBJECT_SCHEMA_NAME(sed.referencing_id),
        OBJECT_NAME(sed.referencing_id),
        o.type_desc,
        sed.referenced_schema_name+'.'+sed.referenced_entity_name
    FROM sys.sql_expression_dependencies sed
    JOIN sys.objects o ON o.object_id=sed.referencing_id
    WHERE sed.referenced_id IS NULL AND sed.referenced_schema_name IS NOT NULL
      AND sed.referenced_database_name IS NULL AND o.is_ms_shipped=0;

OPEN cur; FETCH NEXT FROM cur INTO @oid, @sch, @oname, @otype, @missing;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Contar callers
    SELECT @callers = COUNT(*) FROM sys.sql_expression_dependencies WHERE referenced_id=@oid;

    INSERT INTO dbo.dropped_objects_log (schema_name, object_name, object_type, missing_dependency, had_callers, migration_version)
    VALUES (@sch, @oname, @otype, @missing, CASE WHEN @callers > 0 THEN 1 ELSE 0 END, 'V324');

    IF @callers = 0
    BEGIN
        -- Drop
        IF @otype = 'SQL_STORED_PROCEDURE'
            SET @sql = N'DROP PROCEDURE ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@oname);
        ELSE IF @otype = 'VIEW'
            SET @sql = N'DROP VIEW ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@oname);
        ELSE IF @otype = 'SQL_TRIGGER'
            SET @sql = N'DROP TRIGGER ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@oname);
        ELSE
        BEGIN
            FETCH NEXT FROM cur INTO @oid, @sch, @oname, @otype, @missing;
            CONTINUE;
        END

        BEGIN TRY
            EXEC sp_executesql @sql;
            SET @dropped = @dropped + 1;
            PRINT 'DROP ' + @sch+'.'+@oname + ' (refs ' + @missing + ')';
        END TRY
        BEGIN CATCH
            PRINT 'ERR drop ' + @sch+'.'+@oname + ': ' + ERROR_MESSAGE();
        END CATCH
    END
    ELSE
    BEGIN
        SET @kept = @kept + 1;
        PRINT 'KEEP ' + @sch+'.'+@oname + ' (' + CAST(@callers AS VARCHAR) + ' callers)';
    END

    FETCH NEXT FROM cur INTO @oid, @sch, @oname, @otype, @missing;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'V324 dropped: ' + CAST(@dropped AS VARCHAR);
PRINT 'V324 kept (had callers): ' + CAST(@kept AS VARCHAR);
GO
