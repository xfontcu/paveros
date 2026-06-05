-- =============================================================================
-- INV-COMP-FMECA-AP-CONSISTENT: FMECA severity>=7 obliga Action Priority=H (safety override)
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V616 Director 2026-05-31 Â· Concilio TOP #7 Â· AIAG-VDA PFMEA 2019 Â§5.4
--   Mecanismo:    Invariante nightly + validaciÃ³n frontend al guardar FMECA.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Todo componente de troquel con fmeca_severity >= 7 debe tener action_priority = 'H'. AIAG-VDA PFMEA 2019 Â§5.4: severity alta (impacto seguridad/regulatorio) es override absoluto del AP independientemente de Occurrence y Detection.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_components WHERE fmeca_severity >= 7 AND action_priority IS NOT NULL AND action_priority <> 'H'
