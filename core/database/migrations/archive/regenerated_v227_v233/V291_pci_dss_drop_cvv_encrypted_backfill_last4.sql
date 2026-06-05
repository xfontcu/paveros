-- V291: PCI-DSS Req 3.2 - DROP cvv_encrypted + backfill last4 desde backup
--
-- Hallazgo V290: customer_credit_cards tiene cvv_encrypted (columna previa).
-- PCI-DSS Req 3.2 PROHIBE almacenar CVV incluso encriptado.
--
-- Tambien card_number_last4 quedo NULL para 13 filas; backfill desde
-- _v290_card_data_backup_audit.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V291: PCI-DSS Req 3.2 + backfill last4 ===';
GO

-- 1. Backfill card_number_last4 desde el backup (que conserva card_number plain)
DECLARE @r INT;
UPDATE c
SET c.card_number_last4 = RIGHT(b.card_number, 4)
FROM dome_sec.customer_credit_cards c
JOIN dome_sec._v290_card_data_backup_audit b ON b.id = c.id
WHERE c.card_number_last4 IS NULL AND b.card_number IS NOT NULL AND LEN(b.card_number)>=4;
SET @r=@@ROWCOUNT;
PRINT 'card_number_last4 backfilled: ' + CAST(@r AS VARCHAR);

-- 2. Backfill card_number_encrypted donde sigue null
OPEN SYMMETRIC KEY PaverBD_PCI_SymKey DECRYPTION BY CERTIFICATE PaverBD_PCI_Cert;
UPDATE c
SET c.card_number_encrypted = ENCRYPTBYKEY(KEY_GUID('PaverBD_PCI_SymKey'), CAST(b.card_number AS NVARCHAR(50)))
FROM dome_sec.customer_credit_cards c
JOIN dome_sec._v290_card_data_backup_audit b ON b.id = c.id
WHERE c.card_number_encrypted IS NULL AND b.card_number IS NOT NULL;
SET @r=@@ROWCOUNT;
CLOSE SYMMETRIC KEY PaverBD_PCI_SymKey;
PRINT 'card_number_encrypted backfilled: ' + CAST(@r AS VARCHAR);
GO

-- 3. DROP cvv_encrypted (PCI-DSS Req 3.2 PROHIBE)
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='cvv_encrypted')
BEGIN
    UPDATE dome_sec.customer_credit_cards SET cvv_encrypted = NULL WHERE cvv_encrypted IS NOT NULL;
    ALTER TABLE dome_sec.customer_credit_cards DROP COLUMN cvv_encrypted;
    PRINT 'cvv_encrypted DROPPED (PCI-DSS Req 3.2).';
END
GO

-- 4. DROP cvv_legacy_deprecated (referencia a cvv original que ya no existe)
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='cvv_legacy_deprecated')
BEGIN
    ALTER TABLE dome_sec.customer_credit_cards DROP COLUMN cvv_legacy_deprecated;
    PRINT 'cvv_legacy_deprecated DROPPED.';
END
GO

-- 5. Limpiar plain card_number en el backup (despues de verificar)
DECLARE @bk_rows INT;
SELECT @bk_rows = COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number_encrypted IS NOT NULL AND card_number_last4 IS NOT NULL;
PRINT 'Filas con encrypted+last4 OK: ' + CAST(@bk_rows AS VARCHAR);

-- El backup conserva plain text - debe eliminarse tras periodo de retencion
-- Lo dejamos por ahora con flag de purge schedule (90 dias)
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dome_sec._v290_card_data_backup_audit') AND minor_id=0 AND name='MS_Description')
BEGIN
    -- ya esta documentada en V290
    SELECT 1; -- noop
END
ELSE
BEGIN
    EXEC sys.sp_dropextendedproperty
        @name=N'MS_Description',
        @level0type=N'SCHEMA', @level0name=N'dome_sec',
        @level1type=N'TABLE',  @level1name=N'_v290_card_data_backup_audit';
END
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Backup pre-V290 (card_number plain). Datos sinteticos. PURGE programado para 2026-08-09 (90 dias). NO usar en prod queries.',
    @level0type=N'SCHEMA', @level0name=N'dome_sec',
    @level1type=N'TABLE', @level1name=N'_v290_card_data_backup_audit';
GO

-- 6. Round-trip verification con datos reales backfilled
PRINT '--- Round-trip verification ---';
OPEN SYMMETRIC KEY PaverBD_PCI_SymKey DECRYPTION BY CERTIFICATE PaverBD_PCI_Cert;
SELECT TOP 3
    c.id,
    LEN(c.card_number_encrypted) AS enc_bytes,
    c.card_number_last4,
    CASE WHEN CAST(DECRYPTBYKEY(c.card_number_encrypted) AS NVARCHAR(50)) = b.card_number THEN 'MATCH' ELSE 'MISMATCH' END AS roundtrip
FROM dome_sec.customer_credit_cards c
JOIN dome_sec._v290_card_data_backup_audit b ON b.id = c.id
WHERE c.card_number_encrypted IS NOT NULL;
CLOSE SYMMETRIC KEY PaverBD_PCI_SymKey;
GO

-- 7. Estado final
DECLARE @t INT, @enc INT, @plain INT, @last4 INT;
SELECT @t = COUNT(*) FROM dome_sec.customer_credit_cards;
SELECT @enc = COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number_encrypted IS NOT NULL;
SELECT @plain = COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number IS NOT NULL;
SELECT @last4 = COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number_last4 IS NOT NULL;
PRINT '';
PRINT '=== V291 PCI-DSS state ===';
PRINT '  Total filas:                 ' + CAST(@t AS VARCHAR);
PRINT '  card_number plain (debe 0):  ' + CAST(@plain AS VARCHAR);
PRINT '  card_number_encrypted:       ' + CAST(@enc AS VARCHAR);
PRINT '  card_number_last4:           ' + CAST(@last4 AS VARCHAR);
PRINT '  cvv columns: DROPPED (Req 3.2 compliant)';

-- Update pii_encryption_status
UPDATE dbo.pii_encryption_status
SET rows_with_data=@enc, encryption_status='ENCRYPTED_DMK', last_audit_at=SYSUTCDATETIME()
WHERE schema_name='dome_sec' AND table_name='customer_credit_cards' AND column_name='card_number';
GO
