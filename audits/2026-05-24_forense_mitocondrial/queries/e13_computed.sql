SET NOCOUNT ON;
-- EJE 13: columnas computadas no persisted ni indexadas
WITH cc AS (
  SELECT c.object_id, c.column_id, c.is_persisted,
         SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name AS col
  FROM sys.computed_columns c
  JOIN sys.tables t ON t.object_id = c.object_id
  WHERE t.is_ms_shipped = 0
),
cc_flag AS (
  SELECT cc.*,
         CASE WHEN EXISTS (SELECT 1 FROM sys.index_columns ic WHERE ic.object_id=cc.object_id AND ic.column_id=cc.column_id)
              THEN 1 ELSE 0 END AS in_idx
  FROM cc
)
SELECT
  COUNT(*) AS total_computed,
  SUM(CASE WHEN is_persisted = 0 THEN 1 ELSE 0 END) AS no_persisted,
  SUM(CASE WHEN is_persisted = 0 AND in_idx = 0 THEN 1 ELSE 0 END) AS no_persisted_no_idx
FROM cc_flag;

PRINT '--- ejemplos no persisted no indexed ---';
SELECT TOP 30 tabla, col
FROM (
  SELECT c.object_id, c.column_id, c.is_persisted,
         SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name AS col,
         CASE WHEN EXISTS (SELECT 1 FROM sys.index_columns ic WHERE ic.object_id=c.object_id AND ic.column_id=c.column_id)
              THEN 1 ELSE 0 END AS in_idx
  FROM sys.computed_columns c
  JOIN sys.tables t ON t.object_id = c.object_id
  WHERE t.is_ms_shipped = 0
) x
WHERE is_persisted = 0 AND in_idx = 0
ORDER BY tabla;
