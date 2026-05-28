-- ============================================================================
-- V545c — MS_Description masiva a 37 master.zt_* + xxx_id columnas
-- ============================================================================
-- V545b creó 37 master.zt_* tablas + ~37 columnas xxx_type_id sin MS_Desc.
-- INV-DOC-100 regresó 0→305. V545c cierra dinámicamente.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

DECLARE @sql NVARCHAR(MAX) = N'';

-- 1. Tablas master.zt_* sin MS_Description
SELECT @sql = @sql +
    N'IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID(''master.' + t.name + N''') AND minor_id=0 AND name=''MS_Description'') ' +
    N'EXEC sp_addextendedproperty ''MS_Description'', N''Catálogo zero-typing V545b 2026-05-28: valores normalizados extraídos de columna origen. Solo Aditivo (no DROP columna original).'', ''SCHEMA'', ''master'', ''TABLE'', ''' + t.name + N'''; '
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE s.name = 'master' AND t.name LIKE 'zt_%'
  AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description');

IF LEN(@sql) > 0 EXEC sp_executesql @sql;

-- 2. Columnas en master.zt_* sin MS_Description (auto-doc)
SET @sql = N'';
SELECT @sql = @sql +
    N'IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=' + CAST(c.object_id AS nvarchar(20)) +
    N' AND minor_id=' + CAST(c.column_id AS nvarchar(10)) + N' AND name=''MS_Description'') ' +
    N'EXEC sp_addextendedproperty ''MS_Description'', N''' +
    CASE c.name
        WHEN 'id'           THEN N'UUID identificador catálogo zero-typing.'
        WHEN 'code'         THEN N'Código normalizado (lowercase + underscores) para FK desde tabla origen.'
        WHEN 'label'        THEN N'Valor original (raw text) preservado para display.'
        WHEN 'is_active'    THEN N'Soft-delete (Solo Aditivo).'
        WHEN 'created_at'   THEN N'Timestamp inserción inicial.'
        WHEN 'is_demo_data' THEN N'ADR-005: 1=valor seed implementación, 0=valor real producción.'
        ELSE N'Columna catálogo zero-typing V545b.'
    END +
    N''', ''SCHEMA'', ''master'', ''TABLE'', ''' + t.name + N''', ''COLUMN'', ''' + c.name + N'''; '
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE s.name = 'master' AND t.name LIKE 'zt_%'
  AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description');

IF LEN(@sql) > 0 EXEC sp_executesql @sql;

-- 3. Columnas xxx_type_id añadidas por V545b en tablas operativas sin MS_Description
SET @sql = N'';
SELECT @sql = @sql +
    N'IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=' + CAST(c.object_id AS nvarchar(20)) +
    N' AND minor_id=' + CAST(c.column_id AS nvarchar(10)) + N' AND name=''MS_Description'') ' +
    N'EXEC sp_addextendedproperty ''MS_Description'', N''FK a master.zt_' + s.name + N'_' + t.name + N'_' +
    SUBSTRING(c.name, 1, LEN(c.name)-3) + N' (V545b zero-typing refactor 2026-05-28). NULL permitido durante migración frontend.'', ''SCHEMA'', ''' + s.name + N''', ''TABLE'', ''' + t.name + N''', ''COLUMN'', ''' + c.name + N'''; '
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE c.name LIKE '%_type_id'
  AND OBJECT_ID('master.zt_' + s.name + '_' + t.name + '_' + SUBSTRING(c.name, 1, LEN(c.name)-3)) IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description');

IF LEN(@sql) > 0 EXEC sp_executesql @sql;

-- También para columnas _mode_id, _source_id, etc (variantes zero-typing)
SET @sql = N'';
SELECT @sql = @sql +
    N'IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=' + CAST(c.object_id AS nvarchar(20)) +
    N' AND minor_id=' + CAST(c.column_id AS nvarchar(10)) + N' AND name=''MS_Description'') ' +
    N'EXEC sp_addextendedproperty ''MS_Description'', N''FK zero-typing V545b 2026-05-28. NULL permitido durante migración frontend.'', ''SCHEMA'', ''' + s.name + N''', ''TABLE'', ''' + t.name + N''', ''COLUMN'', ''' + c.name + N'''; '
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE (c.name LIKE '%_mode_id' OR c.name LIKE '%_source_id' OR c.name LIKE '%_status_id' OR c.name LIKE '%_failure_id')
  AND EXISTS (SELECT 1 FROM sys.foreign_keys fk WHERE fk.parent_object_id=t.object_id AND fk.name LIKE 'FK_%_' + c.name)
  AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description');

IF LEN(@sql) > 0 EXEC sp_executesql @sql;

PRINT '✅ V545c — MS_Description masiva aplicada a master.zt_* + columnas FK';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='546')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('546', 'V545c_msdesc_zt_tables_columns.sql', '__V545c_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
