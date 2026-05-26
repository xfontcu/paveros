-- Backup LOG — ejecución cada 15 minutos (RPO 15min)
-- Path destino: F:\PaverBD\production\database\backups\log\
-- Naming: PaverBD_LOG_YYYYMMDD_HHMMSS.trn
-- IMPORTANTE: requiere recovery model FULL en PaverBD (no SIMPLE)

DECLARE @ts NVARCHAR(20) = REPLACE(REPLACE(CONVERT(NVARCHAR(20), SYSUTCDATETIME(), 120),' ','_'),':','');
DECLARE @path NVARCHAR(500) = 'F:\PaverBD\production\database\backups\log\PaverBD_LOG_' + @ts + '.trn';

BACKUP LOG [PaverBD]
TO DISK = @path
WITH COMPRESSION, CHECKSUM, INIT, NAME = N'PaverBD-LOG-Backup';

-- Verificar
RESTORE VERIFYONLY FROM DISK = @path WITH CHECKSUM;
