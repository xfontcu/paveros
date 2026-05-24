SET NOCOUNT ON;
-- EJE 16: UNIQUE / unique-index duplicados sobre mismo conjunto de cols
WITH uniq AS (
  SELECT i.object_id, i.index_id, i.name AS idx_name, i.is_unique_constraint, i.is_primary_key,
         SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla,
         STUFF((
           SELECT ','+CAST(ic.column_id AS varchar(10))
           FROM sys.index_columns ic
           WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.is_included_column = 0
           ORDER BY ic.key_ordinal
           FOR XML PATH('')
         ),1,1,'') AS col_signature
  FROM sys.indexes i
  JOIN sys.tables t ON t.object_id = i.object_id
  WHERE i.is_unique = 1 AND t.is_ms_shipped = 0 AND i.is_primary_key = 0
)
SELECT tabla, col_signature, COUNT(*) AS n_unique
FROM uniq
GROUP BY tabla, col_signature
HAVING COUNT(*) > 1
ORDER BY n_unique DESC;
