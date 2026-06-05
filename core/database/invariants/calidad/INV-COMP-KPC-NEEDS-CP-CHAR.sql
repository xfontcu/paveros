-- =============================================================================
-- INV-COMP-KPC-NEEDS-CP-CHAR: KPC obliga link a control_plan_characteristic (IATF 8.3.3.3)
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V633 Director 2026-05-31
--   Mecanismo:    KPC vinculado a CP characteristic.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Componente con characteristic_class=KPC debe estar vinculado a un control_plan_characteristic activo.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_components WHERE is_active = 1 AND characteristic_class = 'KPC' AND control_plan_characteristic_id IS NULL
