-- ============================================================================
-- V529b — Hotfix EXPIRY_DATE format + CREATE CERTIFICATE + BACKUP
-- ============================================================================
-- V529 falló: EXPIRY_DATE = '2076-05-28' → error 190 "fecha no válida".
-- SQL Server prefiere 'YYYYMMDD' sin separadores en EXPIRY_DATE.
--
-- Usage:
--   sqlcmd -S localhost -E -v KEY_PWD="<48-char>" -i V529b_create_cert_only.sql
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE master;
GO

IF NOT EXISTS (SELECT 1 FROM sys.certificates WHERE name = 'PaverBD_Backup_Cert_2026')
BEGIN
    CREATE CERTIFICATE PaverBD_Backup_Cert_2026
        WITH SUBJECT = 'PaverBD Backup Encryption Certificate V529 2026',
             EXPIRY_DATE = '20760528';
    PRINT '   + CERTIFICATE PaverBD_Backup_Cert_2026 creada (expiry 2076-05-28)';
END
ELSE PRINT '   = CERTIFICATE ya existe';
GO

-- BACKUP CERTIFICATE + private key a F:/PaverOS/database/security/
IF EXISTS (SELECT 1 FROM sys.certificates WHERE name = 'PaverBD_Backup_Cert_2026')
BEGIN
    BACKUP CERTIFICATE PaverBD_Backup_Cert_2026
      TO FILE = 'F:\PaverOS\database\security\PaverBD_Backup_Cert_2026.cer'
      WITH PRIVATE KEY (
        FILE = 'F:\PaverOS\database\security\PaverBD_Backup_Cert_2026.pvk',
        ENCRYPTION BY PASSWORD = '$(KEY_PWD)'
      );
    PRINT '   + Certificate exportado + .pvk encrypted con KEY_PWD';
END
GO

-- Auto-registro V529
IF NOT EXISTS (SELECT 1 FROM PaverBD.dbo.migration_history WHERE version='529')
INSERT INTO PaverBD.dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('529', 'V529_backup_encryption_cert.sql + V529b_create_cert_only.sql',
        '__V529b_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

USE PaverBD;
GO
PRINT '✅ V529b APLICADA — Certificate + .cer/.pvk en F:\PaverOS\database\security\';
PRINT '⚠️ COPIAR .cer/.pvk + passwords a Iron Mountain INMEDIATAMENTE (Constitución §4.6.4)';
GO
