-- RESTORE PaverBD desde PaverBD_PRE_PROMOTION_20260511.bak (06:19 UTC del 2026-05-11)
--
-- CONTEXTO:
-- Sub-agente A aplico DROP de 12 tablas oficiales (gap13.*, gap14.*, knowledge_mgmt.*)
-- e inicio V310 hash chain a medias (5.5M filas pending). Backend roto en 3 endpoints.
--
-- ESTRATEGIA:
-- 1. Backup adicional del estado ACTUAL (para no perder evidencia forense)
-- 2. SET SINGLE_USER WITH ROLLBACK IMMEDIATE para cerrar conexiones
-- 3. RESTORE DATABASE PaverBD WITH REPLACE
-- 4. SET MULTI_USER

USE master;
GO

-- 1. Backup del estado actual (forense + safety net)
PRINT '=== Step 1: Backup actual (forense) ===';
BACKUP DATABASE [PaverBD]
    TO DISK = N'C:\PaverBD_PRE_RESTORE_20260511_FORENSIC.bak'
    WITH FORMAT, INIT, NAME = N'PaverBD pre-restore forensic snapshot',
         COMPRESSION, STATS = 10;
PRINT '';

-- 2. Cerrar conexiones
PRINT '=== Step 2: Single-user mode ===';
ALTER DATABASE [PaverBD] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
PRINT '';

-- 3. Verificar el backup origen
PRINT '=== Step 3: Verify backup file ===';
-- IMPORTANTE: ajustar el path al lugar real del backup
-- Path esperado: \\xxx\database\backups\full\PaverBD_PRE_PROMOTION_20260511.bak
DECLARE @backup_path NVARCHAR(500) = N'CAMBIAR_PATH_AL_BAK_DE_06H19_VER_BACKUPSET';

RESTORE HEADERONLY FROM DISK = @backup_path;
PRINT '';

-- 4. RESTORE
PRINT '=== Step 4: RESTORE DATABASE ===';
RESTORE DATABASE [PaverBD]
    FROM DISK = @backup_path
    WITH REPLACE, RECOVERY, STATS = 5;
PRINT '';

-- 5. Restablecer multi-user
PRINT '=== Step 5: Multi-user mode ===';
ALTER DATABASE [PaverBD] SET MULTI_USER;
PRINT '';

-- 6. Verificacion basica
USE [PaverBD];
PRINT '=== Step 6: Verification ===';
SELECT
    'Total tablas user' AS metric,
    COUNT(*) AS valor
FROM sys.tables WHERE is_ms_shipped = 0
UNION ALL
SELECT 'Schemas gap13/14/knowledge_mgmt restored',
    (SELECT COUNT(*) FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE s.name IN ('gap13','gap14','knowledge_mgmt'));
GO

PRINT '=== RESTORE COMPLETADO. SIGUIENTE: replay V277-V309 excluyendo V308 + V310 ===';
GO
