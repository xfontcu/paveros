SET NOCOUNT ON;
-- audit_ledger detalle: estructura
PRINT '--- audit_ledger en cada schema (debe ser solo 1?) ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla,
       (SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id=t.object_id AND p.index_id IN (0,1)) AS rows_,
       (SELECT i.type_desc FROM sys.indexes i WHERE i.object_id=t.object_id AND i.index_id IN (0,1)) AS estructura
FROM sys.tables t
WHERE t.name LIKE 'audit_ledger%' OR t.name LIKE 'audit_log%' OR t.name LIKE 'audit_trail%';

PRINT '--- staff en multiples schemas? ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla
FROM sys.tables t
WHERE t.name LIKE '%staff%' OR t.name LIKE '%employee%' OR t.name LIKE '%personal%' OR t.name LIKE '%user%';
