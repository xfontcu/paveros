-- =============================================================================
-- INV-IAM-USR-ACTIVE: dome_iam.users.staff_id solo a staff active
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    HIGH
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    invariant_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   Cada row dome_iam.users vivo debe apuntar a box00_adn.staff.is_active=1. Director #53 fix V516.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM dome_iam.users u JOIN box00_adn.staff s ON s.id = u.staff_id WHERE u.is_active = 1 AND s.is_active = 0 AND u.is_demo_data = 0 AND s.is_demo_data = 0
