SET NOCOUNT ON;
-- V64 Smart Coding tipo unico exigible: pero hay 4 tipos position_code y 4 revision_code
-- Tabla canonica engineering.die_components: char(4) / char(2)
-- Tabla canonica maintenance.spare_part_inventory: varchar(4) / varchar(10)
-- Verificar tipos exactos para forenseo
PRINT '--- TIPOS EXACTOS position_code ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name,
       ty.name+'('+CAST(CASE WHEN ty.name LIKE 'n%' THEN c.max_length/2 ELSE c.max_length END AS varchar(5))+')' AS tipo,
       c.is_nullable AS null_ok, c.collation_name
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE c.name = 'position_code'
ORDER BY tabla;

PRINT '--- TIPOS EXACTOS revision_code ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name,
       ty.name+'('+CAST(CASE WHEN ty.name LIKE 'n%' THEN c.max_length/2 ELSE c.max_length END AS varchar(5))+')' AS tipo,
       c.is_nullable AS null_ok, c.collation_name
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE c.name = 'revision_code'
ORDER BY tabla;

PRINT '--- TIPOS EXACTOS smart_code* ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name,
       ty.name+'('+CAST(CASE WHEN ty.name LIKE 'n%' THEN c.max_length/2 ELSE c.max_length END AS varchar(5))+')' AS tipo,
       c.is_nullable AS null_ok
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE c.name LIKE '%smart_code%' OR c.name = 'v64_code'
ORDER BY c.name, tabla;
