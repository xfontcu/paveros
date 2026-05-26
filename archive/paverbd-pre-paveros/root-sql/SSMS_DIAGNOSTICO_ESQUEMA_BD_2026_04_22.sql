-- Diagnóstico de estructura BD para adaptar funciones RLS
USE PaverBD
GO

SET NOCOUNT ON

PRINT 'DIAGNOSTICO ESQUEMA BD - EXPLORAR TABLAS EXISTENTES'
PRINT '======================================================'
PRINT ''

-- Listar todos los schemas
PRINT 'SCHEMAS EXISTENTES:'
SELECT
    schema_id,
    name AS SchemaName,
    principal_id
FROM sys.schemas
WHERE principal_id NOT IN (1, 4)  -- Excluir dbo, guest, INFORMATION_SCHEMA
ORDER BY name
GO

PRINT ''

-- Listar todas las tablas por schema
PRINT 'TABLAS POR SCHEMA:'
SELECT
    SCHEMA_NAME(t.schema_id) AS SchemaName,
    t.name AS TableName,
    COUNT(c.column_id) AS ColumnCount
FROM sys.tables t
LEFT JOIN sys.columns c ON t.object_id = c.object_id
GROUP BY t.schema_id, t.name
ORDER BY SCHEMA_NAME(t.schema_id), t.name
GO

PRINT ''

-- Estrutura de compliance schema
PRINT 'ESTRUCTURA SCHEMA COMPLIANCE (Para adaptar funciones):'
SELECT
    c.name AS ColumnName,
    ty.name AS DataType,
    c.max_length,
    c.is_nullable
FROM sys.tables t
INNER JOIN sys.columns c ON t.object_id = c.object_id
INNER JOIN sys.types ty ON c.user_type_id = ty.user_type_id
WHERE SCHEMA_NAME(t.schema_id) = 'compliance'
ORDER BY t.name, c.column_id
GO

PRINT ''

-- Listar columnas en rls_audit_log específicamente
PRINT 'COLUMNAS EN compliance.rls_audit_log:'
IF OBJECT_ID('compliance.rls_audit_log') IS NOT NULL
BEGIN
    SELECT
        c.name AS ColumnName,
        ty.name AS DataType,
        c.max_length,
        c.is_nullable,
        c.column_id
    FROM sys.tables t
    INNER JOIN sys.columns c ON t.object_id = c.object_id
    INNER JOIN sys.types ty ON c.user_type_id = ty.user_type_id
    WHERE t.object_id = OBJECT_ID('compliance.rls_audit_log')
    ORDER BY c.column_id
END
ELSE
    PRINT 'TABLE compliance.rls_audit_log NOT FOUND'
GO

PRINT ''

-- Buscar tablas con "staff" en nombre
PRINT 'TABLAS CON STAFF EN NOMBRE:'
SELECT
    SCHEMA_NAME(t.schema_id) AS SchemaName,
    t.name AS TableName
FROM sys.tables t
WHERE t.name LIKE '%staff%'
ORDER BY SCHEMA_NAME(t.schema_id), t.name
GO

PRINT ''

-- Buscar tablas con "dies" en nombre
PRINT 'TABLAS CON DIES EN NOMBRE:'
SELECT
    SCHEMA_NAME(t.schema_id) AS SchemaName,
    t.name AS TableName
FROM sys.tables t
WHERE t.name LIKE '%die%'
ORDER BY SCHEMA_NAME(t.schema_id), t.name
GO

PRINT ''

-- Buscar tablas con "work" en nombre
PRINT 'TABLAS CON WORK EN NOMBRE:'
SELECT
    SCHEMA_NAME(t.schema_id) AS SchemaName,
    t.name AS TableName
FROM sys.tables t
WHERE t.name LIKE '%work%'
ORDER BY SCHEMA_NAME(t.schema_id), t.name
GO

PRINT ''

-- Buscar tablas con "cost" en nombre
PRINT 'TABLAS CON COST EN NOMBRE:'
SELECT
    SCHEMA_NAME(t.schema_id) AS SchemaName,
    t.name AS TableName
FROM sys.tables t
WHERE t.name LIKE '%cost%'
ORDER BY SCHEMA_NAME(t.schema_id), t.name
GO

PRINT ''
PRINT 'FIN DIAGNOSTICO'
GO
