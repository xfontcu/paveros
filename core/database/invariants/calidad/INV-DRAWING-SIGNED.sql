-- =============================================================================
-- INV-DRAWING-SIGNED: Drawings aprobados siempre firmados
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    critical
--   ERS seccion:  -
--   Biblia ref:   IATF 16949 seccion 7.5.3.2
--   Mecanismo:    V448 trigger tr_validate_engineer_signature_required + sp_publish_drawing enforce firma.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Ningun die_drawing status=approved/aprobado puede tener engineer_id NULL ni engineer_signature NULL. IATF 16949 seccion 7.5.3.2. Estado actual: 3 drawings aprobados sin firma (seeds legacy). El trigger tr_validate_engineer_signature_required bloquea nuevos casos.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_drawings WHERE status IN ('aprobado','approved') AND (engineer_id IS NULL OR engineer_signature IS NULL) AND is_active=1
