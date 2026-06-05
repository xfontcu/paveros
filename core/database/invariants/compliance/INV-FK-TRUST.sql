-- =============================================================================
-- INV-FK-TRUST: All FKs trusted
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   V279-V287
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   No FK puede estar WITH NOCHECK / not_trusted.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM sys.foreign_keys
WHERE is_not_trusted = 1
