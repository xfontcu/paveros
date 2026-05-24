SET NOCOUNT ON;
-- EXTRA: FK apuntando a heap (mal padre)
PRINT '--- FK que apuntan a un padre HEAP ---';
SELECT COUNT(*) AS fk_padre_heap
FROM sys.foreign_keys fk
WHERE EXISTS (
  SELECT 1 FROM sys.indexes i
  WHERE i.object_id = fk.referenced_object_id AND i.type = 0
)
AND NOT EXISTS (
  SELECT 1 FROM sys.indexes i
  WHERE i.object_id = fk.referenced_object_id AND i.type IN (1,5)
);

-- columnas FK con CASCADE en cadena
PRINT '--- columnas FK referenciando tabla critica (staff, dies, work_orders) ---';
SELECT TOP 20
  OBJECT_SCHEMA_NAME(fk.parent_object_id)+'.'+OBJECT_NAME(fk.parent_object_id) AS hijo,
  fk.name,
  fk.delete_referential_action_desc AS on_delete
FROM sys.foreign_keys fk
WHERE OBJECT_NAME(fk.referenced_object_id) IN ('staff','dies','work_orders','companies','manufacturing_orders')
  AND fk.delete_referential_action <> 0
ORDER BY OBJECT_NAME(fk.referenced_object_id), hijo;

PRINT '--- # de FK por tabla padre (top 20) ---';
SELECT TOP 20
  OBJECT_SCHEMA_NAME(referenced_object_id)+'.'+OBJECT_NAME(referenced_object_id) AS padre,
  COUNT(*) AS n_fks_entrantes
FROM sys.foreign_keys
GROUP BY referenced_object_id
ORDER BY COUNT(*) DESC;
