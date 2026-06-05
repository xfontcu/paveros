-- =============================================================================
-- INV-COMP-PCF-DECLARED-IF-HIGH-VOLUME: Componentes de alto volumen/masa sin PCF declarado
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    LOW
--   ERS seccion:  BD
--   Biblia ref:   V629 Director 2026-05-31 Concilio TOP #10 ISO 14067:2018 Â§6.3.3
--   Mecanismo:    Invariante nightly + PCF Export worker
--   Activa:       1 (activa)
--
-- Descripcion:
--   Componentes activos con quantity >= 10 unidades por troquel O mass_kg >= 1 deben tener pcf_carbon_kg_cradle_to_gate declarado. SegÃºn ISO 14067 Â§6.3.3 el PCF debe cubrir >95% de la masa del producto. Los componentes de alto consumo (tornillerÃ­a masiva, placas base) dominan la huella total del troquel. Advisory â€” no bloquea pero genera aviso en informe PCF Export.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_components dc WHERE dc.is_active = 1   AND (dc.quantity >= 10 OR dc.mass_kg >= 1)   AND dc.pcf_carbon_kg_cradle_to_gate IS NULL
