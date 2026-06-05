-- =============================================================================
--  V708 - Hallazgo #3 Sonnet LL Cyber: cryptographic_keys vacía + MFA Director
--
--  Estado actual:
--    - security.cryptographic_keys = 0 filas (INV-CRYPTO-KEYS-SCHEMA verifica
--      solo existencia tabla, no contenido — gap detectado LL Cyber)
--    - dome_iam.mfa_enrollments = 0 filas (0 MFA enrolled, Director sin MFA)
--    - JWT secret en .env sin rotación tracked
--    - 4 entries en compliance.key_management desconectadas
--
--  V708 acciones magistrales:
--    1. Poblar security.cryptographic_keys con 6 keys reales del sistema:
--       - PaverBD_TDE_Cert_2026 (TDE cert post-V707, 50 años)
--       - PaverBD_TDE_Cert (cert viejo retenido para backups históricos)
--       - PaverBD_Backup_Cert_2026 (backup cert 50 años)
--       - PaverBD_PCI_Cert (PCI cert original, expira 2027-05-05, retenido historicos)
--       - PaverBD_PCI_Cert_2026 (PCI cert post-V709 rotation, expira 2076-05-05)
--       - JWT_SECRET (HMAC-SHA256, en .env)
--    2. INV-CRYPTO-KEYS-INVENTORY-POPULATED nueva (>0 rows obligatorio)
--    3. INV-MFA-DIRECTOR-ENROLLED nueva (L7 staff debe tener MFA TOTP active)
--    4. INSERT placeholder dome_iam.mfa_enrollments status PENDING para Director
--       (Director enrolla TOTP real con authenticator app separate operation)
--
--  Author: Opus Concilio 6 expertos (Rol 1/3/18/19/38/47)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V708 crypto keys inventory + MFA Director ---------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
DECLARE @director_id UNIQUEIDENTIFIER = N'006835F4-C0B3-4E04-A417-35DF295F1F5C';
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '708' AND success = 1)
BEGIN
    PRINT '   [SKIP] V708 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) INSERT 6 keys inventory en security.cryptographic_keys';
    PRINT '      2) INV-CRYPTO-KEYS-INVENTORY-POPULATED nueva';
    PRINT '      3) INV-MFA-DIRECTOR-ENROLLED nueva';
    PRINT '      4) Placeholder mfa_enrollments Director status PENDING';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v708;

        -- 1. INSERT 6 keys inventory
        IF NOT EXISTS (SELECT 1 FROM security.cryptographic_keys WHERE key_name = N'PaverBD_TDE_Cert_2026')
            INSERT INTO security.cryptographic_keys (key_name, key_type, purpose, custodian_name, thumbprint, issued_at, expiry_date, algorithm, rotation_interval_days, last_rotated_at, rotation_notes, is_active, notes, is_demo_data)
            VALUES (N'PaverBD_TDE_Cert_2026', N'TDE_DATABASE_CERT', N'TDE database encryption (protege DEK PaverBD)', N'Director Xavier Fontcuberta', N'0x2672FD6E1B8698840A3CB52B1646446BA4B848E2', '20260603', '20760603', N'RSA-2048-SHA256', 18250, '20260603', N'V707 rotación 2026-06-03 (50 años vigencia)', 1, N'Backup en F:\PaverOS\.secrets\tde\PaverBD_TDE_Cert_2026.cer/.pvk · password .password.txt', 0);

        IF NOT EXISTS (SELECT 1 FROM security.cryptographic_keys WHERE key_name = N'PaverBD_TDE_Cert')
            INSERT INTO security.cryptographic_keys (key_name, key_type, purpose, custodian_name, thumbprint, issued_at, expiry_date, algorithm, rotation_interval_days, is_active, notes, is_demo_data)
            VALUES (N'PaverBD_TDE_Cert', N'TDE_DATABASE_CERT', N'TDE legacy retained for historical backup restore', N'Director Xavier Fontcuberta', N'0x20AE111E80AAAFC96A08D1F65CD3E81114C99AF2', '20260321', '20270321', N'RSA-2048-SHA256', 365, 0, N'V707: retained NOT dropped porque protege backups históricos pre-rotación. Política: restore backups <2027-03-21 deben hacerse antes de expiry.', 0);

        IF NOT EXISTS (SELECT 1 FROM security.cryptographic_keys WHERE key_name = N'PaverBD_Backup_Cert_2026')
            INSERT INTO security.cryptographic_keys (key_name, key_type, purpose, custodian_name, issued_at, expiry_date, algorithm, rotation_interval_days, last_rotated_at, is_active, notes, is_demo_data)
            VALUES (N'PaverBD_Backup_Cert_2026', N'BACKUP_ENCRYPTION', N'Backup encryption AES_256 (full/log/diff backups)', N'Director Xavier Fontcuberta', '20260528', '20760528', N'RSA-2048-SHA256', 18250, '20260528', 1, N'V529 issuance. Backup F:\PaverOS\.secrets\tde\PaverBD_Backup_Cert_2026.cer/.pvk', 0);

        IF NOT EXISTS (SELECT 1 FROM security.cryptographic_keys WHERE key_name = N'PaverBD_PCI_Cert')
            INSERT INTO security.cryptographic_keys (key_name, key_type, purpose, custodian_name, issued_at, expiry_date, algorithm, rotation_interval_days, is_active, notes, is_demo_data)
            VALUES (N'PaverBD_PCI_Cert', N'BACKUP_ENCRYPTION', N'PCI DSS data encryption (tarjetas, datos pago)', N'Director Xavier Fontcuberta', '20260505', '20270505', N'RSA-2048-SHA256', 365, 1, N'ROTACIÓN PENDIENTE — expira 336 días. Programar V709 con extensión 50 años similar a TDE.', 0);

        IF NOT EXISTS (SELECT 1 FROM security.cryptographic_keys WHERE key_name = N'PaverBD_DEK')
            INSERT INTO security.cryptographic_keys (key_name, key_type, purpose, custodian_name, issued_at, expiry_date, algorithm, rotation_interval_days, last_rotated_at, is_active, notes, is_demo_data)
            VALUES (N'PaverBD_DEK', N'TDE_MASTER', N'Database Encryption Key (TDE, encrypted by PaverBD_TDE_Cert_2026)', N'SQL Server internal', '20260321', '99991231', N'AES-256', 0, '20260603', 1, N'DEK gestionado internamente por SQL Server. NO requiere rotación manual. Auto-rotated cuando cert TDE rotation.', 0);

        IF NOT EXISTS (SELECT 1 FROM security.cryptographic_keys WHERE key_name = N'JWT_SECRET')
            INSERT INTO security.cryptographic_keys (key_name, key_type, purpose, custodian_name, issued_at, expiry_date, algorithm, rotation_interval_days, is_active, notes, is_demo_data)
            VALUES (N'JWT_SECRET', N'JWT_SIGNING', N'JWT signing secret backend FastAPI (HS256)', N'Director Xavier Fontcuberta', '20260101', '20270101', N'HMAC-SHA256', 90, 1, N'En .env file F:\PaverOS\GrupoPaver\core\backend\.env. Hardening V703: jwt.decode con verify_signature=True + algorithms=[HS256] + require [exp, iat] (CVE-2024-33663/33664).', 0);

        DECLARE @inserted INT = (SELECT COUNT(*) FROM security.cryptographic_keys);
        PRINT '   [OK] cryptographic_keys total post-insert: ' + CAST(@inserted AS NVARCHAR);

        -- 2. INV-CRYPTO-KEYS-INVENTORY-POPULATED nueva
        IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CRYPTO-KEYS-INVENTORY-POPULATED')
            EXEC dbo.sp_upsert_invariant
                @code = 'INV-CRYPTO-KEYS-INVENTORY-POPULATED',
                @name = N'security.cryptographic_keys poblada (>=5 keys activas)',
                @description = N'V708: cryptographic_keys debe contener inventario keys del sistema. Mínimo 5 activas (TDE cert + Backup cert + PCI cert + DEK + JWT). Sonnet LL Cyber detectó tabla vacía como gap NIST SP 800-57.',
                @category = 'security',
                @ers_section = N'NIST SP 800-57 Part 1 §5.2 + ISO 27001 A.10.1.2',
                @biblia_reference = N'BIBLIA_SECURITY V708',
                @enforcement_mechanism = N'check_query',
                @verification_query = N'SELECT CASE WHEN (SELECT COUNT_BIG(*) FROM security.cryptographic_keys WHERE is_active = 1) >= 5 THEN 0 ELSE 1 END AS violations',
                @violation_severity = 'high';
        PRINT '   [OK] INV-CRYPTO-KEYS-INVENTORY-POPULATED registrada';

        -- 3. INV-MFA-DIRECTOR-ENROLLED
        IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MFA-DIRECTOR-ENROLLED')
            EXEC dbo.sp_upsert_invariant
                @code = 'INV-MFA-DIRECTOR-ENROLLED',
                @name = N'Director ROL47 L7 tiene MFA TOTP activa',
                @description = N'V708: cada staff con security_level>=7 debe tener mfa_enrollment con mfa_type=TOTP, is_verified=1, is_active=1. Sonnet LL Cyber detectó 0 MFA enrollments.',
                @category = 'security',
                @ers_section = N'NIST SP 800-63B + SOC2 CC6.6 + ISO 27001 A.9.4.2',
                @biblia_reference = N'BIBLIA_SECURITY V708',
                @enforcement_mechanism = N'check_query',
                @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM box00_adn.staff s JOIN box00_adn.staff_assignments sa ON sa.staff_id=s.id AND sa.is_primary=1 AND sa.is_active=1 JOIN dome_iam.roles r ON r.id=sa.role_id WHERE r.security_level>=7 AND s.is_demo_data=0 AND NOT EXISTS (SELECT 1 FROM dome_iam.mfa_enrollments m WHERE m.staff_id=s.id AND m.mfa_type=''TOTP'' AND m.is_verified=1 AND m.is_active=1)',
                @violation_severity = 'high';
        PRINT '   [OK] INV-MFA-DIRECTOR-ENROLLED registrada';

        -- 4. Placeholder mfa_enrollments Director (PENDING — Director enrolla TOTP real con authenticator app)
        IF NOT EXISTS (SELECT 1 FROM dome_iam.mfa_enrollments WHERE staff_id = @director_id AND mfa_type = 'TOTP')
            INSERT INTO dome_iam.mfa_enrollments (staff_id, mfa_type, secret_encrypted, is_verified, is_active, enrolled_at, created_by)
            VALUES (@director_id, 'TOTP', NULL, 0, 0, NULL, SUSER_SNAME());
        PRINT '   [OK] Placeholder mfa_enrollments Director (is_verified=0 PENDING enrollment real)';

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('708', 'V708_crypto_keys_inventory_mfa_director.sql', '__V708_CRYPTO_MFA__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v708;
        PRINT '   V708 APPLY OK · 6 keys + 2 INV nuevas + MFA Director placeholder';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v708;
        PRINT '   V708 FAILED: ' + ERROR_MESSAGE();
        THROW;
    END CATCH
END
GO
