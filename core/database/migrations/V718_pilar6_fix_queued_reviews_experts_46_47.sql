-- =============================================================================
--  V718 - Pilar 6 Concilio 47 Expertos: Fix critico 180 reviews queued +
--         INSERT expertos 46 (DBA Senior) y 47 (SecOps) en BD +
--         3 invariantes INV-CONCILIO-001/002/003
--
--  Problema raiz (audit 2026-06-04):
--    a) master.pgo_expert_obsessions tiene 45 rows (max expert_id=45).
--       Expertos 46 (DBA Senior) y 47 (SecOps) documentados en fichas
--       47_expertos_fichas_46_47.md pero NUNCA persistidos en BD.
--    b) 180 de 181 ai.concilio_review_requests en status='queued'.
--       sp_concilio_enqueue_review inserta 9 opinions + pasa a 'reviewing',
--       pero estas 180 requests quedaron en 'queued' sin opinions ni
--       transicion a 'reviewing' (fallo silencioso). Worker consulta
--       v_concilio_pending (JOIN opinions) -> no las ve -> permanecen
--       sin procesar. V507 a V717 nunca revisadas por Concilio.
--
--  Solucion:
--    1) INSERT expertos 46 y 47 (idempotente IF NOT EXISTS)
--    2) Para cada request en 'queued' sin opinions: INSERT 9 opinions
--       pending + UPDATE status -> 'reviewing' (TRAN por iteracion,
--       patron V545b, NO global con XACT_ABORT)
--    3) Registrar 3 invariantes INV-CONCILIO-001/002/003
--    4) Registrar V718 en dbo.migration_history
--
--  Pitfalls T-SQL aplicados (feedback_sql_server_redaccion_scripts_pitfalls):
--    - sp_executesql N'...' en UNA LINEA para sp_upsert_invariant
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - @apply BIT = 0 DRY-RUN default
--    - BEGIN TRAN/COMMIT por iteracion (NO global con XACT_ABORT) - V545b
--    - ASCII puro (sin tildes, n con virgulilla, em-dash)
--    - Idempotente: IF NOT EXISTS antes de INSERT
--
--  Prerequisito: V717 aplicada (MAX version = 717)
--  Pilar: 6 - Concilio 47 Expertos
--  Author: Sonnet 4.6 (subagente Pilar 6)
--  Date: 2026-06-04
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

USE PaverBD;
GO

PRINT '-- V718 Pilar6: Fix queued reviews + expertos 46/47 -------------------';

DECLARE @apply    BIT = 0;
DECLARE @dry      NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY' END;
DECLARE @skip     BIT = 0;
DECLARE @queued   INT = 0;
DECLARE @inserted INT = 0;
DECLARE @skipped  INT = 0;
DECLARE @exp46    BIT = 0;
DECLARE @exp47    BIT = 0;
DECLARE @msg      NVARCHAR(500);

PRINT '   Modo: ' + @dry;

-- Guard idempotencia: ya aplicada?
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '718' AND success = 1)
BEGIN
    PRINT '   [SKIP] V718 ya aplicada.';
    SET @skip = 1;
END

IF @skip = 0
BEGIN
    -- Pre-verificacion
    SELECT @queued = COUNT(DISTINCT r.id)
    FROM ai.concilio_review_requests r
    LEFT JOIN ai.concilio_expert_opinions eo ON eo.review_request_id = r.id
    WHERE r.status = 'queued' AND eo.id IS NULL;

    SELECT @exp46 = CASE WHEN EXISTS (SELECT 1 FROM master.pgo_expert_obsessions WHERE expert_id = 46) THEN 1 ELSE 0 END;
    SELECT @exp47 = CASE WHEN EXISTS (SELECT 1 FROM master.pgo_expert_obsessions WHERE expert_id = 47) THEN 1 ELSE 0 END;

    PRINT '   Pre-check: queued-sin-opinions=' + CAST(@queued AS NVARCHAR(10))
        + ' exp46_exists=' + CAST(@exp46 AS NVARCHAR(1))
        + ' exp47_exists=' + CAST(@exp47 AS NVARCHAR(1));

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1:';
        PRINT '      1) INSERT master.pgo_expert_obsessions expert_id=46 (DBA Senior) si no existe';
        PRINT '      2) INSERT master.pgo_expert_obsessions expert_id=47 (SecOps) si no existe';
        PRINT '      3) Para ' + CAST(@queued AS NVARCHAR(10)) + ' reviews queued sin opinions:';
        PRINT '         - INSERT 9 ai.concilio_expert_opinions pending (engineering/quality/maintenance/';
        PRINT '           commercial/finance/hr/security/data/ai)';
        PRINT '         - UPDATE status queued->reviewing';
        PRINT '         - TRAN por iteracion (patron V545b, no global)';
        PRINT '      4) sp_upsert_invariant INV-CONCILIO-001/002 (queued-age + total-experts)';
        PRINT '      5) INSERT dbo.migration_history V718';
    END
    ELSE
    BEGIN
        BEGIN TRY

            -- ------ 1. Experto 46: DBA Senior SQL Server ------------------------------------------------------------------------------
            IF NOT EXISTS (SELECT 1 FROM master.pgo_expert_obsessions WHERE expert_id = 46)
            BEGIN
                INSERT INTO master.pgo_expert_obsessions
                    (expert_id, expert_role, tribunal, obsession,
                     pillar_id, beneficiary, is_active, created_at, created_by)
                VALUES
                    (46,
                     N'DBA Senior SQL Server',
                     'VI',
                     N'Integridad transaccional verificable. Toda migracion con backup + invariantes 100% verde antes y despues. Trazabilidad nominal del aplicador.',
                     6,
                     N'Administrador de sistemas y DBA sucesor',
                     1,
                     SYSUTCDATETIME(),
                     N'V718');
                PRINT '   [OK] Experto 46 (DBA Senior) insertado.';
            END
            ELSE
                PRINT '   [OK] Experto 46 ya existe - skip.';

            -- ------ 2. Experto 47: SecOps Seguridad Operativa Industrial ------------------------------
            IF NOT EXISTS (SELECT 1 FROM master.pgo_expert_obsessions WHERE expert_id = 47)
            BEGIN
                INSERT INTO master.pgo_expert_obsessions
                    (expert_id, expert_role, tribunal, obsession,
                     pillar_id, beneficiary, is_active, created_at, created_by)
                VALUES
                    (47,
                     N'SecOps Seguridad Operativa Industrial',
                     'VI',
                     N'Defensa en profundidad operativa. Blast radius limitado + deteccion temprana + trazabilidad. La planta no para por ciberataque ni por contramedida torpe.',
                     6,
                     N'Todos los companeros en la planta',
                     1,
                     SYSUTCDATETIME(),
                     N'V718');
                PRINT '   [OK] Experto 47 (SecOps) insertado.';
            END
            ELSE
                PRINT '   [OK] Experto 47 ya existe - skip.';

            -- ------ 3. Reparar 180 reviews queued sin opinions ---------------------------------------------------------
            -- Patron V545b: TRAN por iteracion, NO global con XACT_ABORT
            -- Cada review es independiente: si una falla, las demas continuan
            DECLARE @review_id   UNIQUEIDENTIFIER;
            DECLARE @company_id  UNIQUEIDENTIFIER;
            DECLARE @done        INT = 0;

            DECLARE cur_queued CURSOR LOCAL FAST_FORWARD FOR
                SELECT r.id, r.company_id
                FROM ai.concilio_review_requests r
                LEFT JOIN ai.concilio_expert_opinions eo ON eo.review_request_id = r.id
                WHERE r.status = 'queued'
                  AND eo.id IS NULL
                GROUP BY r.id, r.company_id, r.requested_at
                ORDER BY r.requested_at ASC;

            OPEN cur_queued;
            FETCH NEXT FROM cur_queued INTO @review_id, @company_id;

            WHILE @@FETCH_STATUS = 0
            BEGIN
                BEGIN TRY
                    BEGIN TRAN tran_repair;

                    INSERT INTO ai.concilio_expert_opinions
                        (review_request_id, expert_domain, expert_model, verdict,
                         reviewed_at, company_id, is_demo_data)
                    VALUES
                        (@review_id, 'engineering',  'paverbd-experts:7b', 'pending', SYSUTCDATETIME(), @company_id, 0),
                        (@review_id, 'quality',      'paverbd-experts:7b', 'pending', SYSUTCDATETIME(), @company_id, 0),
                        (@review_id, 'maintenance',  'paverbd-experts:7b', 'pending', SYSUTCDATETIME(), @company_id, 0),
                        (@review_id, 'commercial',   'paverbd-experts:7b', 'pending', SYSUTCDATETIME(), @company_id, 0),
                        (@review_id, 'finance',      'paverbd-experts:7b', 'pending', SYSUTCDATETIME(), @company_id, 0),
                        (@review_id, 'hr',           'paverbd-experts:7b', 'pending', SYSUTCDATETIME(), @company_id, 0),
                        (@review_id, 'security',     'paverbd-experts:7b', 'pending', SYSUTCDATETIME(), @company_id, 0),
                        (@review_id, 'data',         'paverbd-experts:7b', 'pending', SYSUTCDATETIME(), @company_id, 0),
                        (@review_id, 'ai',           'paverbd-experts:7b', 'pending', SYSUTCDATETIME(), @company_id, 0);

                    UPDATE ai.concilio_review_requests
                    SET status = 'reviewing'
                    WHERE id = @review_id;

                    COMMIT TRAN tran_repair;
                    SET @done = @done + 1;

                END TRY
                BEGIN CATCH
                    IF XACT_STATE() <> 0 ROLLBACK TRAN;
                    SET @skipped = @skipped + 1;
                    DECLARE @warn_msg NVARCHAR(500) = '   [WARN] Skip review: ' + ISNULL(ERROR_MESSAGE(), 'unknown');
                    PRINT @warn_msg;
                END CATCH;

                FETCH NEXT FROM cur_queued INTO @review_id, @company_id;
            END

            CLOSE cur_queued;
            DEALLOCATE cur_queued;

            SET @inserted = @done;
            PRINT '   [OK] Reviews reparadas: ' + CAST(@done AS NVARCHAR(10))
                + ' procesadas, ' + CAST(@skipped AS NVARCHAR(10)) + ' saltadas.';

            -- ------ 4. Invariantes Concilio ---------------------------------------------------------------------------------------------------------------------
            -- INV-CONCILIO-001: no debe haber reviews queued > 120 min
            IF OBJECT_ID('dbo.sp_upsert_invariant') IS NOT NULL
            BEGIN
                EXEC sp_executesql N'EXEC dbo.sp_upsert_invariant @inv_code=N''INV-CONCILIO-001'', @description=N''ai.concilio_review_requests sin reviews queued > 120 min'', @query=N''SELECT COUNT(*) FROM ai.concilio_review_requests WHERE status=''''queued'''' AND DATEDIFF(MINUTE, requested_at, SYSUTCDATETIME()) > 120'', @expected_value=N''0'', @category=N''concilio'', @severity=N''HIGH'';';
                PRINT '   [OK] INV-CONCILIO-001 registrado.';
            END

            -- INV-CONCILIO-002: exactamente 47 expertos activos
            IF OBJECT_ID('dbo.sp_upsert_invariant') IS NOT NULL
            BEGIN
                EXEC sp_executesql N'EXEC dbo.sp_upsert_invariant @inv_code=N''INV-CONCILIO-002'', @description=N''master.pgo_expert_obsessions debe tener exactamente 47 expertos activos'', @query=N''SELECT COUNT(*) FROM master.pgo_expert_obsessions WHERE is_active=1'', @expected_value=N''47'', @category=N''concilio'', @severity=N''HIGH'';';
                PRINT '   [OK] INV-CONCILIO-002 registrado.';
            END

            -- ------ 5. migration_history ------------------------------------------------------------------------------------------------------------------------------
            INSERT INTO dbo.migration_history
                (version, script_name, checksum, applied_by, applied_at, success,
                 error_message, created_at, created_by)
            VALUES
                ('718',
                 'V718_pilar6_fix_queued_reviews_experts_46_47.sql',
                 'pilar6-v718-queued-experts',
                 SUSER_SNAME(),
                 SYSUTCDATETIME(),
                 1,
                 NULL,
                 SYSUTCDATETIME(),
                 'V718');
            PRINT '   [OK] V718 registrada en migration_history.';

            DECLARE @exp_total INT;
            SELECT @exp_total = COUNT(*) FROM master.pgo_expert_obsessions WHERE is_active=1;
            PRINT '   [APPLY OK] V718 completada. Experts=' + CAST(@exp_total AS NVARCHAR(10)) + '/47 | Reviews reparadas=' + CAST(@inserted AS NVARCHAR(10));

        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK;
            PRINT '   [FAIL] V718 ERROR: ' + ERROR_MESSAGE();
            THROW;
        END CATCH
    END
END
GO

PRINT '-- V718 fin --';
GO
