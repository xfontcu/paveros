-- =============================================================================
-- INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH: PPAP aprobado si safe_launch released (IATF 8.3.4.4)
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    CRITICAL
--   ERS seccion:  BD
--   Biblia ref:   V632 Director 2026-05-31
--   Mecanismo:    No componentes released sin PPAP aprobado.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Si safe_launch_status=released entonces ppap_component_status debe ser approved o interim.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_components WHERE is_active = 1 AND safe_launch_status = 'released' AND ppap_component_status NOT IN ('approved', 'interim')
