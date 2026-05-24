SET NOCOUNT ON;
-- EJE 15: tablas con > 50 columnas
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, COUNT(*) AS n_cols
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.is_ms_shipped = 0
GROUP BY t.schema_id, t.name
HAVING COUNT(*) > 50
ORDER BY COUNT(*) DESC;
