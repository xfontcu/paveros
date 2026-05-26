/**
 * DIAGNÓSTICO TEAM 2: Identificar exactamente cuáles tablas tienen PK duplicados
 * Enfoque simple y directo - SSMS puro
 */

PRINT '=== IDENTIFICACIÓN DE POSIBLES PK DUPLICADOS ==='
PRINT 'Buscando patrones de duplicación en Primary Keys...'

-- Verificación 1: Tablas con solo 1 columna en PK (más propenso a duplicados)
SELECT
    t.name AS TableName,
    i.name AS PKIndexName,
    COUNT(ic.column_id) AS PKColumnCount,
    STRING_AGG(c.name, ', ') AS PKColumns
INTO #single_col_pks
FROM sys.tables t
JOIN sys.indexes i ON t.object_id = i.object_id AND i.is_primary_key = 1
JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
GROUP BY t.name, i.name
HAVING COUNT(ic.column_id) = 1
ORDER BY TableName

DECLARE @single_col_count INT = (SELECT COUNT(*) FROM #single_col_pks)
PRINT CONCAT('Tablas con PK de 1 columna (mayor riesgo): ', @single_col_count)
SELECT * FROM #single_col_pks

-- Verificación 2: Ejecutar DBCC CHECKDB (sin repair)
PRINT ''
PRINT 'Ejecutando integridad DB...'
DBCC CHECKDB (PaverBD) WITH NO_INFOMSGS

PRINT ''
PRINT '✅ DIAGNÓSTICO COMPLETADO'

DROP TABLE #single_col_pks
