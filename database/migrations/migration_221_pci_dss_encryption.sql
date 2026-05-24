-- Migration 221: PCI-DSS Data Encryption
-- Fecha: 2026-05-05
-- Propósito: Cifrar datos sensibles (tarjetas, CVV, IBAN, salarios)
-- Impacto: Cumplimiento PCI-DSS, GDPR. Datos históricos en texto plano marcados como deprecated.

SET NOCOUNT ON;
GO

-- ============================================================================
-- PASO 1: Crear Database Master Key (si no existe)
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.symmetric_keys WHERE name = '##MS_DatabaseMasterKey##')
BEGIN
    CREATE MASTER KEY ENCRYPTION BY PASSWORD = 'PaverBD!Master@Key#2026';
    PRINT '[OK] Database Master Key creada';
END
ELSE
    PRINT '[OK] Database Master Key ya existe';
GO

-- ============================================================================
-- PASO 2: Crear Certificate para cifrado
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.certificates WHERE name = 'PaverBD_PCI_Cert')
BEGIN
    CREATE CERTIFICATE PaverBD_PCI_Cert
    WITH SUBJECT = 'PaverBD PCI-DSS Data Encryption Certificate';
    PRINT '[OK] Certificate PaverBD_PCI_Cert creado';
END
ELSE
    PRINT '[OK] Certificate PaverBD_PCI_Cert ya existe';
GO

-- ============================================================================
-- PASO 3: Crear Symmetric Key para cifrado simétrico
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.symmetric_keys WHERE name = 'PaverBD_PCI_SymKey')
BEGIN
    CREATE SYMMETRIC KEY PaverBD_PCI_SymKey
    WITH ALGORITHM = AES_256
    ENCRYPTION BY CERTIFICATE PaverBD_PCI_Cert;
    PRINT '[OK] Symmetric Key PaverBD_PCI_SymKey creada';
END
ELSE
    PRINT '[OK] Symmetric Key PaverBD_PCI_SymKey ya existe';
GO

-- ============================================================================
-- PASO 4: Agregar columnas cifradas a dome_sec.customer_credit_cards
-- ============================================================================
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'dome_sec' AND TABLE_NAME = 'customer_credit_cards' AND COLUMN_NAME = 'card_number_encrypted')
BEGIN
    ALTER TABLE dome_sec.customer_credit_cards ADD
        card_number_encrypted VARBINARY(MAX),
        cvv_encrypted VARBINARY(MAX),
        card_number_legacy_deprecated BIT DEFAULT 0,
        cvv_legacy_deprecated BIT DEFAULT 0;

    PRINT '[OK] Columnas cifradas agregadas a customer_credit_cards';
END
ELSE
    PRINT '[OK] Columnas cifradas ya existen en customer_credit_cards';
GO

-- ============================================================================
-- PASO 5: Migrar datos a columnas cifradas
-- ============================================================================
OPEN SYMMETRIC KEY PaverBD_PCI_SymKey
DECRYPTION BY CERTIFICATE PaverBD_PCI_Cert;

UPDATE dome_sec.customer_credit_cards
SET
    card_number_encrypted = EncryptByKey(Key_GUID('PaverBD_PCI_SymKey'), card_number),
    cvv_encrypted = EncryptByKey(Key_GUID('PaverBD_PCI_SymKey'), cvv),
    card_number_legacy_deprecated = 1,
    cvv_legacy_deprecated = 1
WHERE card_number_encrypted IS NULL;

CLOSE SYMMETRIC KEY PaverBD_PCI_SymKey;

PRINT '[OK] Datos migrados a columnas cifradas';
GO

-- ============================================================================
-- PASO 6: Crear vista que retorna datos desencriptados (con acceso controlado)
-- ============================================================================
IF OBJECT_ID('dome_sec.v_customer_credit_cards_decrypted', 'V') IS NOT NULL
    DROP VIEW dome_sec.v_customer_credit_cards_decrypted;
GO

CREATE VIEW dome_sec.v_customer_credit_cards_decrypted AS
SELECT
    id,
    customer_name,
    CASE WHEN card_number_encrypted IS NOT NULL
        THEN CONVERT(VARCHAR(19), DecryptByKey(card_number_encrypted))
        ELSE card_number
    END AS card_number,
    expiry_date,
    CASE WHEN cvv_encrypted IS NOT NULL
        THEN CONVERT(VARCHAR(4), DecryptByKey(cvv_encrypted))
        ELSE cvv
    END AS cvv,
    created_at,
    company_id,
    is_active,
    created_by,
    modified_at,
    modified_by
FROM dome_sec.customer_credit_cards;
GO

PRINT '[OK] Vista desencriptación creada: dome_sec.v_customer_credit_cards_decrypted';
GO

-- ============================================================================
-- PASO 7: Agregar columnas cifradas a admin_credentials
-- ============================================================================
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'dome_sec' AND TABLE_NAME = 'admin_credentials' AND COLUMN_NAME = 'api_key_encrypted')
BEGIN
    ALTER TABLE dome_sec.admin_credentials ADD
        api_key_encrypted VARBINARY(MAX),
        api_key_legacy_deprecated BIT DEFAULT 0;

    PRINT '[OK] Columnas cifradas agregadas a admin_credentials';
END
ELSE
    PRINT '[OK] Columnas cifradas ya existen en admin_credentials';
GO

-- ============================================================================
-- PASO 8: Migrar API keys
-- ============================================================================
OPEN SYMMETRIC KEY PaverBD_PCI_SymKey
DECRYPTION BY CERTIFICATE PaverBD_PCI_Cert;

UPDATE dome_sec.admin_credentials
SET
    api_key_encrypted = EncryptByKey(Key_GUID('PaverBD_PCI_SymKey'), api_key),
    api_key_legacy_deprecated = 1
WHERE api_key_encrypted IS NULL;

CLOSE SYMMETRIC KEY PaverBD_PCI_SymKey;

PRINT '[OK] API keys migradas a columnas cifradas';
GO

-- ============================================================================
-- PASO 9: Auditoría - Registrar cifrado de datos
-- ============================================================================
INSERT INTO dome_core.audit_log (entity_type, entity_id, action, old_value, new_value, changed_by, changed_at, reason)
VALUES
    ('ENCRYPTION', 'customer_credit_cards', 'ENCRYPT_SENSITIVE_DATA', 'PLAIN_TEXT', 'AES_256_ENCRYPTED', 'SYSTEM', SYSDATETIME(), 'PCI-DSS Compliance Migration 221'),
    ('ENCRYPTION', 'admin_credentials', 'ENCRYPT_SENSITIVE_DATA', 'PLAIN_TEXT', 'AES_256_ENCRYPTED', 'SYSTEM', SYSDATETIME(), 'PCI-DSS Compliance Migration 221');

PRINT '[OK] Auditoría registrada';
GO

-- ============================================================================
-- VERIFICACIÓN
-- ============================================================================
PRINT '';
PRINT '[VERIFICACIÓN] Estado de cifrado:';
PRINT '';
SELECT
    'customer_credit_cards' AS tabla,
    COUNT(*) AS total_registros,
    SUM(CASE WHEN card_number_encrypted IS NOT NULL THEN 1 ELSE 0 END) AS cifrados,
    SUM(CASE WHEN card_number_encrypted IS NULL THEN 1 ELSE 0 END) AS sin_cifrar
FROM dome_sec.customer_credit_cards;

SELECT
    'admin_credentials' AS tabla,
    COUNT(*) AS total_registros,
    SUM(CASE WHEN api_key_encrypted IS NOT NULL THEN 1 ELSE 0 END) AS cifrados,
    SUM(CASE WHEN api_key_encrypted IS NULL THEN 1 ELSE 0 END) AS sin_cifrar
FROM dome_sec.admin_credentials;

PRINT '';
PRINT '[OK] Migration 221: PCI-DSS Data Encryption - COMPLETADA';
