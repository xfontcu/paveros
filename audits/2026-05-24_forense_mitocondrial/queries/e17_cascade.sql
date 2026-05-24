SET NOCOUNT ON;
-- EJE 17: FK con CASCADE
SELECT
  SUM(CASE WHEN delete_referential_action = 1 THEN 1 ELSE 0 END) AS cascade_delete,
  SUM(CASE WHEN update_referential_action = 1 THEN 1 ELSE 0 END) AS cascade_update,
  SUM(CASE WHEN delete_referential_action = 2 THEN 1 ELSE 0 END) AS set_null_delete,
  SUM(CASE WHEN delete_referential_action = 3 THEN 1 ELSE 0 END) AS set_default_delete,
  COUNT(*) AS total_fk
FROM sys.foreign_keys;

PRINT '--- FK CASCADE delete detalle ---';
SELECT
  OBJECT_SCHEMA_NAME(fk.parent_object_id)+'.'+OBJECT_NAME(fk.parent_object_id) AS hijo,
  OBJECT_SCHEMA_NAME(fk.referenced_object_id)+'.'+OBJECT_NAME(fk.referenced_object_id) AS padre,
  fk.name
FROM sys.foreign_keys fk
WHERE fk.delete_referential_action = 1
ORDER BY hijo;
