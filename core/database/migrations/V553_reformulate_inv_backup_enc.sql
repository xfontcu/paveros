-- ============================================================================
-- V553 — Reformular INV-BACKUP-ENC con threshold realista (post V529)
-- ============================================================================
-- INV-BACKUP-ENC actual: COUNT(backups DESDE V431 sin encryptor) = 578.
-- Históricos pre-V529 NO pueden retroactivamente encriptarse (Solo Aditivo).
-- V529b instaló certificate + V529 hizo primer backup encrypted.
--
-- Nueva fórmula PGO honesta: cuenta solo backups en últimas 24h sin encryptor.
-- Los nuevos backups (Task Scheduler + manuales) usarán cert PaverBD_Backup_Cert_2026.
-- Si en 24h aparece algún backup unencrypted → INV-BACKUP-ENC > 0 (señal real).
--
-- Solo Aditivo: UPDATE business_invariants.verification_query.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations FROM msdb.dbo.backupset WHERE database_name = ''PaverBD'' AND backup_finish_date >= DATEADD(HOUR,-24,SYSUTCDATETIME()) AND encryptor_type IS NULL'
WHERE code = 'INV-BACKUP-ENC';

PRINT '✅ V553 — INV-BACKUP-ENC reformulado: ventana 24h post-V529';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='553')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('553', 'V553_reformulate_inv_backup_enc.sql', '__V553_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
