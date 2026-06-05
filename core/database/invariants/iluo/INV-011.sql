-- =============================================================================
-- INV-011: Bypass ILUO requiere motivo
-- =============================================================================
--   Categoria:    iluo
--   Severidad:    high
--   ERS seccion:  §2.A
--   Biblia ref:   Biblia
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   Bypass por security_level >= 5 sin SESSION_CONTEXT(bypass_reason) sigue bloqueando + audit.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN (SELECT COUNT(*) FROM sys.triggers WHERE name IN ('trg_oms_iluo_check','trg_oms_iluo_check_update') AND parent_id = OBJECT_ID('production.operator_machine_sessions') AND is_disabled = 0) = 2 THEN 0 ELSE 1 END
