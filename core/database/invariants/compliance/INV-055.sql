-- =============================================================================
-- INV-055: DMS document_references + trigger cierre OF
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  R2
--   Biblia ref:   Biblia V26 / Concilio 45 expertos
--   Mecanismo:    tabla + trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   dms.document_references debe existir + trigger maintenance.trg_mfg_order_closure_doc_required activo. Cierra Regresion V26 R2 (Exp.14 Escriba). Aplica solo a OFs creadas post-V371 (cutoff).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('dms.document_references','U') IS NULL THEN 1 ELSE 0 END + CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE name='trg_mfg_order_closure_doc_required' AND parent_id=OBJECT_ID('maintenance.manufacturing_orders') AND is_disabled=0) THEN 0 ELSE 1 END
