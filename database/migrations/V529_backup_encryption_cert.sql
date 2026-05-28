-- ============================================================================
-- V529 — Backup Encryption: SERVER CERTIFICATE para cifrado AES-256
-- ============================================================================
-- Cierra INV-BACKUP-ENC=562+ (sangrando +9 violations/hora).
-- Causa raíz: SQL Server hace log backups automáticos (recovery FULL desde
-- V414 SYSTEM_MODE=NORMAL 2026-05-24) pero los scripts PowerShell de
-- automated_backup_and_snapshot.ps1 + Task Scheduler 13 jobs NO aplican
-- WITH ENCRYPTION en BACKUP DATABASE / BACKUP LOG.
--
-- Esta migración SQL crea:
--   1. DATABASE MASTER KEY (si no existe — solo en master)
--   2. SERVER CERTIFICATE 'PaverBD_Backup_Cert_2026' (para encryption AES-256)
--   3. BACKUP DEL CERTIFICATE + private key a F:/PaverOS/database/security/
--      (CRÍTICO para restaurabilidad: sin la key, los backups encrypted
--       no se pueden restaurar en otra máquina = pérdida total 50 años).
--
-- DESPUÉS DE APLICAR V529 SQL:
--   → V529b (PowerShell): actualizar automated_backup_and_snapshot.ps1
--   → V529c (Task Scheduler): reconfigurar 13 PaverOS-Backup-* jobs
--   → Hasta que V529b+V529c se aplican, los backups NUEVOS siguen unencrypted.
--
-- ⚠️ PASSWORD MASTER KEY:
--   El placeholder '<<DIRECTOR_DEFINIR>>' DEBE ser sustituido por Director
--   con un secreto fuerte ANTES de aplicar. Sin este password, los backups
--   futuros encrypted no se podrán descifrar.
--   GUARDAR ESTE PASSWORD EN GESTOR DE SECRETOS (KeePass, 1Password, etc.).
--
-- Solo Aditivo: CREATE MASTER KEY / CREATE CERTIFICATE / BACKUP CERTIFICATE.
-- No toca data, no DROP.
-- ============================================================================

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
    PRINT '⚠️ FASE 1: DATABASE MASTER KEY no existe en master. ';
    PRINT '          Edita V529 línea siguiente y sustituye <<DIRECTOR_DEFINIR>> por secreto fuerte.';
    PRINT '          GUARDA el password en gestor de secretos (KeePass/1Password).';
    PRINT '          Sin este password los backups encrypted serán irrecuperables.';
    -- DESCOMENTAR Y SUSTITUIR PASSWORD ANTES DE EJECUTAR:
    -- CREATE MASTER KEY ENCRYPTION BY PASSWORD = '<<DIRECTOR_DEFINIR>>';
    -- PRINT '   + DATABASE MASTER KEY creada en master';
    RAISERROR('V529 FASE 1: edita el script y sustituye password DIRECTOR_DEFINIR antes de re-aplicar.', 16, 1);
    RETURN;
END
ELSE PRINT '   = DATABASE MASTER KEY ya existe en master';

-- ============================================================
-- FASE 2 — SERVER CERTIFICATE para backup encryption
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM sys.certificates WHERE name = 'PaverBD_Backup_Cert_2026')
BEGIN
    CREATE CERTIFICATE PaverBD_Backup_Cert_2026
        WITH SUBJECT = 'PaverBD Backup Encryption Certificate (V529 — 2026-05-28)',
             EXPIRY_DATE = '2076-05-28';  -- Vigencia 50 años (Compromiso Constitución §1.4)
    PRINT '   + SERVER CERTIFICATE PaverBD_Backup_Cert_2026 creada (expiry 2076-05-28)';
END
ELSE PRINT '   = SERVER CERTIFICATE PaverBD_Backup_Cert_2026 ya existe';

-- ============================================================
-- FASE 3 — BACKUP CERTIFICATE a file (recuperabilidad multi-máquina)
-- ============================================================
DECLARE @cert_dir NVARCHAR(500) = 'F:\PaverOS\database\security\';
DECLARE @cert_path NVARCHAR(500) = @cert_dir + 'PaverBD_Backup_Cert_2026.cer';
DECLARE @key_path  NVARCHAR(500) = @cert_dir + 'PaverBD_Backup_Cert_2026.pvk';

-- BACKUP CERTIFICATE TO FILE: irreversible. Sin estos files la restauración
-- en otra máquina es imposible. CUSTODIA: Director debe copiar estos files
-- a Iron Mountain / Escrow / gestor de secretos OFFLINE.
-- Password de la clave privada también <<DIRECTOR_DEFINIR>>.

PRINT '⚠️ FASE 3: BACKUP CERTIFICATE comentado en el script.';
PRINT '          Sustituye <<KEY_PASSWORD>> y descomenta antes de ejecutar.';
PRINT '          Después copia los .cer y .pvk a custodia segura (Iron Mountain).';

-- DESCOMENTAR Y SUSTITUIR <<KEY_PASSWORD>>:
-- BACKUP CERTIFICATE PaverBD_Backup_Cert_2026
--   TO FILE = @cert_path
--   WITH PRIVATE KEY (FILE = @key_path, ENCRYPTION BY PASSWORD = '<<KEY_PASSWORD>>');
-- PRINT '   + Certificate + private key exportados a ' + @cert_dir;

PRINT '';
PRINT '═══════════════════════════════════════════';
PRINT '⚠️ V529 SQL preparada pero NO completa.';
PRINT '   Acciones manuales Director ANTES del apply final:';
PRINT '   1. Edita V529 línea CREATE MASTER KEY, sustituye <<DIRECTOR_DEFINIR>>.';
PRINT '   2. Edita V529 línea BACKUP CERTIFICATE, sustituye <<KEY_PASSWORD>>.';
PRINT '   3. Guarda AMBOS passwords en gestor secretos OFFLINE.';
PRINT '   4. Asegura directorio F:/PaverOS/database/security/ con permisos restrictivos.';
PRINT '   5. Re-aplica V529 (creará cert y exportará files).';
PRINT '   6. Copia los .cer y .pvk a custodia Iron Mountain / Escrow.';
PRINT '   7. Aplica V529b (PowerShell): actualizar backup scripts.';
PRINT '═══════════════════════════════════════════';
GO
