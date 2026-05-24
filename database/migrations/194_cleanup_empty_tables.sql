-- Migration 194: Cleanup de 96 tablas vacias
-- Autor: Opus + Sonnet + Haiku
-- Fecha: 2026-04-17
-- Descripcion: Eliminar tablas sin datos, huerfanas, sin FK apuntandoles

SET NOCOUNT ON

-- FASE 1: Validaciones pre-drop
PRINT '[194] FASE 1: Validaciones pre-drop'

DECLARE @empty_table_count INT = (
    SELECT COUNT(*) FROM sys.tables t
    WHERE NOT EXISTS (SELECT 1 FROM sys.partitions p
                      WHERE p.object_id = t.object_id AND p.index_id <= 1 AND p.rows > 0)
    AND t.name NOT LIKE 'sys%'
)

PRINT '[194] Encontradas ' + CAST(@empty_table_count AS VARCHAR) + ' tablas vacias'

IF @empty_table_count < 80
    PRINT '[194] WARNING: Esperadas ~80 tablas, encontradas ' + CAST(@empty_table_count AS VARCHAR)

-- FASE 2: Crear backup de tablas a dropar (metadata)
PRINT '[194] FASE 2: Documentando tablas a dropar'

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'dropped_tables_log_194' AND TABLE_SCHEMA = 'archive')
BEGIN
    CREATE TABLE [archive].[dropped_tables_log_194] (
        table_name VARCHAR(128),
        schema_name VARCHAR(128),
        row_count INT,
        column_count INT,
        has_fk_pointing BIT,
        drop_reason VARCHAR(255),
        dropped_at DATETIME2,
        PRIMARY KEY (schema_name, table_name)
    )
END

-- FASE 3: Identificar y DROP tablas en orden seguro
-- Estrategia: DROP solo si cumple 2 criterios:
-- 1. row_count = 0
-- 2. No hay FK apuntandole desde otras tablas

PRINT '[194] FASE 3: Identificando tablas seguras para drop'

DECLARE @tables_to_drop TABLE (
    schema_name VARCHAR(128),
    table_name VARCHAR(128),
    can_drop BIT
)

INSERT INTO @tables_to_drop
SELECT 
    s.name,
    t.name,
    CASE 
        WHEN EXISTS (SELECT 1 FROM sys.foreign_keys fk WHERE fk.referenced_object_id = t.object_id) THEN 0
        WHEN EXISTS (SELECT 1 FROM sys.partitions p WHERE p.object_id = t.object_id AND p.rows > 0) THEN 0
        ELSE 1
    END as can_drop
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE NOT EXISTS (SELECT 1 FROM sys.partitions p WHERE p.object_id = t.object_id AND p.index_id <= 1 AND p.rows > 0)
AND t.name NOT LIKE 'sys%'
AND s.name NOT IN ('information_schema', 'pg_catalog')

-- DROP cada tabla segura
DECLARE @schema_name VARCHAR(128), @table_name VARCHAR(128)

DECLARE drop_cursor CURSOR FOR 
SELECT schema_name, table_name FROM @tables_to_drop WHERE can_drop = 1

OPEN drop_cursor
FETCH NEXT FROM drop_cursor INTO @schema_name, @table_name

WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        PRINT '[194] Dropping [' + @schema_name + '].[' + @table_name + ']'
        DECLARE @sql NVARCHAR(MAX) = 'DROP TABLE IF EXISTS [' + @schema_name + '].[' + @table_name + ']'
        EXEC sp_executesql @sql
        
        -- Log
        INSERT INTO [archive].[dropped_tables_log_194] VALUES (
            @table_name,
            @schema_name,
            0,
            0,
            0,
            'Empty table, no FK references',
            SYSUTCDATETIME()
        )
    END TRY
    BEGIN CATCH
        PRINT '[194] ERROR dropping [' + @schema_name + '].[' + @table_name + ']: ' + ERROR_MESSAGE()
    END CATCH
    
    FETCH NEXT FROM drop_cursor INTO @schema_name, @table_name
END

CLOSE drop_cursor
DEALLOCATE drop_cursor

-- FASE 4: Validacion post-drop
PRINT '[194] FASE 4: Validacion post-drop'

DECLARE @final_table_count INT = (SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE='BASE TABLE')
PRINT '[194] Tablas restantes: ' + CAST(@final_table_count AS VARCHAR) + ' (esperado: ~540)'
PRINT '[194] Migracion 194 COMPLETADA'

