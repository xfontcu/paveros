-- =============================================================================
-- INV-002: Mantenimiento al dia
-- =============================================================================
--   Categoria:    mantenimiento
--   Severidad:    LOW
--   ERS seccion:  §2.B.1
--   Biblia ref:   Biblia Mantenimiento Troqueles
--   Mecanismo:    sp_validation
--   Activa:       1 (activa)
--
-- Descripcion:
--   Mantenimiento ERP al dÃ­a. PolÃ­tica Director documentada en runbook. VerificaciÃ³n operativa, no tÃ©cnica. ADVISORY hasta worker auto-monitor.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.maintenance_schedules WHERE is_active=1 AND next_due_at < SYSUTCDATETIME()
