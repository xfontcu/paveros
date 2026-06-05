-- =============================================================================
-- INV-028: Trazabilidad VDA 6.3 completa (post-V228)
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    high
--   ERS seccion:  8.5
--   Biblia ref:   -
--   Mecanismo:    Trigger production.trg_oms_vda63_check + UI Triple Check (V245) bloquea checkout sin trazabilidad
--   Activa:       1 (activa)
--
-- Descripcion:
--   Sesiones OMS finalizadas DESPUES de aplicar V228 deben tener CNC program + material lot. Datos pre-V228 (anteriores a 2026-04-01) son legacy aceptado.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM production.operator_machine_sessions s WHERE s.ended_at IS NOT NULL AND s.ended_at >= '2026-04-01' AND ISNULL(s.is_training_session,0)=0 AND (s.cnc_program_name IS NULL OR s.material_lot_id IS NULL)
