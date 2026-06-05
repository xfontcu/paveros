-- ============================================================================
-- V541 — Auditoría dinámica SCHEMABINDING en 62 vistas engineering+quality
-- ============================================================================
-- Bug 7 Sonnet BD inventario: 325 vistas sin SCHEMABINDING. Las críticas
-- son 33 engineering + 29 quality (operativas, producción).
--
-- Estrategia: dynamic SQL itera cada vista, intenta ALTER añadiendo
-- WITH SCHEMABINDING tras la primera línea CREATE/ALTER VIEW.
-- Las que fallan (por SELECT *, cross-schema, función no-schemabound) se
-- documentan en log audit; las que pasan quedan blindadas.
--
-- Solo Aditivo: ALTER VIEW (modifica, no DROP).
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

DECLARE @schema SYSNAME, @view SYSNAME, @def NVARCHAR(MAX), @new_def NVARCHAR(MAX);
DECLARE @success INT = 0, @fail INT = 0, @already INT = 0;
DECLARE @fail_log TABLE (schema_name SYSNAME, view_name SYSNAME, reason NVARCHAR(MAX));

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, v.name
    FROM sys.views v
    JOIN sys.schemas s ON s.schema_id = v.schema_id
    LEFT JOIN sys.sql_modules m ON m.object_id = v.object_id
    WHERE (m.is_schema_bound = 0 OR m.is_schema_bound IS NULL)
      AND s.name IN ('engineering', 'quality')
    ORDER BY s.name, v.name;

OPEN c;
FETCH NEXT FROM c INTO @schema, @view;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @def = OBJECT_DEFINITION(OBJECT_ID(@schema + '.' + @view));

    IF @def IS NULL OR @def NOT LIKE '%CREATE%VIEW%'
    BEGIN
        INSERT INTO @fail_log VALUES (@schema, @view, 'OBJECT_DEFINITION NULL o no es vista');
        SET @fail = @fail + 1;
        GOTO next_view;
    END

    -- Skip si ya tiene SCHEMABINDING (defensa extra)
    IF @def LIKE '%SCHEMABINDING%'
    BEGIN
        SET @already = @already + 1;
        GOTO next_view;
    END

    -- Skip si tiene SELECT * (no permite SCHEMABINDING)
    IF @def LIKE '%SELECT *%' OR @def LIKE '%SELECT %*%FROM%'
    BEGIN
        INSERT INTO @fail_log VALUES (@schema, @view, 'SELECT * detectado (SCHEMABINDING incompatible)');
        SET @fail = @fail + 1;
        GOTO next_view;
    END

    -- Convertir CREATE → ALTER y añadir WITH SCHEMABINDING
    SET @new_def = REPLACE(@def, 'CREATE   VIEW', 'ALTER VIEW');
    SET @new_def = REPLACE(@new_def, 'CREATE  VIEW',  'ALTER VIEW');
    SET @new_def = REPLACE(@new_def, 'CREATE VIEW',   'ALTER VIEW');
    SET @new_def = REPLACE(@new_def, 'CREATE OR ALTER VIEW', 'ALTER VIEW');

    -- Insertar WITH SCHEMABINDING tras el nombre de la vista, antes de AS
    -- Patrón frecuente: ALTER VIEW schema.viewname AS SELECT ...
    -- Conversión:        ALTER VIEW schema.viewname WITH SCHEMABINDING AS SELECT ...
    DECLARE @as_pos INT = CHARINDEX(CHAR(10) + 'AS' + CHAR(10), @new_def);
    IF @as_pos = 0 SET @as_pos = CHARINDEX(' AS ', @new_def);
    IF @as_pos = 0 SET @as_pos = CHARINDEX(' AS' + CHAR(13), @new_def);
    IF @as_pos = 0 SET @as_pos = CHARINDEX(CHAR(13) + CHAR(10) + 'AS', @new_def);

    IF @as_pos = 0
    BEGIN
        INSERT INTO @fail_log VALUES (@schema, @view, 'No se encontró posición AS en def');
        SET @fail = @fail + 1;
        GOTO next_view;
    END

    SET @new_def = STUFF(@new_def, @as_pos, 0, CHAR(13) + CHAR(10) + 'WITH SCHEMABINDING');

    BEGIN TRY
        EXEC sp_executesql @new_def;
        SET @success = @success + 1;
    END TRY
    BEGIN CATCH
        INSERT INTO @fail_log VALUES (@schema, @view, ERROR_MESSAGE());
        SET @fail = @fail + 1;
    END CATCH;

    next_view:
    FETCH NEXT FROM c INTO @schema, @view;
END;
CLOSE c;
DEALLOCATE c;

PRINT '═══════════════════════════════════════════';
PRINT '✅ V541 SCHEMABINDING auditoría engineering+quality:';
PRINT '   Success:  ' + CAST(@success AS varchar);
PRINT '   Fail:     ' + CAST(@fail AS varchar);
PRINT '   Already:  ' + CAST(@already AS varchar);
PRINT '═══════════════════════════════════════════';

-- Top 10 fallos para audit (no bloquea cierre)
SELECT TOP 20 schema_name + '.' + view_name + ': ' + LEFT(reason, 200) AS audit_fail
FROM @fail_log
ORDER BY schema_name, view_name;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='541')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('541', 'V541_schemabinding_engineering_quality_views.sql', '__V541_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
