-- =============================================================================
-- INV-051: Trigger lessons_learned automatico por anomalia
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  GAP-M10
--   Biblia ref:   Concilio 45 expertos / ISO 30401
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   maintenance.trg_ptl_lessons_on_anomaly debe existir y estar habilitado para generar lessons_learned automaticamente cuando una sesion cerrada supera el 200% del estimated_minutes. Cierra GAP-M10 (Exp.39 ISO 30401 Gestion Conocimiento). El proyecto sentinel rdi.research_projects con id 00000000-0000-0000-0000-A1A1A1A1A1A1 agrupa las lecciones autogeneradas.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE name='trg_ptl_lessons_on_anomaly' AND parent_id=OBJECT_ID('maintenance.phase_time_logs') AND is_disabled=0) AND EXISTS (SELECT 1 FROM rdi.research_projects WHERE id='00000000-0000-0000-0000-A1A1A1A1A1A1') THEN 0 ELSE 1 END
