-- =============================================================================
-- INV-SAGE-REC-UNIQ: Motor Sage Reconciliation unico y activo en calc.*
-- =============================================================================
--   Categoria:    financiero
--   Severidad:    high
--   ERS seccion:  ADR-019 / V440
--   Biblia ref:   V440 2026-05-24 Â· Concilio 47 expertos Â· Sage integration
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo motor_id='SAGE_REC' en calc.engine_registry. Motor canonico reconciliacion sage_pending_exports. Forense F8 P0-18. V440 2026-05-24.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id='SAGE_REC' AND is_active=1
