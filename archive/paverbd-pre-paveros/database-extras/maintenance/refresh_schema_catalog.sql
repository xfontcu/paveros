-- Refresca ai.schema_catalog con descripciones de v_data_dictionary
-- para que el copilot Ollama use el contexto en sus respuestas.
-- Cierra obsesión experto #41 ISO 30186 IA y Gemelos — Fidelidad del Gemelo Digital.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== Refrescando ai.schema_catalog desde v_data_dictionary ===';
GO

DECLARE @inserted INT = 0, @updated INT = 0;

DECLARE @schema_name SYSNAME, @table_name SYSNAME, @column_name SYSNAME, @description NVARCHAR(MAX);
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT schema_name, table_name, column_name, description
    FROM dbo.v_data_dictionary
    WHERE description IS NOT NULL;

OPEN cur;
FETCH NEXT FROM cur INTO @schema_name, @table_name, @column_name, @description;

WHILE @@FETCH_STATUS = 0
BEGIN
    IF EXISTS (SELECT 1 FROM ai.schema_catalog
               WHERE schema_name = @schema_name
                 AND table_name = @table_name
                 AND column_name = @column_name)
    BEGIN
        UPDATE ai.schema_catalog
           SET description_es = @description,
               modified_at = SYSUTCDATETIME()
         WHERE schema_name = @schema_name
           AND table_name = @table_name
           AND column_name = @column_name;
        SET @updated = @updated + 1;
    END
    ELSE
    BEGIN
        BEGIN TRY
            INSERT INTO ai.schema_catalog
                (schema_name, table_name, column_name, description_es,
                 data_sensitivity, min_security_level, is_active, created_at)
            VALUES
                (@schema_name, @table_name, @column_name, @description,
                 'internal', 1, 1, SYSUTCDATETIME());
            SET @inserted = @inserted + 1;
        END TRY BEGIN CATCH
            -- Capturar error real (no silenciar) para diagnóstico
            DECLARE @err NVARCHAR(2000) = ERROR_MESSAGE();
            IF @inserted < 5 PRINT 'ERR ' + @schema_name + '.' + @table_name + '.' + ISNULL(@column_name,'<null>') + ': ' + LEFT(@err, 200);
        END CATCH
    END

    FETCH NEXT FROM cur INTO @schema_name, @table_name, @column_name, @description;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Insertadas: ' + CAST(@inserted AS VARCHAR);
PRINT 'Actualizadas: ' + CAST(@updated AS VARCHAR);

-- Cobertura
SELECT
    (SELECT COUNT(*) FROM ai.schema_catalog WHERE is_active=1) AS rows_in_catalog,
    (SELECT COUNT(*) FROM dbo.v_data_dictionary) AS cols_total;
GO

PRINT '=== ai.schema_catalog refresh COMPLETADO ===';
GO
