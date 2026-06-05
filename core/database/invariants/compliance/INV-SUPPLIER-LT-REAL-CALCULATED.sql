-- =============================================================================
-- INV-SUPPLIER-LT-REAL-CALCULATED: Proveedor preferido debe tener lead time real calculado
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    MEDIUM
--   ERS seccion:  BD
--   Biblia ref:   V615 Director 2026-05-31 Â· Concilio TOP #4 Â· MRP/planificaciÃ³n
--   Mecanismo:    Worker recÃ¡lculo semanal + invariante nightly.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Todo registro en component_supplier_alternatives con is_preferred=1 e is_active=1 debe tener lead_time_days_real_avg NOT NULL cuando last_calculated_at no es NULL. Un proveedor preferido sin LT real impide planificaciÃ³n MRP fiable. Worker Python recalcula semanalmente desde historial de recepciones.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM engineering.component_supplier_alternatives
WHERE is_primary = 1
  AND is_active = 1
  AND last_calculated_at IS NOT NULL
  AND lead_time_days_real_avg IS NULL
