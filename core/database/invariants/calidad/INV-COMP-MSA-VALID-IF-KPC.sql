-- =============================================================================
-- INV-COMP-MSA-VALID-IF-KPC: Componentes KPC/AP-H deben tener GR&R â‰¤ 30% (AIAG MSA Â§4)
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V635 Director 2026-05-31 Â· Sprint H3 Concilio Â· AIAG MSA 4Âª ed. Â§4 Â· IATF 16949 Â§8.3.3.3
--   Mecanismo:    Invariante nightly. El worker MSA actualiza last_grr_percent al cerrar cada estudio. Alerta en dashboard KPC cuando gauge_r_and_r_acceptable = 0.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Todo componente de troquel con characteristic_class IN ('KPC','KCC','SC') o action_priority = 'H' que tenga last_grr_percent declarado, debe tener last_grr_percent <= 30.00. GR&R > 30% indica sistema de medida inaceptable (AIAG MSA 4Âª ed. Â§4). La organizaciÃ³n debe reemplazar el instrumento o redefinir el proceso de medida antes de continuar usando la caracterÃ­stica como criterio de aceptaciÃ³n de producto. IATF 16949 Â§8.3.3.3: los KPC requieren anÃ¡lisis MSA en el APQP.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_components WHERE is_active = 1   AND last_grr_percent IS NOT NULL   AND last_grr_percent > 30.00   AND (         (characteristic_class IS NOT NULL AND characteristic_class IN ('KPC','KCC','SC'))         OR action_priority = 'H'       )
