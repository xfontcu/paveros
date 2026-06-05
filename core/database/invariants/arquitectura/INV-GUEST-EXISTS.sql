-- =============================================================================
-- INV-GUEST-EXISTS: GUEST_INVESTIGADOR L1 activo (Director crea)
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  V474
--   Biblia ref:   Director 2026-05-25 â€” OpciÃ³n C dev-login. Solo Director crea usuarios.
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       0 (inactiva)
--
-- Descripcion:
--   Dev-login OpciÃ³n C fallback. Cuando Director cree un staff con employee_code='GUEST_INVEST' y rol L1 Investigador, esta invariante valida que sigue activo. is_active=0 hasta que Director cree.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'GUEST_INVEST' AND is_active = 1) THEN 0 ELSE 1 END AS violations
