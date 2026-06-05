-- =============================================================================
-- INV-IATF-DOC-COV: IATF Doc Coverage Class A
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   IATF 16949 seccion 8.3.5.2 + Manual MDCT v6.3
--   Mecanismo:    V448 trigger tr_drawing_approved_cascade + INV nightly. Proc quality.sp_generate_iatf_doc_package reporta cobertura.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Cada die_component wear_class=A activo debe tener al menos un die_drawing aprobado. IATF 16949 seccion 8.3.5.2 + Manual MDCT v6.3. Estado actual: 904 Class A componentes, 0 con drawing (seeds). Se resuelve con datos reales en Fase Operativa. | V459: deuda Director â€” requiere acciÃ³n externa (drawings fÃ­sicos / Task Scheduler scripts / V430 Fase 2 refactor 698 triggers).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM calc.v_component_doc_compliance v WHERE wear_class='A' AND has_approved_drawing=0 AND component_active=1 AND EXISTS (SELECT 1 FROM engineering.die_components dc WHERE dc.id = v.component_def_id AND ISNULL(dc.is_demo_data, 1) = 0)
