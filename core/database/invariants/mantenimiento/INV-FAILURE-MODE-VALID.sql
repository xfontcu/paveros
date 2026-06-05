-- =============================================================================
-- INV-FAILURE-MODE-VALID: Todo fallo de componente apunta a modo de fallo activo ISO 14224
-- =============================================================================
--   Categoria:    mantenimiento
--   Severidad:    HIGH
--   ERS seccion:  ISO 14224 Â§A.3
--   Biblia ref:   V618 Director 2026-05-31 Concilio TOP#8 ISO 14224
--   Mecanismo:    FK + Query nightly Â· Informe averÃ­as IATF Â§10.2
--   Activa:       1 (activa)
--
-- Descripcion:
--   engineering.component_failures.failure_mode_id debe referenciar siempre a master.failure_modes.is_active=1. Un modo de fallo desactivado no debe aceptar nuevos registros (dato histÃ³rico preservado).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.component_failures cf INNER JOIN master.failure_modes fm ON fm.id = cf.failure_mode_id WHERE fm.is_active = 0   AND cf.created_at >= DATEADD(DAY, -30, SYSUTCDATETIME())
