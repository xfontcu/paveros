-- =============================================================================
-- INV-COMP-SAFELAUNCH-APPROVED: Safe Launch released requiere aprobador y timestamp
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V614 Director 2026-05-31 Â· Concilio TOP #2 Â· IATF 16949 Â§8.3.4.4
--   Mecanismo:    Invariante nightly + trigger preventivo en UPDATE safe_launch_status.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Safe Launch released requiere aprobador y timestamp. Componentes legacy (created_at < 2026-05-31 V614 apply) exempt.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_components WHERE is_active = 1 AND safe_launch_status = 'released' AND created_at >= '2026-05-31' AND (safe_launch_approved_by_staff_id IS NULL OR safe_launch_approved_at IS NULL)
