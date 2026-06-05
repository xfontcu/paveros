-- =============================================================================
--  V719 - Pilar 6 Concilio 47 Expertos: Schema concilio.* con tablas formales
--         de gobernanza (decisions, votes inmutables, quorum_config)
--
--  Problema raiz (audit 2026-06-04 GAP-4/5/6):
--    - No existe schema 'concilio' dedicado (todo en ai.* multiproposito)
--    - No existe quorum dinamico (sp hardcodea @total_count=9)
--    - ai.concilio_expert_opinions permite UPDATE post-voto (viola inmutabilidad)
--    - No hay tabla de decisiones formales para ADRs, politicas, Biblias
--
--  Solucion:
--    CREATE SCHEMA concilio
--    CREATE TABLE concilio.decisions (decisions formales append-only)
--    CREATE TABLE concilio.votes (votos inmutables - trigger anti-UPDATE/DELETE)
--    CREATE TABLE concilio.quorum_config (5 tipos: migration/adr/policy/emergency/biblia)
--    CREATE VIEW concilio.v_migration_reviews (bridge ai.* -> concilio.*)
--    CREATE VIEW concilio.v_quorum_progress (progreso quorum por decision)
--    ALTER ai.sp_concilio_record_opinion (parametrizar quorum vs hardcoded 9)
--
--  Pitfalls T-SQL aplicados (feedback_sql_server_redaccion_scripts_pitfalls):
--    - sp_executesql N'...' en UNA LINEA para CREATE SCHEMA, CREATE TRIGGER,
--      ALTER PROCEDURE
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - @apply BIT = 0 DRY-RUN default
--    - No iteraciones CURSOR -> TRAN unica para DDL estatico
--    - ASCII puro
--    - Idempotente: IF NOT EXISTS / IF OBJECT_ID IS NULL
--
--  Prerequisito: V718 aplicada
--  Pilar: 6 - Concilio 47 Expertos
--  Author: Sonnet 4.6 (subagente Pilar 6)
--  Date: 2026-06-04
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

USE PaverBD;
GO

PRINT '-- V719 Pilar6: Schema concilio.* + quorum_config + votes inmutables ---';

DECLARE @apply BIT = 0;
DECLARE @dry   NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY' END;
DECLARE @skip  BIT = 0;

PRINT '   Modo: ' + @dry;

-- Guard idempotencia
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '719' AND success = 1)
BEGIN
    PRINT '   [SKIP] V719 ya aplicada.';
    SET @skip = 1;
END

IF @skip = 0
BEGIN
    -- Pre-check
    DECLARE @schema_exists BIT = CASE WHEN EXISTS (SELECT 1 FROM sys.schemas WHERE name='concilio') THEN 1 ELSE 0 END;
    DECLARE @decisions_exists BIT = CASE WHEN OBJECT_ID('concilio.decisions','U') IS NOT NULL THEN 1 ELSE 0 END;
    DECLARE @votes_exists BIT = CASE WHEN OBJECT_ID('concilio.votes','U') IS NOT NULL THEN 1 ELSE 0 END;
    DECLARE @quorum_exists BIT = CASE WHEN OBJECT_ID('concilio.quorum_config','U') IS NOT NULL THEN 1 ELSE 0 END;

    PRINT '   Pre-check: schema_concilio=' + CAST(@schema_exists AS NVARCHAR(1))
        + ' decisions=' + CAST(@decisions_exists AS NVARCHAR(1))
        + ' votes=' + CAST(@votes_exists AS NVARCHAR(1))
        + ' quorum_config=' + CAST(@quorum_exists AS NVARCHAR(1));

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1:';
        PRINT '      1) CREATE SCHEMA concilio (si no existe)';
        PRINT '      2) CREATE TABLE concilio.decisions (append-only formal decisions)';
        PRINT '      3) CREATE TABLE concilio.votes (votos inmutables, trigger anti-UPDATE)';
        PRINT '      4) CREATE TABLE concilio.quorum_config (5 tipos quorum)';
        PRINT '      5) INSERT 5 rows quorum_config (migration/adr/policy/emergency/biblia)';
        PRINT '      6) CREATE VIEW concilio.v_migration_reviews (bridge ai.* -> concilio)';
        PRINT '      7) CREATE VIEW concilio.v_quorum_progress (progreso por decision)';
        PRINT '      8) ALTER ai.sp_concilio_record_opinion para quorum dinamico';
        PRINT '      9) INV-CONCILIO-003 trigger inmutabilidad activo';
        PRINT '     10) INSERT dbo.migration_history V719';
    END
    ELSE
    BEGIN
        BEGIN TRY
            -- ------ 1. Schema concilio ------------------------------------------------------------------------------------------------------------------------------------
            IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'concilio')
            BEGIN
                EXEC sp_executesql N'CREATE SCHEMA concilio AUTHORIZATION dbo;';
                PRINT '   [OK] SCHEMA concilio creado.';
            END
            ELSE
                PRINT '   [OK] SCHEMA concilio ya existe - skip.';

            -- ------ 2. concilio.decisions ---------------------------------------------------------------------------------------------------------------------------
            IF OBJECT_ID('concilio.decisions', 'U') IS NULL
            BEGIN
                EXEC sp_executesql N'CREATE TABLE concilio.decisions (id UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY, decision_code VARCHAR(30) NOT NULL, decision_type VARCHAR(30) NOT NULL, subject NVARCHAR(500) NOT NULL, context_sql NVARCHAR(MAX) NULL, quorum_required TINYINT NOT NULL DEFAULT 9, quorum_achieved TINYINT NULL, aggregate_verdict VARCHAR(20) NULL, aggregate_score DECIMAL(5,2) NULL, opened_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), closed_at DATETIME2 NULL, opened_by NVARCHAR(100) NULL, company_id UNIQUEIDENTIFIER NULL, is_demo_data BIT NOT NULL DEFAULT 0, CONSTRAINT uq_concilio_decision_code UNIQUE (decision_code));';
                PRINT '   [OK] concilio.decisions creada.';
            END
            ELSE
                PRINT '   [OK] concilio.decisions ya existe - skip.';

            -- ------ 3. concilio.votes (inmutable) ---------------------------------------------------------------------------------------------------
            IF OBJECT_ID('concilio.votes', 'U') IS NULL
            BEGIN
                EXEC sp_executesql N'CREATE TABLE concilio.votes (id UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY, decision_id UNIQUEIDENTIFIER NOT NULL REFERENCES concilio.decisions(id), expert_id TINYINT NOT NULL, expert_role NVARCHAR(100) NULL, verdict VARCHAR(20) NOT NULL, score DECIMAL(5,2) NULL, reasoning NVARCHAR(MAX) NULL, specific_concerns NVARCHAR(2000) NULL, voted_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), duration_ms INT NULL, model_used NVARCHAR(100) NULL, signature_hash NVARCHAR(64) NULL, company_id UNIQUEIDENTIFIER NULL, is_demo_data BIT NOT NULL DEFAULT 0);';
                PRINT '   [OK] concilio.votes creada.';
            END
            ELSE
                PRINT '   [OK] concilio.votes ya existe - skip.';

            -- Trigger anti-UPDATE/DELETE en votes (inmutabilidad post-voto)
            IF OBJECT_ID('concilio.trg_votes_immutable', 'TR') IS NULL
            BEGIN
                EXEC sp_executesql N'CREATE TRIGGER concilio.trg_votes_immutable ON concilio.votes AFTER UPDATE, DELETE AS BEGIN SET NOCOUNT ON; RAISERROR(N''concilio.votes: INMUTABLE. Los votos no pueden modificarse ni eliminarse post-registro. (V719)'', 16, 1); ROLLBACK TRANSACTION; END;';
                PRINT '   [OK] Trigger concilio.trg_votes_immutable creado.';
            END
            ELSE
                PRINT '   [OK] Trigger trg_votes_immutable ya existe - skip.';

            -- ------ 4. concilio.quorum_config ---------------------------------------------------------------------------------------------------------------
            IF OBJECT_ID('concilio.quorum_config', 'U') IS NULL
            BEGIN
                EXEC sp_executesql N'CREATE TABLE concilio.quorum_config (decision_type VARCHAR(30) NOT NULL PRIMARY KEY, quorum_required TINYINT NOT NULL, experts_total TINYINT NOT NULL DEFAULT 47, description NVARCHAR(200) NULL, created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());';
                PRINT '   [OK] concilio.quorum_config creada.';

                INSERT INTO concilio.quorum_config
                    (decision_type, quorum_required, experts_total, description)
                VALUES
                    ('migration',   9, 47, 'Migraciones SQL: 9 dominios genericos (modo rapido)'),
                    ('adr',        24, 47, 'ADRs: mayoria simple 47 expertos (24/47)'),
                    ('policy',     30, 47, 'Cambios politica P0: quorum reforzado (30/47)'),
                    ('emergency',   5, 47, 'Emergencia operativa: quorum minimo (5/47) + Director obligatorio'),
                    ('biblia',     47, 47, 'Firma Biblia: unanimidad 47 expertos');
                PRINT '   [OK] 5 rows quorum_config insertadas.';
            END
            ELSE
                PRINT '   [OK] concilio.quorum_config ya existe - skip.';

            -- ------ 5. Vista concilio.v_migration_reviews ---------------------------------------------------------------------------
            IF OBJECT_ID('concilio.v_migration_reviews', 'V') IS NOT NULL
                EXEC sp_executesql N'DROP VIEW concilio.v_migration_reviews;';
            EXEC sp_executesql N'CREATE VIEW concilio.v_migration_reviews AS SELECT r.id AS review_request_id, r.migration_version, r.status, r.aggregate_verdict, r.aggregate_score, r.requested_at, r.completed_at, COUNT(o.id) AS total_opinions, SUM(CASE WHEN o.verdict != ''pending'' THEN 1 ELSE 0 END) AS completed_opinions, SUM(CASE WHEN o.verdict = ''pending'' THEN 1 ELSE 0 END) AS pending_opinions FROM ai.concilio_review_requests r LEFT JOIN ai.concilio_expert_opinions o ON o.review_request_id = r.id GROUP BY r.id, r.migration_version, r.status, r.aggregate_verdict, r.aggregate_score, r.requested_at, r.completed_at;';
            PRINT '   [OK] Vista concilio.v_migration_reviews creada/actualizada.';

            -- ------ 6. Vista concilio.v_quorum_progress ---------------------------------------------------------------------------------
            IF OBJECT_ID('concilio.v_quorum_progress', 'V') IS NOT NULL
                EXEC sp_executesql N'DROP VIEW concilio.v_quorum_progress;';
            EXEC sp_executesql N'CREATE VIEW concilio.v_quorum_progress AS SELECT d.id AS decision_id, d.decision_code, d.decision_type, d.subject, d.quorum_required, d.aggregate_verdict, COUNT(v.id) AS votes_cast, SUM(CASE WHEN v.verdict = ''approve'' THEN 1 ELSE 0 END) AS votes_approve, SUM(CASE WHEN v.verdict = ''reject'' THEN 1 ELSE 0 END) AS votes_reject, SUM(CASE WHEN v.verdict IN (''concern'',''question'') THEN 1 ELSE 0 END) AS votes_concern, AVG(v.score) AS avg_score, d.opened_at, d.closed_at FROM concilio.decisions d LEFT JOIN concilio.votes v ON v.decision_id = d.id GROUP BY d.id, d.decision_code, d.decision_type, d.subject, d.quorum_required, d.aggregate_verdict, d.opened_at, d.closed_at;';
            PRINT '   [OK] Vista concilio.v_quorum_progress creada/actualizada.';

            -- ------ 7. ALTER ai.sp_concilio_record_opinion: quorum dinamico ---------------------
            -- Refactoriza el SP para consultar concilio.quorum_config en lugar
            -- de hardcodear @total_count=9. Si concilio.quorum_config no existe
            -- (pre-V719) usa 9 como fallback seguro.
            EXEC sp_executesql N'ALTER PROCEDURE ai.sp_concilio_record_opinion @review_request_id UNIQUEIDENTIFIER, @expert_domain VARCHAR(50), @verdict VARCHAR(20), @score DECIMAL(5,2) = NULL, @reasoning NVARCHAR(MAX) = NULL, @concerns NVARCHAR(2000) = NULL, @alternatives NVARCHAR(2000) = NULL, @duration_ms INT = NULL AS BEGIN SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON; IF @review_request_id IS NULL BEGIN RAISERROR(N''sp_concilio_record_opinion: @review_request_id obligatorio'', 16, 1); RETURN; END; IF @expert_domain IS NULL BEGIN RAISERROR(N''sp_concilio_record_opinion: @expert_domain obligatorio'', 16, 1); RETURN; END; IF @verdict NOT IN (N''approve'',N''reject'',N''concern'',N''question'') BEGIN RAISERROR(N''sp_concilio_record_opinion: @verdict invalido'', 16, 1); RETURN; END; DECLARE @quorum_req TINYINT = 9; SELECT TOP 1 @quorum_req = quorum_required FROM concilio.quorum_config WHERE decision_type = ''migration''; BEGIN TRANSACTION; UPDATE ai.concilio_expert_opinions SET verdict=@verdict, score=@score, reasoning=@reasoning, specific_concerns=@concerns, alternatives_suggested=@alternatives, reviewed_at=SYSUTCDATETIME(), duration_ms=@duration_ms WHERE review_request_id=@review_request_id AND expert_domain=@expert_domain; IF @@ROWCOUNT = 0 BEGIN ROLLBACK TRANSACTION; RAISERROR(N''sp_concilio_record_opinion: opinion no encontrada para (review_request_id, expert_domain)'', 16, 1); RETURN; END; DECLARE @pending_count INT; DECLARE @total_count INT; DECLARE @reject_count INT; DECLARE @approve_count INT; DECLARE @avg_score DECIMAL(5,2); DECLARE @agg_verdict VARCHAR(20); DECLARE @agg_concerns NVARCHAR(MAX); SELECT @pending_count=SUM(CASE WHEN verdict=N''pending'' THEN 1 ELSE 0 END), @total_count=COUNT(*), @reject_count=SUM(CASE WHEN verdict=N''reject'' THEN 1 ELSE 0 END), @approve_count=SUM(CASE WHEN verdict=N''approve'' THEN 1 ELSE 0 END), @avg_score=AVG(CASE WHEN score IS NOT NULL THEN score END) FROM ai.concilio_expert_opinions WHERE review_request_id=@review_request_id; IF @pending_count = 0 AND @total_count >= @quorum_req BEGIN SET @agg_verdict = CASE WHEN @reject_count > 0 THEN N''FAIL'' WHEN @approve_count = @total_count THEN N''PASS'' ELSE N''CONDITIONAL'' END; SELECT @agg_concerns = STRING_AGG(N''['' + expert_domain + N''] '' + ISNULL(specific_concerns, reasoning), N'' | '') FROM ai.concilio_expert_opinions WHERE review_request_id=@review_request_id AND verdict IN (N''concern'',N''reject'',N''question'') AND (specific_concerns IS NOT NULL OR reasoning IS NOT NULL); UPDATE ai.concilio_review_requests SET aggregate_verdict=@agg_verdict, aggregate_score=@avg_score, aggregate_concerns=@agg_concerns, status=CASE WHEN @agg_verdict=N''PASS'' THEN N''approved'' WHEN @agg_verdict=N''FAIL'' THEN N''rejected'' ELSE N''partial'' END, completed_at=SYSUTCDATETIME() WHERE id=@review_request_id; END; COMMIT TRANSACTION; SELECT r.id, r.migration_version, r.status, r.aggregate_verdict, r.aggregate_score, @pending_count AS pending_opinions_remaining, @total_count AS total_opinions FROM ai.concilio_review_requests r WHERE r.id=@review_request_id; END;';
            PRINT '   [OK] ai.sp_concilio_record_opinion alterado con quorum dinamico.';

            -- ------ 8. INV-CONCILIO-003 ---------------------------------------------------------------------------------------------------------------------------------
            IF OBJECT_ID('dbo.sp_upsert_invariant') IS NOT NULL
            BEGIN
                EXEC sp_executesql N'EXEC dbo.sp_upsert_invariant @inv_code=N''INV-CONCILIO-003'', @description=N''concilio.trg_votes_immutable activo (votos inmutables post-registro)'', @query=N''SELECT COUNT(*) FROM sys.triggers t JOIN sys.objects o ON t.parent_id=o.object_id WHERE t.name=''''trg_votes_immutable'''' AND t.is_disabled=0'', @expected_value=N''1'', @category=N''concilio'', @severity=N''HIGH'';';
                PRINT '   [OK] INV-CONCILIO-003 registrado.';
            END

            -- ------ 9. migration_history ------------------------------------------------------------------------------------------------------------------------------
            INSERT INTO dbo.migration_history
                (version, script_name, checksum, applied_by, applied_at, success,
                 error_message, created_at, created_by)
            VALUES
                ('719',
                 'V719_pilar6_schema_concilio_decisions_votes_quorum.sql',
                 'pilar6-v719-schema-concilio',
                 SUSER_SNAME(),
                 SYSUTCDATETIME(),
                 1,
                 NULL,
                 SYSUTCDATETIME(),
                 'V719');
            PRINT '   [OK] V719 registrada en migration_history.';

            PRINT '   [APPLY OK] V719 completada. Schema concilio.* + quorum_config + votes inmutables.';

        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK;
            PRINT '   [FAIL] V719 ERROR: ' + ERROR_MESSAGE();
            THROW;
        END CATCH
    END
END
GO

PRINT '-- V719 fin --';
GO
