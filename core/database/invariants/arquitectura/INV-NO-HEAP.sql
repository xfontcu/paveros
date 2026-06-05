-- =============================================================================
-- INV-NO-HEAP: Tablas operativas no deben ser heap (sin clustered)
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    MEDIUM
--   ERS seccion:  BD
--   Biblia ref:   V570 close P2.4
--   Mecanismo:    Toda tabla operativa con >0 filas debe tener clustered.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Detecta tablas operativas con index_id=0 (heap) y >0 filas. Excluye tablas _History (system-versioning), staging y dome_monitoring. Heap sin justificaciÃ³n hace lectura masiva costosa, IO no contiguo, page splits frecuentes. Recomendable: aÃ±adir clustered index o PK clustered.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT_BIG(*) AS violations FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id JOIN sys.indexes i ON i.object_id = t.object_id AND i.index_id = 0 JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1) WHERE t.is_ms_shipped = 0 AND p.rows > 0   AND t.name NOT LIKE '%_History'   AND s.name NOT IN ('staging','dome_monitoring','telemetry','tmp')
