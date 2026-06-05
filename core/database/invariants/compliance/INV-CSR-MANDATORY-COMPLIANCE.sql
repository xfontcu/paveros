-- =============================================================================
-- INV-CSR-MANDATORY-COMPLIANCE: CSR obligatorio sin cumplimiento activo detectado
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    nightly_check
--   Activa:       1 (activa)
--
-- Descripcion:
--   Ninguna CSR con severity='mandatory' puede tener un enlace activo (die_component_csr_links.is_active=1) en estado non_compliant sin generar una alarma en el panel de calidad. Esta condiciÃ³n bloquea homologaciones y puede comprometer la certificaciÃ³n IATF 16949 (Annex B Â§1.1).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT r.requirement_code, r.customer_name, r.title,     l.die_component_id, l.die_id, l.compliance_status FROM master.csr_requirements r JOIN engineering.die_component_csr_links l     ON l.csr_requirement_id = r.id AND l.is_active = 1 WHERE r.severity = 'mandatory'   AND r.is_active = 1   AND l.compliance_status = 'non_compliant'
