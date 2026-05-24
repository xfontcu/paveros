SET NOCOUNT ON;
-- Constitucional: V64 Smart Coding POS-REV-TRQ-LOTE deberia estar reflejado uniformemente
PRINT '--- columnas con "code" / "v64" / "smart_code": tipos distintos ---';
SELECT ty.name+'('+CAST(CASE WHEN ty.name LIKE 'n%' THEN c.max_length/2 ELSE c.max_length END AS varchar(5))+')' AS tipo,
       COUNT(*) AS n_cols,
       MAX(SCHEMA_NAME(t.schema_id)+'.'+t.name+'.'+c.name) AS ejemplo
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0
  AND ty.name IN ('nvarchar','varchar','char','nchar')
  AND (c.name = 'code' OR c.name LIKE 'v64%' OR c.name LIKE '%smart_code%' OR c.name = 'die_code'
       OR c.name = 'component_code' OR c.name LIKE '%_code')
GROUP BY ty.name, c.max_length
ORDER BY n_cols DESC;

PRINT '--- columnas posicion/revision/troquel/lote dispersas ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name AS col,
       ty.name+'('+CAST(CASE WHEN ty.name LIKE 'n%' THEN c.max_length/2 ELSE c.max_length END AS varchar(5))+')' AS tipo
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0
  AND (c.name LIKE 'pos%' OR c.name LIKE 'rev%' OR c.name LIKE '%troquel%'
       OR c.name LIKE '%lote%' OR c.name LIKE 'die_revision%')
  AND ty.name IN ('nvarchar','varchar','char','nchar')
ORDER BY c.name, tabla;
