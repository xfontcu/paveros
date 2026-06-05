-- =============================================================================
-- INV-BACKUP-PATH-OK: Backup jobs apuntan a F:\PaverOS\ no F:\PaverBD\
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-002 / ADR-013
--   Biblia ref:   Forense FORENSE-6 (2026-05-24) â€” P0-07 (25 fallos / 7 dÃ­as)
--   Mecanismo:    sp_check_all_invariants nightly + scan msdb.sysjobsteps
--   Activa:       1 (activa)
--
-- Descripcion:
--   Post Big-Bang ADR-002 los paths antiguos F:\PaverBD\backups\ estÃ¡n muertos. Cualquier job que vuelva a apuntar allÃ­ = backup silenciosamente perdido.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM msdb.dbo.sysjobsteps WHERE command LIKE '%F:\PaverBD\backups\%'
