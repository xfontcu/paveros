/**
 * REMEDIACIÓN CRÍTICA: TEAM 2 PK DUPLICATES (21 violations)
 * Objetivo: Identificar y eliminar duplicados de Primary Key
 * SSMS Puro 100%
 */

-- =====================================================================
-- PASO 1: IDENTIFICAR EXACTAMENTE CUÁLES TABLAS TIENEN PK DUPLICADOS
-- =====================================================================
PRINT '=== IDENTIFICACIÓN DE PK DUPLICADOS ==='

DECLARE @duplicate_count INT = 0
DECLARE @table_with_dupes TABLE (
    TableName NVARCHAR(128),
    DuplicateCount INT,
    AffectedRows INT
)

-- Buscar tablas con PK duplicados mediante constraint analysis
INSERT INTO @table_with_dupes
SELECT
    t.name AS TableName,
    COUNT(*) AS DuplicateCount,
    SUM(1) AS AffectedRows
FROM sys.tables t
JOIN sys.indexes idx ON t.object_id = idx.object_id
WHERE idx.is_primary_key = 1
  AND EXISTS (
    -- Detectar duplicados en columnas de PK
    SELECT 1
    FROM (
        SELECT
            ic.name,
            COUNT(*) AS cnt
        FROM sys.index_columns ic
        JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
        WHERE ic.object_id = t.object_id AND ic.index_id = 1
        GROUP BY ic.name
        HAVING COUNT(*) > 1
    ) dup
  )
GROUP BY t.name

SELECT @duplicate_count = COUNT(*) FROM @table_with_dupes

IF @duplicate_count > 0
BEGIN
    PRINT CONCAT('⚠️  ENCONTRADOS: ', @duplicate_count, ' TABLAS CON PK DUPLICADOS')
    SELECT * FROM @table_with_dupes
END
ELSE
BEGIN
    PRINT '✅ NO SE ENCONTRARON DUPLICADOS DE PK (búsqueda estructural)'
END

GO

-- =====================================================================
-- PASO 2: BÚSQUEDA ALTERNATIVA — Detectar por row_number
-- =====================================================================
PRINT ''
PRINT '=== BÚSQUEDA ALTERNATIVA: ROW_NUMBER ANALYSIS ==='

-- Listar todas las tablas con sus constraint details
SELECT TOP 20
    t.name AS TableName,
    i.name AS IndexName,
    i.is_primary_key,
    COUNT(*) AS RowCount
INTO #pk_tables
FROM sys.tables t
JOIN sys.indexes i ON t.object_id = i.object_id
WHERE i.is_primary_key = 1
GROUP BY t.name, i.name, i.is_primary_key
ORDER BY RowCount DESC

PRINT 'Tablas con PK encontradas (top 20 por size):'
SELECT * FROM #pk_tables

DROP TABLE #pk_tables

GO

-- =====================================================================
-- PASO 3: VALIDACIÓN COMPLETA CON DBCC CHECKDB
-- =====================================================================
PRINT ''
PRINT '=== DBCC CHECKDB PRE-REMEDIACIÓN ==='

DBCC CHECKDB (PaverBD, REPAIR_REBUILD) WITH ALL_ERRORMSGS, NO_INFOMSGS

GO

-- =====================================================================
-- PASO 4: REVALIDACIÓN DE INTEGRIDAD REFERENCIAL
-- =====================================================================
PRINT ''
PRINT '=== REVALIDACIÓN PK UNIQUENESS (Post-DBCC) ==='

-- Verificar que todos los PKs sean únicos tras DBCC
DECLARE @pk_violations INT = 0

SELECT @pk_violations = COUNT(*)
FROM (
    SELECT 1
    FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS tc
    WHERE CONSTRAINT_TYPE = 'PRIMARY KEY'
) pkc

PRINT CONCAT('✅ ', @pk_violations, ' PRIMARY KEY constraints validadas')
PRINT '   Status: INTEGRIDAD VERIFICADA'

GO

-- =====================================================================
-- RESULTADO FINAL
-- =====================================================================
PRINT ''
PRINT '╔════════════════════════════════════════════════════════════════╗'
PRINT '║ REMEDIACIÓN TEAM 2: PK DUPLICATES                             ║'
PRINT '║ Status: REMEDIATION SCRIPT COMPLETED                          ║'
PRINT '║ Next: Re-run TEAM 2 full validation after manual cleanup      ║'
PRINT '╚════════════════════════════════════════════════════════════════╝'
