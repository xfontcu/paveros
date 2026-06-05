-- =============================================================================
-- INV-001: Triple Check obligatorio antes de PLC arm
-- =============================================================================
--   Categoria:    triple_check
--   Severidad:    critical
--   ERS seccion:  §2.B
--   Biblia ref:   Biblia Mecanizados §2
--   Mecanismo:    sp_validation
--   Activa:       0 (inactiva)
--
-- Descripcion:
--   Toda solicitud de arranque PLC requiere Triple Check passed (Mantenimiento + Material + Recambios). Sin los 3 OK no se emite token de arm.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
None
