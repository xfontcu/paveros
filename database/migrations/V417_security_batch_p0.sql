-- =============================================================================
-- V417 — Security batch P0: logins zombie + backup paths + sp_update_statistics + v_os_etc_passwd
-- =============================================================================
-- Autor: Director (decisión 2026-05-24 tras forense mitocondrial)
-- Forense ref: 00_INFORME_EJECUTIVO.md → P0-05, P0-07, P0-17, P0-19
--
-- OBJETIVOS:
--   1. DROP 100 logins attacker_* (pen-test 2026-03-28 sin cleanup) +
--      sonnet_impl/sonnet_prod (con db_user en PaverBD).
--   2. Fix paths backup jobs (F:\PaverBD\ → F:\PaverOS\database\)
--      → 3 jobs afectados: PaverBD_Daily_Backup, PaverBD_Hourly_LogBackup,
--      PaverBD_Cleanup_Old_Backups.
--   3. Fix maintenance.sp_update_statistics: 3 strings ilegales según CHECK
--      ('statistics'→'STATISTICS_UPDATE', 'OK'→'SUCCESS', 'ERROR'→'FAILED').
--   4. DROP dbo.v_os_etc_passwd (vista "/etc/passwd" expone PII de 78 staff,
--      0 callers, ningún uso legítimo).
--
-- IDEMPOTENTE. ATÓMICA por bloque (TRY/CATCH cada paso, errcount agregado).
-- ROLLBACK: no aplica para DROPs irreversibles; restaurar de backup PRE_V416.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @start datetime2 = SYSUTCDATETIME();
DECLARE @errcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';
DECLARE @msg NVARCHAR(MAX);

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V417 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT '════════════════════════════════════════════════════════════';

-- ─── 1. DROP db users sonnet_impl + sonnet_prod (en PaverBD) ─────────────────
USE PaverBD;

BEGIN TRY
    DECLARE @u SYSNAME;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT name FROM sys.database_principals
        WHERE name IN ('sonnet_impl','sonnet_prod');
    OPEN c; FETCH NEXT FROM c INTO @u;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC('DROP USER [' + @u + ']');
        PRINT '  [-] DB user [' + @u + '] eliminado de PaverBD';
        FETCH NEXT FROM c INTO @u;
    END
    CLOSE c; DEALLOCATE c;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP USER sonnet: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] DROP USER sonnet: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 2. DROP 100 attacker_* + sonnet_impl + sonnet_prod LOGINs (master) ──────
USE master;

DECLARE @dropped INT = 0;
DECLARE @lname SYSNAME;
DECLARE c2 CURSOR LOCAL FAST_FORWARD FOR
    SELECT name FROM sys.server_principals
    WHERE name LIKE 'attacker[_]%' OR name IN ('sonnet_impl','sonnet_prod');
OPEN c2; FETCH NEXT FROM c2 INTO @lname;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        EXEC('DROP LOGIN [' + @lname + ']');
        SET @dropped += 1;
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'DROP LOGIN ' + @lname + N': ' + ERROR_MESSAGE() + NCHAR(10);
    END CATCH;
    FETCH NEXT FROM c2 INTO @lname;
END
CLOSE c2; DEALLOCATE c2;
PRINT '  [-] ' + CAST(@dropped AS VARCHAR(10)) + ' LOGINs zombie eliminados (target 102)';

-- ─── 3. Fix backup paths en SQL Agent jobs ───────────────────────────────────
USE msdb;

BEGIN TRY
    DECLARE @before INT, @after INT;

    SELECT @before = COUNT(*)
    FROM dbo.sysjobsteps js JOIN dbo.sysjobs j ON j.job_id=js.job_id
    WHERE js.command LIKE '%F:\PaverBD\backups\%';

    UPDATE js
    SET js.command = REPLACE(js.command, 'F:\PaverBD\backups\', 'F:\PaverOS\database\backups\')
    FROM dbo.sysjobsteps js
    JOIN dbo.sysjobs j ON j.job_id = js.job_id
    WHERE js.command LIKE '%F:\PaverBD\backups\%';

    SELECT @after = COUNT(*)
    FROM dbo.sysjobsteps js JOIN dbo.sysjobs j ON j.job_id=js.job_id
    WHERE js.command LIKE '%F:\PaverBD\backups\%';

    PRINT '  [~] backup paths fixed: ' + CAST(@before AS VARCHAR(10))
         + ' steps reescritos (residual=' + CAST(@after AS VARCHAR(10)) + ')';

    IF @after > 0
    BEGIN
        SET @errcount += 1;
        SET @log += N'BACKUP_PATH: ' + CAST(@after AS NVARCHAR(10)) + N' steps residual con F:\PaverBD\' + NCHAR(10);
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'BACKUP_PATH UPDATE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] BACKUP_PATH: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 4. Fix maintenance.sp_update_statistics (strings ilegales) ──────────────
USE PaverBD;

BEGIN TRY
    EXEC('
ALTER PROCEDURE maintenance.sp_update_statistics
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @log_id BIGINT = 0;
    BEGIN TRY
        DECLARE @start DATETIME2 = SYSUTCDATETIME();
        INSERT INTO maintenance.maintenance_log (task_name, task_type, start_time, result, details)
        VALUES (''Update statistics'', ''STATISTICS_UPDATE'', @start, ''PENDING'', ''Full database sp_updatestats'');
        SET @log_id = SCOPE_IDENTITY();

        EXEC sp_updatestats;

        UPDATE maintenance.maintenance_log
        SET end_time = SYSUTCDATETIME(),
            result = ''SUCCESS'',
            details = details + N'' | Completado sin errores''
        WHERE id = @log_id;

        SELECT ''Estadisticas actualizadas'' AS resultado, SYSUTCDATETIME() AS ejecutado_en;
    END TRY
    BEGIN CATCH
        IF @log_id > 0
            UPDATE maintenance.maintenance_log
            SET end_time = SYSUTCDATETIME(), result = ''FAILED'', error_message = ERROR_MESSAGE()
            WHERE id = @log_id;
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES (''maintenance'', ''sp_update_statistics'', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
    ');
    PRINT '  [~] maintenance.sp_update_statistics ALTERed: strings ahora STATISTICS_UPDATE/SUCCESS/FAILED + SYSUTCDATETIME + SET XACT_ABORT ON';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'ALTER sp_update_statistics: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] ALTER sp_update_statistics: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 5. DROP dbo.v_os_etc_passwd (0 callers, expone PII) ─────────────────────
BEGIN TRY
    IF OBJECT_ID('dbo.v_os_etc_passwd','V') IS NOT NULL
    BEGIN
        DROP VIEW dbo.v_os_etc_passwd;
        PRINT '  [-] dbo.v_os_etc_passwd eliminada (PII leak vector)';
    END
    ELSE
        PRINT '  [SKIP] dbo.v_os_etc_passwd no existe';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP v_os_etc_passwd: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] DROP v_os_etc_passwd: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 6. INVARIANTES NUEVAS ───────────────────────────────────────────────────

-- INV-NO-ATTACKER-LOGINS
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NO-ATTACKER')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-NO-ATTACKER',
         N'Sin SQL logins con nombre attacker_*',
         N'Pen-test 2026-03-28 dejó 100 logins attacker_0..99 + sonnet_impl/prod. V417 limpia. Reaparición = brecha.',
         'seguridad',
         'ADR-009 / ADR-010',
         N'Forense FORENSE-4 (2026-05-24) — P0-05',
         N'sp_check_all_invariants nightly + query master.sys.server_principals',
         N'SELECT COUNT(*) AS violations FROM master.sys.server_principals WHERE name LIKE ''attacker[_]%'' OR name IN (''sonnet_impl'',''sonnet_prod'')',
         'CRITICAL', 1);
    PRINT '  [+] INV-NO-ATTACKER creado';
END
ELSE PRINT '  [=] INV-NO-ATTACKER ya existía';

-- INV-BACKUP-PATH-PAVEROS
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-BACKUP-PATH-OK')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-BACKUP-PATH-OK',
         N'Backup jobs apuntan a F:\PaverOS\ no F:\PaverBD\',
         N'Post Big-Bang ADR-002 los paths antiguos F:\PaverBD\backups\ están muertos. Cualquier job que vuelva a apuntar allí = backup silenciosamente perdido.',
         'seguridad',
         'ADR-002 / ADR-013',
         N'Forense FORENSE-6 (2026-05-24) — P0-07 (25 fallos / 7 días)',
         N'sp_check_all_invariants nightly + scan msdb.sysjobsteps',
         N'SELECT COUNT(*) AS violations FROM msdb.dbo.sysjobsteps WHERE command LIKE ''%F:\PaverBD\backups\%''',
         'CRITICAL', 1);
    PRINT '  [+] INV-BACKUP-PATH-OK creado';
END
ELSE PRINT '  [=] INV-BACKUP-PATH-OK ya existía';

-- INV-NO-ETC-PASSWD
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NO-ETC-PASSWD')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-NO-ETC-PASSWD',
         N'Sin vista v_os_etc_passwd ni equivalente',
         N'Vista metafórica /etc/passwd expone id+code+nombre+email+dept de 78 staff sin RLS. Vector exfiltración PII.',
         'gdpr',
         'ADR-010',
         N'Forense FORENSE-4 (2026-05-24) — P0-19',
         N'sp_check_all_invariants nightly + scan sys.views',
         N'SELECT COUNT(*) AS violations FROM sys.views WHERE name IN (''v_os_etc_passwd'',''v_etc_passwd'',''v_user_dump'')',
         'CRITICAL', 1);
    PRINT '  [+] INV-NO-ETC-PASSWD creado';
END
ELSE PRINT '  [=] INV-NO-ETC-PASSWD ya existía';

-- ─── 7. REGISTRO migration_history ───────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '417')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES
        ('417', 'V417_security_batch_p0.sql', 'sha256:pending',
         SUSER_SNAME(), SYSDATETIME(),
         CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
         NULLIF(@log, ''));
    PRINT '  [+] migration_history V417 registrado';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
           error_message = NULLIF(@log, ''),
           modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
     WHERE version = '417';
    PRINT '  [~] migration_history V417 actualizado';
END

PRINT '────────────────────────────────────────────────────────────';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT 'V417 END    ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
     + ' (elapsed ' + CAST(@elapsed_ms AS VARCHAR(20)) + ' ms, errors=' + CAST(@errcount AS VARCHAR(10)) + ')';
PRINT '════════════════════════════════════════════════════════════';

-- Resultado final visible
SELECT 'V417_RESULT' AS k,
       (SELECT COUNT(*) FROM master.sys.server_principals WHERE name LIKE 'attacker[_]%' OR name IN ('sonnet_impl','sonnet_prod')) AS attacker_logins_left,
       (SELECT COUNT(*) FROM msdb.dbo.sysjobsteps WHERE command LIKE '%F:\PaverBD\backups\%') AS bad_paths_left,
       (SELECT COUNT(*) FROM sys.views WHERE name = 'v_os_etc_passwd') AS etc_passwd_left,
       @errcount AS errors,
       CASE WHEN @errcount = 0 THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
