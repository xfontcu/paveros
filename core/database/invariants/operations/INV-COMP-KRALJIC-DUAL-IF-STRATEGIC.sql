-- =============================================================================
-- INV-COMP-KRALJIC-DUAL-IF-STRATEGIC: Componentes estratÃ©gicos Kraljic con Ãºnico proveedor requieren dual-sourcing
-- =============================================================================
--   Categoria:    operations
--   Severidad:    HIGH
--   ERS seccion:  IATF Â§8.4.1
--   Biblia ref:   V617 Director 2026-05-31 Concilio TOP#5 Kraljic Risk
--   Mecanismo:    Query nightly Â· Dashboard IngenierÃ­a Â· Alerta IA Tier-1 Compras
--   Activa:       1 (activa)
--
-- Descripcion:
--   Todo componente clasificado como estratÃ©gico (kraljic_position='estrategico') con single_source_risk_flag=1 e is_dual_sourced=0 constituye un riesgo de suministro crÃ­tico. IATF Â§8.4.1 exige plan de mitigaciÃ³n documentado.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_components WHERE kraljic_position = 'estrategico'   AND single_source_risk_flag = 1   AND is_dual_sourced = 0   AND is_active = 1
