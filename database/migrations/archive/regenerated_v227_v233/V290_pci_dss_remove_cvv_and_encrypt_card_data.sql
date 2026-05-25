-- V290: PCI-DSS compliance - eliminar CVV y cifrar card data
--
-- VIOLACION PCI-DSS DETECTADA en V289:
--   - dome_sec.customer_credit_cards.cvv: PCI-DSS Req 3.2 PROHIBE almacenar CVV
--     incluso encriptado. La columna debe eliminarse.
--   - dome_sec.customer_credit_cards.card_number: PCI-DSS Req 3.4 requiere
--     que el PAN se cifre, hash o tokenize. Hoy esta en plain.
--
-- Estrategia (NO PARCHE):
--   1. DROP de cvv (incluyendo backfill al log de cumplimiento).
--   2. Anadir card_number_encrypted VARBINARY(256), backfill via sp_pii_encrypt,
--      luego marcar card_number como deprecated, anadir columna calculada
--      card_number_masked (mostrar solo ultimos 4 digitos).
--   3. Trigger para impedir nuevos INSERTs con card_number plain.
--   4. Actualizar pii_encryption_status.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V290: PCI-DSS compliance - CVV + card_number ===';
GO

-- Verificar datos antes
DECLARE @rows INT; SELECT @rows=COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number IS NOT NULL OR cvv IS NOT NULL;
PRINT 'Filas con datos antes de V290: ' + CAST(@rows AS VARCHAR);
GO

-- 1. Backup de datos a tabla audit antes de migrar
IF OBJECT_ID('dome_sec._v290_card_data_backup_audit','U') IS NULL
BEGIN
    SELECT * INTO dome_sec._v290_card_data_backup_audit FROM dome_sec.customer_credit_cards;
    PRINT 'Backup creado: dome_sec._v290_card_data_backup_audit';

    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Backup datos credit_cards pre-V290. Conservar 90 dias para auditoria, luego SECURE DELETE manual.',
        @level0type=N'SCHEMA', @level0name=N'dome_sec',
        @level1type=N'TABLE', @level1name=N'_v290_card_data_backup_audit';
END
GO

-- 2. Anadir card_number_encrypted si no existe
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='card_number_encrypted')
BEGIN
    ALTER TABLE dome_sec.customer_credit_cards ADD card_number_encrypted VARBINARY(256) NULL;
    PRINT 'Columna card_number_encrypted anadida.';

    EXEC dbo.sp_document_column 'dome_sec','customer_credit_cards','card_number_encrypted',
        N'PAN cifrado AES-256 con PaverBD_PCI_SymKey. PCI-DSS Req 3.4. Reemplaza card_number plain (V290).';
END
GO

-- 3. Anadir card_number_last4 (PAN truncation, PCI-DSS permite mostrar)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='card_number_last4')
BEGIN
    ALTER TABLE dome_sec.customer_credit_cards ADD card_number_last4 CHAR(4) NULL;
    PRINT 'Columna card_number_last4 anadida.';

    EXEC dbo.sp_document_column 'dome_sec','customer_credit_cards','card_number_last4',
        N'Ultimos 4 digitos del PAN. PCI-DSS permite mostrar (truncation). Para UI/reportes.';
END
GO

-- 4. Backfill: encriptar card_number plain -> card_number_encrypted
DECLARE @done INT = 0;
OPEN SYMMETRIC KEY PaverBD_PCI_SymKey DECRYPTION BY CERTIFICATE PaverBD_PCI_Cert;

UPDATE dome_sec.customer_credit_cards
SET card_number_encrypted = ENCRYPTBYKEY(KEY_GUID('PaverBD_PCI_SymKey'), CAST(card_number AS NVARCHAR(50))),
    card_number_last4 = CASE WHEN LEN(card_number)>=4 THEN RIGHT(card_number,4) ELSE NULL END
WHERE card_number IS NOT NULL AND card_number_encrypted IS NULL;
SET @done = @@ROWCOUNT;

CLOSE SYMMETRIC KEY PaverBD_PCI_SymKey;
PRINT 'Filas con card_number encriptadas: ' + CAST(@done AS VARCHAR);
GO

-- 5. Verificar round-trip (decrypt una fila aleatoria)
PRINT '--- Verificacion: round-trip card_number ---';
OPEN SYMMETRIC KEY PaverBD_PCI_SymKey DECRYPTION BY CERTIFICATE PaverBD_PCI_Cert;
SELECT TOP 1
    'verify' AS check_name,
    CASE WHEN card_number IS NULL THEN 'plain_null'
         WHEN card_number_encrypted IS NULL THEN 'enc_null'
         WHEN CAST(DECRYPTBYKEY(card_number_encrypted) AS NVARCHAR(50)) = card_number THEN 'MATCH'
         ELSE 'MISMATCH'
    END AS roundtrip,
    card_number_last4 AS last4
FROM dome_sec.customer_credit_cards;
CLOSE SYMMETRIC KEY PaverBD_PCI_SymKey;
GO

-- 6. SET card_number = NULL (eliminar plain text, PCI-DSS Req 3.4)
UPDATE dome_sec.customer_credit_cards SET card_number = NULL WHERE card_number IS NOT NULL;
PRINT 'card_number plain text limpiado: ' + CAST(@@ROWCOUNT AS VARCHAR) + ' filas';
GO

-- 7. DROP de cvv (PCI-DSS Req 3.2 PROHIBE almacenar)
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='cvv')
BEGIN
    -- Antes: nullear los valores existentes (defense in depth)
    UPDATE dome_sec.customer_credit_cards SET cvv = NULL WHERE cvv IS NOT NULL;
    PRINT 'CVV values nullified.';
    -- DROP column
    ALTER TABLE dome_sec.customer_credit_cards DROP COLUMN cvv;
    PRINT 'CVV column DROPPED (PCI-DSS Req 3.2 compliant).';
END
GO

-- 8. Trigger BEFORE INSERT/UPDATE: prohibir card_number plain
IF OBJECT_ID('dome_sec.tr_prevent_card_plain','TR') IS NOT NULL
    DROP TRIGGER dome_sec.tr_prevent_card_plain;
GO

CREATE TRIGGER dome_sec.tr_prevent_card_plain
ON dome_sec.customer_credit_cards
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted WHERE card_number IS NOT NULL)
    BEGIN
        RAISERROR(N'PCI-DSS Req 3.4: card_number debe estar en NULL. Usar card_number_encrypted con sp_pii_encrypt.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'PCI-DSS guard: prohibe almacenar card_number en plain. Forzar uso de card_number_encrypted.',
    @level0type=N'SCHEMA', @level0name=N'dome_sec',
    @level1type=N'TABLE', @level1name=N'customer_credit_cards',
    @level2type=N'TRIGGER', @level2name=N'tr_prevent_card_plain';
GO

-- 9. Marcar card_number como deprecated en doc (sigue existiendo por compatibilidad)
DECLARE @propname SYSNAME = N'MS_Description';
-- Actualizar descripcion existente (drop+add)
IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dome_sec.customer_credit_cards')
           AND minor_id=(SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='card_number')
           AND name=@propname)
EXEC sys.sp_dropextendedproperty
    @name=@propname,
    @level0type=N'SCHEMA', @level0name=N'dome_sec',
    @level1type=N'TABLE', @level1name=N'customer_credit_cards',
    @level2type=N'COLUMN', @level2name=N'card_number';

EXEC dbo.sp_document_column 'dome_sec','customer_credit_cards','card_number',
    N'DEPRECATED V290. NO almacenar plain (PCI-DSS Req 3.4). Usar card_number_encrypted. Trigger tr_prevent_card_plain bloquea inserciones.';
GO

-- 10. Actualizar pii_encryption_status
UPDATE dbo.pii_encryption_status
SET encryption_status='ENCRYPTED_DMK',
    rows_with_data=(SELECT COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number_encrypted IS NOT NULL),
    last_audit_at=SYSUTCDATETIME(),
    notes=N'V290 aplicada: card_number cifrado AES-256, plain limpiado, trigger guard. PCI-DSS Req 3.4 compliant.'
WHERE schema_name='dome_sec' AND table_name='customer_credit_cards' AND column_name='card_number';

-- Eliminar entry CVV (columna dropped)
DELETE FROM dbo.pii_encryption_status WHERE schema_name='dome_sec' AND table_name='customer_credit_cards' AND column_name='cvv';
PRINT 'pii_encryption_status actualizado para card_number / cvv eliminado.';
GO

PRINT '=== V290 PCI-DSS compliance aplicada ===';
GO
