-- =============================================================================
-- INV-019: Inmutabilidad tarifa maquina
-- =============================================================================
--   Categoria:    financiero
--   Severidad:    critical
--   ERS seccion:  §5
--   Biblia ref:   Biblia §V
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   machine_rate_eur_hour cambio dispara trigger que cierra periodo + abre nuevo en machine_rate_history.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM master.machines m
WHERE m.is_active = 1
  AND NOT EXISTS (
      SELECT 1 FROM master.machine_rate_history mrh
      WHERE mrh.machine_id = m.id
  )
