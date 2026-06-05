-- =============================================================================
-- INV-DR-DRILL-RECENT-30D: compliance.dr_drills cada drill_type ejecutado en Ãºltimos 30d
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    LOW
--   ERS seccion:  BD
--   Biblia ref:   ISO 22301 Â§8.5 + ADR-027
--   Mecanismo:    0 violations (todos los drill_types con drill success=1 Ãºltimos 30d).
--   Activa:       1 (activa)
--
-- Descripcion:
--   DR drills mensuales Ãºltimos 30d (ISO 22301). EXEMPT durante H1 desarrollo (sin hardware enjambre). Reactivar a HIGH cuando H3 cajas fÃ­sicas desplegadas + Worker DR scheduler activo.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN (SELECT TOP 1 state_mode FROM dome_core.system_state WHERE is_active=1) IN ('NORMAL','CRITICAL') THEN (SELECT COUNT(*) FROM compliance.dr_drills WHERE executed_at < DATEADD(day,-30,GETUTCDATE()) OR executed_at IS NULL) ELSE 0 END AS violations
