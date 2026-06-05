-- =============================================================================
-- INV-COMP-KPC-TOLERANCE-COMPLETE: KPC siempre con nominal + tolerancias definidas
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V613 Director 2026-05-31 Â· Concilio TOP #1 Â· IATF 16949 Â§8.3.3.1
--   Mecanismo:    Invariante nightly + validaciÃ³n frontend ComponentNew al guardar KPC.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Todo componente de troquel clasificado como KPC (Key Product Characteristic) debe tener nominal_value, tolerance_plus_um y tolerance_minus_um NOT NULL. Requisito IATF 16949 Â§8.3.3.1 â€” caracterÃ­sticas especiales documentadas.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_components WHERE characteristic_class = 'KPC' AND (nominal_value IS NULL OR tolerance_plus_um IS NULL OR tolerance_minus_um IS NULL)
