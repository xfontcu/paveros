-- =============================================================================
-- INV-SPARE-COHERENT: V478: recambios coherentes MDCT 4.3.36
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    medium
--   ERS seccion:  4.3.36 MDCT v6.4
--   Biblia ref:   MDCT 4.3.36
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   is_spare_part_effective=1 debe corresponder a combinaciÃ³n vÃ¡lida (component_category Ã— mdct_subcategory) catalogada en master.spare_part_categories con is_spare=1.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):

SELECT COUNT(*) AS violations
FROM engineering.die_components dc
LEFT JOIN master.spare_part_categories spc
    ON  spc.component_category = dc.component_category
    AND (spc.mdct_subcategory = dc.mdct_subcategory OR spc.mdct_subcategory IS NULL)
    AND spc.is_active = 1
WHERE dc.is_active = 1
  AND dc.is_spare_part_effective = 1
  AND (spc.is_spare <> 1 OR spc.is_spare IS NULL)
