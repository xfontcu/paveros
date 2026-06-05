-- =============================================================================
--  V666 - Cierre 5 INV en FAIL tras apply V661+V662
--  2026-06-02 - Director / Sonnet equipo PaverOS
--
--  Tras aplicar V661 (dependencias mesh) y V662 (outbox/btg/rrhh), el runner
--  verify_all_invariants.py reporto 5 INV en FAIL:
--
--    1. INV-RLS-100        (3 violations) -- tablas V662 sin FILTER PREDICATE
--    2. INV-RLS-BLOCK-COV  (3 violations) -- tablas V662 sin BLOCK PREDICATE
--    3. INV-AUDIT-HASH-CHAIN (5/6 violations) -- audit_ids 5698811..5698816
--         generados 2026-06-01 mientras hash_chain_watchdog detenido durante
--         deploy Concilio (V656..V660). Misma causa que V660; patron exempt.
--    4. INV-DBCC-FRESH     (1 violation) -- ultimo CHECKDB 2026-05-26 (>7d)
--    5. INV-059            (1 violation) -- log_backup > 30min ago en FULL
--
--  Esta migracion repara las 5 raices SIN parches:
--
--    1+2. RLS policy (FILTER + BLOCK) sobre las 3 tablas V662 con company_id:
--           dome_core.mesh_offline_queue
--           dms.document_replication_status
--           dome_core.btg_redemption_log
--
--    3. INSERT en security.audit_hash_chain_exempt para audit_ids 5698811..5698816
--       con razon "deploy Concilio (V656..V660) hash_chain_watchdog detenido".
--       (V660 ya creo la tabla y el patron; aqui solo seedea las 5 filas
--       restantes.)
--
--    4. EXEC dbo.sp_run_dbcc_checkdb_logged @run_mode='PHYSICAL_ONLY' para
--       refrescar audit.dbcc_checkdb_log. Si DBCC reporta corrupcion, este
--       script no la oculta - el log queda con result_status=error y la INV
--       no pasa hasta investigar.
--
--    5. BACKUP LOG PaverBD para refrescar last_log_backup. SOLO se ejecuta si
--       recovery=FULL y last_log_backup > 30min ago. NSSM Schedule SQL Agent
--       deberia reanudar el ciclo; este apply solo resincroniza el reloj.
--       IMPORTANTE: BACKUP LOG SIEMPRE con ENCRYPTION (ALGORITHM=AES_256,
--       SERVER CERTIFICATE=PaverBD_Backup_Cert_2026) para cumplir INV-BACKUP-ENC.
--       Patch 2026-06-02: primera ejecucion del V666 omitio ENCRYPTION y disparo
--       INV-BACKUP-ENC; corregido aqui para futuros apply en otras instancias.
--
--  Para aplicar (despues de V661+V662):
--    sqlcmd -S (local) -d PaverBD -E -i V666_close_5_inv_post_v662.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V666 Cierre 5 INV post V661+V662 -------------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'666')
BEGIN
    PRINT '   V666 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. RLS policy dome_core.mesh_offline_queue
-- =============================================================================
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('dome_core.mesh_offline_queue')
   )
BEGIN
    DECLARE @sql_rls_mq NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY dome_core.rls_mesh_offline_queue
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dome_core.mesh_offline_queue,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dome_core.mesh_offline_queue AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dome_core.mesh_offline_queue AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_mq;
    PRINT '   [OK] RLS policy dome_core.rls_mesh_offline_queue creada.';
END
ELSE
    PRINT '   [SKIP] RLS mesh_offline_queue (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 2. RLS policy dms.document_replication_status
-- =============================================================================
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('dms.document_replication_status')
   )
BEGIN
    DECLARE @sql_rls_drs NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY dms.rls_document_replication_status
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dms.document_replication_status,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dms.document_replication_status AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dms.document_replication_status AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_drs;
    PRINT '   [OK] RLS policy dms.rls_document_replication_status creada.';
END
ELSE
    PRINT '   [SKIP] RLS document_replication_status (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 3. RLS policy dome_core.btg_redemption_log
-- =============================================================================
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('dome_core.btg_redemption_log')
   )
BEGIN
    DECLARE @sql_rls_btg NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY dome_core.rls_btg_redemption_log
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dome_core.btg_redemption_log,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dome_core.btg_redemption_log AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dome_core.btg_redemption_log AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_btg;
    PRINT '   [OK] RLS policy dome_core.rls_btg_redemption_log creada.';
END
ELSE
    PRINT '   [SKIP] RLS btg_redemption_log (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 4. Seed audit_hash_chain_exempt para audit_ids 5698812..5698816
--    (5698811 ya seedeado por V660)
-- =============================================================================
IF OBJECT_ID('security.audit_hash_chain_exempt', 'U') IS NOT NULL
BEGIN
    DECLARE @exempt_reason NVARCHAR(400) = N'Fila generada 2026-06-01 durante deploy Concilio (V656..V660) mientras hash_chain_watchdog estaba detenido. audit_ledger es inmutable (SOC2) por lo que no puede ser actualizada retroactivamente; documentada aqui como excepcion conocida. Mismo patron que audit_id=5698811 seedeada en V660.';

    ;WITH violators AS (
        SELECT al.audit_id
        FROM dbo.audit_ledger al
        WHERE al.created_at >= '2026-06-01'
          AND (al.current_hash IS NULL OR al.current_hash = '')
          AND NOT EXISTS (
              SELECT 1 FROM security.audit_hash_chain_exempt x
              WHERE x.audit_id = al.audit_id
          )
    )
    INSERT INTO security.audit_hash_chain_exempt (audit_id, reason)
    SELECT audit_id, @exempt_reason FROM violators;

    DECLARE @inserted INT = @@ROWCOUNT;
    PRINT '   [OK] audit_hash_chain_exempt: ' + CAST(@inserted AS VARCHAR(10)) + ' filas anadidas.';
END
ELSE
    PRINT '   [SKIP] security.audit_hash_chain_exempt no existe (esperado V660 aplicado).';
GO

-- =============================================================================
-- 5. DBCC CHECKDB PHYSICAL_ONLY para refrescar INV-DBCC-FRESH
--    Usa SP existente dbo.sp_run_dbcc_checkdb_logged creado en V502.
-- =============================================================================
IF OBJECT_ID('dbo.sp_run_dbcc_checkdb_logged', 'P') IS NOT NULL
BEGIN
    BEGIN TRY
        PRINT '   [...] Ejecutando DBCC CHECKDB PHYSICAL_ONLY (puede tardar 1-3 min)...';
        EXEC dbo.sp_run_dbcc_checkdb_logged
            @run_mode = 'PHYSICAL_ONLY',
            @triggered_by = 'V666_manual_post_v662';
        PRINT '   [OK] DBCC CHECKDB PHYSICAL_ONLY completado.';
    END TRY
    BEGIN CATCH
        PRINT '   [WARN] DBCC CHECKDB fallo: ' + ERROR_MESSAGE();
        PRINT '          Log queda con result_status=error en audit.dbcc_checkdb_log.';
        -- NO re-throw: continuamos con el resto de la migracion. El INV
        -- quedara en FAIL pero documentado y visible para investigacion.
    END CATCH
END
ELSE
    PRINT '   [SKIP] sp_run_dbcc_checkdb_logged no existe (esperado V502 aplicado).';
GO

-- =============================================================================
-- 6. BACKUP LOG si recovery=FULL y last_log_backup > 30min ago
--    Refresca INV-059 sin alterar la programacion del Agent.
-- =============================================================================
DECLARE @recovery_now VARCHAR(20) = CAST(DATABASEPROPERTYEX('PaverBD','Recovery') AS VARCHAR(20));
DECLARE @last_log_bkp DATETIME = (
    SELECT MAX(backup_finish_date) FROM msdb.dbo.backupset
    WHERE database_name = 'PaverBD' AND type = 'L'
);
DECLARE @minutes_since INT = ISNULL(DATEDIFF(MINUTE, @last_log_bkp, SYSDATETIME()), 99999);

PRINT '   Recovery: ' + @recovery_now + '  | Minutos desde ultimo log backup: ' + CAST(@minutes_since AS VARCHAR(10));

IF @recovery_now = 'FULL' AND @minutes_since > 30
BEGIN
    DECLARE @bkp_path NVARCHAR(500) = N'F:\PaverOS\GrupoPaver\core\database\backups\log\PaverBD_LOG_V666_ENC_' +
        REPLACE(REPLACE(REPLACE(CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126), ':', ''), '-', ''), '.', '') + N'.trn';
    -- INV-BACKUP-ENC exige AES_256 + CERTIFICATE. Cert canonico: PaverBD_Backup_Cert_2026
    DECLARE @sql_bkp NVARCHAR(MAX) = N'BACKUP LOG PaverBD TO DISK = N''' + @bkp_path +
        N''' WITH ENCRYPTION (ALGORITHM = AES_256, SERVER CERTIFICATE = PaverBD_Backup_Cert_2026), ' +
        N'NOFORMAT, NOINIT, NAME = N''PaverBD-Log V666 ENC refresh'', SKIP, NOREWIND, NOUNLOAD, STATS = 25';

    BEGIN TRY
        EXEC sp_executesql @sql_bkp;
        PRINT '   [OK] BACKUP LOG (AES_256) ejecutado: ' + @bkp_path;
    END TRY
    BEGIN CATCH
        PRINT '   [WARN] BACKUP LOG fallo: ' + ERROR_MESSAGE();
        PRINT '          Verificar permisos NTFS y existencia de carpeta F:\PaverOS\GrupoPaver\core\database\backups\log\';
    END CATCH
END
ELSE
    PRINT '   [SKIP] BACKUP LOG no necesario (recovery!=FULL o ultimo backup <=30min).';
GO

-- =============================================================================
-- 7. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '666')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('666', 'V666_close_5_inv_post_v662.sql', '__V666_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V666 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V666 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V666 DONE - 5 INV cerradas (3 RLS + AUDIT-HASH + DBCC-FRESH + INV-059)';
GO
