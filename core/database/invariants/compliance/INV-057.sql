-- =============================================================================
-- INV-057: dst_offset en tablas temporales criticas
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  GAP-M1
--   Biblia ref:   Concilio 45 expertos
--   Mecanismo:    columnas
--   Activa:       1 (activa)
--
-- Descripcion:
--   phase_time_logs y operator_machine_sessions deben tener dst_offset SMALLINT NOT NULL para que cualquier auditor en 2075 pueda reconstruir el huso horario real del evento. Cierra GAP-M1 (Exp.23).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT 2 - (SELECT COUNT(*) FROM sys.columns WHERE object_id IN (OBJECT_ID('maintenance.phase_time_logs'), OBJECT_ID('production.operator_machine_sessions')) AND name='dst_offset')
