-- =============================================================================
--  V721 - Pilar 6 Concilio 47 Expertos: SP para endpoint /concilio/reviews +
--         vista de soporte al dashboard UI
--
--  Problema raiz (audit 2026-06-04 GAP-7):
--    El dashboard frontend ConcilioV27Dashboard.tsx llama a /concilio/dashboard
--    que no incluye metricas de review_requests ni votaciones por experto.
--    Director no tiene visibilidad del estado operativo del Concilio IA.
--
--  Solucion SQL (este script):
--    1) CREATE VIEW concilio.v_reviews_summary: resumen de todas las reviews
--       con metricas de votacion para el endpoint /concilio/reviews
--    2) CREATE VIEW concilio.v_expert_scores: score promedio por expert_domain
--       para el endpoint /concilio/reviews (seccion expert_scores)
--    3) CREATE PROCEDURE concilio.sp_get_reviews_dashboard: payload completo
--       para el endpoint Python GET /concilio/reviews
--    El endpoint Python y componente React se crean en archivos separados
--    (routes/concilio.py y pages/ConcilioDashboard.tsx).
--
--  Pitfalls T-SQL aplicados:
--    - sp_executesql N'...' en UNA LINEA
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - @apply BIT = 0 DRY-RUN default
--    - ASCII puro
--    - Idempotente
--
--  Prerequisito: V720 aplicada
--  Pilar: 6 - Concilio 47 Expertos
--  Author: Sonnet 4.6 (subagente Pilar 6)
--  Date: 2026-06-04
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

USE PaverBD;
GO

PRINT '-- V721 Pilar6: Vistas + SP para endpoint /concilio/reviews dashboard --';

DECLARE @apply BIT = 0;
DECLARE @dry   NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY' END;
DECLARE @skip  BIT = 0;

PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '721' AND success = 1)
BEGIN
    PRINT '   [SKIP] V721 ya aplicada.';
    SET @skip = 1;
END

IF @skip = 0
BEGIN
    DECLARE @v720_ok BIT = CASE WHEN EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='720' AND success=1) THEN 1 ELSE 0 END;
    DECLARE @schema_ok BIT = CASE WHEN EXISTS (SELECT 1 FROM sys.schemas WHERE name='concilio') THEN 1 ELSE 0 END;

    PRINT '   Pre-check: V720_aplicada=' + CAST(@v720_ok AS NVARCHAR(1))
        + ' schema_concilio=' + CAST(@schema_ok AS NVARCHAR(1));

    IF (@v720_ok = 0 OR @schema_ok = 0) AND @apply = 1
    BEGIN
        PRINT '   [ERROR] V720 no aplicada o schema concilio no existe.';
        RAISERROR('V721 prerequisito falla: V720 no aplicada o schema concilio no existe.', 16, 1);
    END
    ELSE IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1:';
        PRINT '      1) CREATE VIEW concilio.v_reviews_summary (metricas por status/verdict)';
        PRINT '      2) CREATE VIEW concilio.v_expert_scores (score promedio por dominio)';
        PRINT '      3) CREATE PROC concilio.sp_get_reviews_dashboard (payload GET /concilio/reviews)';
        PRINT '      4) INSERT dbo.migration_history V721';
    END
    ELSE
    BEGIN
        BEGIN TRY

            -- ------ 1. Vista concilio.v_reviews_summary ---------------------------------------------------------------------------------
            IF OBJECT_ID('concilio.v_reviews_summary', 'V') IS NOT NULL
                EXEC sp_executesql N'DROP VIEW concilio.v_reviews_summary;';

            EXEC sp_executesql N'CREATE VIEW concilio.v_reviews_summary AS SELECT COUNT(*) AS total, SUM(CASE WHEN r.status=''queued''    THEN 1 ELSE 0 END) AS queued, SUM(CASE WHEN r.status=''reviewing'' THEN 1 ELSE 0 END) AS reviewing, SUM(CASE WHEN r.status=''approved''  THEN 1 ELSE 0 END) AS approved, SUM(CASE WHEN r.status=''rejected''  THEN 1 ELSE 0 END) AS rejected, SUM(CASE WHEN r.status=''partial''   THEN 1 ELSE 0 END) AS partial_conditional, SUM(CASE WHEN r.status NOT IN (''queued'',''reviewing'',''approved'',''rejected'',''partial'') THEN 1 ELSE 0 END) AS other_status, AVG(CASE WHEN r.aggregate_score IS NOT NULL THEN r.aggregate_score END) AS avg_score_global, MAX(r.completed_at) AS last_completed_at, MIN(CASE WHEN r.status IN (''queued'',''reviewing'') THEN r.requested_at END) AS oldest_pending_at FROM ai.concilio_review_requests r;';
            PRINT '   [OK] Vista concilio.v_reviews_summary creada.';

            -- ------ 2. Vista concilio.v_expert_scores ---------------------------------------------------------------------------------------
            IF OBJECT_ID('concilio.v_expert_scores', 'V') IS NOT NULL
                EXEC sp_executesql N'DROP VIEW concilio.v_expert_scores;';

            EXEC sp_executesql N'CREATE VIEW concilio.v_expert_scores AS SELECT o.expert_domain, COUNT(*) AS total_opinions, SUM(CASE WHEN o.verdict=''approve'' THEN 1 ELSE 0 END) AS approvals, SUM(CASE WHEN o.verdict=''reject'' THEN 1 ELSE 0 END) AS rejections, SUM(CASE WHEN o.verdict IN (''concern'',''question'') THEN 1 ELSE 0 END) AS concerns, AVG(CASE WHEN o.score IS NOT NULL THEN o.score END) AS avg_score, SUM(CASE WHEN o.verdict=''pending'' THEN 1 ELSE 0 END) AS pending FROM ai.concilio_expert_opinions o GROUP BY o.expert_domain;';
            PRINT '   [OK] Vista concilio.v_expert_scores creada.';

            -- ------ 3. SP concilio.sp_get_reviews_dashboard ---------------------------------------------------------------------
            IF OBJECT_ID('concilio.sp_get_reviews_dashboard', 'P') IS NULL
                EXEC sp_executesql N'CREATE PROCEDURE concilio.sp_get_reviews_dashboard AS BEGIN SELECT 1; END;';

            EXEC sp_executesql N'ALTER PROCEDURE concilio.sp_get_reviews_dashboard @company_id UNIQUEIDENTIFIER = NULL, @limit_recent INT = 20 AS BEGIN SET NOCOUNT ON; SELECT total, queued, reviewing, approved, rejected, partial_conditional, avg_score_global, last_completed_at, oldest_pending_at FROM concilio.v_reviews_summary; SELECT expert_domain, total_opinions, approvals, rejections, concerns, avg_score, pending FROM concilio.v_expert_scores ORDER BY avg_score DESC; SELECT TOP (@limit_recent) r.id, r.migration_version, r.status, r.aggregate_verdict, r.aggregate_score, r.requested_at, r.completed_at, COUNT(o.id) AS total_opinions, SUM(CASE WHEN o.verdict!=''pending'' THEN 1 ELSE 0 END) AS completed_opinions FROM ai.concilio_review_requests r LEFT JOIN ai.concilio_expert_opinions o ON o.review_request_id=r.id WHERE (@company_id IS NULL OR r.company_id=@company_id) GROUP BY r.id, r.migration_version, r.status, r.aggregate_verdict, r.aggregate_score, r.requested_at, r.completed_at ORDER BY r.requested_at DESC; SELECT COUNT(*) AS total_experts_active FROM master.pgo_expert_obsessions WHERE is_active=1; SELECT quorum_required, experts_total, description FROM concilio.quorum_config WHERE decision_type=''migration''; END;';
            PRINT '   [OK] SP concilio.sp_get_reviews_dashboard creado/actualizado.';

            -- ------ 4. migration_history ------------------------------------------------------------------------------------------------------------------------------
            INSERT INTO dbo.migration_history
                (version, script_name, checksum, applied_by, applied_at, success,
                 error_message, created_at, created_by)
            VALUES
                ('721',
                 'V721_pilar6_endpoint_concilio_reviews_ui.sql',
                 'pilar6-v721-reviews-dashboard-sp',
                 SUSER_SNAME(),
                 SYSUTCDATETIME(),
                 1,
                 NULL,
                 SYSUTCDATETIME(),
                 'V721');
            PRINT '   [OK] V721 registrada en migration_history.';

            PRINT '   [APPLY OK] V721 completada. Vistas + SP para endpoint /concilio/reviews.';

        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK;
            PRINT '   [FAIL] V721 ERROR: ' + ERROR_MESSAGE();
            THROW;
        END CATCH
    END
END
GO

PRINT '-- V721 fin --';
GO
