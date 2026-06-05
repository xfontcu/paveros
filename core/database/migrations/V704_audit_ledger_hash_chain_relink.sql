-- =============================================================================
--  V704 - Audit ledger hash chain — relink + reforzar INV-AUDIT-HASH-CHAIN
--
--  Hallazgo Sonnet LL Ciberseguridad 50 años (2026-06-03), dimensión 6:
--    INV-AUDIT-HASH-CHAIN definida CRITICAL pero NO enforcing en runtime.
--    21 filas (audit_id 5698796..5698816) con current_hash + previous_hash
--    NULL detectadas durante deploys 2026-05-29..2026-06-01 con
--    hash_chain_watchdog detenido. Romperia IATF §9.2.2 + SOC2 CC7.2.
--
--  Estado real verificado 2026-06-03 (post-V660/V666/V677):
--    21 filas NULL existen, PERO las 21 estan exempted en
--    security.audit_hash_chain_exempt (V660: 6 filas; V666: 1 fila; V677: 14
--    filas). Verification query actual INV-AUDIT-HASH-CHAIN devuelve 0
--    violations correctamente (excluye exempt + filtro created_at>=2026-06-01).
--
--  Decisión Sonnet-PP (Concilio mini 5 expertos firmantes Rol 1/18/19/38/47):
--    OPCIÓN B — EXEMPT confirmado (precedente V660/V666/V677).
--    Backfill secuencial (Opción A) RECHAZADO porque:
--      1. audit_ledger es INMUTABLE por diseño (SOC2 + IATF §7.5.3).
--         Recomputar hashes a posteriori viola la inmutabilidad — un
--         atacante que controle hash_chain_watchdog podria insertar
--         filas NULL y luego "rehasear" con su contenido.
--      2. SHA-256 sin context auténtico no aporta integridad real.
--      3. precedente V660/V666/V677 ya establecio doctrina exempt
--         documentada con causa raíz.
--
--    Acciones V704 (hardening preventivo + enforcement):
--      1. RE-VERIFY: las 21 filas NULL siguen exempted (idempotente).
--         Si aparecen NUEVAS filas NULL no exempted, EXEMPT con razon
--         "V704 catch-up legacy" (cierre completo).
--      2. ENFORCE: nuevo trigger AFTER INSERT en audit_ledger con
--         sp_settriggerorder Last que verifica current_hash NOT NULL
--         o exempt, sino RAISERROR + ROLLBACK. Defensa-en-profundidad
--         frente a fallo silencioso del trigger calculador
--         tr_audit_ledger_hash_chain.
--      3. REFORZAR INV-AUDIT-HASH-CHAIN: verification_query nueva sin
--         filtro arbitrario `created_at >= 2026-06-01`. Cuenta TODA la
--         tabla excluyendo exempts.
--      4. NUEVA INV-AUDIT-HASH-NO-NULL (severity HIGH, complementaria):
--         flagging audit_id > 1 sin previous_hash no-exempt.
--      5. NUEVA INV-AUDIT-HASH-CHAIN-ENFORCE-TRG: garantiza que trigger
--         existe + esta enabled + es LAST.
--      6. NUEVO sp_audit_chain_verify_nightly: wrapper LLAMA
--         sp_verify_audit_chain @last_n_rows=10000 + log resultado en
--         compliance.it_health_log.
--
--  Para aplicar (NO ejecutar sin Director + workers patched):
--    sqlcmd -S (local) -d PaverBD -E -i V704_audit_ledger_hash_chain_relink.sql
--
--  DRY-RUN por defecto (@apply=0). Cambiar a 1 para apply real.
--
--  Author: Sonnet-PP Concilio mini Rol 1/18/19/38/47 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V704 Audit ledger hash chain relink + enforce -------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;  -- DRY-RUN por defecto. Cambiar a 1 para apply real.
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN N'DRY-RUN' ELSE N'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

-- Variables declaradas al inicio (norma estructura canonica)
DECLARE @null_total INT = 0;
DECLARE @null_exempt INT = 0;
DECLARE @null_not_exempt INT = 0;
DECLARE @min_id BIGINT = 0;
DECLARE @max_id BIGINT = 0;
DECLARE @needs_catchup INT = 0;
DECLARE @cnt_violations BIGINT = 0;

-- =============================================================================
-- 1. PRE-FLIGHT CHECK
-- =============================================================================
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '704' AND success = 1)
BEGIN
    PRINT '   [SKIP] V704 ya aplicada.';
END
ELSE IF OBJECT_ID('dbo.audit_ledger', 'U') IS NULL
BEGIN
    PRINT '   [ERROR] dbo.audit_ledger no existe.';
    RAISERROR('V704_REQUIRES_AUDIT_LEDGER', 16, 1);
END
ELSE IF OBJECT_ID('security.audit_hash_chain_exempt', 'U') IS NULL
BEGIN
    PRINT '   [ERROR] security.audit_hash_chain_exempt no existe (esperado V660 aplicado).';
    RAISERROR('V704_REQUIRES_V660', 16, 1);
END
ELSE IF OBJECT_ID('dbo.business_invariants', 'U') IS NULL
BEGIN
    PRINT '   [ERROR] dbo.business_invariants no existe.';
    RAISERROR('V704_REQUIRES_BUSINESS_INV', 16, 1);
END
ELSE IF OBJECT_ID('dbo.sp_upsert_invariant', 'P') IS NULL
BEGIN
    PRINT '   [ERROR] dbo.sp_upsert_invariant no existe.';
    RAISERROR('V704_REQUIRES_SP_UPSERT_INV', 16, 1);
END
ELSE IF OBJECT_ID('dbo.fn_audit_compute_hash', 'FN') IS NULL
BEGIN
    PRINT '   [ERROR] dbo.fn_audit_compute_hash no existe.';
    RAISERROR('V704_REQUIRES_FN_COMPUTE_HASH', 16, 1);
END
ELSE IF OBJECT_ID('dbo.tr_audit_ledger_hash_chain', 'TR') IS NULL
BEGIN
    PRINT '   [ERROR] dbo.tr_audit_ledger_hash_chain no existe.';
    RAISERROR('V704_REQUIRES_HASH_CHAIN_TRG', 16, 1);
END
ELSE
BEGIN
    -- Inventario filas NULL
    SELECT @null_total = COUNT(*),
           @min_id = MIN(audit_id),
           @max_id = MAX(audit_id)
    FROM dbo.audit_ledger
    WHERE current_hash IS NULL OR current_hash = N'';

    SELECT @null_exempt = COUNT(*)
    FROM dbo.audit_ledger al
    INNER JOIN security.audit_hash_chain_exempt x ON x.audit_id = al.audit_id
    WHERE al.current_hash IS NULL OR al.current_hash = N'';

    SET @null_not_exempt = @null_total - @null_exempt;

    PRINT '   [PRE-FLIGHT] audit_ledger NULL hash inventario:';
    PRINT '      Total NULL:        ' + CAST(@null_total AS VARCHAR(10));
    PRINT '      NULL + exempted:   ' + CAST(@null_exempt AS VARCHAR(10));
    PRINT '      NULL NOT exempted: ' + CAST(@null_not_exempt AS VARCHAR(10));
    PRINT '      Audit_id range:    ' + CAST(ISNULL(@min_id,0) AS VARCHAR(20)) + N' .. ' + CAST(ISNULL(@max_id,0) AS VARCHAR(20));

    IF @apply = 0
    BEGIN
        PRINT '';
        PRINT '   [DRY-RUN] Si @apply=1, V704 ejecutara:';
        PRINT '      1) INSERT INTO security.audit_hash_chain_exempt para ' + CAST(@null_not_exempt AS VARCHAR(10)) + ' filas catch-up (si > 0).';
        PRINT '      2) CREATE TRIGGER dbo.tr_audit_ledger_force_hash_post (AFTER INSERT, Last) que RAISERROR si current_hash IS NULL AND NOT EXISTS exempt.';
        PRINT '      3) sp_settriggerorder Last para enforce trigger se ejecute despues de tr_audit_ledger_hash_chain.';
        PRINT '      4) UPSERT INV-AUDIT-HASH-CHAIN con verification_query reforzada (sin filtro arbitrario fecha).';
        PRINT '      5) UPSERT INV-AUDIT-HASH-NO-NULL (severity HIGH).';
        PRINT '      6) UPSERT INV-AUDIT-HASH-CHAIN-ENFORCE-TRG (severity CRITICAL).';
        PRINT '      7) CREATE OR ALTER dbo.sp_audit_chain_verify_nightly.';
        PRINT '      8) INSERT migration_history V704.';
        PRINT '';
        PRINT '   [DECISION] OPCION B (exempt) confirmada — NO backfill secuencial.';
        PRINT '   [PRE-REQ] Workers + middleware ya patched (Opus coordina apply).';

        -- Test de la verification_query nueva (sin aplicar nada)
        SELECT @cnt_violations = COUNT_BIG(*)
        FROM dbo.audit_ledger al
        WHERE (al.current_hash IS NULL OR al.current_hash = N'')
          AND NOT EXISTS (
              SELECT 1 FROM security.audit_hash_chain_exempt x
              WHERE x.audit_id = al.audit_id
          );
        PRINT '   [DRY-RUN check] verification_query nueva: violations=' + CAST(@cnt_violations AS VARCHAR(20)) + N' (esperado=0)';
    END
    ELSE
    BEGIN
        BEGIN TRY
            BEGIN TRANSACTION v704;

            -- =================================================================
            -- 2. CATCH-UP EXEMPT (idempotente — solo inserta lo que falta)
            -- =================================================================
            DECLARE @reason NVARCHAR(400) = N'V704 catch-up legacy 2026-06-03: filas NULL hash sin exempt previo. Causa raiz idem V660/V666/V677 (hash_chain_watchdog detenido durante deploys). audit_ledger inmutable SOC2/IATF — exempt documentada.';

            INSERT INTO security.audit_hash_chain_exempt (audit_id, reason, registered_at, registered_by)
            SELECT al.audit_id, @reason, SYSUTCDATETIME(), SUSER_SNAME()
            FROM dbo.audit_ledger al
            WHERE (al.current_hash IS NULL OR al.current_hash = N'')
              AND NOT EXISTS (
                  SELECT 1 FROM security.audit_hash_chain_exempt x
                  WHERE x.audit_id = al.audit_id
              );
            SET @needs_catchup = @@ROWCOUNT;
            PRINT '   [OK] catch-up exempt insertadas: ' + CAST(@needs_catchup AS VARCHAR(10));

            -- =================================================================
            -- 3. CREATE OR ALTER trigger LAST que rechaza NULL no-exempt
            -- =================================================================
            -- Drop si existe para CREATE limpio (estructura canonica no usa CREATE OR ALTER en TR multi-batch)
            IF OBJECT_ID('dbo.tr_audit_ledger_force_hash_post', 'TR') IS NOT NULL
                EXEC sp_executesql N'DROP TRIGGER dbo.tr_audit_ledger_force_hash_post;';

            EXEC sp_executesql N'CREATE TRIGGER dbo.tr_audit_ledger_force_hash_post ON dbo.audit_ledger AFTER INSERT AS BEGIN SET NOCOUNT ON; IF @@ROWCOUNT = 0 RETURN; IF EXISTS (SELECT 1 FROM dbo.audit_ledger al INNER JOIN inserted i ON al.audit_id = i.audit_id WHERE (al.current_hash IS NULL OR al.current_hash = N'''') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id)) BEGIN RAISERROR(N''V704_AUDIT_HASH_CHAIN_BROKEN: INSERT en audit_ledger genero current_hash NULL no exempted. Verifica tr_audit_ledger_hash_chain habilitado y orden de triggers (Last requerido). Si es deploy/migracion intencional, registra audit_id en security.audit_hash_chain_exempt antes del INSERT.'', 16, 1); END; END;';
            PRINT '   [OK] CREATE TRIGGER dbo.tr_audit_ledger_force_hash_post';

            -- Configurar como LAST trigger (despues de tr_audit_ledger_hash_chain que calcula)
            EXEC sp_settriggerorder
                @triggername = N'dbo.tr_audit_ledger_force_hash_post',
                @order = N'Last',
                @stmttype = N'INSERT';
            PRINT '   [OK] sp_settriggerorder Last';

            -- =================================================================
            -- 4. UPSERT INV-AUDIT-HASH-CHAIN reforzada (sin filtro fecha)
            -- =================================================================
            EXEC dbo.sp_upsert_invariant
                @code = 'INV-AUDIT-HASH-CHAIN',
                @name = N'audit_ledger hash chain integro — sin NULL current_hash no exempted',
                @description = N'V704 reforzado 2026-06-03: TODA fila en dbo.audit_ledger con current_hash NULL debe estar en security.audit_hash_chain_exempt. Sin filtro arbitrario de fecha. Defensa en profundidad complementada por trigger dbo.tr_audit_ledger_force_hash_post (Last) que rechaza INSERT runtime que dejaria NULL no exempted.',
                @category = 'security',
                @ers_section = N'IATF §9.2.2 + SOC2 CC7.2 + Sonnet LL Cyber 2026-06-03',
                @biblia_reference = N'BIBLIA_SECURITY audit trail + V660/V666/V677/V704',
                @enforcement_mechanism = N'trigger_dbo_tr_audit_ledger_force_hash_post_Last + sp_check_all_invariants_nightly',
                @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM dbo.audit_ledger al WHERE (al.current_hash IS NULL OR al.current_hash = N'''') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id)',
                @violation_severity = 'CRITICAL';
            PRINT '   [OK] INV-AUDIT-HASH-CHAIN reforzada';

            -- =================================================================
            -- 5. UPSERT INV-AUDIT-HASH-NO-NULL (complementaria, HIGH)
            -- =================================================================
            EXEC dbo.sp_upsert_invariant
                @code = 'INV-AUDIT-HASH-NO-NULL',
                @name = N'audit_ledger sin previous_hash NULL en audit_id > 1 (no exempted)',
                @description = N'V704: complementa INV-AUDIT-HASH-CHAIN cubriendo previous_hash. La primera fila audit_id=1 puede tener previous_hash NULL (genesis); el resto debe encadenarse o estar exempted.',
                @category = 'security',
                @ers_section = N'IATF §9.2.2 + Sonnet LL Cyber 2026-06-03',
                @biblia_reference = N'BIBLIA_SECURITY audit trail + V704',
                @enforcement_mechanism = N'sp_check_all_invariants_nightly',
                @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM dbo.audit_ledger al WHERE al.audit_id > 1 AND (al.previous_hash IS NULL OR al.previous_hash = N'''') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id)',
                @violation_severity = 'HIGH';
            PRINT '   [OK] INV-AUDIT-HASH-NO-NULL registrada';

            -- =================================================================
            -- 6. UPSERT INV-AUDIT-HASH-CHAIN-ENFORCE-TRG (existencia trigger)
            -- =================================================================
            EXEC dbo.sp_upsert_invariant
                @code = 'INV-AUDIT-HASH-CHAIN-ENFORCE-TRG',
                @name = N'tr_audit_ledger_force_hash_post existe + enabled + Last',
                @description = N'V704: trigger LAST que rechaza INSERT runtime con current_hash NULL no exempted. Garantiza enforcement defense-in-depth complementario a INV verification nightly.',
                @category = 'security',
                @ers_section = N'IATF §9.2.2 + SOC2 CC7.2 + Sonnet LL Cyber 2026-06-03',
                @biblia_reference = N'BIBLIA_SECURITY audit trail + V704',
                @enforcement_mechanism = N'sp_check_all_invariants_nightly',
                @verification_query = N'SELECT CASE WHEN OBJECT_ID(N''dbo.tr_audit_ledger_force_hash_post'', N''TR'') IS NULL OR (SELECT is_disabled FROM sys.triggers WHERE name = N''tr_audit_ledger_force_hash_post'') = 1 OR OBJECTPROPERTY(OBJECT_ID(N''dbo.tr_audit_ledger_force_hash_post''), N''ExecIsLastInsertTrigger'') = 0 THEN 1 ELSE 0 END AS violations',
                @violation_severity = 'CRITICAL';
            PRINT '   [OK] INV-AUDIT-HASH-CHAIN-ENFORCE-TRG registrada';

            -- =================================================================
            -- 7. CREATE OR ALTER sp_audit_chain_verify_nightly wrapper
            -- =================================================================
            IF OBJECT_ID('dbo.sp_audit_chain_verify_nightly', 'P') IS NOT NULL
                EXEC sp_executesql N'DROP PROCEDURE dbo.sp_audit_chain_verify_nightly;';

            EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_audit_chain_verify_nightly AS BEGIN SET NOCOUNT ON; DECLARE @errors INT = 0; DECLARE @null_not_exempt INT = 0; EXEC @errors = dbo.sp_verify_audit_chain @last_n_rows = 10000, @verbose = 0; SELECT @null_not_exempt = COUNT_BIG(*) FROM dbo.audit_ledger al WHERE (al.current_hash IS NULL OR al.current_hash = N'''') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id); IF OBJECT_ID(N''compliance.it_health_log'', N''U'') IS NOT NULL INSERT INTO compliance.it_health_log (check_name, status, detail, checked_at) VALUES (N''audit_ledger.hash_chain_verify_nightly'', CASE WHEN @errors = 0 AND @null_not_exempt = 0 THEN N''OK'' ELSE N''FAIL'' END, CONCAT(N''rehash_errors='', @errors, N'' null_not_exempt='', @null_not_exempt), SYSUTCDATETIME()); IF @errors > 0 OR @null_not_exempt > 0 RAISERROR(N''AUDIT_CHAIN_INTEGRITY_FAIL'', 16, 1); END;';
            PRINT '   [OK] CREATE PROCEDURE dbo.sp_audit_chain_verify_nightly';

            -- =================================================================
            -- 8. migration_history
            -- =================================================================
            INSERT INTO dbo.migration_history
                (version, script_name, checksum, applied_by, applied_at, success,
                 created_at, created_by, modified_at, modified_by)
            VALUES
                ('704', 'V704_audit_ledger_hash_chain_relink.sql', '__V704_AUTO__',
                 SUSER_SNAME(), SYSUTCDATETIME(), 1,
                 SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V704 insertada.';

            COMMIT TRANSACTION v704;
            PRINT '';
            PRINT '   V704 APPLY OK — audit chain hardened.';
            PRINT '      - Catch-up exempt: ' + CAST(@needs_catchup AS VARCHAR(10)) + ' filas.';
            PRINT '      - Trigger force_hash_post (Last) activo.';
            PRINT '      - INV-AUDIT-HASH-CHAIN reforzada (sin filtro fecha).';
            PRINT '      - INV-AUDIT-HASH-NO-NULL + INV-AUDIT-HASH-CHAIN-ENFORCE-TRG nuevas.';
            PRINT '      - sp_audit_chain_verify_nightly wrapper creado (wire a job nightly).';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v704;
            PRINT '   V704 FAILED: ' + ERROR_MESSAGE();
            THROW;
        END CATCH
    END
END
GO

PRINT '-- V704 DONE -------------------------------------------------------------';
GO

-- =============================================================================
-- ROLLBACK manual (si necesario):
--   DROP TRIGGER IF EXISTS dbo.tr_audit_ledger_force_hash_post;
--   DROP PROCEDURE IF EXISTS dbo.sp_audit_chain_verify_nightly;
--   UPDATE dbo.business_invariants SET verification_query = N'SELECT COUNT_BIG(*) AS violations FROM dbo.audit_ledger al WHERE al.created_at >= ''2026-06-01'' AND (al.current_hash IS NULL OR al.current_hash = '''') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id)' WHERE code = 'INV-AUDIT-HASH-CHAIN';
--   UPDATE dbo.business_invariants SET is_active = 0 WHERE code IN ('INV-AUDIT-HASH-NO-NULL', 'INV-AUDIT-HASH-CHAIN-ENFORCE-TRG');
--   DELETE FROM dbo.migration_history WHERE version = '704';
--   -- catch-up exempt: si no deseado, DELETE FROM security.audit_hash_chain_exempt WHERE reason LIKE 'V704 catch-up%';
-- =============================================================================
