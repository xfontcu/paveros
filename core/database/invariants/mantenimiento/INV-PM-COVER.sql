-- =============================================================================
-- INV-PM-COVER: Cobertura PM: toda maquina activa con schedule preventivo
-- =============================================================================
--   Categoria:    mantenimiento
--   Severidad:    high
--   ERS seccion:  Mant.Prev.PM-COV
--   Biblia ref:   Dictamen Concilio 2026-05-25 â€” Experto 1 Preventivo, Gap #5
--   Mecanismo:    BD detectiva â€” no bloquea, detecta y expone al Director via calc.v_maintenance_gaps_dashboard
--   Activa:       1 (activa)
--
-- Descripcion:
--   Cuenta de maquinas activas en master.machines que NO tienen al menos 1 maintenance_schedule activo (target_machine_id = machine.id AND is_active=1). Resultado 0 = todas las maquinas tienen plan PM. Gap actual esperado: ~112 maquinas sin cobertura.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM master.machines m WHERE m.is_active = 1 AND NOT EXISTS (    SELECT 1 FROM maintenance.maintenance_schedules ms     WHERE ms.target_machine_id = m.id AND ms.is_active = 1)
