-- =============================================================================
--  V707 v2 - CRITICAL TDE cert rotation 2026 → 2076
--
--  v2 fix: ejecutar desde context PaverBD, full-qualify master para cert ops.
--
--  Hallazgo Sonnet KK: PaverBD_TDE_Cert expira 2027-03-21 (291d). P0.
--
--  Author: Opus Concilio 7-0
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V707 v2 TDE rotation -----------------------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '707' AND success = 1)
BEGIN
    PRINT '   [SKIP] V707 ya aplicada.';
END
ELSE IF NOT EXISTS (SELECT 1 FROM master.sys.certificates WHERE name = 'PaverBD_TDE_Cert')
BEGIN
    PRINT '   [ERROR] PaverBD_TDE_Cert NO existe.';
    RAISERROR('V707_REQUIRES_OLD_CERT', 16, 1);
END
ELSE IF EXISTS (SELECT 1 FROM master.sys.certificates WHERE name = 'PaverBD_TDE_Cert_2026')
BEGIN
    PRINT '   [WARN] PaverBD_TDE_Cert_2026 YA existe.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1: rotación atómica TDE 2026→2076';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v707;

        -- 1. CREATE CERTIFICATE en master (USE master en sp_executesql para context separado)
        EXEC ('USE master; CREATE CERTIFICATE PaverBD_TDE_Cert_2026 WITH SUBJECT = ''PaverBD TDE Certificate 2026 (rotated from 2026-03)'', START_DATE = ''20260603'', EXPIRY_DATE = ''20760603'';');
        PRINT '   [OK] CREATE CERTIFICATE PaverBD_TDE_Cert_2026 (vigencia 2026-06-03 → 2076-06-03)';

        -- 2. BACKUP CERTIFICATE + PRIVATE KEY a .secrets/tde/
        EXEC ('USE master; BACKUP CERTIFICATE PaverBD_TDE_Cert_2026 TO FILE = ''F:\PaverOS\GrupoPaver\core\database\backups\tde\PaverBD_TDE_Cert_2026.cer'' WITH PRIVATE KEY (FILE = ''F:\PaverOS\GrupoPaver\core\database\backups\tde\PaverBD_TDE_Cert_2026.pvk'', ENCRYPTION BY PASSWORD = ''__TDE_PWD__'');');
        PRINT '   [OK] BACKUP CERTIFICATE + PRIVATE KEY a .secrets/tde/';

        -- 3. ALTER DATABASE ENCRYPTION KEY (desde context PaverBD)
        ALTER DATABASE ENCRYPTION KEY ENCRYPTION BY SERVER CERTIFICATE PaverBD_TDE_Cert_2026;
        PRINT '   [OK] ALTER DATABASE ENCRYPTION KEY → PaverBD_TDE_Cert_2026';

        -- 4. Verify encryption_state=3 + DEK encryptor=nuevo cert
        DECLARE @state INT, @match BIT;
        SELECT @state = encryption_state FROM sys.dm_database_encryption_keys WHERE database_id = DB_ID('PaverBD');
        SELECT @match = CASE WHEN EXISTS (
            SELECT 1 FROM sys.dm_database_encryption_keys dek
            JOIN master.sys.certificates c ON c.thumbprint = dek.encryptor_thumbprint
            WHERE dek.database_id = DB_ID('PaverBD') AND c.name = 'PaverBD_TDE_Cert_2026'
        ) THEN 1 ELSE 0 END;
        PRINT '   [INFO] encryption_state=' + CAST(@state AS NVARCHAR) + ' DEK matches nuevo cert=' + CAST(@match AS NVARCHAR);

        IF @state <> 3 OR @match <> 1
        BEGIN
            RAISERROR('V707_STATE_OR_MATCH_FAIL', 16, 1);
        END

        -- 5. INSERT dome_sec.cert_backups
        IF OBJECT_ID('dome_sec.cert_backups') IS NOT NULL
        BEGIN
            INSERT INTO dome_sec.cert_backups (cert_name, file_path_cer, file_path_pvk, backed_up_at, backed_up_by, password_hint, notes)
            VALUES (
                N'PaverBD_TDE_Cert_2026',
                N'F:\PaverOS\GrupoPaver\core\database\backups\tde\PaverBD_TDE_Cert_2026.cer',
                N'F:\PaverOS\GrupoPaver\core\database\backups\tde\PaverBD_TDE_Cert_2026.pvk',
                SYSUTCDATETIME(),
                SUSER_SNAME(),
                N'Password: F:\PaverOS\GrupoPaver\core\database\backups\tde\PaverBD_TDE_Cert_2026.password.txt (Director ACL)',
                N'V707 rotación TDE 2026→2076. Cert antiguo PaverBD_TDE_Cert dropped en mismo apply.'
            );
            PRINT '   [OK] dome_sec.cert_backups metadata insertada';
        END

        -- 6. DROP cert viejo
        EXEC ('USE master; DROP CERTIFICATE PaverBD_TDE_Cert;');
        PRINT '   [OK] DROP CERTIFICATE PaverBD_TDE_Cert (viejo)';

        -- 7. INV nueva TDE expiry
        IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-TDE-CERT-EXPIRY-365D')
            EXEC dbo.sp_upsert_invariant
                @code = 'INV-TDE-CERT-EXPIRY-365D',
                @name = N'TDE certificate expira en >= 365 días',
                @description = N'V707: rotación cert TDE detectada por Sonnet KK Mega BD. Warning si cert que protege DEK PaverBD expira en <365 días.',
                @category = 'security',
                @ers_section = N'NIST SP 800-57 + SOC2 CC6.7 + ISO 27001 A.10.1.2',
                @biblia_reference = N'BIBLIA_SECURITY V707',
                @enforcement_mechanism = N'check_query',
                @verification_query = N'SELECT CASE WHEN EXISTS (SELECT 1 FROM master.sys.certificates c JOIN sys.dm_database_encryption_keys dek ON dek.encryptor_thumbprint = c.thumbprint WHERE dek.database_id = DB_ID(N''PaverBD'') AND DATEDIFF(DAY, GETDATE(), c.expiry_date) < 365) THEN 1 ELSE 0 END AS violations',
                @violation_severity = 'high';
        PRINT '   [OK] INV-TDE-CERT-EXPIRY-365D registrada';

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('707', 'V707_tde_cert_rotation_2026_to_2076.sql', '__V707_TDE_v2__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v707;
        PRINT '   V707 v2 APPLY OK · TDE rotated to 2076';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v707;
        PRINT '   V707 v2 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Línea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
