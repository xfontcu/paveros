-- =============================================================================
-- INV-054: Retal valioso post-Nesting
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  GAP-M9
--   Biblia ref:   Concilio 45 expertos
--   Mecanismo:    tabla + fks
--   Activa:       1 (activa)
--
-- Descripcion:
--   engineering.nesting_reclaim debe existir con FKs trusted a strip_designs, of_component_phases y companies. Tipo de fase reclaim debe estar activo. Cierra GAP-M9 (Exp.9 Logistica).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('engineering.nesting_reclaim','U') IS NULL THEN 1 ELSE 0 END + CASE WHEN (SELECT COUNT(*) FROM sys.foreign_keys WHERE name IN ('FK_nr_strip_design','FK_nr_phase','FK_nr_company') AND is_not_trusted=0) = 3 THEN 0 ELSE 1 END + CASE WHEN EXISTS (SELECT 1 FROM master.manufacturing_phase_types WHERE code='reclaim' AND is_active=1) THEN 0 ELSE 1 END
