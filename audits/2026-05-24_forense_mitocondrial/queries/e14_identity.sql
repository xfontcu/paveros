SET NOCOUNT ON;
-- EJE 14: identity overflow risk - sorted by pct consumido (top + bottom)
WITH x AS (
  SELECT
    SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla,
    c.name AS col,
    ty.name AS tipo,
    IDENT_CURRENT(SCHEMA_NAME(t.schema_id)+'.'+t.name) AS ident_actual,
    CASE ty.name
      WHEN 'int' THEN 2147483647.0
      WHEN 'smallint' THEN 32767.0
      WHEN 'tinyint' THEN 255.0
      WHEN 'bigint' THEN 9223372036854775807.0
    END AS ident_max
  FROM sys.columns c
  JOIN sys.tables t ON t.object_id = c.object_id
  JOIN sys.types ty ON ty.user_type_id = c.user_type_id
  WHERE t.is_ms_shipped = 0
    AND c.is_identity = 1
)
SELECT TOP 30
  tabla, col, tipo,
  CAST(ident_actual AS bigint) AS ident_actual,
  CAST(100.0 * ident_actual / ident_max AS decimal(9,4)) AS pct
FROM x
WHERE ident_actual IS NOT NULL
ORDER BY 100.0 * ident_actual / ident_max DESC;

PRINT '--- Resumen tipos identity ---';
SELECT ty.name AS tipo, COUNT(*) AS n
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0 AND c.is_identity = 1
GROUP BY ty.name
ORDER BY n DESC;
