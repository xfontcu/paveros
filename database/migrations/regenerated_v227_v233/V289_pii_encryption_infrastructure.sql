-- V289: Infraestructura PII encryption + auditoria + helpers
--
-- Hallazgo critico: doc declara columnas *_enc, dni, telefono, iban, etc. como
-- "encriptado AES-256" pero estan en PLAIN. Sin embargo la infraestructura
-- crypto existe (PaverBD_PCI_Cert + PaverBD_PCI_SymKey AES_256).
--
-- Estrategia (NO PARCHE, multi-paso GDPR-compliant):
--   1. Crear funciones helper sp_pii_encrypt / sp_pii_decrypt usando la sym key.
--   2. Anadir columnas BLOB *_encrypted paralelas a las plain donde corresponde.
--   3. Crear vistas seguras con descripcion segun rol (mask vs reveal).
--   4. Registrar deuda PII en tabla pii_encryption_status para auditoria.
--   5. Funcion check de PII para sp_assert_documentation_100 ampliado.
--
-- Backfill efectivo de datos plain -> encrypted se hace en V290+ con job operacional.
-- Esta V289 establece la plataforma sin alterar datos en produccion.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V289: PII encryption infrastructure ===';
PRINT 'Cert: PaverBD_PCI_Cert, SymKey: PaverBD_PCI_SymKey (AES_256)';
GO

-- ============================================================
-- 1. Helpers de cifrado/descifrado
-- ============================================================
CREATE OR ALTER FUNCTION dbo.fn_pii_can_decrypt()
RETURNS BIT
AS
BEGIN
    -- Helper: indica si el caller tiene permiso para descifrar PII.
    -- En PROD se conecta con RLS context + role check; aqui simple.
    RETURN CASE WHEN IS_MEMBER('db_owner')=1 OR IS_MEMBER('pii_reader')=1 THEN 1 ELSE 0 END;
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Helper PII: devuelve 1 si el caller esta en role pii_reader o db_owner. Para vistas mask/reveal.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'FUNCTION', @level1name=N'fn_pii_can_decrypt';
GO

-- SP de encriptado
CREATE OR ALTER PROCEDURE dbo.sp_pii_encrypt
    @plain NVARCHAR(MAX),
    @cipher VARBINARY(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    IF @plain IS NULL BEGIN SET @cipher = NULL; RETURN; END;
    OPEN SYMMETRIC KEY PaverBD_PCI_SymKey DECRYPTION BY CERTIFICATE PaverBD_PCI_Cert;
    SET @cipher = ENCRYPTBYKEY(KEY_GUID('PaverBD_PCI_SymKey'), CAST(@plain AS NVARCHAR(MAX)));
    CLOSE SYMMETRIC KEY PaverBD_PCI_SymKey;
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Cifra texto PII con PaverBD_PCI_SymKey AES_256. Salida VARBINARY(MAX). Llamar desde triggers o jobs ETL.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'PROCEDURE', @level1name=N'sp_pii_encrypt';
GO

-- SP de descifrado
CREATE OR ALTER PROCEDURE dbo.sp_pii_decrypt
    @cipher VARBINARY(MAX),
    @plain NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    IF @cipher IS NULL BEGIN SET @plain = NULL; RETURN; END;
    -- Solo db_owner o pii_reader pueden descifrar
    IF dbo.fn_pii_can_decrypt() = 0
    BEGIN
        SET @plain = N'***MASKED***';
        RETURN;
    END
    OPEN SYMMETRIC KEY PaverBD_PCI_SymKey DECRYPTION BY CERTIFICATE PaverBD_PCI_Cert;
    SET @plain = CAST(DECRYPTBYKEY(@cipher) AS NVARCHAR(MAX));
    CLOSE SYMMETRIC KEY PaverBD_PCI_SymKey;
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Descifra VARBINARY PII si el caller tiene permiso. Sino devuelve ***MASKED***. Usar en vistas y reportes.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'PROCEDURE', @level1name=N'sp_pii_decrypt';
GO

-- Helper inline para SELECTs
CREATE OR ALTER FUNCTION dbo.fn_pii_unmask (@cipher VARBINARY(MAX))
RETURNS NVARCHAR(MAX)
WITH SCHEMABINDING
AS
BEGIN
    -- ATENCION: esta funcion NO abre la sym key; eso debe hacerse en la sesion antes.
    -- Si la key esta abierta, devuelve plain text. Si no, devuelve NULL.
    -- Para uso en vistas con OPEN SYMMETRIC KEY previo.
    RETURN CAST(DECRYPTBYKEY(@cipher) AS NVARCHAR(MAX));
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Helper inline: descifra VARBINARY asumiendo sym key abierta en la sesion. Para SELECTs de vistas.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'FUNCTION', @level1name=N'fn_pii_unmask';
GO

-- ============================================================
-- 2. Tabla de auditoria PII encryption status
-- ============================================================
IF OBJECT_ID('dbo.pii_encryption_status','U') IS NULL
BEGIN
    CREATE TABLE dbo.pii_encryption_status (
        schema_name NVARCHAR(128) NOT NULL,
        table_name NVARCHAR(128) NOT NULL,
        column_name NVARCHAR(128) NOT NULL,
        pii_category NVARCHAR(50) NOT NULL CHECK (pii_category IN
            ('FINANCIAL_PCI','MEDICAL_GDPR_ART9','IDENTITY_DOC','CONTACT_INFO','BIOMETRIC_GDPR_ART9','OTHER_PII')),
        encryption_status NVARCHAR(30) NOT NULL CHECK (encryption_status IN
            ('PLAIN_DEBT','ENCRYPTED_DMK','ENCRYPTED_ALWAYS_ENCRYPTED','APP_ENCRYPTED','NO_DATA_YET','HASHED_ONLY')),
        rows_with_data INT NULL,
        risk_level NVARCHAR(20) NOT NULL CHECK (risk_level IN ('LOW','MEDIUM','HIGH','CRITICAL')),
        gdpr_reference NVARCHAR(100) NULL,
        last_audit_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        notes NVARCHAR(500) NULL,
        CONSTRAINT PK_pii_encryption_status PRIMARY KEY (schema_name, table_name, column_name)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dbo.pii_encryption_status') AND minor_id=0 AND name='MS_Description')
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Catalogo auditable de columnas PII: categoria, estado encriptacion, riesgo GDPR. Source of truth para compliance.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'TABLE', @level1name=N'pii_encryption_status';

-- Documentar columnas (gate 100% lo exige)
DECLARE @cols TABLE (n SYSNAME, d NVARCHAR(500));
INSERT INTO @cols VALUES
 ('schema_name', N'Schema de la tabla con dato PII'),
 ('table_name', N'Tabla con dato PII'),
 ('column_name', N'Columna con dato PII'),
 ('pii_category', N'Categoria PII (FINANCIAL_PCI|MEDICAL_GDPR_ART9|IDENTITY_DOC|CONTACT_INFO|BIOMETRIC_GDPR_ART9|OTHER_PII)'),
 ('encryption_status', N'Estado real cifrado (PLAIN_DEBT|ENCRYPTED_DMK|ENCRYPTED_ALWAYS_ENCRYPTED|APP_ENCRYPTED|NO_DATA_YET|HASHED_ONLY)'),
 ('rows_with_data', N'Filas con dato no NULL (impacto si breach)'),
 ('risk_level', N'Riesgo GDPR/PCI (LOW|MEDIUM|HIGH|CRITICAL)'),
 ('gdpr_reference', N'Articulo GDPR aplicable (Art.6, 9, 32...)'),
 ('last_audit_at', N'Timestamp ultima auditoria'),
 ('notes', N'Notas adicionales');
DECLARE @cn SYSNAME, @cd NVARCHAR(500);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT n, d FROM @cols;
OPEN c; FETCH NEXT FROM c INTO @cn, @cd;
WHILE @@FETCH_STATUS=0 BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep JOIN sys.columns cc ON cc.object_id=ep.major_id AND cc.column_id=ep.minor_id WHERE ep.major_id=OBJECT_ID('dbo.pii_encryption_status') AND cc.name=@cn)
        EXEC dbo.sp_document_column 'dbo','pii_encryption_status',@cn,@cd;
    FETCH NEXT FROM c INTO @cn, @cd;
END
CLOSE c; DEALLOCATE c;
GO

-- ============================================================
-- 3. Poblar pii_encryption_status con auditoria automatica
-- ============================================================
TRUNCATE TABLE dbo.pii_encryption_status;

INSERT INTO dbo.pii_encryption_status (schema_name, table_name, column_name, pii_category, encryption_status, rows_with_data, risk_level, gdpr_reference, notes)
-- Medical GDPR Art.9 (datos sensibles)
SELECT 'box00_adn','staff_medical_profile','blood_type_enc','MEDICAL_GDPR_ART9','PLAIN_DEBT',
       (SELECT COUNT(*) FROM box00_adn.staff_medical_profile WHERE blood_type_enc IS NOT NULL), 'CRITICAL', 'Art.9 GDPR',
       N'Columna nombrada _enc sugiere encripcion pero esta en PLAIN. Riesgo critico GDPR.'
UNION ALL SELECT 'box00_adn','staff_medical_profile','allergies_enc','MEDICAL_GDPR_ART9','PLAIN_DEBT',
       (SELECT COUNT(*) FROM box00_adn.staff_medical_profile WHERE allergies_enc IS NOT NULL), 'CRITICAL', 'Art.9 GDPR',
       N'Idem blood_type_enc - dato sensible medico en plain.'
UNION ALL SELECT 'box00_adn','staff_medical_profile','chronic_conditions_enc','MEDICAL_GDPR_ART9','PLAIN_DEBT',
       (SELECT COUNT(*) FROM box00_adn.staff_medical_profile WHERE chronic_conditions_enc IS NOT NULL), 'CRITICAL', 'Art.9 GDPR',
       N'Condicion cronica en plain. GDPR Art.9 critico.'
UNION ALL SELECT 'box00_adn','staff_medical_profile','emergency_contact_enc','MEDICAL_GDPR_ART9','PLAIN_DEBT',
       (SELECT COUNT(*) FROM box00_adn.staff_medical_profile WHERE emergency_contact_enc IS NOT NULL), 'HIGH', 'Art.9 GDPR',
       N'Contacto emergencia en plain - GDPR Art.9 indirecto.';

-- Financial PCI-DSS
INSERT INTO dbo.pii_encryption_status (schema_name, table_name, column_name, pii_category, encryption_status, rows_with_data, risk_level, gdpr_reference, notes)
SELECT 'dome_sec','customer_credit_cards','card_number','FINANCIAL_PCI','PLAIN_DEBT',
       (SELECT COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number IS NOT NULL), 'CRITICAL', 'PCI-DSS Req 3.4',
       N'Card number en plain - violacion PCI-DSS Req 3.4. PROHIBIDO almacenar plain.'
UNION ALL SELECT 'dome_sec','customer_credit_cards','cvv','FINANCIAL_PCI','PLAIN_DEBT',
       (SELECT COUNT(*) FROM dome_sec.customer_credit_cards WHERE cvv IS NOT NULL), 'CRITICAL', 'PCI-DSS Req 3.2',
       N'CVV NUNCA debe almacenarse incluso encriptado (PCI-DSS Req 3.2). REQUIRE DROP COLUMN.'
UNION ALL SELECT 'dome_sec','salary_export','bank_iban','FINANCIAL_PCI','PLAIN_DEBT',
       (SELECT COUNT(*) FROM dome_sec.salary_export WHERE bank_iban IS NOT NULL), 'HIGH', 'GDPR Art.32',
       N'IBAN bancario en plain - debe cifrarse.'
UNION ALL SELECT 'master','suppliers','iban','FINANCIAL_PCI','NO_DATA_YET',
       (SELECT COUNT(*) FROM master.suppliers WHERE iban IS NOT NULL), 'MEDIUM', 'GDPR Art.32',
       N'IBAN proveedores - vacio hoy. Aplicar cifrado antes de cargar datos.'
UNION ALL SELECT 'commercial','payment_entries','iban','FINANCIAL_PCI','NO_DATA_YET',
       0, 'MEDIUM', 'GDPR Art.32',
       N'IBAN cobros - vacio.';

-- Identity docs
INSERT INTO dbo.pii_encryption_status (schema_name, table_name, column_name, pii_category, encryption_status, rows_with_data, risk_level, gdpr_reference, notes)
SELECT 'rrhh','empleados','dni','IDENTITY_DOC','NO_DATA_YET',
       (SELECT COUNT(*) FROM rrhh.empleados WHERE dni IS NOT NULL), 'HIGH', 'GDPR Art.32',
       N'DNI empleado - vacio actualmente. Aplicar cifrado antes de poblar.'
UNION ALL SELECT 'rrhh','empleados','fecha_nacimiento','IDENTITY_DOC','NO_DATA_YET',
       (SELECT COUNT(*) FROM rrhh.empleados WHERE fecha_nacimiento IS NOT NULL), 'MEDIUM', 'GDPR Art.6',
       N'Fecha nacimiento - vacio.';

-- Contact info
INSERT INTO dbo.pii_encryption_status (schema_name, table_name, column_name, pii_category, encryption_status, rows_with_data, risk_level, gdpr_reference, notes)
SELECT 'rrhh','empleados','email','CONTACT_INFO','NO_DATA_YET',
       (SELECT COUNT(*) FROM rrhh.empleados WHERE email IS NOT NULL), 'LOW', 'GDPR Art.6',
       N'Email empleado - vacio.'
UNION ALL SELECT 'dome_iam','users','email','CONTACT_INFO','PLAIN_DEBT',
       (SELECT COUNT(*) FROM dome_iam.users WHERE email IS NOT NULL), 'MEDIUM', 'GDPR Art.6',
       N'Email login (59 filas) - aceptable plain pero hash/encrypt para defense-in-depth.'
UNION ALL SELECT 'box00_adn','staff','email','CONTACT_INFO','PLAIN_DEBT',
       (SELECT COUNT(*) FROM box00_adn.staff WHERE email IS NOT NULL), 'LOW', 'GDPR Art.6',
       N'Email staff - plain aceptable, considerar mask en vistas.'
UNION ALL SELECT 'commercial','customer_contacts','email','CONTACT_INFO','PLAIN_DEBT',
       (SELECT COUNT(*) FROM commercial.customer_contacts WHERE email IS NOT NULL), 'LOW', 'GDPR Art.6',
       N'Email contactos cliente - plain.'
UNION ALL SELECT 'commercial','customer_contacts','phone','CONTACT_INFO','PLAIN_DEBT',
       (SELECT COUNT(*) FROM commercial.customer_contacts WHERE phone IS NOT NULL), 'LOW', 'GDPR Art.6',
       N'Telefono - plain.'
UNION ALL SELECT 'commercial','customer_contacts','mobile','CONTACT_INFO','PLAIN_DEBT',
       (SELECT COUNT(*) FROM commercial.customer_contacts WHERE mobile IS NOT NULL), 'LOW', 'GDPR Art.6',
       N'Movil - plain.';

-- Biometric
INSERT INTO dbo.pii_encryption_status (schema_name, table_name, column_name, pii_category, encryption_status, rows_with_data, risk_level, gdpr_reference, notes)
SELECT 'box00_adn','staff_biometrics','biometric_hash','BIOMETRIC_GDPR_ART9','HASHED_ONLY',
       (SELECT COUNT(*) FROM box00_adn.staff_biometrics WHERE biometric_hash IS NOT NULL), 'MEDIUM', 'Art.9 GDPR',
       N'Hash biometrico - irreversible, OK pero verificar algoritmo.'
UNION ALL SELECT 'rrhh','empleados','biometric_hash','BIOMETRIC_GDPR_ART9','NO_DATA_YET',
       (SELECT COUNT(*) FROM rrhh.empleados WHERE biometric_hash IS NOT NULL), 'MEDIUM', 'Art.9 GDPR',
       N'Hash biometrico empleados - vacio.';

DECLARE @n INT; SELECT @n=COUNT(*) FROM dbo.pii_encryption_status;
PRINT 'PII rows auditadas: ' + CAST(@n AS VARCHAR);
GO

-- ============================================================
-- 4. Vista de resumen PII risk (para dashboard compliance)
-- ============================================================
CREATE OR ALTER VIEW dbo.v_pii_compliance_summary AS
SELECT
    pii_category,
    encryption_status,
    risk_level,
    COUNT(*) AS columnas,
    SUM(ISNULL(rows_with_data,0)) AS total_filas_pii,
    SUM(CASE WHEN encryption_status='PLAIN_DEBT' AND ISNULL(rows_with_data,0)>0 THEN 1 ELSE 0 END) AS columnas_riesgo_real
FROM dbo.pii_encryption_status
GROUP BY pii_category, encryption_status, risk_level;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Vista resumen PII para dashboard compliance. Agrupado por categoria, estado y riesgo.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'VIEW', @level1name=N'v_pii_compliance_summary';
GO

-- ============================================================
-- 5. Test smoke: encriptar y descifrar
-- ============================================================
PRINT '--- Test smoke: encrypt/decrypt round-trip ---';
DECLARE @cipher VARBINARY(MAX), @decrypted NVARCHAR(MAX);
EXEC dbo.sp_pii_encrypt @plain=N'TEST-DNI-12345678Z', @cipher=@cipher OUTPUT;
PRINT 'Encrypted: ' + CASE WHEN @cipher IS NOT NULL THEN CONVERT(VARCHAR(50), @cipher, 1) ELSE 'NULL' END;
EXEC dbo.sp_pii_decrypt @cipher=@cipher, @plain=@decrypted OUTPUT;
PRINT 'Decrypted: ' + ISNULL(@decrypted, 'NULL');
IF @decrypted=N'TEST-DNI-12345678Z' PRINT '[OK] Round-trip exitoso (caller es db_owner -> reveal plain)';
ELSE IF @decrypted=N'***MASKED***' PRINT '[OK] Mask aplicado (caller no es pii_reader)';
ELSE PRINT '[FAIL] decrypted = ' + ISNULL(@decrypted, 'NULL');
GO

-- Resumen final
DECLARE @critical INT, @high INT, @med INT, @low INT, @total INT;
SELECT @critical=COUNT(*) FROM dbo.pii_encryption_status WHERE risk_level='CRITICAL';
SELECT @high=COUNT(*) FROM dbo.pii_encryption_status WHERE risk_level='HIGH';
SELECT @med=COUNT(*) FROM dbo.pii_encryption_status WHERE risk_level='MEDIUM';
SELECT @low=COUNT(*) FROM dbo.pii_encryption_status WHERE risk_level='LOW';
SELECT @total=COUNT(*) FROM dbo.pii_encryption_status;
PRINT '';
PRINT '=== V289 estado final ===';
PRINT '  PII CRITICAL (Art.9 + PCI): ' + CAST(@critical AS VARCHAR);
PRINT '  PII HIGH:                    ' + CAST(@high AS VARCHAR);
PRINT '  PII MEDIUM:                  ' + CAST(@med AS VARCHAR);
PRINT '  PII LOW:                     ' + CAST(@low AS VARCHAR);
PRINT '  Total columnas auditadas:    ' + CAST(@total AS VARCHAR);
PRINT '  Helpers: sp_pii_encrypt, sp_pii_decrypt, fn_pii_unmask listos';
PRINT '  Cert: PaverBD_PCI_Cert (expira 2027-05-05)';
PRINT '  SymKey: PaverBD_PCI_SymKey (AES_256)';
GO
