-- =============================================================================
-- INV-OF-VALID-STATE: OFs solo en estados validos ciclo V446
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    critical
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    CHECK ck_mfg_orders_status + trigger TR_mfg_status_machine V446
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda manufacturing_order activa debe tener status IN (draft, active, paused, completed, cancelled). Ciclo armonizado V446: trigger TR_mfg_status_machine reescrito.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.manufacturing_orders WHERE status NOT IN ('draft','active','paused','completed','cancelled')
