-- =============================================================================
-- INV-009: Bloqueo ILUO en INSERT
-- =============================================================================
--   Categoria:    iluo
--   Severidad:    high
--   ERS seccion:  §2.A
--   Biblia ref:   Biblia RRHH §3
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   Operario sin nivel ILUO requerido NO puede iniciar sesion en una maquina con requisito ILUO configurado.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_oms_iluo_check' AND parent_id = OBJECT_ID('production.operator_machine_sessions') AND is_disabled = 0) THEN 0 ELSE 1 END
