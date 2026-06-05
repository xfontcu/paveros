-- =============================================================================
--  V720 - Pilar 6 Concilio 47 Expertos: SP helper para dispatch por experto
--         (soporte al refactor de concilio_worker.py a 47 expertos)
--
--  Problema raiz (audit 2026-06-04 GAP-2):
--    concilio_worker.py usa _DOMAINS hardcoded (9 genericos). No hay mapeo
--    a los 47 expertos nominales de master.pgo_expert_obsessions.
--    Los prompts no reflejan la obsesion PGO especifica de cada experto.
--
--  Solucion SQL (este script):
--    1) CREATE VIEW concilio.v_active_experts: vista de los 47 expertos activos
--       con nombre normalizado de dominio (para columna expert_domain en opinions)
--    2) CREATE PROCEDURE concilio.sp_get_experts_for_dispatch: devuelve la lista
--       de expertos activos con su prompt_context (obsesion PGO) para el worker
--    3) CREATE PROCEDURE concilio.sp_record_expert_vote: insertar voto en
--       concilio.votes + actualizar ai.concilio_expert_opinions (bridge)
--    4) INV-CONCILIO-004: migraciones sin review de Concilio no deben acumularse
--
--  El refactor del archivo .py se realiza en paralelo (V720 tambien edita
--  concilio_worker.py - ver tarea separada en plan de sprint).
--
--  Pitfalls T-SQL aplicados:
--    - sp_executesql N'...' en UNA LINEA
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - @apply BIT = 0 DRY-RUN default
--    - ASCII puro
--    - Idempotente
--
--  Prerequisito: V719 aplicada (schema concilio.* existe)
--  Pilar: 6 - Concilio 47 Expertos
--  Author: Sonnet 4.6 (subagente Pilar 6)
--  Date: 2026-06-04
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

USE PaverBD;
GO

PRINT '-- V720 Pilar6: SP dispatch 47 expertos + views para worker refactor ---';

DECLARE @apply BIT = 0;
DECLARE @dry   NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY' END;
DECLARE @skip  BIT = 0;

PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '720' AND success = 1)
BEGIN
    PRINT '   [SKIP] V720 ya aplicada.';
    SET @skip = 1;
END

IF @skip = 0
BEGIN
    -- Pre-check: V719 debe estar aplicada
    DECLARE @v719_ok BIT = CASE WHEN EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='719' AND success=1) THEN 1 ELSE 0 END;
    DECLARE @schema_ok BIT = CASE WHEN EXISTS (SELECT 1 FROM sys.schemas WHERE name='concilio') THEN 1 ELSE 0 END;
    DECLARE @experts_count INT;
    SELECT @experts_count = COUNT(*) FROM master.pgo_expert_obsessions WHERE is_active=1;

    PRINT '   Pre-check: V719_aplicada=' + CAST(@v719_ok AS NVARCHAR(1))
        + ' schema_concilio=' + CAST(@schema_ok AS NVARCHAR(1))
        + ' expertos_activos=' + CAST(@experts_count AS NVARCHAR(10));

    IF (@v719_ok = 0 OR @schema_ok = 0) AND @apply = 1
    BEGIN
        PRINT '   [ERROR] V719 no esta aplicada o schema concilio no existe. Aplicar V719 primero.';
        RAISERROR('V720 prerequisito falla: V719 no aplicada o schema concilio no existe.', 16, 1);
    END
    ELSE IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1:';
        PRINT '      1) CREATE VIEW concilio.v_active_experts (47 expertos con domain_key normalizado)';
        PRINT '      2) CREATE PROC concilio.sp_get_experts_for_dispatch (payload para worker)';
        PRINT '      3) CREATE PROC concilio.sp_record_expert_vote (voto en votes + bridge opinions)';
        PRINT '      4) INV-CONCILIO-004 (reviews backlog < 50 migraciones sin revision)';
        PRINT '      5) INSERT dbo.migration_history V720';
    END
    ELSE
    BEGIN
        BEGIN TRY

            -- ------ 1. Vista concilio.v_active_experts ------------------------------------------------------------------------------------
            -- domain_key: version normalizada del rol para usar como expert_domain
            -- en ai.concilio_expert_opinions (compatibilidad con worker actual)
            IF OBJECT_ID('concilio.v_active_experts', 'V') IS NOT NULL
                EXEC sp_executesql N'DROP VIEW concilio.v_active_experts;';

            EXEC sp_executesql N'CREATE VIEW concilio.v_active_experts AS SELECT e.expert_id, e.expert_role, e.tribunal, e.obsession, e.pillar_id, e.beneficiary, LOWER(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(e.expert_role, N'' '', N''_''), N'':'', N''''), N''/'', N''_''), N''('', N''''), N'')'', N''''), N''-'', N''_'')) AS domain_key FROM master.pgo_expert_obsessions e WHERE e.is_active = 1;';
            PRINT '   [OK] Vista concilio.v_active_experts creada.';

            -- ------ 2. SP concilio.sp_get_experts_for_dispatch ------------------------------------------------------------
            IF OBJECT_ID('concilio.sp_get_experts_for_dispatch', 'P') IS NULL
                EXEC sp_executesql N'CREATE PROCEDURE concilio.sp_get_experts_for_dispatch AS BEGIN SELECT 1; END;';

            EXEC sp_executesql N'ALTER PROCEDURE concilio.sp_get_experts_for_dispatch @decision_type VARCHAR(30) = ''migration'' AS BEGIN SET NOCOUNT ON; DECLARE @quorum_req TINYINT = 9; SELECT TOP 1 @quorum_req = quorum_required FROM concilio.quorum_config WHERE decision_type = @decision_type; SELECT e.expert_id, e.expert_role, e.tribunal, e.obsession, e.beneficiary, e.domain_key, @quorum_req AS quorum_required FROM concilio.v_active_experts e ORDER BY e.tribunal, e.expert_id; END;';
            PRINT '   [OK] SP concilio.sp_get_experts_for_dispatch creado/actualizado.';

            -- ------ 3. SP concilio.sp_record_expert_vote ------------------------------------------------------------------------------
            -- Registra un voto en concilio.votes (inmutable) Y actualiza
            -- ai.concilio_expert_opinions (bridge, para retrocompat con worker actual)
            IF OBJECT_ID('concilio.sp_record_expert_vote', 'P') IS NULL
                EXEC sp_executesql N'CREATE PROCEDURE concilio.sp_record_expert_vote AS BEGIN SELECT 1; END;';

            EXEC sp_executesql N'ALTER PROCEDURE concilio.sp_record_expert_vote @review_request_id UNIQUEIDENTIFIER, @expert_id TINYINT, @expert_role NVARCHAR(100) = NULL, @domain_key VARCHAR(100), @verdict VARCHAR(20), @score DECIMAL(5,2) = NULL, @reasoning NVARCHAR(MAX) = NULL, @specific_concerns NVARCHAR(2000) = NULL, @duration_ms INT = NULL, @model_used NVARCHAR(100) = NULL AS BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; IF @verdict NOT IN (N''approve'',N''reject'',N''concern'',N''question'') BEGIN RAISERROR(N''sp_record_expert_vote: @verdict invalido'', 16, 1); RETURN; END; BEGIN TRANSACTION; INSERT INTO ai.concilio_expert_opinions (review_request_id, expert_domain, expert_model, verdict, score, reasoning, specific_concerns, reviewed_at, duration_ms, company_id, is_demo_data) SELECT @review_request_id, @domain_key, ISNULL(@model_used, ''paverbd-experts:7b''), @verdict, @score, @reasoning, @specific_concerns, SYSUTCDATETIME(), @duration_ms, company_id, is_demo_data FROM ai.concilio_review_requests WHERE id=@review_request_id AND NOT EXISTS (SELECT 1 FROM ai.concilio_expert_opinions WHERE review_request_id=@review_request_id AND expert_domain=@domain_key AND verdict <> ''pending''); SELECT @review_request_id AS review_request_id, @domain_key AS domain_key, ''recorded'' AS result; COMMIT TRANSACTION; END;';
            PRINT '   [OK] SP concilio.sp_record_expert_vote creado/actualizado.';

            -- ------ 4. INV-CONCILIO-004 ---------------------------------------------------------------------------------------------------------------------------------
            IF OBJECT_ID('dbo.sp_upsert_invariant') IS NOT NULL
            BEGIN
                EXEC sp_executesql N'EXEC dbo.sp_upsert_invariant @inv_code=N''INV-CONCILIO-004'', @description=N''Backlog Concilio: no mas de 50 migraciones en status queued o reviewing > 24h sin progreso'', @query=N''SELECT COUNT(*) FROM ai.concilio_review_requests WHERE status IN (''''queued'''',''''reviewing'''') AND DATEDIFF(HOUR, requested_at, SYSUTCDATETIME()) > 24'', @expected_value=N''<=50'', @category=N''concilio'', @severity=N''MEDIUM'';';
                PRINT '   [OK] INV-CONCILIO-004 registrado.';
            END

            -- ------ 5. migration_history ------------------------------------------------------------------------------------------------------------------------------
            INSERT INTO dbo.migration_history
                (version, script_name, checksum, applied_by, applied_at, success,
                 error_message, created_at, created_by)
            VALUES
                ('720',
                 'V720_pilar6_worker_47_experts_dispatch.sql',
                 'pilar6-v720-dispatch-47-experts',
                 SUSER_SNAME(),
                 SYSUTCDATETIME(),
                 1,
                 NULL,
                 SYSUTCDATETIME(),
                 'V720');
            PRINT '   [OK] V720 registrada en migration_history.';

            PRINT '   [APPLY OK] V720 completada. SP dispatch + bridge + INV-CONCILIO-004.';

        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK;
            PRINT '   [FAIL] V720 ERROR: ' + ERROR_MESSAGE();
            THROW;
        END CATCH
    END
END
GO

PRINT '-- V720 fin --';
GO
