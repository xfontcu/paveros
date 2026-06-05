-- =============================================================================
-- V429 — Sysadmin whitelist documentation + invariante de regresión
-- =============================================================================
-- Forense F3/F4 reportó "8 sysadmin extras además del Director" como P0-16.
-- Pre-flight V429 reveló: los 8 sysadmin son TODOS legítimos (1 builtin disabled +
-- 2 cert-internals SQL Server + 4 OS services Windows + 1 Director).
-- Forense fue impreciso al contar OS services como "humanos extras".
--
-- V429 documenta el whitelist actual + crea INV-SYSADMIN-WL que dispara
-- si aparece un sysadmin NO listado en el whitelist (futuro guard).
--
-- Whitelist V429 (8 esperados):
--   1. sa                              (BUILTIN, is_disabled=1)
--   2. l_certSignPolyBaseAuthorize     (CERT_INTERNAL, PolyBase)
--   3. l_certSignSmDetach              (CERT_INTERNAL, Service Master Detach)
--   4. NT Service\MSSQLSERVER          (OS_SERVICE, SQL engine)
--   5. NT SERVICE\SQLSERVERAGENT       (OS_SERVICE, SQL Agent)
--   6. NT SERVICE\SQLWriter            (OS_SERVICE, VSS Writer backup)
--   7. NT SERVICE\Winmgmt              (OS_SERVICE, WMI)
--   8. DOMINIO\xfontcuberta            (DIRECTOR, único humano legítimo)
--
-- Cualquier sysadmin que aparezca fuera de este whitelist = regresión P0.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @start datetime2 = SYSUTCDATETIME();
DECLARE @errcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V429 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT 'Sysadmin whitelist + INV-SYSADMIN-WL';
PRINT '════════════════════════════════════════════════════════════';

-- ─── PRE-FLIGHT: confirma que los 8 esperados están y NADA más ─────────────
DECLARE @sysadmin_count INT;
SELECT @sysadmin_count = COUNT(*)
FROM sys.server_role_members rm
JOIN sys.server_principals r ON rm.role_principal_id = r.principal_id
WHERE r.name = 'sysadmin';

DECLARE @unauthorized_count INT;
SELECT @unauthorized_count = COUNT(*)
FROM sys.server_role_members rm
JOIN sys.server_principals r ON rm.role_principal_id = r.principal_id
JOIN sys.server_principals sp ON sp.principal_id = rm.member_principal_id
WHERE r.name = 'sysadmin'
  AND sp.name NOT IN (
      'sa',
      'l_certSignPolyBaseAuthorize',
      'l_certSignSmDetach',
      'NT Service\MSSQLSERVER',
      'NT SERVICE\SQLSERVERAGENT',
      'NT SERVICE\SQLWriter',
      'NT SERVICE\Winmgmt',
      'DOMINIO\xfontcuberta'
  );

PRINT 'PRE  → sysadmin total=' + CAST(@sysadmin_count AS VARCHAR)
     + ' | unauthorized=' + CAST(@unauthorized_count AS VARCHAR);

IF @unauthorized_count > 0
BEGIN
    SET @log += N'Sysadmin extras DETECTADOS (' + CAST(@unauthorized_count AS NVARCHAR(10))
             + N') — investigar antes de continuar.' + NCHAR(10);
    PRINT '  [!!!] ' + CAST(@unauthorized_count AS VARCHAR) + ' sysadmin no whitelisted detectados';
END
ELSE
    PRINT '  [OK] 0 sysadmin no whitelisted — estado limpio';

-- ─── Confirmar sa is_disabled=1 ─────────────────────────────────────────────
DECLARE @sa_disabled BIT;
SELECT @sa_disabled = is_disabled FROM sys.server_principals WHERE name = 'sa';
IF @sa_disabled = 1
    PRINT '  [OK] sa is_disabled=1';
ELSE
BEGIN
    SET @log += N'sa is_disabled=0 — bypass authentication path' + NCHAR(10);
    PRINT '  [!!!] sa is_disabled=0 — REVISAR (V417 lo debería haber detectado)';
END

-- ─── Crear INV-SYSADMIN-WL ──────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SYSADMIN-WL')
BEGIN
    BEGIN TRY
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity, is_active)
        VALUES
            ('INV-SYSADMIN-WL',
             N'Sysadmin solo en whitelist V429',
             N'Whitelist V429 (8): sa+2 cert internals+4 OS services+Director. Cualquier sysadmin fuera = brecha.',
             'seguridad',
             'ADR-009',
             N'Forense FORENSE-3 H-R05 + V429 (2026-05-24)',
             N'sp_check_all_invariants nightly + scan sys.server_role_members',
             N'SELECT COUNT(*) AS violations FROM sys.server_role_members rm JOIN sys.server_principals r ON rm.role_principal_id=r.principal_id JOIN sys.server_principals sp ON sp.principal_id=rm.member_principal_id WHERE r.name=''sysadmin'' AND sp.name NOT IN (''sa'',''l_certSignPolyBaseAuthorize'',''l_certSignSmDetach'',''NT Service\MSSQLSERVER'',''NT SERVICE\SQLSERVERAGENT'',''NT SERVICE\SQLWriter'',''NT SERVICE\Winmgmt'',''DOMINIO\xfontcuberta'')',
             'critical', 1);
        PRINT '  [+] INV-SYSADMIN-WL creado';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'INV-SYSADMIN-WL: ' + ERROR_MESSAGE() + NCHAR(10);
        PRINT '  [ERR] INV-SYSADMIN-WL: ' + ERROR_MESSAGE();
    END CATCH;
END
ELSE PRINT '  [=] INV-SYSADMIN-WL ya existía';

-- ─── INV-SA-DISABLED ─────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SA-DISABLED')
BEGIN
    BEGIN TRY
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity, is_active)
        VALUES
            ('INV-SA-DISABLED',
             N'sa BUILTIN deshabilitado',
             N'sa con is_disabled=1 obligatorio. Autenticación Windows-only desde V417.',
             'seguridad',
             'ADR-009',
             N'Forense FORENSE-4 (2026-05-24)',
             N'sp_check_all_invariants nightly',
             N'SELECT CASE WHEN is_disabled=1 THEN 0 ELSE 1 END AS violations FROM sys.server_principals WHERE name=''sa''',
             'high', 1);
        PRINT '  [+] INV-SA-DISABLED creado';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'INV-SA-DISABLED: ' + ERROR_MESSAGE() + NCHAR(10);
    END CATCH;
END
ELSE PRINT '  [=] INV-SA-DISABLED ya existía';

-- ─── REGISTRO migration_history ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '429')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES
        ('429', 'V429_sysadmin_whitelist.sql', 'sha256:pending',
         SUSER_SNAME(), SYSDATETIME(),
         CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
         NULLIF(@log, ''));
    PRINT '  [+] migration_history V429 registrado';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
           error_message = NULLIF(@log, ''),
           modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
     WHERE version = '429';
    PRINT '  [~] migration_history V429 actualizado';
END

PRINT '────────────────────────────────────────────────────────────';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT 'V429 END    ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
     + ' (elapsed ' + CAST(@elapsed_ms AS VARCHAR) + ' ms, errors=' + CAST(@errcount AS VARCHAR) + ')';
PRINT '════════════════════════════════════════════════════════════';

SELECT 'V429_RESULT' AS k,
       @sysadmin_count AS sysadmin_total,
       @unauthorized_count AS unauthorized,
       @sa_disabled AS sa_disabled,
       @errcount AS errors,
       CASE WHEN @errcount=0 AND @unauthorized_count=0 AND @sa_disabled=1 THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
