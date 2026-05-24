SET NOCOUNT ON;
-- EXTRA: tablas zombie sospechosas (_backup, _old, _pre_, _temp, _tmp, _v1, _v2 ...)
PRINT '--- tablas zombie sospechosas ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla,
       (SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id=t.object_id AND p.index_id IN (0,1)) AS rows_,
       t.create_date
FROM sys.tables t
WHERE t.is_ms_shipped = 0
  AND (t.name LIKE '%_backup%' OR t.name LIKE '%_old%' OR t.name LIKE '%_pre_%'
    OR t.name LIKE '%_temp%' OR t.name LIKE '%_tmp%' OR t.name LIKE '%_legacy%'
    OR t.name LIKE '%_obsolete%' OR t.name LIKE '%_deprecated%'
    OR t.name LIKE '%_v[0-9]%' OR t.name LIKE '%test%' OR t.name LIKE '%trial%'
    OR t.name LIKE '%_archived%' OR t.name LIKE 'baseline.%' OR t.name LIKE 'tmp_%')
ORDER BY rows_ DESC;

PRINT '--- schemas con n_tablas < 4 (huerfanos potenciales) ---';
SELECT SCHEMA_NAME(t.schema_id) AS sch, COUNT(*) AS n_tbl
FROM sys.tables t
WHERE t.is_ms_shipped = 0
GROUP BY t.schema_id
HAVING COUNT(*) < 4
ORDER BY n_tbl;
