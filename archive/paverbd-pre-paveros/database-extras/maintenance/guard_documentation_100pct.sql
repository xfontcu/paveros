-- =============================================================================
-- GUARD: documentacion al 100% (anti-regresion)
-- =============================================================================
-- Principio: NUNCA puede haber columnas ni tablas user-shipped sin MS_Description.
-- Esta SP se debe ejecutar tras cada migracion / despliegue / DDL change.
-- Si detecta cualquier objeto sin documentar, lanza error (THROW) y devuelve
-- listado de pendientes para que el responsable lo arregle ANTES de continuar.
-- =============================================================================

SET NOCOUNT ON;
USE PaverBD;
GO

IF OBJECT_ID('dbo.sp_assert_documentation_100','P') IS NOT NULL
    DROP PROCEDURE dbo.sp_assert_documentation_100;
GO

CREATE PROCEDURE dbo.sp_assert_documentation_100
    @raise_on_fail BIT = 1,   -- 1 = THROW si hay pendientes (uso en CI)
    @verbose       BIT = 1    -- 1 = imprime listado de pendientes
AS
BEGIN
    SET NOCOUNT ON;

    -- Columnas pendientes
    DECLARE @cols_pend INT, @cols_total INT, @cols_doc INT;
    SELECT @cols_total = COUNT(*) FROM dbo.v_data_dictionary;
    SELECT @cols_doc   = SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) FROM dbo.v_data_dictionary;
    SET @cols_pend = @cols_total - @cols_doc;

    -- Tablas pendientes
    DECLARE @tbl_pend INT, @tbl_total INT, @tbl_doc INT;
    SELECT @tbl_total = COUNT(*) FROM sys.tables WHERE is_ms_shipped=0;
    SELECT @tbl_doc   = COUNT(*) FROM sys.tables t
        JOIN sys.extended_properties ep
          ON ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'
       WHERE t.is_ms_shipped=0;
    SET @tbl_pend = @tbl_total - @tbl_doc;

    -- Resumen
    PRINT 'Cobertura columnas: ' + CAST(@cols_doc AS VARCHAR) + '/' + CAST(@cols_total AS VARCHAR)
        + ' (pendientes: ' + CAST(@cols_pend AS VARCHAR) + ')';
    PRINT 'Cobertura tablas:   ' + CAST(@tbl_doc AS VARCHAR) + '/' + CAST(@tbl_total AS VARCHAR)
        + ' (pendientes: ' + CAST(@tbl_pend AS VARCHAR) + ')';

    -- Listado detallado si hay pendientes
    IF @verbose = 1 AND (@cols_pend > 0 OR @tbl_pend > 0)
    BEGIN
        PRINT '--- COLUMNAS sin MS_Description ---';
        SELECT s.name AS schema_name, t.name AS table_name, c.name AS column_name
          FROM sys.columns c
          JOIN sys.tables  t ON c.object_id = t.object_id
          JOIN sys.schemas s ON t.schema_id = s.schema_id
         WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
                            WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id
                              AND ep.name='MS_Description')
           AND s.name NOT IN ('sys','INFORMATION_SCHEMA')
           AND t.is_ms_shipped = 0
         ORDER BY s.name, t.name, c.column_id;

        PRINT '--- TABLAS sin MS_Description ---';
        SELECT s.name AS schema_name, t.name AS table_name
          FROM sys.tables  t
          JOIN sys.schemas s ON t.schema_id = s.schema_id
         WHERE t.is_ms_shipped = 0
           AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
                            WHERE ep.major_id=t.object_id AND ep.minor_id=0
                              AND ep.name='MS_Description')
         ORDER BY s.name, t.name;
    END

    -- Gate: fallar si no esta al 100%
    IF (@cols_pend > 0 OR @tbl_pend > 0)
    BEGIN
        DECLARE @msg NVARCHAR(2000) =
            N'DOCUMENTATION GATE FAILED: cobertura no es 100%. '
          + N'Columnas pendientes=' + CAST(@cols_pend AS NVARCHAR(20))
          + N', Tablas pendientes='  + CAST(@tbl_pend AS NVARCHAR(20))
          + N'. Aplicar dbo.sp_document_column / sp_addextendedproperty antes de continuar.';
        IF @raise_on_fail = 1
            THROW 50001, @msg, 1;
        ELSE
            PRINT @msg;
    END
    ELSE
    BEGIN
        PRINT 'OK: cobertura 100,0000% columnas + 100,0000% tablas.';
    END
END
GO

-- Documentar la propia SP guardian
EXEC sys.sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Gate anti-regresion: verifica que toda columna y tabla user-shipped tenga MS_Description. THROW si hay pendientes. Llamar tras cada migracion/despliegue.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'PROCEDURE', @level1name = N'sp_assert_documentation_100';
GO

-- Verificacion inmediata
EXEC dbo.sp_assert_documentation_100 @raise_on_fail = 1, @verbose = 1;
GO
