SET NOCOUNT ON;
-- EJE 11: decimales con precision exagerada
SELECT
  SUM(CASE WHEN c.precision = 38 THEN 1 ELSE 0 END) AS dec_38,
  SUM(CASE WHEN c.scale > 6 THEN 1 ELSE 0 END) AS scale_gt_6,
  SUM(CASE WHEN c.precision >= 30 THEN 1 ELSE 0 END) AS prec_ge_30,
  COUNT(*) AS total_dec
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0
  AND ty.name IN ('decimal','numeric');

PRINT '--- detalle scale > 6 ---';
SELECT TOP 30 SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name AS col,
       ty.name+'('+CAST(c.precision AS varchar(3))+','+CAST(c.scale AS varchar(3))+')' AS tipo
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0
  AND ty.name IN ('decimal','numeric')
  AND c.scale > 6
ORDER BY c.scale DESC, c.precision DESC;
