-- =============================================================================
-- INV-GUEST-OFF: guest user sin CONNECT en PaverBD
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    HIGH
--   ERS seccion:  ADR-010
--   Biblia ref:   Forense FORENSE-4 (2026-05-24)
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   guest enabled = entry point sin auth. Mejor prÃ¡ctica Microsoft: REVOKE CONNECT FROM guest en TODAS las DBs usuario.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN HAS_PERMS_BY_NAME(NULL, NULL, 'CONNECT', 'guest', 'DATABASE PRINCIPAL') = 1 THEN 1 ELSE 0 END AS violations
