-- =============================================================================
-- INV-VISI-IMPORT-AUD: V479: cada die_components de origen VISI tiene job auditado
-- =============================================================================
--   Categoria:    audit
--   Severidad:    high
--   ERS seccion:  V479 MDCT 4.3.36
--   Biblia ref:   MDCT 4.3.35-36 traceabilidad recambios
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   Todo registro engineering.die_components creado vÃ­a import VISI (extraction_method=visi_*) debe tener trazabilidad en engineering.visi_import_job_components con accepted_by_director=1 y inserted_component_id apuntando al componente.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_components dc WHERE dc.is_active=1 AND dc.extraction_method LIKE 'visi_%' AND NOT EXISTS (SELECT 1 FROM engineering.visi_import_job_components jc WHERE jc.inserted_component_id = dc.id AND jc.accepted_by_director = 1)
