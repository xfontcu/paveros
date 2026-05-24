SET NOCOUNT ON;
-- columnas critical sin default (NOT NULL sin default = bomba en INSERT)
PRINT '--- columnas NOT NULL sin default ni identity ni computed ---';
SELECT COUNT(*) AS total
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.is_ms_shipped = 0
  AND c.is_nullable = 0
  AND c.default_object_id = 0
  AND c.is_identity = 0
  AND c.is_computed = 0
  AND c.is_rowguidcol = 0;

PRINT '--- columnas timestamp/audit NOT NULL sin default ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name AS col
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE t.is_ms_shipped = 0
  AND c.is_nullable = 0
  AND c.default_object_id = 0
  AND c.is_identity = 0
  AND c.is_computed = 0
  AND c.name IN ('created_at','updated_at','created_date','updated_date','timestamp','version','concurrency_token','rowversion','recorded_at');

PRINT '--- columnas company_id NULL pero la tabla tiene staff_id / dies / etc (orfanas tenant) ---';
WITH cols_with_company AS (
  SELECT t.object_id, t.name AS tn,
         MAX(CASE WHEN c.name='company_id' THEN CAST(c.is_nullable AS tinyint) END) AS company_null,
         MAX(CASE WHEN c.name='staff_id' THEN 1 ELSE 0 END) AS has_staff
  FROM sys.tables t
  JOIN sys.columns c ON c.object_id = t.object_id
  WHERE t.is_ms_shipped = 0
  GROUP BY t.object_id, t.name
)
SELECT COUNT(*) AS tablas_company_null_pero_tenant
FROM cols_with_company
WHERE company_null = 1 AND has_staff = 1;
