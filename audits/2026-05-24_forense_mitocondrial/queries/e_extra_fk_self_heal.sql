SET NOCOUNT ON;
-- BUSCAR: orphans (rows con FK apuntando a id que no existe en padre)
-- Solo para FK criticas (staff, dies, companies, machines)
PRINT '--- FK apuntando a box00_adn.staff con NULL permitido (zero-typing OK pero ?) ---';
SELECT
  OBJECT_SCHEMA_NAME(fk.parent_object_id)+'.'+OBJECT_NAME(fk.parent_object_id) AS hijo,
  c.name AS col,
  c.is_nullable AS null_ok,
  fk.name AS fk_name
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
JOIN sys.columns c ON c.object_id = fkc.parent_object_id AND c.column_id = fkc.parent_column_id
WHERE OBJECT_NAME(fk.referenced_object_id) = 'staff'
  AND OBJECT_SCHEMA_NAME(fk.referenced_object_id) = 'box00_adn'
  AND c.is_nullable = 1
ORDER BY hijo;
