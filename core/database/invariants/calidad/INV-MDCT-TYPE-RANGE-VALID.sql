-- =============================================================================
-- INV-MDCT-TYPE-RANGE-VALID: master.mdct_component_types FK a mdct_position_ranges activos
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V606 Director 2026-05-31 Manual MDCT v6.4 maestro
--   Mecanismo:    No existe tipo MDCT activo apuntando a rango deshabilitado.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Todo tipo MDCT v6.4 activo debe apuntar a un rango activo manual seccion 4.3.1.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM master.mdct_component_types t INNER JOIN engineering.mdct_position_ranges r ON r.id = t.mdct_range_id WHERE t.is_active = 1 AND r.is_active = 0
