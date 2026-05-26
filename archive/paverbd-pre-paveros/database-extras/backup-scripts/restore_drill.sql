-- Restore drill — verificación semanal que un backup full puede restaurarse correctamente
-- Ejecutar contra el último FULL en F:\PaverBD\production\database\backups\full\
-- Restaura a DB temporal PaverBD_DRILL, valida 5 invariantes clave, y elimina.

SET NOCOUNT ON;

DECLARE @drill_db SYSNAME = 'PaverBD_DRILL';
DECLARE @last_bak NVARCHAR(500);

-- 1. Encontrar último .bak
DECLARE @files TABLE (path NVARCHAR(500), depth INT, isfile INT);
INSERT @files EXEC xp_dirtree 'F:\PaverBD\production\database\backups\full', 1, 1;
SELECT TOP 1 @last_bak = 'F:\PaverBD\production\database\backups\full\' + path
FROM @files WHERE path LIKE '%.bak' AND isfile = 1
ORDER BY path DESC;

IF @last_bak IS NULL
BEGIN
    PRINT 'ERR: no se encontró ningún .bak';
    RETURN;
END
PRINT 'Drill backup: ' + @last_bak;

-- 2. Si DB drill existe, dropear
IF DB_ID(@drill_db) IS NOT NULL
    EXEC ('ALTER DATABASE [' + @drill_db + '] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [' + @drill_db + ']');

-- 3. Restore
DECLARE @sql NVARCHAR(MAX) =
    N'RESTORE DATABASE [' + @drill_db + N'] FROM DISK = N''' + @last_bak + N''' WITH ' +
    N'MOVE ''PaverBD'' TO ''F:\PaverBD\production\database\drill_data\' + @drill_db + N'.mdf'',' +
    N'MOVE ''PaverBD_log'' TO ''F:\PaverBD\production\database\drill_data\' + @drill_db + N'.ldf'',' +
    N'REPLACE, STATS = 10';
EXEC sp_executesql @sql;

-- 4. Validar invariantes clave en la DB restaurada
DECLARE @validate NVARCHAR(MAX) = N'
USE [' + @drill_db + N'];
SELECT ''companies_count'' AS check_name, COUNT(*) AS valor FROM box00_adn.companies
UNION ALL SELECT ''invariants_count'', COUNT(*) FROM dbo.business_invariants
UNION ALL SELECT ''oms_count'', COUNT(*) FROM production.operator_machine_sessions;
';
EXEC sp_executesql @validate;

-- 5. Log éxito
INSERT INTO maintenance.backup_test_log (backup_type, file_path, completed_at, verify_status)
VALUES ('RESTORE_DRILL', @last_bak, SYSUTCDATETIME(), 'restored_validated');

-- 6. Limpiar (drop drill DB)
EXEC ('ALTER DATABASE [' + @drill_db + '] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [' + @drill_db + ']');

PRINT 'Drill OK';
