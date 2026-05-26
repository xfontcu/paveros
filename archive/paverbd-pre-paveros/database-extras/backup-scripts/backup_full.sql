-- Backup FULL — ejecución diaria 02:00 vía SQL Agent / Task Scheduler
-- Path destino: F:\PaverBD\production\database\backups\full\
-- Naming: PaverBD_FULL_YYYYMMDD_HHMMSS.bak
-- Política: retención 30 días (limpieza manual o vía script paralelo)

DECLARE @ts NVARCHAR(20) = REPLACE(REPLACE(CONVERT(NVARCHAR(20), SYSUTCDATETIME(), 120),' ','_'),':','');
DECLARE @path NVARCHAR(500) = 'F:\PaverBD\production\database\backups\full\PaverBD_FULL_' + @ts + '.bak';

BACKUP DATABASE [PaverBD]
TO DISK = @path
WITH COMPRESSION, CHECKSUM, INIT,
     NAME = N'PaverBD-FULL-Backup',
     STATS = 10;

-- Verificar integridad inmediatamente
RESTORE VERIFYONLY FROM DISK = @path WITH CHECKSUM;

-- Log al maintenance.backup_test_log
INSERT INTO maintenance.backup_test_log (backup_type, file_path, completed_at, verify_status)
VALUES ('FULL', @path, SYSUTCDATETIME(), 'verified');
