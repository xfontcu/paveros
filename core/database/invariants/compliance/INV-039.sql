-- =============================================================================
-- INV-039: CHR snapshot estrictamente positivo
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    critical
--   ERS seccion:  GAP-C4
--   Biblia ref:   Concilio 45 expertos - Tribunal II
--   Mecanismo:    check_constraint + verification_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   chr_snapshot_eur_hour debe ser > 0 (no 0, no negativo, no NULL en phase_time_logs). Si v_cet_por_empleado devuelve NULL/0 el calculo de coste queda corrupto silenciosamente. Cierra GAP-C4 del Concilio 45 expertos (Exp.2 - calidad del dato de entrada).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT (SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE chr_snapshot_eur_hour <= 0) + (SELECT COUNT(*) FROM maintenance.work_order_operation_staff WHERE chr_snapshot_eur_hour <= 0) + (SELECT COUNT(*) FROM maintenance.work_order_operations WHERE chr_snapshot_eur_hour <= 0) + (SELECT COUNT(*) FROM maintenance.work_orders WHERE chr_snapshot_eur_hour <= 0) + (SELECT COUNT(*) FROM production.time_entries WHERE chr_snapshot_eur_hour <= 0) + (SELECT COUNT(*) FROM production.production_runs WHERE chr_snapshot_eur_hour <= 0)
