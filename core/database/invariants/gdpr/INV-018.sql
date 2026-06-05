-- =============================================================================
-- INV-018: GDPR preserva trazabilidad financiera
-- =============================================================================
--   Categoria:    gdpr
--   Severidad:    critical
--   ERS seccion:  §6
--   Biblia ref:   GDPR Art.17
--   Mecanismo:    sp_validation
--   Activa:       1 (activa)
--
-- Descripcion:
--   Anonimizar staff PRESERVA staff.id (foreign keys de costes historicos siguen funcionando).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM rrhh.staff
WHERE is_anonymized = 1
  AND id IS NULL
