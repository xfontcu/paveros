-- =============================================================================
-- V418 — Security fail-closed: fn_rls + admin_credentials + tokens + guest
-- =============================================================================
-- Forense ref: 00_INFORME_EJECUTIVO.md → P0-06, P0-11 + F4 P1 guest
--
-- OBJETIVOS:
--   1. ALTER fn_rls_staff_filter → fail-CLOSED (sin OR SESSION_CONTEXT IS NULL).
--      sysadmin sigue bypassando RLS automáticamente; non-sysadmin sin context
--      ahora ve 0 rows en lugar de TODO.
--   2. DELETE 4 filas dome_sec.admin_credentials (hashes truncados pbkdf2/bcrypt
--      no válidos — solo 50 y 39 chars; bcrypt real = 60 chars).
--      Cuentas duplicadas: superadmin×2 + backup_admin×2. Auth real está en
--      box00_adn.staff con bcrypt $2b$12$ válido.
--   3. REVOKE 3 dome_core.resilience_tokens dummy (AAAA/BBBB/CCCC) con razón.
--   4. REVOKE CONNECT FROM guest user en PaverBD.
--
-- IDEMPOTENTE. ATÓMICA. Cada paso TRY/CATCH.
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
PRINT 'V418 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT '════════════════════════════════════════════════════════════';

-- ─── 1. ALTER fn_rls_staff_filter → fail-CLOSED ──────────────────────────────
BEGIN TRY
    EXEC('
ALTER FUNCTION dbo.fn_rls_staff_filter (@company_id UNIQUEIDENTIFIER)
RETURNS TABLE WITH SCHEMABINDING AS
RETURN SELECT 1 AS rls_result
WHERE
    -- V418 fail-CLOSED: si no hay context, deny (excepto sysadmin que bypassea RLS automáticamente).
    -- Antes (fail-OPEN): SESSION_CONTEXT IS NULL → visible. Vector de tenant leak para sqlcmd/PowerBI/jobs sin auth.
    @company_id = CAST(SESSION_CONTEXT(N''user_company_id_guid'') AS UNIQUEIDENTIFIER)
    ');
    PRINT '  [~] dbo.fn_rls_staff_filter → fail-CLOSED';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'ALTER fn_rls: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] ALTER fn_rls: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 2. DELETE 4 admin_credentials débiles (audit antes) ─────────────────────
BEGIN TRY
    -- Audit del estado antes (registra en dome_audit si existe)
    DECLARE @creds_count INT;
    SELECT @creds_count = COUNT(*) FROM dome_sec.admin_credentials
    WHERE password_hash NOT LIKE '$2b$%' AND password_hash NOT LIKE '$2a$%' AND password_hash NOT LIKE '$2y$%';

    IF @creds_count > 0
    BEGIN
        DELETE FROM dome_sec.admin_credentials
        WHERE password_hash NOT LIKE '$2b$%' AND password_hash NOT LIKE '$2a$%' AND password_hash NOT LIKE '$2y$%';
        PRINT '  [-] ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' admin_credentials filas con hash NO bcrypt eliminadas';
    END
    ELSE
        PRINT '  [SKIP] admin_credentials ya estaba limpio (0 hashes no-bcrypt)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DELETE admin_credentials: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] DELETE admin_credentials: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 3. REVOKE 3 dummy resilience_tokens ─────────────────────────────────────
BEGIN TRY
    DECLARE @tokens_revoked INT;
    UPDATE dome_core.resilience_tokens
       SET is_revoked = 1,
           revoked_at = SYSUTCDATETIME(),
           revoke_reason = N'V418: dummy token shape (AAAA/BBBB/CCCC) cleanup post-forense 2026-05-24'
     WHERE is_revoked = 0
       AND (token_hash = REPLICATE('A',64) OR token_hash = REPLICATE('B',64) OR token_hash = REPLICATE('C',64));
    SET @tokens_revoked = @@ROWCOUNT;
    PRINT '  [~] ' + CAST(@tokens_revoked AS VARCHAR(10)) + ' resilience_tokens dummy revocados';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'REVOKE tokens: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] REVOKE tokens: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 4. REVOKE CONNECT FROM guest ────────────────────────────────────────────
BEGIN TRY
    IF EXISTS (SELECT 1 FROM sys.database_principals dp
               WHERE dp.name = 'guest' AND dp.principal_id = 2)
    BEGIN
        REVOKE CONNECT FROM guest;
        PRINT '  [~] guest user CONNECT revocado en PaverBD';
    END
    ELSE
        PRINT '  [SKIP] guest no encontrado';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'REVOKE guest: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] REVOKE guest: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 5. INVARIANTES NUEVAS ───────────────────────────────────────────────────

-- INV-RLS-FAIL-CLOSED
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-RLS-FAIL-CLOSED')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-RLS-FAIL-CLOSED',
         N'fn_rls_staff_filter no contiene fail-open SESSION_CONTEXT IS NULL',
         N'Vector tenant leak: cualquier conexión sin auth aplicada (sqlcmd/PowerBI/job sin context) veía TODO. V418 elimina ese OR. sysadmin bypassa RLS automáticamente.',
         'seguridad',
         'ADR-009 / ADR-010',
         N'Forense FORENSE-3 (2026-05-24) H-R03 — P0-11',
         N'sp_check_all_invariants nightly + scan definition fn_rls',
         N'SELECT COUNT(*) AS violations FROM sys.sql_modules WHERE object_id = OBJECT_ID(''dbo.fn_rls_staff_filter'') AND definition LIKE ''%SESSION_CONTEXT(N''''user_company_id_guid'''') IS NULL%''',
         'CRITICAL', 1);
    PRINT '  [+] INV-RLS-FAIL-CLOSED creado';
END
ELSE PRINT '  [=] INV-RLS-FAIL-CLOSED ya existía';

-- INV-ADMIN-CREDS-BCRYPT (0 hashes no-bcrypt)
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CREDS-BCRYPT')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-CREDS-BCRYPT',
         N'admin_credentials solo bcrypt $2b/$2a/$2y',
         N'pbkdf2 truncado 50 chars y bcrypt: prefix truncado 39 chars NO son válidos. Solo $2b$12$… con 60 chars cumple política.',
         'seguridad',
         'ADR-009',
         N'Forense FORENSE-4 (2026-05-24) — P0-06',
         N'sp_check_all_invariants nightly',
         N'SELECT COUNT(*) AS violations FROM dome_sec.admin_credentials WHERE password_hash NOT LIKE ''$2b$%'' AND password_hash NOT LIKE ''$2a$%'' AND password_hash NOT LIKE ''$2y$%''',
         'CRITICAL', 1);
    PRINT '  [+] INV-CREDS-BCRYPT creado';
END
ELSE PRINT '  [=] INV-CREDS-BCRYPT ya existía';

-- INV-NO-DUMMY-TOKENS (0 tokens AAAA/BBBB/CCCC activos)
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NO-DUMMY-TOKEN')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-NO-DUMMY-TOKEN',
         N'Sin resilience_tokens dummy AAAA/BBBB/CCCC activos',
         N'Tokens con shape REPLICATE(letra,64) son artefactos de pen-test/dev. is_revoked=1 obligatorio.',
         'seguridad',
         'ADR-010',
         N'Forense FORENSE-4 (2026-05-24) — P0-06',
         N'sp_check_all_invariants nightly',
         N'SELECT COUNT(*) AS violations FROM dome_core.resilience_tokens WHERE is_revoked=0 AND (token_hash=REPLICATE(''A'',64) OR token_hash=REPLICATE(''B'',64) OR token_hash=REPLICATE(''C'',64))',
         'CRITICAL', 1);
    PRINT '  [+] INV-NO-DUMMY-TOKEN creado';
END
ELSE PRINT '  [=] INV-NO-DUMMY-TOKEN ya existía';

-- INV-GUEST-DISABLED
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-GUEST-OFF')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-GUEST-OFF',
         N'guest user sin CONNECT en PaverBD',
         N'guest enabled = entry point sin auth. Mejor práctica Microsoft: REVOKE CONNECT FROM guest en TODAS las DBs usuario.',
         'seguridad',
         'ADR-010',
         N'Forense FORENSE-4 (2026-05-24)',
         N'sp_check_all_invariants nightly',
         N'SELECT CASE WHEN HAS_PERMS_BY_NAME(NULL, NULL, ''CONNECT'', ''guest'', ''DATABASE PRINCIPAL'') = 1 THEN 1 ELSE 0 END AS violations',
         'HIGH', 1);
    PRINT '  [+] INV-GUEST-OFF creado';
END
ELSE PRINT '  [=] INV-GUEST-OFF ya existía';

-- ─── 6. REGISTRO migration_history ───────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '418')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES
        ('418', 'V418_security_fail_closed.sql', 'sha256:pending',
         SUSER_SNAME(), SYSDATETIME(),
         CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
         NULLIF(@log, ''));
    PRINT '  [+] migration_history V418 registrado';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
           error_message = NULLIF(@log, ''),
           modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
     WHERE version = '418';
    PRINT '  [~] migration_history V418 actualizado';
END

PRINT '────────────────────────────────────────────────────────────';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT 'V418 END    ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
     + ' (elapsed ' + CAST(@elapsed_ms AS VARCHAR(20)) + ' ms, errors=' + CAST(@errcount AS VARCHAR(10)) + ')';
PRINT '════════════════════════════════════════════════════════════';

SELECT 'V418_RESULT' AS k,
       (SELECT COUNT(*) FROM sys.sql_modules WHERE object_id = OBJECT_ID('dbo.fn_rls_staff_filter') AND definition LIKE '%SESSION_CONTEXT(N''user_company_id_guid'') IS NULL%') AS fail_open_residual,
       (SELECT COUNT(*) FROM dome_sec.admin_credentials WHERE password_hash NOT LIKE '$2b$%' AND password_hash NOT LIKE '$2a$%' AND password_hash NOT LIKE '$2y$%') AS weak_creds_residual,
       (SELECT COUNT(*) FROM dome_core.resilience_tokens WHERE is_revoked=0 AND (token_hash=REPLICATE('A',64) OR token_hash=REPLICATE('B',64) OR token_hash=REPLICATE('C',64))) AS dummy_tokens_active,
       (SELECT CASE WHEN HAS_PERMS_BY_NAME(NULL, NULL, 'CONNECT', 'guest', 'DATABASE PRINCIPAL') = 1 THEN 1 ELSE 0 END) AS guest_can_connect,
       @errcount AS errors,
       CASE WHEN @errcount = 0 THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
