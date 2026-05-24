SET NOCOUNT ON;
-- EJE 2 deep dive: ejemplos concretos created_at NULL
PRINT '--- created_at NULL: cual tabla ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.is_ms_shipped = 0 AND c.name = 'created_at' AND c.is_nullable = 1;

PRINT '--- company_id NULL: las 167 tablas con company_id NULL (top 30 con datos) ---';
SELECT TOP 30 SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla,
       (SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id=t.object_id AND p.index_id IN (0,1)) AS rows_
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.is_ms_shipped = 0 AND c.name = 'company_id' AND c.is_nullable = 1
ORDER BY rows_ DESC;

PRINT '--- staff_id NULL en tablas con datos ---';
SELECT TOP 20 SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla,
       (SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id=t.object_id AND p.index_id IN (0,1)) AS rows_
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.is_ms_shipped = 0 AND c.name = 'staff_id' AND c.is_nullable = 1
ORDER BY rows_ DESC;

PRINT '--- is_active NULL: las 52 ---';
SELECT TOP 20 SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.is_ms_shipped = 0 AND c.name = 'is_active' AND c.is_nullable = 1;
