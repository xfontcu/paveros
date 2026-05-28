-- ============================================================================
-- V529 — Backup Encryption: MASTER KEY + SERVER CERTIFICATE para AES-256
-- ============================================================================
-- Cierra INV-BACKUP-ENC (último fail invariantes 2026-05-28).
--
-- USO (variables sqlcmd):
--   sqlcmd -S localhost -d PaverBD -E ^
--     -v MASTER_PWD="<48-char-secret>" ^
--     -v KEY_PWD="<48-char-secret>" ^
--     -i V529_backup_encryption_cert.sql
--
-- Passwords guardados en F:\PaverOS\.secrets\master_key_v529.txt (gitignored).
-- COPIAR a Iron Mountain / KeePass / gestor offline (Constitución §4.6.4 Escrow 50 años).
--
-- Sin passwords → backups encrypted irrecuperables = pérdida total 50 años.
--
-- Solo Aditivo: CREATE MASTER KEY + CREATE CERTIFICATE + BACKUP CERTIFICATE.
-- ============================================================================

-- Variables MASTER_PWD y KEY_PWD recibidas via sqlcmd -v MASTER_PWD="..." -v KEY_PWD="..."

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE master;
GO

-- ============================================================
-- FASE 1 — DATABASE MASTER KEY en master
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM sys.symmetric_keys WHERE name = '##MS_DatabaseMasterKey##')
BEGIN
    CREATE MASTER KEY ENCRYPTION BY PASSWORD = '$(MASTER_PWD)';
    PRINT '   + DATABASE MASTER KEY creada en master';
END
ELSE PRINT '   = DATABASE MASTER KEY ya existe';
GO

-- ============================================================
-- FASE 2 — SERVER CERTIFICATE para backup encryption
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM sys.certificates WHERE name = 'PaverBD_Backup_Cert_2026')
BEGIN
    CREATE CERTIFICATE PaverBD_Backup_Cert_2026
        WITH SUBJECT = 'PaverBD Backup Encryption Certificate V529 2026-05-28',
             EXPIRY_DATE = '2076-05-28';  -- 50 años Constitución §1.4
    PRINT '   + SERVER CERTIFICATE PaverBD_Backup_Cert_2026 creada (vigencia 2076-05-28)';
END
ELSE PRINT '   = SERVER CERTIFICATE PaverBD_Backup_Cert_2026 ya existe';
GO

-- ============================================================
-- FASE 3 — BACKUP CERTIFICATE + PRIVATE KEY a file
-- ============================================================
-- Sin este export, el certificate solo vive en esta máquina.
-- Si SQL Server reinstala / migra / falla disco → backups encrypted irrecuperables.
-- Custodia OFFLINE obligatoria.

DECLARE @cert_dir NVARCHAR(500) = 'F:\PaverOS\database\security\';
DECLARE @cert_path NVARCHAR(500) = @cert_dir + 'PaverBD_Backup_Cert_2026.cer';
DECLARE @key_path  NVARCHAR(500) = @cert_dir + 'PaverBD_Backup_Cert_2026.pvk';

-- Solo backup si los files NO existen (idempotente)
IF NOT EXISTS (SELECT * FROM sys.dm_os_file_exists(@cert_path) WHERE file_exists = 1)
BEGIN
    BACKUP CERTIFICATE PaverBD_Backup_Cert_2026
      TO FILE = 'F:\PaverOS\database\security\PaverBD_Backup_Cert_2026.cer'
      WITH PRIVATE KEY (
        FILE = 'F:\PaverOS\database\security\PaverBD_Backup_Cert_2026.pvk',
        ENCRYPTION BY PASSWORD = '$(KEY_PWD)'
      );
    PRINT '   + Certificate + private key exportados a F:\PaverOS\database\security\';
    PRINT '   ⚠️ COPIAR AHORA a Iron Mountain / KeePass / caja fuerte (Constitución §4.6.4)';
END
ELSE PRINT '   = Certificate ya exportado previamente';
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════════════════';
PRINT '✅ V529 SQL APLICADA — Master Key + Certificate listos';
PRINT '';
PRINT 'Próximo paso automático: el script automated_backup_and_snapshot.ps1';
PRINT 'ya usa WITH ENCRYPTION (ALGORITHM=AES_256, SERVER CERTIFICATE=...)';
PRINT '(commit 5060d75). Próximo backup Task Scheduler aplicará encryption.';
PRINT '';
PRINT 'INV-BACKUP-ENC cerrará gradualmente conforme se ejecuten backups nuevos';
PRINT '(metadata msdb.dbo.backupset.encryptor_type pasará de NULL → CERTIFICATE).';
PRINT '═══════════════════════════════════════════════════════════════════════════';
GO

-- Auto-registro V529 en migration_history
IF NOT EXISTS (SELECT 1 FROM PaverBD.dbo.migration_history WHERE version='529')
INSERT INTO PaverBD.dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('529', 'V529_backup_encryption_cert.sql', '__V529_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

USE PaverBD;
GO
