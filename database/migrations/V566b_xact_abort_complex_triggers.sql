-- ============================================================================
-- V566b — XACT_ABORT 72 triggers complejos (insertar después de BEGIN)
-- ============================================================================
-- V566 fixed 615 de 687 triggers con pattern ` AS `. 72 fallaron porque su
-- body tiene múltiples " AS " (en CAST, alias, etc.) y mi STUFF insertó
-- en el lugar equivocado.
--
-- V566b usa estrategia diferente: localiza el primer BEGIN tras el CREATE
-- TRIGGER e inserta SET XACT_ABORT ON; justo después. Más robusto.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V566b — XACT_ABORT 72 triggers complejos';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @trigger_object_id INT, @body NVARCHAR(MAX);
DECLARE @body_modified NVARCHAR(MAX), @sql NVARCHAR(MAX);
DECLARE @fixed INT = 0, @failed INT = 0;
DECLARE @errors TABLE (trigger_name NVARCHAR(512), reason NVARCHAR(MAX));

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT tr.object_id, OBJECT_DEFINITION(tr.object_id)
    FROM sys.triggers tr
    JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
    WHERE tr.is_disabled = 0
      AND tr.parent_class = 1
      AND sm.uses_quoted_identifier = 1
      AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%'
      AND OBJECT_DEFINITION(tr.object_id) IS NOT NULL;

OPEN c;
FETCH NEXT FROM c INTO @trigger_object_id, @body;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        -- 1) CREATE → ALTER
        SET @body_modified = STUFF(@body, PATINDEX('%CREATE%TRIGGER%', @body), 14, 'ALTER TRIGGER');

        -- 2) Insertar SET XACT_ABORT ON; DESPUÉS del primer "AS\nBEGIN" o "AS BEGIN"
        --    Estrategia: localizar el BEGIN tras AS al inicio del trigger.
        DECLARE @begin_pos INT = 0;

        -- Buscar varias variantes (en orden de preferencia)
        IF PATINDEX('%AS' + CHAR(13) + CHAR(10) + 'BEGIN%', @body_modified) > 0
            SET @begin_pos = PATINDEX('%AS' + CHAR(13) + CHAR(10) + 'BEGIN%', @body_modified)
                           + LEN('AS' + CHAR(13) + CHAR(10) + 'BEGIN');
        ELSE IF PATINDEX('%AS BEGIN%', @body_modified) > 0
            SET @begin_pos = PATINDEX('%AS BEGIN%', @body_modified) + LEN('AS BEGIN');
        ELSE IF PATINDEX('%AS' + CHAR(13) + CHAR(10) + 'begin%', @body_modified) > 0
            SET @begin_pos = PATINDEX('%AS' + CHAR(13) + CHAR(10) + 'begin%', @body_modified)
                           + LEN('AS' + CHAR(13) + CHAR(10) + 'begin');
        ELSE IF PATINDEX('%' + CHAR(13) + CHAR(10) + 'BEGIN%', @body_modified) > 0
            SET @begin_pos = PATINDEX('%' + CHAR(13) + CHAR(10) + 'BEGIN%', @body_modified)
                           + LEN(CHAR(13) + CHAR(10) + 'BEGIN');

        IF @begin_pos > 0
        BEGIN
            SET @body_modified = STUFF(
                @body_modified,
                @begin_pos,
                0,
                CHAR(13) + CHAR(10) + '    SET XACT_ABORT ON;'
            );
        END
        ELSE
        BEGIN
            -- Sin BEGIN identificable: añadir al final del AS clause
            -- (caso de triggers sin BEGIN/END explícitos)
            DECLARE @as_pos INT = PATINDEX('% AS %', @body_modified + ' ');
            IF @as_pos > 0
                SET @body_modified = STUFF(@body_modified, @as_pos + 4, 0,
                    'SET XACT_ABORT ON; ');
        END

        SET @sql = @body_modified;
        EXEC sp_executesql @sql;

        SET @fixed = @fixed + 1;
    END TRY
    BEGIN CATCH
        INSERT INTO @errors (trigger_name, reason)
        VALUES (
            OBJECT_SCHEMA_NAME(@trigger_object_id) + '.' + OBJECT_NAME(@trigger_object_id),
            ERROR_MESSAGE()
        );
        SET @failed = @failed + 1;
    END CATCH;

    FETCH NEXT FROM c INTO @trigger_object_id, @body;
END
CLOSE c;
DEALLOCATE c;

PRINT '   FIXED: ' + CAST(@fixed AS varchar) + ' FAILED: ' + CAST(@failed AS varchar);
IF @failed > 0
BEGIN
    PRINT '   Errores muestra:';
    SELECT TOP 15 trigger_name + ': ' + LEFT(reason, 150) AS sample FROM @errors;
END
GO

-- Verificación
DECLARE @post_count INT;
SELECT @post_count = COUNT(*)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id=tr.object_id
WHERE tr.is_disabled=0 AND tr.parent_class=1
  AND sm.uses_quoted_identifier=1
  AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';
PRINT '';
PRINT '   Triggers sin XACT_ABORT ON restantes: ' + CAST(@post_count AS varchar);
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='566.1')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('566.1', 'V566b_xact_abort_complex_triggers.sql', '__V566b_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V566b COMPLETADA';
PRINT '═══════════════════════════════════════════════════════════════';
