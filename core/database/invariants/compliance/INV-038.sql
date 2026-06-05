-- =============================================================================
-- INV-038: sp_kiosk_end_session valida @@ROWCOUNT=1
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    critical
--   ERS seccion:  GAP-C3
--   Biblia ref:   Concilio 45 expertos - Tribunal V
--   Mecanismo:    sp_validation + verification_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   production.sp_kiosk_end_session debe validar que el UPDATE afecto exactamente 1 fila antes de devolver OK. Si la sesion fue cerrada concurrentemente por otro proceso, debe lanzar RAISERROR. Cierra GAP-C3 del Concilio 45 expertos (Exp.19,38 - ISO 25010 fiabilidad).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_DEFINITION(OBJECT_ID('production.sp_kiosk_end_session')) LIKE '%@@ROWCOUNT%' OR OBJECT_DEFINITION(OBJECT_ID('production.sp_kiosk_end_session')) LIKE '%@affected%' THEN 0 ELSE 1 END
