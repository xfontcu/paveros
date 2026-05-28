-- =============================================================================
-- V508 — Compresión PAGE índice-por-índice (corrige V507 log full)
-- =============================================================================
-- Director 2026-05-27: V507 falló error 9002 (log lleno) intentando REBUILD ALL
-- de 9 indexes audit_ledger 4.8GB + biometric 1.8GB en una sola transacción.
--
-- Lección V507:
--   • REBUILD WITH (ONLINE=ON) en recovery FULL con nvarchar(max) cols genera
--     enorme volumen log write (>7GB en el caso V507).
--   • Log file era 7GB max y autogrow 64MB chunks → backpressure inmediato.
--   • CHECKPOINT no truncará log mientras transacción REBUILD activa.
--
-- Fix V508:
--   • Log pre-grown a 20GB + autogrow 512MB chunks (aplicado por ALTER DATABASE).
--   • REBUILD por índice individual (no ALL), BACKUP LOG entre cada uno.
--   • Si fallo: rollback solo afecta 1 índice (no perdemos todo el progreso).
--   • Smallest-first → más rápido validar el flow + permite abortar temprano.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V508 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Pre-flight ────────────────────────────────────────────────────────
DECLARE @pre_total_mb DECIMAL(12,2);
SELECT @pre_total_mb = SUM(used_page_count) * 8.0 / 1024
FROM sys.dm_db_partition_stats
WHERE object_id IN (OBJECT_ID('dbo.audit_ledger'), OBJECT_ID('dbo.biometric_audit_log'));
PRINT CONCAT('  [V508 PRE] Total tamaño audit tables: ', @pre_total_mb, ' MB');

-- Verificar log file tiene espacio
DECLARE @log_size_mb DECIMAL(10,2), @log_used_mb DECIMAL(10,2);
SELECT @log_size_mb = size*8.0/1024, @log_used_mb = FILEPROPERTY(name,'SpaceUsed')*8.0/1024
FROM sys.database_files WHERE name='PaverBD_v27_log';
PRINT CONCAT('  [V508 PRE] Log file: ', @log_used_mb, ' / ', @log_size_mb, ' MB');
IF @log_size_mb < 15000
BEGIN
    PRINT '  [V508 ABORT] Log file <15GB. Ejecuta ALTER DATABASE MODIFY FILE primero.';
    THROW 50508, 'V508 abort: log file insufficient', 1;
END
GO

-- ─── F2. REBUILD biometric_audit_log primero (más pequeño, sin LOB) ────────
PRINT '  [V508 F2] Rebuilding dbo.biometric_audit_log (1.8GB, sin LOB cols)...';
ALTER INDEX ALL ON dbo.biometric_audit_log
    REBUILD WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);
PRINT '  [V508 F2] biometric_audit_log DONE';
GO
CHECKPOINT;
BACKUP LOG PaverBD TO DISK='F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_step2.bak'
    WITH COMPRESSION, CHECKSUM, INIT;
GO

-- ─── F3. REBUILD audit_ledger índice por índice (smallest first) ───────────
-- NC indexes (no particionados): rebuild simple
PRINT '  [V508 F3.1] Rebuilding NC IX_audit_ledger_hash_chain...';
ALTER INDEX IX_audit_ledger_hash_chain ON dbo.audit_ledger
    REBUILD WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);
GO
CHECKPOINT;
BACKUP LOG PaverBD TO DISK='F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_step3_1.bak'
    WITH COMPRESSION, CHECKSUM, INIT;
GO

PRINT '  [V508 F3.2] Rebuilding NC IX_audit_ledger_record_id...';
ALTER INDEX IX_audit_ledger_record_id ON dbo.audit_ledger
    REBUILD WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);
GO
CHECKPOINT;
BACKUP LOG PaverBD TO DISK='F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_step3_2.bak'
    WITH COMPRESSION, CHECKSUM, INIT;
GO

PRINT '  [V508 F3.3] Rebuilding NC idx_audit_operation_createdat...';
ALTER INDEX idx_audit_operation_createdat ON dbo.audit_ledger
    REBUILD WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);
GO
CHECKPOINT;
BACKUP LOG PaverBD TO DISK='F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_step3_3.bak'
    WITH COMPRESSION, CHECKSUM, INIT;
GO

PRINT '  [V508 F3.4] Rebuilding NC idx_audit_schema_createdat...';
ALTER INDEX idx_audit_schema_createdat ON dbo.audit_ledger
    REBUILD WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);
GO
CHECKPOINT;
BACKUP LOG PaverBD TO DISK='F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_step3_4.bak'
    WITH COMPRESSION, CHECKSUM, INIT;
GO

PRINT '  [V508 F3.5] Rebuilding NC idx_audit_table_createdat...';
ALTER INDEX idx_audit_table_createdat ON dbo.audit_ledger
    REBUILD WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);
GO
CHECKPOINT;
BACKUP LOG PaverBD TO DISK='F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_step3_5.bak'
    WITH COMPRESSION, CHECKSUM, INIT;
GO

PRINT '  [V508 F3.6] Rebuilding NC idx_audit_table_date...';
ALTER INDEX idx_audit_table_date ON dbo.audit_ledger
    REBUILD WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);
GO
CHECKPOINT;
BACKUP LOG PaverBD TO DISK='F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_step3_6.bak'
    WITH COMPRESSION, CHECKSUM, INIT;
GO

-- ─── F4. Particionados (37 partitions cada uno, partition by partition) ────
PRINT '  [V508 F4.1] Rebuilding partitioned IX_audit_ledger_company_id (37 partitions)...';
DECLARE @part INT = 1;
WHILE @part <= 37
BEGIN
    DECLARE @sql NVARCHAR(MAX) = N'ALTER INDEX IX_audit_ledger_company_id ON dbo.audit_ledger REBUILD PARTITION = ' + CAST(@part AS NVARCHAR(10)) + N' WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);';
    EXEC sp_executesql @sql;
    IF @part % 5 = 0  -- backup log cada 5 particiones
    BEGIN
        CHECKPOINT;
        DECLARE @bk NVARCHAR(500) = N'BACKUP LOG PaverBD TO DISK=''F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_F4_1_p' + RIGHT('00'+CAST(@part AS NVARCHAR(2)),2) + N'.bak'' WITH COMPRESSION, CHECKSUM, INIT;';
        EXEC sp_executesql @bk;
    END
    SET @part = @part + 1;
END;
PRINT '  [V508 F4.1] IX_audit_ledger_company_id DONE 37/37';
GO
CHECKPOINT;
BACKUP LOG PaverBD TO DISK='F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_F4_1_final.bak'
    WITH COMPRESSION, CHECKSUM, INIT;
GO

PRINT '  [V508 F4.2] Rebuilding partitioned IX_dbo_audit_ledger_created_at_part (37 partitions)...';
DECLARE @part2 INT = 1;
WHILE @part2 <= 37
BEGIN
    DECLARE @sql2 NVARCHAR(MAX) = N'ALTER INDEX IX_dbo_audit_ledger_created_at_part ON dbo.audit_ledger REBUILD PARTITION = ' + CAST(@part2 AS NVARCHAR(10)) + N' WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);';
    EXEC sp_executesql @sql2;
    IF @part2 % 5 = 0
    BEGIN
        CHECKPOINT;
        DECLARE @bk2 NVARCHAR(500) = N'BACKUP LOG PaverBD TO DISK=''F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_F4_2_p' + RIGHT('00'+CAST(@part2 AS NVARCHAR(2)),2) + N'.bak'' WITH COMPRESSION, CHECKSUM, INIT;';
        EXEC sp_executesql @bk2;
    END
    SET @part2 = @part2 + 1;
END;
PRINT '  [V508 F4.2] IX_dbo_audit_ledger_created_at_part DONE 37/37';
GO
CHECKPOINT;
BACKUP LOG PaverBD TO DISK='F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_F4_2_final.bak'
    WITH COMPRESSION, CHECKSUM, INIT;
GO

-- ─── F5. Cluster PK (last — más caro, requiere espacio para sort/rebuild) ──
PRINT '  [V508 F5] Rebuilding CLUSTERED PK_audit_ledger (37 partitions)...';
DECLARE @part3 INT = 1;
WHILE @part3 <= 37
BEGIN
    DECLARE @sql3 NVARCHAR(MAX) = N'ALTER INDEX PK_audit_ledger ON dbo.audit_ledger REBUILD PARTITION = ' + CAST(@part3 AS NVARCHAR(10)) + N' WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);';
    EXEC sp_executesql @sql3;
    IF @part3 % 3 = 0  -- backup log cada 3 particiones (PK más pesado)
    BEGIN
        CHECKPOINT;
        DECLARE @bk3 NVARCHAR(500) = N'BACKUP LOG PaverBD TO DISK=''F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_F5_p' + RIGHT('00'+CAST(@part3 AS NVARCHAR(2)),2) + N'.bak'' WITH COMPRESSION, CHECKSUM, INIT;';
        EXEC sp_executesql @bk3;
    END
    SET @part3 = @part3 + 1;
END;
PRINT '  [V508 F5] PK_audit_ledger DONE 37/37';
GO
CHECKPOINT;
BACKUP LOG PaverBD TO DISK='F:\PaverOS\database\backups\operational\PaverBD_OperLog_V508_F5_final.bak'
    WITH COMPRESSION, CHECKSUM, INIT;
GO

-- ─── F6. Post-flight ───────────────────────────────────────────────────────
DECLARE @post_audit_mb DECIMAL(10,2), @post_biom_mb DECIMAL(10,2);
SELECT @post_audit_mb = SUM(used_page_count) * 8.0 / 1024
FROM sys.dm_db_partition_stats WHERE object_id=OBJECT_ID('dbo.audit_ledger');
SELECT @post_biom_mb = SUM(used_page_count) * 8.0 / 1024
FROM sys.dm_db_partition_stats WHERE object_id=OBJECT_ID('dbo.biometric_audit_log');

PRINT CONCAT('  [V508 POST] dbo.audit_ledger:       ', @post_audit_mb, ' MB');
PRINT CONCAT('  [V508 POST] dbo.biometric_audit_log: ', @post_biom_mb, ' MB');

-- Verificar compression status
DECLARE @uncompressed INT;
SELECT @uncompressed = COUNT(*) FROM sys.partitions p
JOIN sys.tables t ON t.object_id=p.object_id
WHERE t.name IN ('audit_ledger','biometric_audit_log')
  AND p.data_compression_desc != 'PAGE';
PRINT CONCAT('  [V508 F6] Particiones SIN PAGE compression (esperado 0): ', @uncompressed);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('508', 'V508_audit_compression_per_index.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V508 COMMIT ════';
GO
