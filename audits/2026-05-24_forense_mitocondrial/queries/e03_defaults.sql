SET NOCOUNT ON;
PRINT '--- 3a: mix de funciones tiempo ---';
SELECT
  SUM(CASE WHEN UPPER(dc.definition) LIKE '%GETDATE%' AND UPPER(dc.definition) NOT LIKE '%GETUTCDATE%' THEN 1 ELSE 0 END) AS getdate_,
  SUM(CASE WHEN UPPER(dc.definition) LIKE '%SYSUTCDATETIME%' THEN 1 ELSE 0 END) AS sysutc_,
  SUM(CASE WHEN UPPER(dc.definition) LIKE '%SYSDATETIME%' AND UPPER(dc.definition) NOT LIKE '%SYSUTCDATETIME%' THEN 1 ELSE 0 END) AS sysdatetime_,
  SUM(CASE WHEN UPPER(dc.definition) LIKE '%GETUTCDATE%' THEN 1 ELSE 0 END) AS getutcdate_,
  SUM(CASE WHEN UPPER(dc.definition) LIKE '%CURRENT_TIMESTAMP%' THEN 1 ELSE 0 END) AS current_ts_
FROM sys.default_constraints dc;

PRINT '--- 3b: NEWID/NEWSEQUENTIALID ---';
SELECT COUNT(*) AS newid_total
FROM sys.default_constraints dc
WHERE UPPER(dc.definition) LIKE '%NEWID%' OR UPPER(dc.definition) LIKE '%NEWSEQUENTIALID%';

PRINT '--- 3c: defaults string vacio en NOT NULL ---';
SELECT COUNT(*) AS defaults_str_vacio_notnull
FROM sys.default_constraints dc
JOIN sys.columns c ON c.default_object_id = dc.object_id
JOIN sys.tables t ON t.object_id = c.object_id
WHERE (dc.definition LIKE '(''%''_' ESCAPE '_'
   OR dc.definition = '('''')'
   OR dc.definition = '(N'''')')
  AND c.is_nullable = 0;

PRINT '--- 3c bis: ejemplos string vacio NOT NULL ---';
SELECT TOP 30 SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name AS col, dc.definition AS def
FROM sys.default_constraints dc
JOIN sys.columns c ON c.default_object_id = dc.object_id
JOIN sys.tables t ON t.object_id = c.object_id
WHERE (dc.definition = '('''')' OR dc.definition = '(N'''')')
  AND c.is_nullable = 0;

PRINT '--- 3d: ejemplos GETDATE() (no UTC) en tablas criticas ---';
SELECT TOP 30 SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name AS col, dc.definition AS def
FROM sys.default_constraints dc
JOIN sys.columns c ON c.default_object_id = dc.object_id
JOIN sys.tables t ON t.object_id = c.object_id
WHERE UPPER(dc.definition) LIKE '%GETDATE%' AND UPPER(dc.definition) NOT LIKE '%GETUTCDATE%'
ORDER BY t.name;
