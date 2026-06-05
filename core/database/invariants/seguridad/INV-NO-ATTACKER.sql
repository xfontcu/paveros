-- =============================================================================
-- INV-NO-ATTACKER: Sin SQL logins con nombre attacker_*
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-009 / ADR-010
--   Biblia ref:   Forense FORENSE-4 (2026-05-24) â€” P0-05
--   Mecanismo:    sp_check_all_invariants nightly + query master.sys.server_principals
--   Activa:       1 (activa)
--
-- Descripcion:
--   Pen-test 2026-03-28 dejÃ³ 100 logins attacker_0..99 + sonnet_impl/prod. V417 limpia. ReapariciÃ³n = brecha.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM master.sys.server_principals WHERE name LIKE 'attacker[_]%' OR name IN ('sonnet_impl','sonnet_prod')
