SET NOCOUNT ON;
-- Verificacion segunda de eje 4: FK leading column index
PRINT '--- FK con cantidad de columnas > 1 ---';
SELECT COUNT(*) AS fks_multicol
FROM (
  SELECT fk.object_id, COUNT(*) AS n
  FROM sys.foreign_keys fk
  JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
  GROUP BY fk.object_id
  HAVING COUNT(*) > 1
) x;

-- chequear: para FK multicol, indice cubre TODAS las cols en orden
PRINT '--- FK multi-col sin cobertura completa (orden importa) ---';
WITH fk_signature AS (
  SELECT fk.object_id AS fk_id,
         OBJECT_SCHEMA_NAME(fk.parent_object_id)+'.'+OBJECT_NAME(fk.parent_object_id) AS hijo,
         fk.parent_object_id AS tid,
         STUFF((SELECT ','+CAST(fkc2.parent_column_id AS varchar(10))
                FROM sys.foreign_key_columns fkc2
                WHERE fkc2.constraint_object_id = fk.object_id
                ORDER BY fkc2.constraint_column_id
                FOR XML PATH('')),1,1,'') AS fk_sig
  FROM sys.foreign_keys fk
),
idx_signature AS (
  SELECT i.object_id AS tid, i.index_id,
         STUFF((SELECT ','+CAST(ic2.column_id AS varchar(10))
                FROM sys.index_columns ic2
                WHERE ic2.object_id = i.object_id AND ic2.index_id = i.index_id AND ic2.is_included_column = 0
                ORDER BY ic2.key_ordinal
                FOR XML PATH('')),1,1,'') AS idx_sig
  FROM sys.indexes i
  WHERE i.type IN (1,2,5,6)
)
SELECT COUNT(DISTINCT fs.fk_id) AS fk_no_cubiertas
FROM fk_signature fs
WHERE NOT EXISTS (
  SELECT 1 FROM idx_signature isig
  WHERE isig.tid = fs.tid
    AND (isig.idx_sig = fs.fk_sig OR isig.idx_sig LIKE fs.fk_sig + ',%')
);
