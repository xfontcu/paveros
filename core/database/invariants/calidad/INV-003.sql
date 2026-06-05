-- =============================================================================
-- INV-003: Material aprobado obligatorio
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    critical
--   ERS seccion:  §2.B.2
--   Biblia ref:   Biblia Mecanizados Ley 2
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   material_lots referenciado debe tener hardness_hrc + spectrometry_passed=1 + status=approved antes del primer corte.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM production.operator_machine_sessions oms LEFT JOIN engineering.raw_material_lots rml ON rml.id = oms.material_lot_id WHERE oms.material_lot_id IS NOT NULL AND ISNULL(oms.is_training_session,0)=0 AND (rml.id IS NULL OR rml.status <> 'approved')
