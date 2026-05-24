SET NOCOUNT ON;
-- EXTRA: heterogeneidad en monetarias
PRINT '--- columnas con eur/cost/price/amount/total: precision distinta ---';
SELECT ty.name+'('+CAST(c.precision AS varchar(3))+','+CAST(c.scale AS varchar(3))+')' AS tipo,
       COUNT(*) AS n
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0
  AND (c.name LIKE '%_eur' OR c.name LIKE '%cost%' OR c.name LIKE '%price%'
       OR c.name LIKE '%amount%' OR c.name LIKE '%total%')
  AND ty.name IN ('decimal','numeric','money','float','real')
GROUP BY ty.name, c.precision, c.scale
ORDER BY n DESC;

PRINT '--- columnas float/real en datos numericos (financiero o quantity) ---';
SELECT TOP 30 SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name AS col, ty.name AS tipo
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0 AND ty.name IN ('float','real')
ORDER BY tabla;
