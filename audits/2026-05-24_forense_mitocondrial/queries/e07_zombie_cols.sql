SET NOCOUNT ON;
-- columnas en tablas con 0 rows
WITH t_rows AS (
  SELECT t.object_id, SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla,
         ISNULL(SUM(p.rows),0) AS rows_
  FROM sys.tables t
  LEFT JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
  WHERE t.is_ms_shipped = 0
  GROUP BY t.object_id, t.schema_id, t.name
)
SELECT 'tablas_0rows' AS metrica, COUNT(*) AS n
FROM t_rows WHERE rows_ = 0
UNION ALL
SELECT 'cols_en_tablas_0rows', COUNT(*)
FROM t_rows tr JOIN sys.columns c ON c.object_id = tr.object_id
WHERE tr.rows_ = 0;

-- Top tablas vacias
SELECT TOP 30 tabla, rows_
FROM (
  SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla,
         ISNULL((SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id=t.object_id AND p.index_id IN (0,1)),0) AS rows_,
         (SELECT COUNT(*) FROM sys.columns c WHERE c.object_id = t.object_id) AS ncols
  FROM sys.tables t
  WHERE t.is_ms_shipped = 0
) x
WHERE rows_ = 0
ORDER BY ncols DESC;
