SET NOCOUNT ON;
-- EJE 10: tipos MAX
SELECT ty.name AS tipo, COUNT(*) AS n
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0
  AND c.max_length = -1
GROUP BY ty.name
ORDER BY n DESC;

PRINT '--- top tablas con mas cols MAX ---';
SELECT TOP 25 SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, COUNT(*) AS cols_max
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.is_ms_shipped = 0 AND c.max_length = -1
GROUP BY t.schema_id, t.name
ORDER BY COUNT(*) DESC;
