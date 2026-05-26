-- ============================================================================
-- Data Dictionary auto-generator — PaverBD
-- Cierra obsesiones #1 Arquitecto BD + #14 Documentación Técnica
-- ============================================================================
-- Genera la vista dbo.v_data_dictionary que cataloga TODA tabla/columna
-- con: schema, table, column, type, length, nullable, default, FK target,
-- check constraint, descripción (de extended_properties si existe).
--
-- Ejecutar: sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i generate_data_dictionary.sql
-- Luego: SELECT * FROM dbo.v_data_dictionary WHERE schema_name='engineering'
-- ============================================================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== Generando data_dictionary ===';
GO

-- Vista canónica
EXEC('
CREATE OR ALTER VIEW dbo.v_data_dictionary AS
SELECT
    s.name              AS schema_name,
    t.name              AS table_name,
    c.column_id         AS column_position,
    c.name              AS column_name,
    ty.name             AS data_type,
    CASE
        WHEN ty.name IN (''varchar'',''nvarchar'',''char'',''nchar'',''varbinary'',''binary'')
            THEN CASE WHEN c.max_length = -1 THEN ''MAX'' ELSE CAST(c.max_length AS VARCHAR(10)) END
        WHEN ty.name IN (''decimal'',''numeric'') THEN CAST(c.precision AS VARCHAR(10)) + '','' + CAST(c.scale AS VARCHAR(10))
        ELSE NULL
    END                 AS type_size,
    c.is_nullable       AS is_nullable,
    c.is_identity       AS is_identity,
    c.is_computed       AS is_computed,
    OBJECT_DEFINITION(c.default_object_id) AS default_value,
    -- Primary key
    CASE WHEN EXISTS(
        SELECT 1 FROM sys.index_columns ic
        JOIN sys.indexes i ON i.object_id=ic.object_id AND i.index_id=ic.index_id
        WHERE ic.object_id=c.object_id AND ic.column_id=c.column_id AND i.is_primary_key=1
    ) THEN 1 ELSE 0 END AS is_primary_key,
    -- FK target (si esta columna es FK)
    (SELECT TOP 1 OBJECT_SCHEMA_NAME(rt.object_id) + ''.'' + rt.name + ''.'' + rc.name
     FROM sys.foreign_keys fk
     JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
     JOIN sys.tables rt ON rt.object_id = fk.referenced_object_id
     JOIN sys.columns rc ON rc.object_id = rt.object_id AND rc.column_id = fkc.referenced_column_id
     WHERE fkc.parent_object_id = c.object_id AND fkc.parent_column_id = c.column_id
    ) AS fk_target,
    -- CHECK constraint
    (SELECT TOP 1 cc.definition
     FROM sys.check_constraints cc
     WHERE cc.parent_object_id = c.object_id
       AND cc.parent_column_id = c.column_id
    ) AS check_constraint,
    -- Descripción (extended property MS_Description)
    CAST(ep.value AS NVARCHAR(MAX)) AS description
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
JOIN sys.types ty ON c.user_type_id = ty.user_type_id
LEFT JOIN sys.extended_properties ep
    ON ep.major_id = c.object_id
   AND ep.minor_id = c.column_id
   AND ep.name = ''MS_Description''
WHERE s.name NOT IN (''sys'',''INFORMATION_SCHEMA'',''dbo'')
   OR t.name LIKE ''business%''  -- excluir basura, incluir tablas dbo de negocio
');
PRINT 'OK: dbo.v_data_dictionary';
GO

-- SP para imprimir reporte de cobertura: cuántas columnas tienen descripción
CREATE OR ALTER PROCEDURE dbo.sp_data_dictionary_coverage
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        schema_name,
        COUNT(*)                                       AS total_columns,
        SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) AS documented,
        CAST(100.0 * SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) / NULLIF(COUNT(*),0) AS DECIMAL(5,1)) AS pct_documented
    FROM dbo.v_data_dictionary
    GROUP BY schema_name
    ORDER BY pct_documented ASC;
END
GO

PRINT 'OK: dbo.sp_data_dictionary_coverage';
GO

-- Helper SP: añadir descripción a una columna (genera ALTER TABLE ... ADD EXTENDED PROPERTY)
CREATE OR ALTER PROCEDURE dbo.sp_document_column
    @schema NVARCHAR(128),
    @table NVARCHAR(128),
    @column NVARCHAR(128),
    @description NVARCHAR(2000)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @existing_id INT = (
        SELECT TOP 1 ep.major_id
        FROM sys.extended_properties ep
        WHERE ep.major_id = OBJECT_ID(@schema + '.' + @table)
          AND ep.minor_id = (SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID(@schema + '.' + @table) AND name=@column)
          AND ep.name = 'MS_Description'
    );
    IF @existing_id IS NULL
        EXEC sp_addextendedproperty
            @name = N'MS_Description', @value = @description,
            @level0type = N'SCHEMA', @level0name = @schema,
            @level1type = N'TABLE',  @level1name = @table,
            @level2type = N'COLUMN', @level2name = @column;
    ELSE
        EXEC sp_updateextendedproperty
            @name = N'MS_Description', @value = @description,
            @level0type = N'SCHEMA', @level0name = @schema,
            @level1type = N'TABLE',  @level1name = @table,
            @level2type = N'COLUMN', @level2name = @column;
END
GO

PRINT 'OK: dbo.sp_document_column';
GO

-- Reporte inicial
PRINT '';
PRINT '=== Cobertura inicial de documentacion ===';
EXEC dbo.sp_data_dictionary_coverage;
GO

PRINT '';
PRINT '=== Data dictionary listo ===';
PRINT 'Uso: SELECT * FROM dbo.v_data_dictionary WHERE schema_name=''engineering''';
PRINT 'Cobertura por schema: EXEC dbo.sp_data_dictionary_coverage';
PRINT 'Documentar columna: EXEC dbo.sp_document_column ''engineering'',''dies'',''die_number'',''Identificador unico de troquel''';
GO
