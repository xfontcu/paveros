-- =============================================================================
-- Forensic DB Audit 2026-05-23 — Búsqueda destructiva de bugs/incoherencias
-- =============================================================================
SET NOCOUNT ON;

PRINT '=== 1. TRIGGERS DISABLED (no se ejecutan) ===';
SELECT TOP 30
    OBJECT_SCHEMA_NAME(parent_id) + '.' + OBJECT_NAME(parent_id) AS tbl,
    name AS trigger_name
FROM sys.triggers
WHERE is_disabled = 1
ORDER BY tbl, name;

PRINT '';
PRINT '=== 2. TABLAS SIN PRIMARY KEY ===';
SELECT TOP 30 s.name + '.' + t.name AS tbl
FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE NOT EXISTS (
    SELECT 1 FROM sys.indexes i
    WHERE i.object_id = t.object_id AND i.is_primary_key = 1
)
AND t.is_ms_shipped = 0
ORDER BY tbl;

PRINT '';
PRINT '=== 3. FKs SIN ÍNDICE EN LA COLUMNA HIJA (performance ALTO) ===';
SELECT TOP 30
    OBJECT_SCHEMA_NAME(fk.parent_object_id) + '.' + OBJECT_NAME(fk.parent_object_id) AS tbl,
    fk.name AS fk_name,
    COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS col
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
WHERE NOT EXISTS (
    SELECT 1
    FROM sys.index_columns ic
    WHERE ic.object_id = fkc.parent_object_id
      AND ic.column_id = fkc.parent_column_id
      AND ic.key_ordinal = 1
)
ORDER BY tbl, fk_name;

PRINT '';
PRINT '=== 4. CHECK CONSTRAINTS NO CONFIABLES (potential silent violations) ===';
SELECT TOP 30
    OBJECT_SCHEMA_NAME(parent_object_id) + '.' + OBJECT_NAME(parent_object_id) AS tbl,
    name AS check_constraint
FROM sys.check_constraints
WHERE is_not_trusted = 1
ORDER BY tbl, name;

PRINT '';
PRINT '=== 5. FKs NO CONFIABLES (rows pueden violar FK) ===';
SELECT TOP 30
    OBJECT_SCHEMA_NAME(parent_object_id) + '.' + OBJECT_NAME(parent_object_id) AS tbl,
    name AS fk_constraint
FROM sys.foreign_keys
WHERE is_not_trusted = 1
ORDER BY tbl, name;

PRINT '';
PRINT '=== 6. DUPLICADOS POTENCIALES master.* por nombre (case-insensitive) ===';
SELECT 'materials' AS tabla, name, COUNT(*) AS dup_count
FROM master.materials WHERE is_active=1
GROUP BY name HAVING COUNT(*) > 1;
SELECT 'suppliers' AS tabla, name, COUNT(*) AS dup_count
FROM master.suppliers WHERE is_active=1
GROUP BY name HAVING COUNT(*) > 1;
SELECT 'coatings' AS tabla, name, COUNT(*) AS dup_count
FROM master.coatings WHERE is_active=1
GROUP BY name HAVING COUNT(*) > 1;

PRINT '';
PRINT '=== 7. DUPLICADOS engineering.dies por die_number ===';
SELECT die_number, COUNT(*) AS dup_count
FROM engineering.dies
GROUP BY die_number HAVING COUNT(*) > 1;

PRINT '';
PRINT '=== 8. ROWS HUÉRFANAS die_components con die_id inexistente ===';
SELECT COUNT(*) AS huerfanos
FROM engineering.die_components dc
WHERE NOT EXISTS (SELECT 1 FROM engineering.dies d WHERE d.id = dc.die_id);

PRINT '';
PRINT '=== 9. ROWS HUÉRFANAS part_analysis con component_def_id inexistente ===';
SELECT COUNT(*) AS huerfanos
FROM engineering.part_analysis pa
WHERE NOT EXISTS (SELECT 1 FROM engineering.die_components dc WHERE dc.id = pa.component_def_id);

PRINT '';
PRINT '=== 10. TABLAS SIN FILAS (deuda?) — TOP 20 con > 0 columnas ===';
SELECT TOP 20 s.name + '.' + t.name AS tbl, SUM(p.rows) AS rows_count
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
WHERE t.is_ms_shipped = 0
GROUP BY s.name, t.name
HAVING SUM(p.rows) = 0
ORDER BY tbl;

PRINT '';
PRINT '=== 11. ÍNDICES MUY FRAGMENTADOS (>50% frag) — TOP 10 ===';
SELECT TOP 10
    OBJECT_SCHEMA_NAME(ips.object_id) + '.' + OBJECT_NAME(ips.object_id) AS tbl,
    i.name AS idx_name,
    CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,2)) AS frag_pct,
    ips.page_count
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i ON i.object_id = ips.object_id AND i.index_id = ips.index_id
WHERE ips.avg_fragmentation_in_percent > 50
  AND ips.page_count > 100
ORDER BY ips.avg_fragmentation_in_percent DESC;
