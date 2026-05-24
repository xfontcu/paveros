SET NOCOUNT ON;
-- temporales sin history clustered (todas las _History) y tablas systemversioned
PRINT '--- Tablas system_versioned activas ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla,
       t.temporal_type_desc,
       OBJECT_SCHEMA_NAME(t.history_table_id)+'.'+OBJECT_NAME(t.history_table_id) AS history_tbl
FROM sys.tables t
WHERE t.is_ms_shipped = 0 AND t.temporal_type_desc <> 'NON_TEMPORAL'
ORDER BY tabla;

PRINT '--- Estado de tablas History (clustered? rows?) ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS history_tbl,
       (SELECT type_desc FROM sys.indexes i WHERE i.object_id = t.object_id AND i.index_id IN (0,1)) AS estructura,
       (SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id=t.object_id AND p.index_id IN (0,1)) AS rows_
FROM sys.tables t
WHERE t.name LIKE '%[_]History'
ORDER BY history_tbl;
