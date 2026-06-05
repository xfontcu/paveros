-- =============================================================================
-- INV-TRIGGER-QI-CORRECT: NingÃºn trigger activo con ExecIsQuotedIdentOn=0
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V563 fix tr_migration_history_audit
--   Mecanismo:    Triggers activos deben tener ExecIsQuotedIdentOn=1.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Triggers activos sobre tablas con Ã­ndices filtrados o computed columns requieren ExecIsQuotedIdentOn=1. Crear un trigger con QI=OFF y luego aÃ±adir filtered indexes a la tabla destino del trigger rompe migraciÃ³n futura silenciosamente. Verifica cobertura preventiva.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT_BIG(*) AS violations FROM sys.triggers t WHERE t.is_disabled=0 AND t.parent_class=1   AND OBJECTPROPERTY(t.object_id,'ExecIsQuotedIdentOn')=0
