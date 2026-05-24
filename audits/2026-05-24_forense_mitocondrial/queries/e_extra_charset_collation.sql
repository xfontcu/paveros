SET NOCOUNT ON;
-- EXTRA: heterogeneidad de COLLATION en columnas string
PRINT '--- Collations distintas ---';
SELECT c.collation_name, COUNT(*) AS n_cols
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.is_ms_shipped = 0 AND c.collation_name IS NOT NULL
GROUP BY c.collation_name
ORDER BY n_cols DESC;

PRINT '--- charset varchar vs nvarchar mismatch ---';
SELECT
  SUM(CASE WHEN ty.name='varchar' THEN 1 ELSE 0 END) AS varchar_,
  SUM(CASE WHEN ty.name='nvarchar' THEN 1 ELSE 0 END) AS nvarchar_,
  SUM(CASE WHEN ty.name='char' THEN 1 ELSE 0 END) AS char_,
  SUM(CASE WHEN ty.name='nchar' THEN 1 ELSE 0 END) AS nchar_,
  SUM(CASE WHEN ty.name='text' THEN 1 ELSE 0 END) AS text_,
  SUM(CASE WHEN ty.name='ntext' THEN 1 ELSE 0 END) AS ntext_,
  SUM(CASE WHEN ty.name='image' THEN 1 ELSE 0 END) AS image_
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0;
