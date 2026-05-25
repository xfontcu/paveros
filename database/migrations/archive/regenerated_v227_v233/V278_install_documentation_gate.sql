-- V278: Install documentation gate (sp_assert_documentation_100)
--
-- Proposito: gate anti-regresion que garantiza cobertura 100% MS_Description
-- en TODAS las columnas y tablas user-shipped. Llamado automaticamente por:
--   - Flyway callback afterMigrate__assert_documentation_100pct.sql
--   - migrate.py al finalizar bloque de migraciones
--   - CI/CD pipelines antes de promocionar a produccion
--
-- Principio Paver: "NUNCA puede haber nada menos del 100%".
--
-- Estado actual al instalar: 12.953/12.953 columnas y 808/808 tablas (100,0000%).
--
-- NO PARCHE: idempotente, sin DROP de objetos productivos, valida resultado.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V278: Install documentation gate ===';
GO

-- Crear/actualizar la SP guardian (idempotente via CREATE OR ALTER)
CREATE OR ALTER PROCEDURE dbo.sp_assert_documentation_100
    @raise_on_fail BIT = 1,   -- 1 = THROW si hay pendientes (uso CI)
    @verbose       BIT = 1    -- 1 = imprime listado de pendientes
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @cols_pend INT, @cols_total INT, @cols_doc INT;
    SELECT @cols_total = COUNT(*) FROM dbo.v_data_dictionary;
    SELECT @cols_doc   = SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) FROM dbo.v_data_dictionary;
    SET @cols_pend = @cols_total - @cols_doc;

    DECLARE @tbl_pend INT, @tbl_total INT, @tbl_doc INT;
    SELECT @tbl_total = COUNT(*) FROM sys.tables WHERE is_ms_shipped=0;
    SELECT @tbl_doc   = COUNT(*) FROM sys.tables t
        JOIN sys.extended_properties ep
          ON ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'
       WHERE t.is_ms_shipped=0;
    SET @tbl_pend = @tbl_total - @tbl_doc;

    PRINT 'Cobertura columnas: ' + CAST(@cols_doc AS VARCHAR) + '/' + CAST(@cols_total AS VARCHAR)
        + ' (pendientes: ' + CAST(@cols_pend AS VARCHAR) + ')';
    PRINT 'Cobertura tablas:   ' + CAST(@tbl_doc AS VARCHAR) + '/' + CAST(@tbl_total AS VARCHAR)
        + ' (pendientes: ' + CAST(@tbl_pend AS VARCHAR) + ')';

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

    IF (@cols_pend > 0 OR @tbl_pend > 0)
    BEGIN
        DECLARE @msg NVARCHAR(2000) =
            N'DOCUMENTATION GATE FAILED: cobertura no es 100%. '
          + N'Columnas pendientes=' + CAST(@cols_pend AS NVARCHAR(20))
          + N', Tablas pendientes='  + CAST(@tbl_pend AS NVARCHAR(20))
          + N'. Aplicar dbo.sp_document_column / sp_addextendedproperty antes de promocionar.';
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

-- Documentar la SP guardian (MS_Description en la propia procedure)
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
     WHERE ep.major_id = OBJECT_ID('dbo.sp_assert_documentation_100')
       AND ep.name = 'MS_Description' AND ep.minor_id = 0)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Gate anti-regresion. Verifica que toda columna y tabla user-shipped tenga MS_Description. THROW si hay pendientes (50001). Llamado por Flyway afterMigrate callback y migrate.py.',
        @level0type = N'SCHEMA',    @level0name = N'dbo',
        @level1type = N'PROCEDURE', @level1name = N'sp_assert_documentation_100';
END
GO

-- Verificacion inmediata de instalacion (sin THROW para no bloquear V278 si por
-- algun motivo la cobertura no esta al 100% en el momento de la migracion;
-- el afterMigrate callback ya lo hace con THROW activado).
EXEC dbo.sp_assert_documentation_100 @raise_on_fail = 0, @verbose = 1;
GO

PRINT '=== V278: gate instalado. afterMigrate callback hara enforcement. ===';
GO
