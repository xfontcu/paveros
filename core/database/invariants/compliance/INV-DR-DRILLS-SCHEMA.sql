-- =============================================================================
-- INV-DR-DRILLS-SCHEMA: compliance.dr_drills schema operativo (ISO 22301 Â§8.5)
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V602 ADR-027 ISO 22301
--   Mecanismo:    Tabla debe existir.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Worker 24 drill_scheduler depende. Si DROP â†’ BCP gap detectable.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('compliance.dr_drills') IS NULL THEN 1 ELSE 0 END AS violations
