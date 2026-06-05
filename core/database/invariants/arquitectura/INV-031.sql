-- =============================================================================
-- INV-031: Foreign Keys 100% trusted
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  ERS-2.3
--   Biblia ref:   Biblia Arquitecto Datos cap.4 - referential integrity
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda FK debe estar verificada por el motor (is_not_trusted=0). Si una FK queda WITH NOCHECK tras un import o reload, el optimizador no puede usarla para eliminar joins ni garantizar integridad referencial.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1
