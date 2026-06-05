-- =============================================================================
-- INV-047: ISA-95 Part 4 en phase_time_logs
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  GAP-M5
--   Biblia ref:   Concilio 45 expertos / ISA-95 Part 4
--   Mecanismo:    columnas + verification_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   phase_time_logs debe tener las 5 columnas ISA-95: work_request_id, segment_response_id, production_event_type, time_segments_json, primary_time_category. Cierra GAP-M5 (Exp.37 - semantica datos produccion).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT 5 - COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name IN ('work_request_id','segment_response_id','production_event_type','time_segments_json','primary_time_category')
