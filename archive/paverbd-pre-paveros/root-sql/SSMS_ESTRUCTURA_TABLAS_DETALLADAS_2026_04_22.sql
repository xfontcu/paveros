-- Diagnóstico detallado de estructura de tablas críticas
USE PaverBD
GO

SET NOCOUNT ON

-- Estructura box00_adn.staff
PRINT 'ESTRUCTURA box00_adn.staff:'
SELECT
    c.name AS ColumnName,
    ty.name AS DataType,
    c.max_length,
    c.is_nullable
FROM sys.tables t
INNER JOIN sys.columns c ON t.object_id = c.object_id
INNER JOIN sys.types ty ON c.user_type_id = ty.user_type_id
WHERE SCHEMA_NAME(t.schema_id) = 'box00_adn' AND t.name = 'staff'
ORDER BY c.column_id
GO

PRINT ''

-- Estructura engineering.dies
PRINT 'ESTRUCTURA engineering.dies:'
SELECT
    c.name AS ColumnName,
    ty.name AS DataType,
    c.max_length,
    c.is_nullable
FROM sys.tables t
INNER JOIN sys.columns c ON t.object_id = c.object_id
INNER JOIN sys.types ty ON c.user_type_id = ty.user_type_id
WHERE SCHEMA_NAME(t.schema_id) = 'engineering' AND t.name = 'dies'
ORDER BY c.column_id
GO

PRINT ''

-- Estructura maintenance.work_orders
PRINT 'ESTRUCTURA maintenance.work_orders:'
SELECT
    c.name AS ColumnName,
    ty.name AS DataType,
    c.max_length,
    c.is_nullable
FROM sys.tables t
INNER JOIN sys.columns c ON t.object_id = c.object_id
INNER JOIN sys.types ty ON c.user_type_id = ty.user_type_id
WHERE SCHEMA_NAME(t.schema_id) = 'maintenance' AND t.name = 'work_orders'
ORDER BY c.column_id
GO

PRINT ''

-- Estructura commercial.die_cost_breakdown
PRINT 'ESTRUCTURA commercial.die_cost_breakdown:'
SELECT
    c.name AS ColumnName,
    ty.name AS DataType,
    c.max_length,
    c.is_nullable
FROM sys.tables t
INNER JOIN sys.columns c ON t.object_id = c.object_id
INNER JOIN sys.types ty ON c.user_type_id = ty.user_type_id
WHERE SCHEMA_NAME(t.schema_id) = 'commercial' AND t.name = 'die_cost_breakdown'
ORDER BY c.column_id
GO

PRINT ''

-- Buscar tabla de clientes/empresas para mapeo
PRINT 'TABLAS POSIBLES PARA COMPANY/CUSTOMER MAPPING:'
SELECT DISTINCT
    SCHEMA_NAME(t.schema_id) AS SchemaName,
    t.name AS TableName
FROM sys.tables t
WHERE t.name LIKE '%compan%'
   OR t.name LIKE '%customer%'
   OR t.name LIKE '%client%'
ORDER BY SchemaName, TableName
GO

PRINT ''
PRINT 'FIN DIAGNOSTICO ESTRUCTURAS'
GO
