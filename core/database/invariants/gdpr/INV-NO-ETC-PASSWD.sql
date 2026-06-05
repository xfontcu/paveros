-- =============================================================================
-- INV-NO-ETC-PASSWD: Sin vista v_os_etc_passwd ni equivalente
-- =============================================================================
--   Categoria:    gdpr
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-010
--   Biblia ref:   Forense FORENSE-4 (2026-05-24) â€” P0-19
--   Mecanismo:    sp_check_all_invariants nightly + scan sys.views
--   Activa:       1 (activa)
--
-- Descripcion:
--   Vista metafÃ³rica /etc/passwd expone id+code+nombre+email+dept de 78 staff sin RLS. Vector exfiltraciÃ³n PII.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.views WHERE name IN ('v_os_etc_passwd','v_etc_passwd','v_user_dump')
