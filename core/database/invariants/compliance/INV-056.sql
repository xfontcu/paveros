-- =============================================================================
-- INV-056: Offboarding workflow automatizado
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  R3
--   Biblia ref:   Biblia V26 / Concilio 45 expertos
--   Mecanismo:    stored_procedure
--   Activa:       1 (activa)
--
-- Descripcion:
--   rrhh.sp_offboard_employee orquesta: plan transferencia + cierre sesiones OMS + revocar badges + chr_events + desactivar staff. Cierra Regresion V26 R3 (Exp.31 RRHH).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('rrhh.sp_offboard_employee','P') IS NULL THEN 1 ELSE 0 END
