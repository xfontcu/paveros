-- =============================================================================
-- INV-DOC-RETENTION: Retencion documental minima 5 anos IATF
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   IATF 16949 seccion 7.5.3.1
--   Mecanismo:    V448 + politica backup V431. Nightly check.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Documentos tipo plano_aprobado/plano_2d/certificado_lote/certificado_material no pueden tener retention_date menor a created_at + 5 anos. IATF 16949 seccion 7.5.3.1.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM maintenance.documents WHERE document_type IN ('plano_aprobado','plano_2d','certificado_lote','certificado_material') AND retention_date IS NOT NULL AND retention_date < DATEADD(YEAR, 5, created_at) AND is_active=1
