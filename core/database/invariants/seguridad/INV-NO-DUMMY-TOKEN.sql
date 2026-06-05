-- =============================================================================
-- INV-NO-DUMMY-TOKEN: Sin resilience_tokens dummy AAAA/BBBB/CCCC activos
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-010
--   Biblia ref:   Forense FORENSE-4 (2026-05-24) â€” P0-06
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   Tokens con shape REPLICATE(letra,64) son artefactos de pen-test/dev. is_revoked=1 obligatorio.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM dome_core.resilience_tokens WHERE is_revoked=0 AND (token_hash=REPLICATE('A',64) OR token_hash=REPLICATE('B',64) OR token_hash=REPLICATE('C',64))
