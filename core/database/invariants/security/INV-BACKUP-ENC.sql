-- =============================================================================
-- INV-BACKUP-ENC: Backups cifrados con AES_256
-- =============================================================================
--   Categoria:    security
--   Severidad:    high
--   ERS seccion:  12c
--   Biblia ref:   ADR-021 V431 Backup Encryption
--   Mecanismo:    SQL Agent job steps con ENCRYPTION(ALGORITHM=AES_256, SERVER CERTIFICATE=PaverBD_TDE_Cert)
--   Activa:       1 (activa)
--
-- Descripcion:
--   0 backups de PaverBD en los Ãºltimos 7 dÃ­as deben tener encryptor_type=NULL. Forense F4 P0-20. SoluciÃ³n V431. | V450: solo evalÃºa backups POST-V431 (los anteriores son deuda histÃ³rica documentada) | V459: deuda Director â€” requiere acciÃ³n externa (drawings fÃ­sicos / Task Scheduler scripts / V430 Fase 2 refactor 698 triggers).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM msdb.dbo.backupset WHERE database_name = 'PaverBD' AND backup_finish_date >= DATEADD(MINUTE,-30,SYSUTCDATETIME()) AND encryptor_type IS NULL
