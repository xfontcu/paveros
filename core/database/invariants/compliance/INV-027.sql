-- =============================================================================
-- INV-027: Solo una version current
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    high
--   ERS seccion:  §4
--   Biblia ref:   VDA 6.3
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   Por instruction_id, max 1 version con is_current=1.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM (
    SELECT instruction_id
    FROM engineering.work_instruction_versions
    WHERE is_current = 1
    GROUP BY instruction_id
    HAVING COUNT(*) > 1
) x
