SET NOCOUNT ON;
-- EXTRA: tipos PK heterogeneos (int vs bigint vs uniqueidentifier vs nvarchar)
PRINT '--- distribucion de tipos PK ---';
WITH pk_cols AS (
  SELECT i.object_id, ic.column_id
  FROM sys.indexes i
  JOIN sys.index_columns ic ON ic.object_id=i.object_id AND ic.index_id=i.index_id
  WHERE i.is_primary_key = 1
)
SELECT ty.name+CASE WHEN ty.name IN ('nvarchar','varchar') THEN '('+CAST(c.max_length AS varchar(5))+')' ELSE '' END AS pk_tipo,
       COUNT(*) AS n_pks
FROM pk_cols p
JOIN sys.columns c ON c.object_id = p.object_id AND c.column_id = p.column_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
JOIN sys.tables t ON t.object_id = p.object_id
WHERE t.is_ms_shipped = 0
GROUP BY ty.name, c.max_length
ORDER BY n_pks DESC;

PRINT '--- tablas con PK uniqueidentifier (NEWID default - performance trap si no NEWSEQUENTIAL) ---';
WITH pk_cols AS (
  SELECT i.object_id, ic.column_id
  FROM sys.indexes i
  JOIN sys.index_columns ic ON ic.object_id=i.object_id AND ic.index_id=i.index_id
  WHERE i.is_primary_key = 1
)
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla,
       (SELECT dc.definition FROM sys.default_constraints dc WHERE dc.object_id = c.default_object_id) AS default_def
FROM pk_cols p
JOIN sys.columns c ON c.object_id = p.object_id AND c.column_id = p.column_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
JOIN sys.tables t ON t.object_id = p.object_id
WHERE t.is_ms_shipped = 0 AND ty.name = 'uniqueidentifier'
ORDER BY tabla;
