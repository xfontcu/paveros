-- =============================================================================
-- INV-DEPT-STAFF: Cadena staff a caja-cupula completa
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    critical
--   ERS seccion:  -
--   Biblia ref:   Director 2026-05-24: cada usuario por caja+cupula segun empresa+depto
--   Mecanismo:    verification_query nightly + trigger preventivo BEFORE INSERT/UPDATE staff (futuro)
--   Activa:       1 (activa)
--
-- Descripcion:
--   Todo staff activo debe ser alcanzable via cadena staff.department_id -> departments -> nexus.boxes (scope_type=department) -> dome_core.cupula_scopes. Sin excepciones. Garantiza RLS coherente, autorizacion correcta, observabilidad.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM box00_adn.staff s WHERE s.is_active=1 AND (s.department_id IS NULL OR NOT EXISTS (SELECT 1 FROM box00_adn.departments d JOIN nexus.boxes b ON b.scope_type='department' AND b.scope_id=d.id AND b.is_active=1 JOIN dome_core.cupula_scopes cs ON cs.id=b.cupula_scope_id AND cs.is_active=1 WHERE d.id=s.department_id AND d.is_active=1))
