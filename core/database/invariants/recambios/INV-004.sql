-- =============================================================================
-- INV-004: Recambios criticos disponibles
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    high
--   ERS seccion:  §2.B.3
--   Biblia ref:   Biblia Mecanizados
--   Mecanismo:    sp_validation
--   Activa:       1 (activa)
--
-- Descripcion:
--   No iniciar tirada si hay punzones criticos con vida<20% o longitud<minima.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM engineering.v_component_wear_status ws
JOIN engineering.dies d ON d.id = ws.die_id
WHERE d.is_active = 1
  AND d.is_demo_data = 0
  AND (
      ws.regrind_pct >= 80
      OR (ws.minimum_safe_length_mm > 0
          AND ws.current_length_mm < ws.minimum_safe_length_mm)
  )
