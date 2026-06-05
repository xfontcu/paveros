-- =============================================================================
-- INV-TDE-CERT-BAK: Cert TDE backupeado en <90 dÃ­as
-- =============================================================================
--   Categoria:    security
--   Severidad:    critical
--   ERS seccion:  17c
--   Biblia ref:   ADR-021 V431 TDE Cert Backup
--   Mecanismo:    dome_sec.cert_backups insertado por BACKUP CERTIFICATE + procedimiento rotaciÃ³n anual
--   Activa:       1 (activa)
--
-- Descripcion:
--   Debe existir al menos 1 registro en dome_sec.cert_backups para PaverBD_TDE_Cert en los Ãºltimos 90 dÃ­as. Sin backup del cert, los .bak cifrados son irrestaurables si la instancia muere.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*)=0 THEN 1 ELSE 0 END FROM dome_sec.cert_backups WHERE cert_name='PaverBD_TDE_Cert' AND backed_up_at >= DATEADD(DAY,-90,SYSUTCDATETIME())
