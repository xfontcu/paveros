-- =============================================================================
-- V414 — Transparent Data Encryption (TDE) setup PREPARADO
-- =============================================================================
-- ⚠️ NO EJECUTAR sin OK Director + ventana de mantenimiento programada.
--
-- TDE encripta TODA la BD a nivel de archivo (no por filegroup). Tiempo
-- estimado para BD 25GB: ~30-60 minutos. Durante encryption:
--   - BD permanece online y accesible.
--   - IO escritura aumenta temporalmente.
--   - Pool watchdog puede detectar timeouts si conn tiene queries largas.
--
-- Pre-requisitos:
--   1. Backup completo previo (V414_backup.bak debe existir).
--   2. Recovery model FULL (TDE no requiere pero recomendado).
--   3. Almacenar certificate + private key en lugar seguro (NO en BD).
--      Sin el cert, BACKUP no se puede restaurar tras encryption.
--   4. Documentar password del private key en KeePass/vault.
--
-- Después de TDE ON:
--   - master.mdf permanece sin encriptar.
--   - PaverBD_v27.mdf + .ndf + .ldf todos encriptados at-rest.
--   - tempdb también se encripta automáticamente.
--   - Backups (.bak) salen encriptados.
--
-- Rollback (si necesario):
--   ALTER DATABASE PaverBD SET ENCRYPTION OFF;
--   -- esperar a que avg_encryption_state vuelva a 1 (decryption complete)
--   DROP DATABASE ENCRYPTION KEY;
-- =============================================================================

USE master;
GO

-- ─── 1. Master key (si no existe) ─────────────────────────────────────────
-- Password debe estar en KeePass del Director. Cambia 'STRONG_PWD_PLACEHOLDER'.
IF NOT EXISTS (SELECT 1 FROM sys.symmetric_keys WHERE name = '##MS_DatabaseMasterKey##')
BEGIN
    CREATE MASTER KEY ENCRYPTION BY PASSWORD = 'CHANGEME_BEFORE_RUN_2026_05_23!';
    PRINT 'Master key creada en master DB';
END
ELSE
    PRINT 'Master key ya existe en master DB';
GO

-- ─── 2. Certificate para TDE ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.certificates WHERE name = 'PaverBD_TDE_Cert')
BEGIN
    CREATE CERTIFICATE PaverBD_TDE_Cert
        WITH SUBJECT = 'PaverBD TDE Certificate 2026',
             EXPIRY_DATE = '2031-12-31';
    PRINT 'Certificate PaverBD_TDE_Cert creado (expira 2031-12-31)';
END
GO

-- ─── 3. Backup del certificate ⚠️ CRÍTICO ─────────────────────────────────
-- SIN este backup, los .bak encriptados no se pueden restaurar JAMÁS.
-- Guardar los 2 archivos en F:/PaverOS/database/secrets/ (NO en git).
BACKUP CERTIFICATE PaverBD_TDE_Cert
    TO FILE = N'F:\PaverOS\database\secrets\PaverBD_TDE_Cert.cer'
    WITH PRIVATE KEY (
        FILE = N'F:\PaverOS\database\secrets\PaverBD_TDE_Cert_PrivateKey.pvk',
        ENCRYPTION BY PASSWORD = 'CHANGEME_BEFORE_RUN_KEEPASS_2026!'
    );
PRINT 'Certificate backup en F:\PaverOS\database\secrets\ (CUSTODIA EXTERNA)';
GO

-- ─── 4. Database Encryption Key (DEK) en PaverBD ─────────────────────────
USE PaverBD;
GO

IF NOT EXISTS (SELECT 1 FROM sys.dm_database_encryption_keys WHERE database_id = DB_ID())
BEGIN
    CREATE DATABASE ENCRYPTION KEY
        WITH ALGORITHM = AES_256
        ENCRYPTION BY SERVER CERTIFICATE PaverBD_TDE_Cert;
    PRINT 'DEK creado (AES_256) en PaverBD';
END
GO

-- ─── 5. ACTIVAR TDE ⚠️ Inicia encryption asíncrona ────────────────────────
ALTER DATABASE PaverBD SET ENCRYPTION ON;
PRINT 'TDE ENCRYPTION ON — encryption en background. Monitorizar:';
PRINT '  SELECT encryption_state, percent_complete FROM sys.dm_database_encryption_keys WHERE database_id = DB_ID(''PaverBD'');';
PRINT '  encryption_state: 1=desencriptada, 2=en proceso, 3=encriptada, 5=descifrando, 6=cifrado de protector';
GO

-- ─── 6. Registrar en migration_history ────────────────────────────────────
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
VALUES (414, 'V414_tde_setup_PREPARED_NOT_APPLIED.sql', 'sha256:pending', SYSTEM_USER, SYSDATETIME(), 1);
GO
