-- =============================================================================
-- INV-032-V2: CHECK constraints todos trusted (excl v430_softlocks)
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    medium
--   ERS seccion:  ADR-008.2 + V430
--   Biblia ref:   V450c â€” desacopla del SP hardcoded
--   Mecanismo:    sp_check_all_invariants v5 dinÃ¡mico
--   Activa:       1 (activa)
--
-- Descripcion:
--   Reemplaza INV-032 hardcoded. v430_softlocks son intencionalmente CHECK(1=0) sobre audit_ledger huÃ©rfanos â€” NO regresiÃ³n.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.check_constraints WHERE (is_not_trusted=1 OR is_disabled=1) AND name NOT LIKE '%_v430_softlock'
