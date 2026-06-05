-- =============================================================================
-- INV-INTERCHANGE-GROUP-MIN-2-MEMBERS: Grupo intercambiabilidad con mÃ­nimo 2 miembros activos
-- =============================================================================
--   Categoria:    engineering
--   Severidad:    HIGH
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    nightly_check
--   Activa:       1 (activa)
--
-- Descripcion:
--   Todo engineering.interchangeability_groups activo debe tener al menos 2 miembros activos en die_component_group_memberships. Un grupo con <=1 miembro es un error de datos (IATF Â§7.1.4).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT g.group_code, g.name_es, COUNT(m.id) AS n_members FROM engineering.interchangeability_groups g LEFT JOIN engineering.die_component_group_memberships m     ON m.group_id = g.id AND m.is_active = 1 WHERE g.is_active = 1 GROUP BY g.id, g.group_code, g.name_es HAVING COUNT(m.id) < 2
