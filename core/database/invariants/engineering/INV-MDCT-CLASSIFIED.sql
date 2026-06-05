-- =============================================================================
-- INV-MDCT-CLASSIFIED: MDCT 4.3.1: 100% componentes clasificados por posición
-- =============================================================================
--   Categoria:    engineering
--   Severidad:    high
--   ERS seccion:  4.3.1 MDCT v6.4
--   Biblia ref:   Manual MDCT 4.3.1 Especificaciones de posiciones
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   Cada engineering.die_components con position_code numérico válido debe tener mdct_layer != UNKNOWN. Posiciones fuera rango 1000-3999 son drift de codificación que requiere revisión Ingeniería.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.v_components_mdct_classified WHERE is_active=1 AND mdct_layer=N'UNKNOWN'
