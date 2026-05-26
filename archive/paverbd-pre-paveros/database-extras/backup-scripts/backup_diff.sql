-- Backup DIFFERENTIAL — ejecución cada 6 horas
-- Path destino: F:\PaverBD\production\database\backups\diff\
-- Naming: PaverBD_DIFF_YYYYMMDD_HHMMSS.bak

DECLARE @ts NVARCHAR(20) = REPLACE(REPLACE(CONVERT(NVARCHAR(20), SYSUTCDATETIME(), 120),' ','_'),':','');
DECLARE @path NVARCHAR(500) = 'F:\PaverBD\production\database\backups\diff\PaverBD_DIFF_' + @ts + '.bak';

BACKUP DATABASE [PaverBD]
TO DISK = @path
WITH DIFFERENTIAL, COMPRESSION, CHECKSUM, INIT,
     NAME = N'PaverBD-DIFF-Backup',
     STATS = 10;

RESTORE VERIFYONLY FROM DISK = @path WITH CHECKSUM;

INSERT INTO maintenance.backup_test_log (backup_type, file_path, completed_at, verify_status)
VALUES ('DIFF', @path, SYSUTCDATETIME(), 'verified');
