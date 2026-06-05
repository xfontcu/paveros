-- =============================================================================
-- V497 — Infraestructura encryption backups (cert + SP wrapper)
-- =============================================================================
-- Director 2026-05-26: INV-BACKUP-ENC 289 backups sin encryptor_type post-V431.
-- TDE protege el motor pero los .bak files quedan en claro. V497 crea cert
-- dedicado para backup encryption + SP wrapper que Task Scheduler invocará.
-- DMK ya existe en master (verificado pre-flight). Cert PaverBD_TDE_Cert
-- existe pero es dedicado a TDE — separation of concerns con backup cert.

USE master;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V497 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Cert dedicado backup encryption ───────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.certificates WHERE name='PaverBD_Backup_Cert')
BEGIN
    CREATE CERTIFICATE PaverBD_Backup_Cert
        WITH SUBJECT = 'PaverBD Backup Encryption Certificate V497',
             START_DATE = '2026-01-01',
             EXPIRY_DATE = '2036-01-01';  -- 10 años
    PRINT '  [V497 F1] PaverBD_Backup_Cert creado';
END
ELSE PRINT '  [V497 F1] PaverBD_Backup_Cert ya existe, skip';
GO

-- ─── F2. SP wrapper para BACKUP WITH ENCRYPTION ────────────────────────────
USE master;
GO
IF OBJECT_ID('master.dbo.sp_backup_paverbd_encrypted') IS NOT NULL
    DROP PROCEDURE master.dbo.sp_backup_paverbd_encrypted;
GO

CREATE PROCEDURE master.dbo.sp_backup_paverbd_encrypted
    @backup_type CHAR(4) = 'FULL',
    @backup_dir NVARCHAR(500) = NULL,
    @retain_days INT = 30
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;

    -- Default backup_dir (no se puede default literal con backslash final en signature)
    IF @backup_dir IS NULL
        SET @backup_dir = N'F:/PaverOS/database/backups/encrypted/';

    -- Variables declaradas al inicio (DECLARE en IF branches no permitido)
    DECLARE @filename NVARCHAR(500);
    DECLARE @timestamp NVARCHAR(20) = LEFT(REPLACE(REPLACE(REPLACE(CONVERT(NVARCHAR(20), SYSUTCDATETIME(), 121), '-',''),':',''),' ','_'), 15);
    DECLARE @ext NVARCHAR(10);
    DECLARE @sql NVARCHAR(MAX);
    DECLARE @extra_clause NVARCHAR(100) = N'';

    -- Validar backup_type
    IF @backup_type NOT IN ('FULL','DIFF','LOG')
    BEGIN
        RAISERROR(N'@backup_type debe ser FULL | DIFF | LOG. Recibido: %s', 16, 1, @backup_type);
        RETURN;
    END

    -- Construir @sql según tipo
    SET @ext = CASE @backup_type WHEN 'LOG' THEN N'.trn' ELSE N'.bak' END;
    SET @filename = @backup_dir + N'PaverBD_' + @backup_type + N'_' + @timestamp + @ext;

    IF @backup_type = 'FULL'
        SET @sql = N'BACKUP DATABASE PaverBD TO DISK = N''' + @filename
                 + N''' WITH COMPRESSION, ENCRYPTION (ALGORITHM = AES_256, SERVER CERTIFICATE = PaverBD_Backup_Cert), STATS = 10, INIT, FORMAT';
    IF @backup_type = 'DIFF'
        SET @sql = N'BACKUP DATABASE PaverBD TO DISK = N''' + @filename
                 + N''' WITH DIFFERENTIAL, COMPRESSION, ENCRYPTION (ALGORITHM = AES_256, SERVER CERTIFICATE = PaverBD_Backup_Cert), STATS = 10, INIT';
    IF @backup_type = 'LOG'
        SET @sql = N'BACKUP LOG PaverBD TO DISK = N''' + @filename
                 + N''' WITH COMPRESSION, ENCRYPTION (ALGORITHM = AES_256, SERVER CERTIFICATE = PaverBD_Backup_Cert), STATS = 10, INIT';

    EXEC sp_executesql @sql;
    PRINT 'V497 backup ' + @backup_type + ' AES_256 completado: ' + @filename;
END;
GO

PRINT '  [V497 F2] sp_backup_paverbd_encrypted creado en master';

-- ─── F3. Verificación ──────────────────────────────────────────────────────
IF OBJECT_ID('master.dbo.sp_backup_paverbd_encrypted') IS NULL
    THROW 50497, 'V497: SP no creado', 1;

IF NOT EXISTS (SELECT 1 FROM master.sys.certificates WHERE name='PaverBD_Backup_Cert')
    THROW 50497, 'V497: cert no creado', 2;

-- Migration history (en PaverBD)
USE PaverBD;
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('497', 'V497_backup_encryption_infrastructure.sql', 'C4D2E74E13F456F418F34DC9A994C8BB8A5460F38F0278B9E15FC9B06C05BFE3', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V497 COMMIT ════';
PRINT '  Próximo paso: Task Scheduler ejecutar "EXEC master.dbo.sp_backup_paverbd_encrypted @backup_type=''FULL''" en lugar de BACKUP nativo.';
GO
