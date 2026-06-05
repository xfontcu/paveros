-- =============================================================================
--  V709 - CRITICAL PCI-DSS cert rotation 2027 to 2076 (50 anos PGO)
--
--  Hallazgo Sonnet KK Mega audit (2026-06-03):
--    PaverBD_PCI_Cert expira 2027-05-05 (336 dias). Control PCI-DSS 3.5.1.
--
--  Patron V707 (sin DEK rekey: PCI cert NO protege DEK, solo simetricas PCI).
--  Cert viejo PaverBD_PCI_Cert RETENIDO para descifrar datos PCI historicos.
--
--  Password en F:\PaverOS\.secrets\tde\PaverBD_PCI_Cert_2026.password.txt
--  (Director ACL only). Placeholder __PCI_PWD__ sustituido por PowerShell apply.
--
--  Author: Opus + Concilio 7-0 + Sonnet KK
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V709 PCI cert rotation 2026 to 2076 ---------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '709' AND success = 1)
BEGIN
    PRINT '   [SKIP] V709 ya aplicada.';
END
ELSE IF NOT EXISTS (SELECT 1 FROM master.sys.certificates WHERE name = 'PaverBD_PCI_Cert')
BEGIN
    PRINT '   [ERROR] PaverBD_PCI_Cert NO existe.';
    RAISERROR('V709_REQUIRES_OLD_PCI_CERT', 16, 1);
END
ELSE IF EXISTS (SELECT 1 FROM master.sys.certificates WHERE name = 'PaverBD_PCI_Cert_2026')
BEGIN
    PRINT '   [WARN] PaverBD_PCI_Cert_2026 YA existe.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE CERTIFICATE PaverBD_PCI_Cert_2026 EXPIRY 2076-06-03';
    PRINT '      2) BACKUP CERTIFICATE + PRIVATE KEY a backups/tde/';
    PRINT '      3) INSERT dome_sec.cert_backups metadata';
    PRINT '      4) UPDATE security.cryptographic_keys: PCI_Cert is_active=0, INSERT PCI_Cert_2026 active';
    PRINT '      5) INSERT INV-PCI-CERT-EXPIRY-365D';
    PRINT '      6) NO DROP cert viejo (retain por datos PCI historicos)';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v709;

        -- 1. CREATE CERTIFICATE (context master)
        EXEC ('USE master; CREATE CERTIFICATE PaverBD_PCI_Cert_2026 WITH SUBJECT = ''PaverBD PCI-DSS Data Encryption Certificate 2026 (rotated)'', START_DATE = ''20260603'', EXPIRY_DATE = ''20760603'';');
        PRINT '   [OK] CREATE CERTIFICATE PaverBD_PCI_Cert_2026 (vigencia 2026-06-03 -> 2076-06-03)';

        -- 2. BACKUP CERTIFICATE + PRIVATE KEY a backups/tde/ (Director ACL move post-apply)
        EXEC ('USE master; BACKUP CERTIFICATE PaverBD_PCI_Cert_2026 TO FILE = ''F:\PaverOS\GrupoPaver\core\database\backups\tde\v709-pci\PaverBD_PCI_Cert_2026.cer'' WITH PRIVATE KEY (FILE = ''F:\PaverOS\GrupoPaver\core\database\backups\tde\v709-pci\PaverBD_PCI_Cert_2026.pvk'', ENCRYPTION BY PASSWORD = ''__PCI_PWD__'');');
        PRINT '   [OK] BACKUP CERTIFICATE + PRIVATE KEY a backups/tde/';

        -- 3. INSERT dome_sec.cert_backups metadata
        IF OBJECT_ID('dome_sec.cert_backups') IS NOT NULL
        BEGIN
            INSERT INTO dome_sec.cert_backups (cert_name, file_path_cer, file_path_pvk, backed_up_at, backed_up_by, password_hint, notes)
            VALUES (
                N'PaverBD_PCI_Cert_2026',
                N'F:\PaverOS\.secrets\tde\PaverBD_PCI_Cert_2026.cer',
                N'F:\PaverOS\.secrets\tde\PaverBD_PCI_Cert_2026.pvk',
                SYSUTCDATETIME(),
                SUSER_SNAME(),
                N'Password: F:\PaverOS\.secrets\tde\PaverBD_PCI_Cert_2026.password.txt (Director ACL)',
                N'V709 rotacion PCI 2026 a 2076. Cert antiguo PaverBD_PCI_Cert RETAINED para datos PCI historicos.'
            );
            PRINT '   [OK] dome_sec.cert_backups metadata insertada';
        END

        -- 4. UPDATE security.cryptographic_keys
        IF EXISTS (SELECT 1 FROM security.cryptographic_keys WHERE key_name = N'PaverBD_PCI_Cert')
        BEGIN
            UPDATE security.cryptographic_keys
            SET is_active = 0,
                purpose = purpose + N' (rotated 2026-06-03, retained for historical PCI data)',
                modified_at = SYSUTCDATETIME(),
                modified_by = SUSER_SNAME()
            WHERE key_name = N'PaverBD_PCI_Cert';
            PRINT '   [OK] PCI_Cert viejo marcado is_active=0';
        END

        IF NOT EXISTS (SELECT 1 FROM security.cryptographic_keys WHERE key_name = N'PaverBD_PCI_Cert_2026')
        BEGIN
            DECLARE @pci_thumb NVARCHAR(64);
            SELECT @pci_thumb = CONVERT(NVARCHAR(64), thumbprint, 1) FROM master.sys.certificates WHERE name = N'PaverBD_PCI_Cert_2026';

            INSERT INTO security.cryptographic_keys (
                key_id, key_name, key_type, purpose,
                thumbprint, issued_at, expiry_date, algorithm,
                rotation_interval_days, is_active, is_demo_data,
                created_at, created_by, modified_at, modified_by
            )
            VALUES (
                NEWID(),
                N'PaverBD_PCI_Cert_2026',
                N'BACKUP_ENCRYPTION',
                N'PCI-DSS data encryption (rotated 2026-06-03, vigencia 2076-06-03)',
                @pci_thumb,
                '2026-06-03', '2076-06-03',
                N'RSA-2048',
                18250,
                1, 0,
                SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
            );
            PRINT '   [OK] PCI_Cert_2026 nuevo insertado is_active=1 thumbprint=' + ISNULL(@pci_thumb,'NULL');
        END

        -- 5. INV-PCI-CERT-EXPIRY-365D
        IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-PCI-CERT-EXPIRY-365D')
            EXEC dbo.sp_upsert_invariant
                @code = 'INV-PCI-CERT-EXPIRY-365D',
                @name = N'PCI-DSS certificate expira en >= 365 dias',
                @description = N'V709: rotacion cert PCI detectada por Sonnet KK Mega BD. Warning si cert PCI activo expira en <365 dias. Control PCI-DSS 3.5.1.',
                @category = 'security',
                @ers_section = N'PCI-DSS 3.5.1 + ISO 27001 A.10.1.2',
                @biblia_reference = N'BIBLIA_SECURITY V709',
                @enforcement_mechanism = N'check_query',
                @verification_query = N'SELECT CASE WHEN EXISTS (SELECT 1 FROM master.sys.certificates WHERE name = N''PaverBD_PCI_Cert_2026'' AND DATEDIFF(DAY, GETDATE(), expiry_date) < 365) THEN 1 ELSE 0 END AS violations',
                @violation_severity = 'high';
        PRINT '   [OK] INV-PCI-CERT-EXPIRY-365D registrada';

        -- 6. migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('709', 'V709_pci_cert_rotation_2026_to_2076.sql', '__V709_PCI__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v709;
        PRINT '   V709 APPLY OK - PCI rotated to 2076';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v709;
        PRINT '   V709 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
