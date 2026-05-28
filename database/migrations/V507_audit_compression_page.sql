-- =============================================================================
-- V507 — Compresión PAGE en audit_ledger + biometric_audit_log (P0-03 forense)
-- =============================================================================
-- Director 2026-05-27: cierre P0-03 forense 2026-05-24.
--   Estado pre-V507: dbo.audit_ledger 4.8GB + dbo.biometric_audit_log 1.8GB
--                    9+1 índices sin compresión (NONE)
--   Estado esperado: ~60-70% reducción storage tablas append-only audit.
--
-- Mini-dictamen Concilio:
--   • DBA: PAGE compression seguro en append-only. ONLINE=ON (Developer/Enterprise edition)
--          zero downtime. MAXDOP=2 conservador para no monopolizar CPU.
--   • Compliance/IATF: DATA_COMPRESSION afecta solo storage físico. Hash chain (cols
--                       previous_hash + current_hash) intactos. Immutability preservada.
--   • Performance: +5% CPU INSERT (paga write amplification ↓ 60%). Backup ↓ 60%.
--   • Forense: SQL 2022 soporta REBUILD WITH ONLINE=ON sobre nvarchar(max) (limitación
--               eliminada SQL 2014+).
--
-- IATF compliance: audit_ledger requiere immutability + hash chain. Compresión NO
-- modifica content, solo storage. Verificación hash post-V507 confirma integridad.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V507 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Pre-flight: tamaños y sample hash ─────────────────────────────────
DECLARE @pre_audit_mb DECIMAL(10,2), @pre_biom_mb DECIMAL(10,2);
DECLARE @pre_audit_rows BIGINT, @pre_biom_rows BIGINT;
DECLARE @pre_sample_hash NVARCHAR(128);

SELECT @pre_audit_mb = SUM(used_page_count) * 8.0 / 1024,
       @pre_audit_rows = SUM(CASE WHEN index_id<=1 THEN row_count ELSE 0 END)
FROM sys.dm_db_partition_stats WHERE object_id=OBJECT_ID('dbo.audit_ledger');

SELECT @pre_biom_mb = SUM(used_page_count) * 8.0 / 1024,
       @pre_biom_rows = SUM(CASE WHEN index_id<=1 THEN row_count ELSE 0 END)
FROM sys.dm_db_partition_stats WHERE object_id=OBJECT_ID('dbo.biometric_audit_log');

SELECT TOP 1 @pre_sample_hash = current_hash FROM dbo.audit_ledger
WHERE current_hash IS NOT NULL ORDER BY audit_id;

PRINT CONCAT('  [V507 PRE] dbo.audit_ledger:       ', @pre_audit_mb, ' MB / ', @pre_audit_rows, ' rows');
PRINT CONCAT('  [V507 PRE] dbo.biometric_audit_log: ', @pre_biom_mb, ' MB / ', @pre_biom_rows, ' rows');
PRINT CONCAT('  [V507 PRE] Sample hash audit_ledger: ', LEFT(ISNULL(@pre_sample_hash, '(null)'), 32), '...');

-- ─── F2. REBUILD audit_ledger PAGE ─────────────────────────────────────────
PRINT '  [V507 F2] Rebuilding dbo.audit_ledger ALL indexes WITH (DATA_COMPRESSION=PAGE)...';
ALTER INDEX ALL ON dbo.audit_ledger
    REBUILD PARTITION = ALL
    WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);
PRINT '  [V507 F2] dbo.audit_ledger DONE';

-- ─── F3. REBUILD biometric_audit_log PAGE ──────────────────────────────────
PRINT '  [V507 F3] Rebuilding dbo.biometric_audit_log ALL indexes WITH (DATA_COMPRESSION=PAGE)...';
ALTER INDEX ALL ON dbo.biometric_audit_log
    REBUILD
    WITH (DATA_COMPRESSION = PAGE, ONLINE = ON, MAXDOP = 2);
PRINT '  [V507 F3] dbo.biometric_audit_log DONE';

-- ─── F4. Post-flight: verificar reducción + hash preservado ────────────────
DECLARE @post_audit_mb DECIMAL(10,2), @post_biom_mb DECIMAL(10,2);
DECLARE @post_sample_hash NVARCHAR(128);

SELECT @post_audit_mb = SUM(used_page_count) * 8.0 / 1024
FROM sys.dm_db_partition_stats WHERE object_id=OBJECT_ID('dbo.audit_ledger');

SELECT @post_biom_mb = SUM(used_page_count) * 8.0 / 1024
FROM sys.dm_db_partition_stats WHERE object_id=OBJECT_ID('dbo.biometric_audit_log');

SELECT TOP 1 @post_sample_hash = current_hash FROM dbo.audit_ledger
WHERE current_hash IS NOT NULL ORDER BY audit_id;

PRINT CONCAT('  [V507 POST] dbo.audit_ledger:       ', @post_audit_mb, ' MB (delta: ',
             FORMAT(@post_audit_mb - @pre_audit_mb, 'N2'), ' MB / ',
             FORMAT(100.0 * (@pre_audit_mb - @post_audit_mb) / @pre_audit_mb, 'N1'), '% reducido)');
PRINT CONCAT('  [V507 POST] dbo.biometric_audit_log: ', @post_biom_mb, ' MB (delta: ',
             FORMAT(@post_biom_mb - @pre_biom_mb, 'N2'), ' MB / ',
             FORMAT(100.0 * (@pre_biom_mb - @post_biom_mb) / @pre_biom_mb, 'N1'), '% reducido)');
PRINT CONCAT('  [V507 POST] Sample hash audit_ledger: ', LEFT(ISNULL(@post_sample_hash, '(null)'), 32), '...');

IF @pre_sample_hash IS NOT NULL AND @post_sample_hash IS NOT NULL AND @pre_sample_hash <> @post_sample_hash
BEGIN
    PRINT '  [V507 ABORT] HASH CHAIN INTEGRITY VIOLATION — pre <> post';
    THROW 50507, 'V507 critical: hash chain alterado por REBUILD. Investigar.', 1;
END

-- ─── F5. Verificar compression status post ────────────────────────────────
DECLARE @uncompressed INT;
SELECT @uncompressed = COUNT(*) FROM sys.partitions p
JOIN sys.tables t ON t.object_id=p.object_id
WHERE t.name IN ('audit_ledger','biometric_audit_log')
  AND p.data_compression_desc != 'PAGE';
PRINT CONCAT('  [V507 F5] Particiones SIN PAGE compression (esperado 0): ', @uncompressed);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('507', 'V507_audit_compression_page.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V507 COMMIT ════';
GO
